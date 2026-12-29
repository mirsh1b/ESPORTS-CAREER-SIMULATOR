extends RefCounted
const Staff = preload("res://scripts/club_staff.gd")
# The player uses the same physical identities as the living world. Invitations
# are voluntary, durable and rate limited; aliases never create a second member.
const Data = preload("res://scripts/career_contract_data.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Special = preload("res://scripts/special_npc.gd")
const Format = preload("res://scripts/amateur_format.gd")
const Cooldown := 7
const Commitment=preload("res://scripts/mix_commitment.gd")

static func draft(c: Dictionary) -> Dictionary:
	var s := Data.state(c)
	if not s.get("amateur_draft") is Dictionary: s["amateur_draft"] = {}
	var d: Dictionary = s["amateur_draft"]
	if not d.get("members") is Array: d["members"] = []
	if not d.get("requests") is Dictionary: d["requests"] = {}
	if not d.get("name") is String: d["name"] = ""
	return d

# The index belongs to ONE synchronous list build. Clicks omit it and always
# resolve ownership, friendship, the open slot and cooldown against the save.
static func review(c: Dictionary, size_hint: int) -> Dictionary:
	var s:=Data.state(c)
	var social:=Rules.social(c)
	var friends:={}
	for raw in social["friends"]: friends[str(raw)]=true
	var cup:={}
	for team in s.get("amateur_circuit",{}).get("event",{}).get("teams",[]):
		cup[str(team.get("key",""))]=true
	var people:={}
	# For a handful of contacts keep the original O(1) catalog lookup.
	# Longer lists, successors and reordered saves share a single pass.
	if size_hint>12 or (size_hint<0 and friends.size()>12):
		for identity_row in c.get("faceit_players",[]):
			var id:=str(identity_row["id"])
			if not people.has(id): people[id]=identity_row
	return {"social":social,"friends":friends,"cup":cup,"people":people,"draft":draft(c),
		"elo":float(Accounts.primary(c,"elo",650)),"locked":not can_recruit(c) or active(c)}

static func person(c: Dictionary,id: String,view: Dictionary) -> Dictionary:
	var people: Dictionary=view.get("people",{})
	if people.is_empty(): return Accounts.owner(c,id)
	var target:=Accounts.owner_id(id)
	if people.has(target): return people[target]
	return c.get("npc_generations",{}).get("retired",{}).get(target,{})

static func membership_reason(c: Dictionary,id: String,view: Dictionary={}) -> String:
	if id.is_empty() or id=="you" or Accounts.owner_id(id)!=id: return "IDENTITY"
	var p:=person(c,id,view)
	if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)): return "RETIRED"
	var life: Dictionary = p.get("career_life",{})
	if not str(life.get("club","")).is_empty(): return "PRO CLUB"
	if not str(life.get("mix","")).is_empty(): return "OTHER TEAM"
	if Staff.is_staff(id) or Special.is_identity(id) or str(p.get("npc_category",""))=="ATHLETE": return "OTHER CAREER"
	return ""

static func _relation(social: Dictionary,id: String,preview: bool) -> Dictionary:
	if not preview: return Dialogue.bond(social,id)
	var stored: Dictionary=social["bonds"].get(id,{})
	if stored.has("trust") and stored.has("tension"): return stored
	# Reuse Dialogue's defaults without creating relationships from a UI read.
	var local:={"bonds":{}}
	local["bonds"][id]=stored.duplicate()
	return Dialogue.bond(local,id)

static func reason(c: Dictionary,id: String,view: Dictionary={}) -> String:
	var base := membership_reason(c,id,view)
	if not base.is_empty(): return base
	var social: Dictionary=Rules.social(c) if view.is_empty() else view["social"]
	var friend: bool=id in social["friends"] if view.is_empty() else view["friends"].has(id)
	if not friend: return "CONTACT"
	if Rules._blocked(social,id): return "CONTACT" if view.is_empty() else "BLOCKED"
	if id in social["muted"]: return "CONTACT" if view.is_empty() else "MUTED"
	if Moderation.banned(c,id): return "SUSPENDED"
	var b:=_relation(social,id,not view.is_empty())
	if int(b["tension"])>=55: return "RELATIONSHIP" if view.is_empty() else "TENSION"
	if int(b["trust"])<35: return "RELATIONSHIP" if view.is_empty() else "TRUST"
	return ""

