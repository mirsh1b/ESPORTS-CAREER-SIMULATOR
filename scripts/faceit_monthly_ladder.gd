extends RefCounted
const EvidenceRules=preload("res://scripts/ranked_match_rules.gd")
# Calendar-month qualification; prize positions are ordered by main-account Elo.
const Dates = preload("res://scripts/career_dates.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const Contract = preload("res://scripts/career_contract_data.gd")
const Memories = preload("res://scripts/career_memories.gd")
const PRIZES := [250,180,120,90,75,60,45,35,25,20]
const GLOBAL_PRIZES := [2500,1800,1200,900,750,600,450,350,250,200]

static func prizes(worldwide: bool=false) -> Array:
	return GLOBAL_PRIZES if worldwide else PRIZES

static func prize_pool(worldwide: bool=false) -> int:
	var total:=0
	for amount in prizes(worldwide): total+=int(amount)
	return total
const MIN_MATCHES := 10

static func month(day: int) -> int:
	var date := Dates.date(maxi(1,day))
	return int(date["year"])*12+int(date["month"])-1

static func month_text(key: int) -> String:
	return "%04d-%02d"%[floori(float(key)/12.0),posmod(key,12)+1]

# OPEN keeps its original fund. GLOBAL is an independent higher-stakes ranking.
# Both count the same completed main-account match at most once.
static func state(c: Dictionary,before_serial: int=0) -> Dictionary:
	var legacy: bool=c.get("monthly_faceit_ladder") is Dictionary
	if not legacy:
		c["monthly_faceit_ladder"]={"months":{},"archive":{},"closed_through":-1,"income":0}
	var s: Dictionary=c["monthly_faceit_ladder"]
	for key in ["months","archive","global_months","global_archive","global_partial"]:
		if not s.get(key) is Dictionary: s[key]={}
	if not s.has("closed_through"): s["closed_through"]=-1
	if not s.has("income"): s["income"]=0
	if not s.has("global_income"): s["global_income"]=0
	if not s.has("global_v2"):
		var first_global:=not s.has("global_v1")
		s["global_v1"]=true
		s["global_v2"]=true
		if legacy and not bool(c.get("_world_generation_active",false)): _recover_global(c,s,before_serial,first_global)
	return s

static func npc_main_eligible(p: Dictionary) -> bool:
	return not p.is_empty() and not p.has("retired_day") and not bool(p.get("retired",false)) and not bool(p.get("faceit_no_account",false))

static func npc_eligible(p: Dictionary,worldwide: bool=false) -> bool:
	return npc_main_eligible(p) and (worldwide or str(p.get("career_life",{}).get("club","")).is_empty())

static func human_eligible(c: Dictionary,worldwide: bool=false) -> bool:
	return Accounts.state(c)["own"].has("main") and (worldwide or c.get("pro_career",{}).get("contract",{}).is_empty())

static func points(row: Dictionary) -> int:
	return int(row.get("played",0))+2*int(row.get("wins",0))

static func _add(rows: Dictionary,id: String,player_name: String,elo: int,won: bool,serial: int,ordered: bool=true) -> bool:
	var row: Dictionary=rows.get(id,{"id":id,"played":0,"wins":0,"serial":0})
	if ordered and serial<=int(row["serial"]): return false
	if serial>=int(row["serial"]):
		row["name"]=player_name
		row["elo"]=elo
		row["serial"]=serial
	row["played"]=int(row["played"])+1
	row["wins"]=int(row["wins"])+int(won)
	rows[id]=row
	return true

static func _month_rows(months: Dictionary,key: String) -> Dictionary:
	if not months.has(key): months[key]={}
	return months[key]

# Live rooms retain their start day for history. Monthly qualification uses
# the actual finish timestamp so a match crossing midnight is not lost.
static func _completion_day(card: Dictionary,fallback: int) -> int:
	var start:=int(card.get("day",fallback))
	var finished:=int(card.get("finished_at",-1))
	if start>=1 and finished>=(start-1)*1440:
		return floori(float(finished)/1440.0)+1
	return fallback

# Migration is deliberately conservative. Retained real scoreboards can prove
# old NPC results, but pruned games and historical account ownership cannot
# always be reconstructed. Never create an old payout or invent a match.
# Merge lower bounds from overlapping evidence by wins AND losses, not by
# adding duplicate counts. Preserve the newest proven serial and rating.
static func _merge_evidence(a: Dictionary,b: Dictionary) -> Dictionary:
	if a.is_empty(): return b.duplicate(true)
	if b.is_empty(): return a.duplicate(true)
	var row: Dictionary=(b if int(b.get("serial",0))>int(a.get("serial",0)) else a).duplicate(true)
	var wins:=maxi(int(a.get("wins",0)),int(b.get("wins",0)))
	var losses:=maxi(maxi(0,int(a.get("played",0))-int(a.get("wins",0))),maxi(0,int(b.get("played",0))-int(b.get("wins",0))))
	row["wins"]=wins
	row["played"]=wins+losses
	return row

# Old OPEN counters could include the world's generated matches. Subtract
# every possible generated win/loss for the same participant to obtain a
# safe lower bound, even if they had a pro contract for some of those games.
static func _generated_counts(pre: Dictionary) -> Dictionary:
	var out: Dictionary={}
	var cards: Array=pre.get("maps",[])
	if int(pre.get("version",0))!=2 or cards.size()!=int(pre.get("match_count",0)): return out
	for card in cards:
		if not card is Dictionary: return {}
		var day:=int(card.get("day",0))
		var a:=int(card.get("our_score",-1))
		var b:=int(card.get("enemy_score",-1))
		if day<1 or a<0 or b<0 or a==b or card.get("scoreboard",[]).size()!=10: return {}
		var rows:=_month_rows(out,str(month(day)))
		var seen: Dictionary={}
		for entry in card["scoreboard"]:
			if not entry is Dictionary: return {}
			var id:=str(entry.get("id",""))
			var team:=int(entry.get("team",-1))
			if id.is_empty() or seen.has(id) or team not in [0,1]: return {}
			seen[id]=true
			var count: Dictionary=rows.get(id,{"wins":0,"losses":0})
			var field: String="wins" if (a>b)==(team==0) else "losses"
			count[field]=int(count[field])+1
			rows[id]=count
	return out

static func _recover_global(c: Dictionary,s: Dictionary,before_serial: int,first_global: bool) -> void:
	var current:=month(int(c.get("day",1)))
	var closed:=int(s["closed_through"])
	var people: Dictionary={}
	for p in c.get("faceit_players",[]):
		if npc_main_eligible(p): people[str(p["id"])]=p
	var own: Dictionary=c.get("faceit_accounts",{}).get("own",{})
	var human_ids: Dictionary={}
	if own.has("main"):
		var history: Array=Accounts.value(c,"main","faceit_history",[])
		for item in history:
			if item is Dictionary and not bool(item.get("generated_history",false)):
				var mid:=str(item.get("profile_match_id",""))
				if str(item.get("id","you"))=="you" and mid.is_valid_int(): human_ids[mid]=true
	var pre: Dictionary=c.get("world_prehistory",{})
	var pre_count:=int(pre.get("match_count",0)) if int(pre.get("version",0))==2 else 0
	var pre_start:=month(int(pre.get("start_day",1)))
	var pre_end:=month(int(pre.get("end_day",1)))
	var suffix: Dictionary={}
	var recovered: Dictionary={}
	var generated:=_generated_counts(pre)
	var match_archive: Dictionary=c.get("profile_match_archive",{})
	var cards: Dictionary=match_archive.get("maps",{})
	var stamps: Dictionary=match_archive.get("identity_by_match",{})
	var main_uid:=str(own.get("main",{}).get("account_uid","faceit_you_main"))
	for mid in cards:
		var serial_text:=str(mid)
		if not serial_text.is_valid_int(): continue
		var serial:=int(serial_text)
		if serial<=maxi(0,pre_count) or (before_serial>0 and serial>=before_serial): continue
		var card: Dictionary=cards[mid]
		if EvidenceRules.invalid_legacy(card): continue
		var day:=_completion_day(card,int(card.get("day",0)))
		if day<1: continue
		var key:=month(day)
		if key<=closed or key>current: continue
		var k:=str(key)
		if not first_global and not bool(s["global_partial"].get(k,false)): continue
		var a:=int(card.get("our_score",-1))
		var b:=int(card.get("enemy_score",-1))
		if a<0 or b<0 or a==b or card.get("scoreboard",[]).size()!=10: continue
		var seen: Dictionary={}
		for entry in card["scoreboard"]:
			if not entry is Dictionary or not entry.has("elo_after"): continue
			var id:=str(entry.get("id",""))
			if seen.has(id): continue
			var stamp: Dictionary=stamps.get(serial_text,{}).get(id,{})
			if id=="you":
				if not own.has("main"): continue
				if stamp.is_empty():
					if not human_ids.has(serial_text): continue
				elif stamp.get("operator_id")!="you" or stamp.get("owner_id")!="you" or stamp.get("slot")!="main" or stamp.get("account_uid")!=main_uid: continue
			else:
				if not people.has(id) or bool(people[id].get("darknet_contract",false)): continue
				if not stamp.is_empty() and (stamp.get("operator_id")!=id or stamp.get("owner_id")!=id or stamp.get("slot")!=id or stamp.get("account_uid")!=str(people[id].get("faceit_account_uid","faceit_primary_"+id))): continue
			var team:=int(entry.get("team",-1))
			if team not in [0,1]: continue
			seen[id]=true
			var won: bool=(a>b)==(team==0)
			var player_name:=str(entry.get("name",id))
			var elo:=int(entry["elo_after"])
			_add(_month_rows(recovered,k),id,player_name,elo,won,serial,false)
			var baseline: Dictionary=s["months"].get(k,{}).get(id,{})
			if not baseline.is_empty() and serial>int(baseline.get("serial",0)):
				_add(_month_rows(suffix,k),id,player_name,elo,won,serial,false)
	# Recover pruned matches from durable OPEN counters, less the maximum
	# possible generated history. The old OPEN ledger itself is untouched.
	for k in s["months"]:
		var key:=int(k)
		if key<=closed or key>current: continue
		if not first_global and not bool(s["global_partial"].get(k,false)): continue
		var target:=_month_rows(recovered,str(k))
		for id in s["months"][k]:
			if id!="you" and not people.has(id): continue
			if id=="you" and not own.has("main"): continue
			var baseline: Dictionary=s["months"][k][id].duplicate(true)
			if before_serial>0 and int(baseline.get("serial",0))>=before_serial: continue
			if id!="you" and pre_count>0 and key>=pre_start and key<=pre_end:
				if generated.is_empty(): continue
				var g: Dictionary=generated.get(k,{}).get(id,{})
				var wins:=maxi(0,int(baseline.get("wins",0))-int(g.get("wins",0)))
				var losses:=maxi(0,int(baseline.get("played",0))-int(baseline.get("wins",0))-int(g.get("losses",0)))
				baseline["wins"]=wins
				baseline["played"]=wins+losses
			var extra: Dictionary=suffix.get(k,{}).get(id,{})
			if not extra.is_empty():
				baseline["played"]=int(baseline.get("played",0))+int(extra["played"])
				baseline["wins"]=int(baseline.get("wins",0))+int(extra["wins"])
				for field in ["serial","name","elo"]: baseline[field]=extra[field]
			if int(baseline.get("played",0))>0: target[id]=_merge_evidence(target.get(id,{}),baseline)
	for k in recovered:
		var target:=_month_rows(s["global_months"],k)
		for id in recovered[k]: target[id]=_merge_evidence(target.get(id,{}),recovered[k][id])
		s["global_partial"][k]=true
	if first_global:
		for k in s["months"]:
			if int(k)>closed and int(k)<=current: s["global_partial"][k]=true
		if not cards.is_empty() and current>closed: s["global_partial"][str(current)]=true

# Private temporary view for one synchronous settlement of one archived map.
# Only completion metadata and the repaired ladder branch are common; every
# participant still observes their own eligibility, current Elo and ban.
# Migration remains lazy: even a completely ineligible board must not create
# a ladder state. Do not retain this view across yields, matches or account work.
class RecordContext:
	var career: Dictionary
	var day: int
	var match_id: String
	var completion := -1
	var key := -1
	var serial := -1
	var ladder: Dictionary={}

	func _init(c: Dictionary,at: int,id: String) -> void:
		career=c
		day=at
		match_id=id

# Serial comes from the actual shared match archive. Generated history is not
# a live qualification match. Existing OPEN archives and payments stay intact.
static func record(c: Dictionary,p: Dictionary,id: String,won: bool,day: int,match_id: String,context: RecordContext=null) -> bool:
	if day<1 or bool(c.get("_world_generation_active",false)) or not match_id.is_valid_int() or int(match_id)<=0: return false
	var player_name: String
	var elo: int
	var open_ok: bool
	if id=="you":
		if not human_eligible(c,true) or Accounts.active_id(c)!="main" or not Accounts.signed_in(c): return false
		player_name=Accounts.nickname(c)
		elo=int(c.get("elo",650))
		open_ok=human_eligible(c)
	else:
		if id!=str(p.get("id","")) or not npc_eligible(p,true) or bool(p.get("darknet_contract",false)): return false
		player_name=str(p.get("faceit_name",p.get("name",id)))
		elo=int(p.get("elo",650))
		open_ok=npc_eligible(p)
	# Context is supplied by the accepted ordinary NPC board path only.
	# A different career/map or controller/alternate always keeps the
	# standalone path; if a branch has been replaced, repair the new one.
	var shared:=context!=null and id!="you" and is_same(context.career,c) and context.day==day and context.match_id==match_id
	var serial:=context.serial if shared and context.serial>0 else int(match_id)
	var completion: int
	if shared and context.completion>=1:
		completion=context.completion
	else:
		var card: Dictionary=c.get("profile_match_archive",{}).get("maps",{}).get(match_id,{})
		completion=_completion_day(card,day)
		if shared:
			context.serial=serial
			context.completion=completion
	if Moderation.banned(c,id,completion): return false
	var s: Dictionary
	var key: int
	if shared and context.key>=0 and is_same(c.get("monthly_faceit_ladder"),context.ladder):
		s=context.ladder
		key=context.key
	else:
		s=state(c,serial)
		key=month(completion)
		if shared:
			context.ladder=s
			context.key=key
	if key<=int(s["closed_through"]): return false
	var k:=str(key)
	var global_rows:=_month_rows(s["global_months"],k)
	var open_row: Dictionary=s["months"].get(k,{}).get(id,{})
	# A previously accepted GLOBAL match cannot be replayed into OPEN after
	# the player leaves a club. The legacy OPEN high-water mark also protects
	# records whose detailed GLOBAL evidence was pruned.
	if serial<=maxi(int(global_rows.get(id,{}).get("serial",0)),int(open_row.get("serial",0))): return false
	_add(global_rows,id,player_name,elo,won,serial)
	if open_ok: _add(_month_rows(s["months"],k),id,player_name,elo,won,serial)
	return true

static func _roster(c: Dictionary) -> Dictionary:
	var active: Dictionary={}
	for p in c.get("faceit_players",[]):
		active[str(p["id"])]=p
	return active

# Stable status codes are also used by the search UI and frozen in the archive.
static func _status(c: Dictionary,id: String,p: Dictionary,played: int,day: int,worldwide: bool) -> String:
	if id=="you":
		if not human_eligible(c,true): return "NO_ACCOUNT"
		if not worldwide and not human_eligible(c): return "PRO_CONTRACT"
	else:
		if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)): return "INACTIVE"
		if bool(p.get("faceit_no_account",false)): return "NO_ACCOUNT"
		if not worldwide and not npc_eligible(p): return "PRO_CONTRACT"
	if Moderation.banned(c,id,day): return "BANNED"
	if played<MIN_MATCHES: return "MATCHES"
	return "QUALIFIED"

