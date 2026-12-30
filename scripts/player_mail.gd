extends RefCounted
const Dates = preload("res://scripts/career_dates.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")

# Persistent mail is a presentation of real career events, never an independent offer generator.
const LIMIT := 180

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("player_mail",{}) if c.get("player_mail",{}) is Dictionary else {}
	if not s.get("messages") is Array: s["messages"]=[]
	if not s.get("seen") is Dictionary: s["seen"]={}
	if not s.get("serial") is int and not s.get("serial") is float: s["serial"]=0
	# Normalize old saves once: valid unique IDs, serial above every existing
	# letter, and safe terms. Never discard a valid letter or reset read flags.
	if int(s.get("schema_version",0))!=2:
		var serial := maxi(0,int(s["serial"]))
		for m in s["messages"]:
			if m is Dictionary: serial=maxi(serial,int(m.get("id",0)))
		var ids := {}
		var valid: Array=[]
		for m in s["messages"]:
			if not m is Dictionary: continue
			var id := int(m.get("id",0))
			if id<=0 or ids.has(id):
				serial+=1
				id=serial
			m["id"]=id
			ids[id]=true
			if not m.get("terms") is Dictionary: m["terms"]={}
			if not m.has("day"): m["day"]=int(c.get("day",1))
			if not m.has("subject"): m["subject"]="CAREER_UPDATE"
			if not m.has("kind"): m["kind"]="INFO"
			valid.append(m)
		s["messages"]=valid
		s["serial"]=serial
		s["schema_version"]=2
	c["player_mail"]=s
	return s

# Keep actionable offers even when routine notices fill the mailbox.
# Expired/closed letters and archived notices are safe to remove first.
static func requires_open(m: Dictionary) -> bool:
	return str(m.get("subject",""))=="DM_ELITE_DROP" and not bool(m.get("read",false))

static func _trim(c: Dictionary,s: Dictionary) -> void:
	while s["messages"].size()>LIMIT:
		var remove_index := -1
		# Prefer already read/archived notices before any unread routine mail.
		for pass_index in range(2):
			for i in range(s["messages"].size()-1,-1,-1):
				var letter = s["messages"][i]
				if not letter is Dictionary:
					remove_index=i
					break
				if requires_open(letter) or not opportunity(c,letter).is_empty(): continue
				if pass_index==0 and not bool(letter.get("read",false)) and not bool(letter.get("archived",false)): continue
				remove_index=i
				break
			if remove_index>=0: break
		if remove_index<0:
			# Never silently discard a real offer; the career model bounds
			# the number of simultaneous offers independently of the inbox.
			break
		s["messages"].remove_at(remove_index)

static func send(c: Dictionary,key: String,kind: String,sender: String,subject: String,detail: String = "",tag: String = "",expires: int = 0,day: int = -1,terms: Dictionary = {},minute: int = -1) -> void:
	var s := state(c)
	if s["seen"].has(key): return
	s["seen"][key]=int(c.get("day",1))
	s["serial"]=int(s["serial"])+1
	var m := {"id":int(s["serial"]),"kind":kind,"sender":sender,"subject":subject,"detail":detail,"tag":tag,"expires":expires,"day":int(c.get("day",1)) if day<0 else day,"read":false,"terms":terms.duplicate(true),"archived":false,"status":""}
	# Store the event clock, never the reader's clock. A restored letter with
	# only a date stays date-only (-2); time is not inferred for a past day.
	var cal = c.get("calendar")
	if minute==-1 and int(m["day"])==int(c.get("day",1)) and cal is Dictionary:
		minute=int(cal.get("minute",-1))
	if minute>=0 and minute<1440: m["minute"]=minute
	s["messages"].push_front(m)
	_trim(c,s)
	# Keep deduplication longer than an offer can be valid, without growing saves forever.
	if s["seen"].size()>LIMIT*4:
		var cutoff := int(c.get("day",1))-120
		for k in s["seen"].keys():
			if int(s["seen"][k])<cutoff: s["seen"].erase(k)
		while s["seen"].size()>LIMIT*4: s["seen"].erase(s["seen"].keys()[0])