static func active(c: Dictionary) -> bool:
	var s := Data.state(c)
	return not s["amateur"].is_empty() and not bool(s["amateur"].get("archived",false)) and s["contract"].is_empty()

static func members(c: Dictionary) -> Array:
	return Data.state(c)["amateur"]["roster"] if active(c) else draft(c)["members"]

static func recruitment_lock(c: Dictionary) -> String:
	var s:=Data.state(c)
	if not s["contract"].is_empty(): return "CONTRACT"
	if not s["trial"].is_empty(): return "TRIAL"
	if Format.human_index(s.get("amateur_circuit",{}).get("event",{}))>=0: return "CUP LOCK"
	if int(Accounts.primary(c,"matches",0))<10: return "MATCHES"
	return ""

static func can_recruit(c: Dictionary) -> bool:
	return recruitment_lock(c).is_empty()

static func proposal(c: Dictionary,id: String) -> Dictionary:
	var social:=Rules.social(c)
	var link:=_relation(social,id,true)
	var a: Dictionary=Data.state(c).amateur
	var reserve: bool=active(c) and (id in a.get("reserves",[]) or (id not in a.roster and a.roster.size()>=4))
	var old: Dictionary=a.get("commitments",{}).get(id,{}) if active(c) else {}
	var count:=int(old.get("renewals",0)) if int(c.day)<int(old.get("until",0))+7 else 0
	return Commitment.proposal(Accounts.owner(c,id),int(Accounts.primary(c,"elo",650)),int(link.trust),int(link.tension),int(social.get("shared_matches",{}).get(id,{}).get("played",0)),reserve,count)

static func renew_term(c: Dictionary,id: String,days: int) -> String:
	if not active(c) or not can_recruit(c): return "LOCKED"
	var a: Dictionary=Data.state(c).amateur
	if not str(a.get("origin_mix","")).is_empty(): return "LOCKED"
	if not id in a.roster and not id in a.get("reserves",[]): return "LOCKED"
	var day:=int(c.day)
	var end:=Commitment.until_day(a,id)
	var old: Dictionary=a.get("commitments",{}).get(id,{})
	if day<end-2 or day<=int(old.get("start",0)): return "LOCKED"
	var why:=reason(c,id)
	if not why.is_empty(): return why
	var limit:=int(proposal(c,id).days)
	if limit==0: return "MARKET"
	if not days in Commitment.TERMS or days>limit: return "COUNTER"
	Commitment.agree(a,id,day,days,true)
	return "ACCEPTED"