static func _live_row(c: Dictionary,id: String,p: Dictionary,raw: Dictionary,key: int,day: int,worldwide: bool,at_month: int=-1) -> Dictionary:
	var row:=raw.duplicate()
	row["id"]=id
	row["played"]=int(row.get("played",0))
	row["wins"]=int(row.get("wins",0))
	row["status"]=_status(c,id,p,int(row["played"]),day,worldwide)
	row["rank"]=0
	row["prize"]=0
	var live_rating:=key==(at_month if at_month>=0 else month(day)) and day>=int(c.get("day",day))-1
	if id=="you":
		var account: Dictionary=Accounts.state(c)["own"].get("main",{})
		if live_rating or not row.has("name"): row["name"]=str(account.get("name",c.get("player_name","You")))
		if (live_rating or not row.has("elo")) and not account.is_empty(): row["elo"]=int(Accounts.primary(c,"elo",650))
		row["preferred_role"]=str(c.get("preferred_role",""))
	elif not p.is_empty():
		if live_rating or not row.has("name"): row["name"]=str(p.get("faceit_name",p.get("name",id)))
		if live_rating or not row.has("elo"): row["elo"]=int(p.get("elo",650))
		row["preferred_role"]=str(p.get("preferred_role",""))
	if not row.has("name"): row["name"]=id
	if not row.has("elo"): row["elo"]=0
	return row