static func opportunity_key(kind: String,tag: String,expires: int) -> String:
	return "%s:%s:%d" % [kind,tag,expires]

static func sync(c: Dictionary) -> void:
	var s := state(c)
	var p: Dictionary = c.get("pro_career",{}) if c.get("pro_career",{}) is Dictionary else {}
	var day := int(c.get("day",1))
	var initializing:=not bool(s.get("introduced",false))
	if initializing:
		s["introduced"]=true
		send(c,"welcome","INFO","ESPORTS CAREER SIMULATOR","WELCOME_MAIL")
		# Existing saves keep their current invitations; past log entries are imported once.
		var old: Array = p.get("events",[]).duplicate()
		old.reverse()
		for event in old:
			var line := str(event)
			if not line.contains("invitation from") and not line.contains("contract offer from"):
				var parts := line.split("  ·  ",true,1)
				var event_day := int(parts[0].trim_prefix("DAY ")) if parts.size()==2 else day
				send(c,"legacy:"+line,"CAREER","Career office","CAREER_UPDATE",line,"",0,maxi(1,event_day),{},-2)
	for spec in [["TRIAL","invitations","TRIAL_INVITE"],["OFFER","offers","CONTRACT_OFFER"]]:
		var kind: String = spec[0]
		for entry in p.get(spec[1],[]):
			if not entry is Dictionary: continue
			var tag := str(entry.get("tag",""))
			var expires := int(entry.get("expires",0))
			if tag.is_empty() or expires<=day: continue
			var key := opportunity_key(kind,tag,expires)
			# Older builds could evict an active letter but retain its seen key.
			# Restore the missing letter once, without duplicating valid ones.
			var found := false
			for m in s["messages"]:
				if m is Dictionary and str(m.get("kind",""))==kind and str(m.get("tag",""))==tag and int(m.get("expires",0))==expires and str(m.get("status","")).is_empty():
					found = true
					break
			if found:
				# The bounded seen index may already have evicted this key.
				# The existing actionable letter is authoritative.
				s["seen"][key] = day
			else:
				var restored: bool=initializing or s["seen"].has(key)
				s["seen"].erase(key)
				# Do not invent a delivery time for an older outstanding offer.
				send(c,key,kind,tag,str(spec[2]),"",tag,expires,-1,entry,-2 if restored else -1)
			if expires-day==1:
				send(c,"reminder:"+key,"INFO",tag,"EXPIRY_REMINDER","",tag,expires,-1,{"kind":kind})
	# Restore only outstanding real relationship events from older saves;
	# never create a new opportunity simply to populate an empty inbox.
	var raw_social = Accounts.primary(c,"faceit_social",{})
	var social: Dictionary = raw_social if raw_social is Dictionary else {}
	var requests: Dictionary = social.get("friend_requests",{}) if social.get("friend_requests",{}) is Dictionary else {}
	for target in requests:
		var request = requests[target]
		if not request is Dictionary or request.get("status","")!="INCOMING": continue
		var network_key := str(request.get("network_key",""))
		var expires := int(request.get("due",0))
		if network_key.is_empty() or expires<=day: continue
		var guest := Accounts.owner(c,str(target))
		_restore_network(c,network_key,"INTRO",str(guest.get("name",target)),"NETWORK_INTRO",str(target),expires,request)
	var network: Dictionary = c.get("career_network",{}) if c.get("career_network",{}) is Dictionary else {}
	var mix: Dictionary = network.get("mix",{}) if network.get("mix",{}) is Dictionary else {}
	var mix_key := str(mix.get("key",""))
	var mix_expires := int(mix.get("expires",0))
	if mix.get("status","")=="PENDING" and not mix_key.is_empty() and mix_expires>day:
		var saved_names: Variant=mix.get("names",[])
		var inviter:=str(saved_names[0]) if saved_names is Array and not saved_names.is_empty() else "FACEIT"
		_restore_network(c,mix_key,"MIX",inviter,"NETWORK_MIX",mix_key,mix_expires,mix)
	# Reconcile status with authoritative career state, including choices made in Transfers.
	for m in s["messages"]:
		if not m is Dictionary or str(m.get("kind","")) not in ["TRIAL","OFFER","INTRO","MIX","BATTLE"] or not str(m.get("status","")).is_empty(): continue
		var active := opportunity(c,m)
		if not active.is_empty():
			if m.get("terms",{})!=active: m["terms"]=active.duplicate(true)
			m["archived"]=false
			continue
		var resolved := network_status(c,m)
		if not resolved.is_empty(): m["status"]=resolved
		elif int(m.get("expires",0))<=day: m["status"]="EXPIRED"
		else: m["status"]="CLOSED"