static func invite(c: Dictionary,id: String,days: int=0) -> String:
	if not can_recruit(c): return "LOCKED"
	var d := draft(c)
	var roster := members(c)
	if id in roster: return "MEMBER"
	if active(c):
		var a: Dictionary=Data.state(c).amateur
		if id in a.get("reserves",[]): return "MEMBER"
		if roster.size()>=4:
			if not str(a.get("origin_mix","")).is_empty() or a.get("reserves",[]).size()>=2: return "FULL"
			if not a.has("reserves"): a["reserves"]=[]
			roster=a.reserves
	elif roster.size()>=4: return "FULL"
	var why := reason(c,id)
	if not why.is_empty(): return why
	var day := int(c["day"])
	var previous: Dictionary = d["requests"].get(id,{})
	if day<int(previous.get("day",-Cooldown))+Cooldown: return "COOLDOWN"
	var terms:=proposal(c,id)
	if days==0: days=int(terms.days)
	if not days in Commitment.TERMS or days>int(terms.days): return "COUNTER"
	var social := Rules.social(c)
	var b := Dialogue.bond(social,id)
	var shared := int(social["shared_matches"].get(id,{}).get("played",0))
	var p := Accounts.owner(c,id)
	var gap := absi(int(Accounts.primary(c,"elo",650))-int(p.get("elo",650)))
	var chance := clampf(0.30+float(b["trust"])*0.007+mini(20,shared)*0.012-float(b["tension"])*0.007-maxf(0.0,float(gap-350))/2400.0,0.08,0.95)
	var accepted := float(posmod((id+"/amateur/"+str(day)).hash(),10000))/10000.0<chance
	var result := "ACCEPTED" if accepted else "DECLINED"
	d["requests"][id] = {"day":day,"status":result,"days":days}
	if accepted:
		roster.append(id)
		if active(c): Commitment.agree(Data.state(c).amateur,id,day,days)
	var msg := Dialogue.emit(c,social,id,"ACCEPT" if accepted else "BUSY","AMATEUR")
	if not msg.is_empty():
		var reply:="Договорились. Остаюсь в составе на %d дн. с момента вступления. %s"%[days,terms.why] if accepted else "Пока не готов вступать в команду. Давай вернёмся к этому позже."
		msg["reply"]={"ru":reply}
	return result

static func remove(c: Dictionary,id: String) -> bool:
	if not can_recruit(c): return false
	if active(c) and not str(Data.state(c)["amateur"].get("origin_mix","")).is_empty(): return false
	var roster := members(c)
	if not id in roster:
		if not active(c): return false
		roster=Data.state(c).amateur.get("reserves",[])
		if id not in roster: return false
	roster.erase(id)
	if active(c): Data.state(c).amateur.get("commitments",{}).erase(id)
	return true

static func found(c: Dictionary,title: String) -> bool:
	var s := Data.state(c)
	var name := title.strip_edges()
	var d := draft(c)
	var roster: Array = d["members"]
	if not can_recruit(c) or active(c) or name.length()<2 or name.length()>24 or roster.size()!=4: return false
	var unique := {}
	for raw in roster:
		var id := str(raw)
		if unique.has(id) or not membership_reason(c,id).is_empty() or d["requests"].get(id,{}).get("status","")!="ACCEPTED": return false
		unique[id] = true
	if not s["amateur"].is_empty():
		if not s.get("amateur_archive") is Array: s["amateur_archive"] = []
		s["amateur_archive"].push_front(s["amateur"].duplicate(true))
		s["amateur_archive"].resize(mini(20,s["amateur_archive"].size()))
	if not s.has("first_roster_day"): s["first_roster_day"]=int(c.day)
	s["amateur"] = {"name":name,"roster":roster.duplicate(),"matches":0,"wins":0,"titles":0,"cup_round":0,"next_day":int(c["day"]),"created":int(c["day"]),"recruitment_v1":true,"departures":[]}
	for id in roster:
		var days:=int(d.requests[id].get("days",3))
		Commitment.agree(s.amateur,id,int(c.day),days if days in Commitment.TERMS else 3)
	d["members"] = []
	d["name"] = ""
	return true