# The live board can collect its search projection in the same pass.
# Ordinary standings callers still request only the ranked rows.
static func standings(c: Dictionary,key: int,day: int,worldwide: bool=false,available: Variant=null) -> Array:
	var s:=state(c)
	var rows: Dictionary=s["global_months" if worldwide else "months"].get(str(key),{})
	var result: Array=[]
	var other: Array=[]
	var active:=_roster(c)
	var at_month:=month(day)
	for id in rows:
		var row:=_live_row(c,str(id),active.get(id,{}),rows[id],key,day,worldwide,at_month)
		if row["status"]=="QUALIFIED": result.append(row)
		elif available is Array: other.append(row)
	_rank(result,worldwide)
	if available is Array:
		available.append_array(result)
		available.append_array(other)
		for id in active:
			if not rows.has(id):
				available.append(_live_row(c,str(id),active[id],{},key,day,worldwide,at_month))
		if not rows.has("you"):
			available.append(_live_row(c,"you",{}, {},key,day,worldwide,at_month))
	return result

static func _rank(result: Array,worldwide: bool) -> Array:
	result.sort_custom(func(a,b):
		if int(a["elo"])!=int(b["elo"]): return int(a["elo"])>int(b["elo"])
		return str(a["id"])<str(b["id"]))
	var awards:=prizes(worldwide)
	for i in range(result.size()):
		result[i]["rank"]=i+1
		result[i]["prize"]=int(awards[i]) if i<awards.size() else 0
	return result