static func _restore_network(c: Dictionary,key: String,kind: String,sender: String,subject: String,tag: String,expires: int,terms: Dictionary) -> void:
	var s := state(c)
	for m in s["messages"]:
		if not m is Dictionary or m.get("kind","")!=kind or m.get("tag","")!=tag or int(m.get("expires",0))!=expires: continue
		if kind=="INTRO" and str(m.get("terms",{}).get("network_key",""))!=key: continue
		if str(m.get("status","")).is_empty():
			s["seen"][key]=int(c.get("day",1))
			return
	s["seen"].erase(key)
	var sent := int(terms.get("sent",0))
	var stamp := int(terms.get("sent_minute",-2))
	if sent>0 and sent<=int(c.get("day",1)):
		send(c,key,kind,sender,subject,"",tag,expires,sent,terms,posmod(stamp,1440) if stamp>=0 else -2)
	else:
		send(c,key,kind,sender,subject,"",tag,expires,-1,terms,-2)

# Career actions resolve the exact letter, regardless of which UI initiated
# them. Never mark a different offer from the same club as accepted.
static func resolve(c: Dictionary,kind: String,tag: String,expires: int,result: String) -> void:
	for m in state(c)["messages"]:
		if m is Dictionary and m.get("kind","")==kind and m.get("tag","")==tag and int(m.get("expires",0))==expires and str(m.get("status","")).is_empty():
			m["status"]=result

static func _network_entry(c: Dictionary,m: Dictionary) -> Dictionary:
	var terms: Dictionary = m.get("terms",{}) if m.get("terms",{}) is Dictionary else {}
	if m.get("kind","")=="INTRO":
		var raw_social = Accounts.primary(c,"faceit_social",{})
		var social: Dictionary = raw_social if raw_social is Dictionary else {}
		var requests: Dictionary = social.get("friend_requests",{}) if social.get("friend_requests",{}) is Dictionary else {}
		var request: Dictionary = requests.get(str(m.get("tag","")),{}) if requests.get(str(m.get("tag","")),{}) is Dictionary else {}
		if not terms.get("network_key","").is_empty() and request.get("network_key","") == terms["network_key"]:
			return request
	if m.get("kind","")=="MIX":
		var network: Dictionary = c.get("career_network",{}) if c.get("career_network",{}) is Dictionary else {}
		var invite: Dictionary = network.get("mix",{}) if network.get("mix",{}) is Dictionary else {}
		if not str(m.get("tag","")).is_empty() and invite.get("key","")==m["tag"]:
			return invite
	return {}

static func network_status(c: Dictionary,m: Dictionary) -> String:
	var entry := _network_entry(c,m)
	var status := str(entry.get("status",""))
	if status in ["ACCEPTED","DECLINED","EXPIRED"]:
		return status
	return ""