static func reconcile(c: Dictionary) -> void:
	var s := Data.state(c)
	var a: Dictionary = s["amateur"]
	if not a.is_empty() and not bool(a.get("archived",false)) and not s["contract"].is_empty():
		if not a.has("promoted_to"): restore_mix(c,a)
		a["archived"] = true
	if s.has("amateur_draft"):
		var d := draft(c)
		for id in d["members"].duplicate():
			if not membership_reason(c,str(id)).is_empty(): d["members"].erase(id)
	if not active(c) or not bool(a.get("recruitment_v1",false)): return
	for id in a.get("reserves",[]).duplicate():
		if id in a.roster or not membership_reason(c,id).is_empty():
			a.reserves.erase(id)
			if not id in a.roster: a.get("commitments",{}).erase(id)
	for id in a["roster"].duplicate():
		var why := membership_reason(c,str(id))
		if why.is_empty(): continue
		a["roster"].erase(id)
		a.get("commitments",{}).erase(id)
		if not a.get("departures") is Array: a["departures"] = []
		a["departures"].push_front({"id":id,"day":int(c["day"]),"reason":why})
		if a["departures"].size()>20: a["departures"].pop_back()

	# Keep cup registrations immutable. Only promote an accepted reserve once
	# the official roster is unlocked and a starter has actually left.
	if a.roster.size()<4 and not a.get("reserves",[]).is_empty() and can_recruit(c) and a.get("origin_mix","")=="":
		while a.roster.size()<4 and not a.reserves.is_empty():
			var promoted: String=a.reserves.pop_front()
			a.roster.append(promoted)
			a["promotion_note"]="%s перешёл из запаса в основу. Открыто место в запасе."%Accounts.owner(c,promoted).get("name",promoted)

static func swap_reserve(c: Dictionary,id: String,starter: String) -> bool:
	if not active(c) or not can_recruit(c): return false
	var a: Dictionary=Data.state(c).amateur
	if a.get("origin_mix","")!="" or id not in a.get("reserves",[]) or starter not in a.roster: return false
	if not membership_reason(c,id).is_empty() or not membership_reason(c,starter).is_empty(): return false
	a.reserves[a.reserves.find(id)]=starter
	a.roster[a.roster.find(starter)]=id
	return true

static func match_reason(c: Dictionary) -> String:
	if not active(c): return "NO TEAM"
	var a: Dictionary = Data.state(c)["amateur"]
	if a["roster"].size()!=4: return "INCOMPLETE"
	if bool(a.get("recruitment_v1",false)):
		for id in a["roster"]:
			if not membership_reason(c,str(id)).is_empty(): return "ROSTER CHANGED"
	return ""

# Existing NPC squads keep their identity and results when one member leaves.
static func join_reason(c: Dictionary,key: String,view: Dictionary={}) -> String:
	var locked: bool=(not can_recruit(c) or active(c)) if view.is_empty() else bool(view["locked"])
	if locked: return "LOCKED"
	var mix: Dictionary=c.get("living_world",{}).get("mixes",{}).get(key,{})
	if mix.is_empty() or mix.get("roster",[]).size()!=4: return "NO VACANCY"
	if not view.is_empty():
		if view["cup"].has(key): return "CUP LOCK"
	else:
		for entry in Data.state(c).get("amateur_circuit",{}).get("event",{}).get("teams",[]):
			if str(entry.get("key",""))==key: return "CUP LOCK"
	var total:=0.0
	var known:=false
	var social: Dictionary=Rules.social(c) if view.is_empty() else view["social"]
	for raw in mix["roster"]:
		var id:=str(raw)
		var p:=person(c,id,view)
		if Staff.is_staff(id) or p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)) or Moderation.banned(c,id) or Rules._blocked(social,id): return "ROSTER CHANGED"
		var life: Dictionary=p.get("career_life",{})
		if not str(life.get("club","")).is_empty() or str(life.get("mix",""))!=key: return "ROSTER CHANGED"
		total+=float(p.get("elo",650))
		var friend: bool=id in social["friends"] if view.is_empty() else view["friends"].has(id)
		if friend and int(_relation(social,id,not view.is_empty())["trust"])>=35: known=true
	var elo:=float(Accounts.primary(c,"elo",650)) if view.is_empty() else float(view["elo"])
	if absf(elo-total/4.0)> (450.0 if known else 250.0): return "RATING GAP"
	var d: Dictionary=draft(c) if view.is_empty() else view["draft"]
	var last: Dictionary=d.get("applications",{}).get(key,{})
	if int(c["day"])<int(last.get("day",-Cooldown))+Cooldown: return "COOLDOWN"
	return ""