# Use the full current roster for live lookup, including zero-match players.
# At month close keep only recorded entrants, plus the hero's own result.
static func entries(c: Dictionary,key: int,day: int,worldwide: bool,ranked: Array,include_inactive: bool=false) -> Array:
	var s:=state(c)
	var rows: Dictionary=s["global_months" if worldwide else "months"].get(str(key),{})
	var active:=_roster(c)
	var at_month:=month(day)
	var result: Array=ranked.duplicate(true)
	var seen: Dictionary={}
	for row in ranked: seen[str(row["id"])]=true
	for id in rows:
		if not seen.has(id):
			result.append(_live_row(c,str(id),active.get(id,{}),rows[id],key,day,worldwide,at_month))
			seen[id]=true
	if include_inactive:
		for id in active:
			if seen.has(id): continue
			result.append(_live_row(c,str(id),active[id],{},key,day,worldwide,at_month))
		if not seen.has("you"): result.append(_live_row(c,"you",{}, {},key,day,worldwide,at_month))
	return result

static func _snapshot(c: Dictionary,s: Dictionary,key: int,day: int,worldwide: bool,active: Dictionary={}) -> Dictionary:
	# Resolve each entrant once. Preserve ranked order first, then the
	# original insertion order of all other entries and independent copies.
	var k:=str(key)
	var rows: Dictionary=s["global_months" if worldwide else "months"].get(k,{})
	var ranked: Array=[]
	var other: Array=[]
	if active.is_empty() and not rows.is_empty(): active=_roster(c)
	var at_month:=month(day-1)
	for id in rows:
		var entry:=_live_row(c,str(id),active.get(id,{}),rows[id],key,day-1,worldwide,at_month)
		if entry["status"]=="QUALIFIED": ranked.append(entry)
		else: other.append(entry)
	_rank(ranked,worldwide)
	var top:=ranked.slice(0,PRIZES.size())
	var all_entries:=ranked.duplicate(true)
	all_entries.append_array(other)
	var personal: Dictionary={}
	for row in all_entries:
		if row["id"]=="you": personal=row.duplicate(true); break
	var paid:=0
	var event_id:=("global-monthly-ladder/" if worldwide else "monthly-ladder/")+k
	var title: String="GLOBAL LADDER" if worldwide else "OPEN LADDER"
	for row in top:
		var id:=str(row["id"])
		var prize:=int(row["prize"])
		if prize<=0: continue
		if id=="you":
			var before_income := Memories.income(c)
			var wallet:=Contract.state(c)
			wallet["balance"]=int(wallet["balance"])+prize
			var income_key: String="global_income" if worldwide else "income"
			s[income_key]=int(s[income_key])+prize
			Memories.income_changed(c,before_income)
			load("res://scripts/player_mail.gd").send(c,event_id,"INFO","FACEIT",title,"%s · #%d · $%d"%[month_text(key),int(row["rank"]),prize])
			paid+=prize
		else:
			var p:=Accounts.owner(c,id)
			if not p.is_empty() and Chronicle.prize(p,day,event_id,prize): paid+=prize
	return {"top":top,"own":personal,"entries":all_entries,"eligible":ranked.size(),"paid":paid,"pool":prize_pool(worldwide),"ranking":"elo","partial":worldwide and bool(s["global_partial"].get(k,false))}