static func opportunity(c: Dictionary,m: Dictionary) -> Dictionary:
	if not str(m.get("status","")).is_empty(): return {}
	if m.get("kind")=="BATTLE":
		var e:Dictionary=c.get("streamers_battle",{})
		if e.get("answer")=="PENDING" and e.get("key")==m.get("tag") and int(e.start)==int(m.expires) and int(c.day)<int(e.start): return m.terms
		return {}
	if str(m.get("kind","")) in ["INTRO","MIX"]:
		var entry := _network_entry(c,m)
		var pending := "INCOMING" if m["kind"]=="INTRO" else "PENDING"
		if m["kind"]=="MIX" and int(entry.get("expires",0))!=int(m.get("expires",0)): return {}
		if entry.get("status","")==pending and int(m.get("expires",0))>int(c.get("day",1)):
			return entry
		return {}
	if str(m.get("kind","")) not in ["TRIAL","OFFER"]: return {}
	var p: Dictionary = c.get("pro_career",{}) if c.get("pro_career",{}) is Dictionary else {}
	var key := "invitations" if m["kind"]=="TRIAL" else "offers"
	for entry in p.get(key,[]):
		if entry is Dictionary and str(entry.get("tag",""))==str(m.get("tag","")) and int(entry.get("expires",0))==int(m.get("expires",-1)) and int(entry["expires"])>int(c.get("day",1)):
			return entry
	return {}

static func find(c: Dictionary,id: int) -> Dictionary:
	for m in state(c)["messages"]:
		if m is Dictionary and int(m.get("id",0))==id: return m
	return {}

static func unread(c: Dictionary) -> int:
	var count := 0
	for m in state(c)["messages"]:
		if m is Dictionary and not bool(m.get("read",false)) and not bool(m.get("archived",false)): count+=1
	return count

static func mark_read(c: Dictionary,m: Dictionary) -> bool:
	if m.is_empty() or bool(m.get("read",false)): return false
	m["read"]=true
	m["read_minute"]=(int(c.get("day",1))-1)*1440+clampi(int(c.get("calendar",{}).get("minute",0)),0,1439)
	return true

static func bulk_unread(c: Dictionary) -> int:
	var count:=0
	for m in state(c)["messages"]:
		if m is Dictionary and not bool(m.get("archived",false)) and not bool(m.get("read",false)) and not requires_open(m): count+=1
	return count

static func read_all(c: Dictionary) -> void:
	for m in state(c)["messages"]:
		if m is Dictionary and not bool(m.get("archived",false)) and not requires_open(m): mark_read(c,m)

static func note(c: Dictionary,message: String) -> void:
	if message.begins_with("Direct contract offer from") or message.begins_with("Trial invitation from") or message.begins_with("Amateur cup map"): return
	if not bool(state(c).get("introduced",false)): sync(c)
	var legacy_key := "legacy:DAY %d  ·  %s"%[int(c.get("day",1)),message]
	if state(c)["seen"].has(legacy_key): return
	send(c,"note:%d:%s"%[int(c.get("day",1)),message],"CAREER","Career office","CAREER_UPDATE",message)

static func dynamic_note(c: Dictionary,kind: String,detail: String) -> void:
	if kind not in ["TRANSFER APPROVED","TRANSFER REJECTED","TRANSFER REQUEST APPROVED","TRANSFER REQUEST REJECTED","BREAKTHROUGH","GOAL COMPLETED","GOAL MISSED","TRANSFER REQUEST EXPIRED","CAREER CRISIS"]: return
	send(c,"dynamic:%d:%s:%s"%[int(c.get("day",1)),kind,detail],"CAREER","Career office",kind,detail)

# A trial is a window for three player-controlled maps, not a match booked
# at an invented time. The calendar reads the same exclusive deadline.
static func trial_opened(c: Dictionary,trial: Dictionary) -> void:
	var day := int(c.get("day",1))
	var tag := str(trial.get("tag",""))
	var expires := int(trial.get("expires",0))
	if tag.is_empty() or expires<=day: return
	send(c,"trial-window:%s:%d"%[tag,expires],"CAREER",tag,"TRIAL_CALENDAR","",tag,0,day,{"start":day,"expires":expires})