static func apply_to_mix(c: Dictionary,key: String) -> String:
	var why:=join_reason(c,key)
	if not why.is_empty(): return why
	var life: Dictionary=c["living_world"]
	var mix: Dictionary=life["mixes"][key]
	var d:=draft(c)
	if not d.get("applications") is Dictionary: d["applications"]={}
	var social:=Rules.social(c)
	var support:=0
	var total:=0.0
	for raw in mix["roster"]:
		var id:=str(raw)
		var p:=Accounts.owner(c,id)
		total+=float(p.get("elo",650))
		if id in social["friends"] and int(Dialogue.bond(social,id)["trust"])>=35: support+=1
	var chance:=clampf(0.35+0.12*support+(float(Accounts.primary(c,"elo",650))-total/4.0)/1500.0,0.12,0.90)
	var day:=int(c["day"])
	var accepted:=float(posmod((key+"/application/"+str(day)).hash(),10000))/10000.0<chance
	d["applications"][key]={"day":day,"status":"ACCEPTED" if accepted else "DECLINED"}
	if not accepted: return "DECLINED"
	var s:=Data.state(c)
	if not s["amateur"].is_empty():
		if not s.get("amateur_archive") is Array: s["amateur_archive"]=[]
		s["amateur_archive"].push_front(s["amateur"].duplicate(true))
		s["amateur_archive"].resize(mini(20,s["amateur_archive"].size()))
	var roster: Array=mix["roster"].duplicate()
	s["amateur"]={"name":mix["name"],"roster":roster,"matches":0,"wins":0,"titles":0,"prior_maps":int(mix.get("maps",0)),"prior_wins":int(mix.get("wins",0)),"prior_titles":int(mix.get("titles",0)),"created":int(mix.get("created",day)),"joined":day,"origin_mix":key,"captain":str(roster[0]),"cup_round":0,"next_day":day,"recruitment_v1":true,"departures":[],"team_life":mix.get("team_life",{}).duplicate(true)}
	for id in roster:
		Accounts.owner(c,str(id))["career_life"]["mix"]=""
		Commitment.agree(s.amateur,id,day,3)
	life["mixes"].erase(key)
	d["members"]=[]
	d["name"]=""
	load("res://scripts/mix_ballot.gd").propose(c)
	return "ACCEPTED"

# On a solo transfer or voluntary exit the four teammates remain a real squad.
static func restore_mix(c: Dictionary,a: Dictionary) -> void:
	var life: Dictionary=c.get("living_world",{})
	if not life.get("mixes") is Dictionary: return
	var ids: Array=[]
	for raw in a.get("roster",[]):
		if membership_reason(c,str(raw)).is_empty(): ids.append(str(raw))
	if ids.size()!=4: return
	var key:=str(a.get("origin_mix",""))
	if key.is_empty() or life["mixes"].has(key):
		var serial:=int(life.get("next_mix",1))
		while life["mixes"].has("mix_%04d"%serial): serial+=1
		key="mix_%04d"%serial
		life["next_mix"]=serial+1
	life["mixes"][key]={"name":a["name"],"roster":ids,"created":a.get("created",c["day"]),"maps":int(a.get("prior_maps",0))+int(a.get("matches",0)),"wins":int(a.get("prior_wins",0))+int(a.get("wins",0)),"titles":int(a.get("prior_titles",0))+int(a.get("titles",0)),"vacant_since":int(c["day"])}
	for id in ids: Accounts.owner(c,id)["career_life"]["mix"]=key
	var logs: Dictionary=c.get("team_life",{}).get("teams",{})
	var old_key:=str(a.get("origin_mix","player/%d/%s"%[int(a.get("created",1)),str(a["name"])]))
	if old_key!=key and logs.has(old_key): logs[key]=logs[old_key].duplicate(true)

static func leave(c: Dictionary) -> bool:
	if not active(c) or not can_recruit(c): return false
	var a: Dictionary=Data.state(c)["amateur"]
	restore_mix(c,a)
	a["archived"]=true
	return true