# Close each calendar month exactly once. Separate event IDs keep the two funds independent; old archives are immutable.
static func close_before(c: Dictionary,day: int) -> void:
	var s:=state(c)
	var current:=month(day)
	var previous:=current-1
	var keys: Dictionary={}
	for field in ["months","global_months"]:
		for k in s[field]: keys[str(k)]=true
	if day>1 and month(day-1)!=current and previous>int(s["closed_through"]): keys[str(previous)]=true
	var ordered: Array=keys.keys()
	var active: Dictionary={}
	ordered.sort_custom(func(a,b):return int(a)<int(b))
	for k in ordered:
		var key:=int(k)
		if key>=current: continue
		if key>int(s["closed_through"]) and (not s["archive"].has(k) or not s["global_archive"].has(k)):
			# Membership cannot change between OPEN and GLOBAL settlements.
			if active.is_empty(): active=_roster(c)
			if not s["archive"].has(k): s["archive"][k]=_snapshot(c,s,key,day,false,active)
			if not s["global_archive"].has(k): s["global_archive"][k]=_snapshot(c,s,key,day,true,active)
		s["months"].erase(k)
		s["global_months"].erase(k)
		s["global_partial"].erase(k)
	s["closed_through"]=maxi(int(s["closed_through"]),current-1)