# Only an actual locked five for a cup map. Never announce a prospective
# roster, a forfeit, regular league game, map result or opponent's line-up.
static func cup_lineup(c: Dictionary,event: Dictionary,day: int,minute: int,a: String,b: String,ours: Array,theirs: Array,map_name: String) -> void:
	var edition := int(event.get("edition",0))
	if edition<1 or bool(event.get("regular",false)) or not event.has_all(["tier","name","start"]) or a not in event.get("teams",[]) or b not in event.get("teams",[]): return
	var deal: Dictionary=c.get("pro_career",{}).get("contract",{})
	var tag := str(deal.get("tag",""))
	if tag.is_empty() or tag not in [a,b] or day<int(deal.get("start",0)) or day>=int(deal.get("end",0)): return
	var tier:=str(event.get("tier",""))
	var key:="cup-five:%s:%d:%s"%[tier,edition,tag]
	if state(c)["seen"].has(key): return
	var names: Array[String]=[]
	var seen: Dictionary={}
	for row in (ours if tag==a else theirs):
		if not row is Dictionary: return
		var id:=str(row.get("id",""))
		var name:=str(row.get("name","")).strip_edges()
		if id.is_empty() or name.is_empty() or seen.has(id): return
		seen[id]=true
		names.append(name)
	if names.size()!=5: return
	var terms:={"edition":edition,"tier":tier,"start":int(event["start"]),"cup":str(event["name"]),"opponent":b if tag==a else a,"map":map_name,"names":names,"playing":seen.has("you")}
	send(c,key,"CAREER",tag,"CUP_LINEUP","",tag,0,day,terms,minute)

const MATCH_RECORDS:=["FACEIT","AIM_DUEL","AMATEUR CUP","PRO MATCH","CLUB MATCH","TEAM SCRIM","TRIAL","OFFICIAL","CLUB TOURNAMENT"]

# The journal is bounded. Report entries actually retained, not an estimate
# of the number of matches played, and offer the same range in the calendar.
static func week_records(c: Dictionary,first: int,last: int) -> Array:
	var result: Array=[]
	if first<1 or last<first or last-first>6: return result
	for row in c.get("calendar",{}).get("history",[]):
		if not row is Dictionary or int(row.get("day",0))<first or int(row["day"])>last: continue
		var kind:=str(row.get("activity",""))
		if kind not in MATCH_RECORDS: continue
		if str(row.get("detail","")).begins_with("MATCH ERROR"): continue
		result.append(row)
	return result

static func week_closed(c: Dictionary,day: int) -> void:
	if day<2 or Dates.weekday(day)!=0: return
	var first:=maxi(1,day-7)
	var key:="calendar-week:%d"%(day-1)
	if state(c)["seen"].has(key): return
	var records:=week_records(c,first,day-1)
	if records.is_empty(): return
	var faceit:=0
	var aim:=0
	for row in records:
		faceit+=int(row["activity"]=="FACEIT")
		aim+=int(row["activity"]=="AIM_DUEL")
	send(c,key,"CAREER","Career office","CALENDAR_WEEK","","",0,day,{"first":first,"last":day-1,"count":records.size(),"faceit":faceit,"aim":aim})

# This is a receipt ledger only. The wallet was already credited by the
# contract system. Flush outstanding amounts even if a contract ended early.
static func salary(c: Dictionary,tag: String,amount: int,day: int,closing: bool=false) -> void:
	var s:=state(c)
	var pending: Dictionary=s.get("salary_by_club",{}) if s.get("salary_by_club",{}) is Dictionary else {}
	if not tag.is_empty() and amount>0:
		pending[tag]=int(pending.get(tag,0))+amount
	if (day%7==0 or closing) and not pending.is_empty():
		for employer in pending:
			var paid:=int(pending[employer])
			if paid<=0: continue
			send(c,"salary:%s:%d"%[employer,day],"INFO",str(employer),"SALARY",str(paid),str(employer),0,day,{"net":paid})
		pending.clear()
	s["salary_by_club"]=pending
