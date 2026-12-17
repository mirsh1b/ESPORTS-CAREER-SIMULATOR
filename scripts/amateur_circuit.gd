extends RefCounted
const Staff = preload("res://scripts/club_staff.gd")
# Persistent four-team weekend cup. Every played score comes from MatchSimulator.
const Data = preload("res://scripts/career_contract_data.gd")
const R = preload("res://scripts/amateur_roster.gd")
const A = preload("res://scripts/faceit_accounts.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Attr = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Roles = preload("res://scripts/role_system.gd")
const ClubRoles = preload("res://scripts/club_role_plan.gd")

const Chemistry = preload("res://scripts/team_chemistry.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const Memories = preload("res://scripts/career_memories.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const GameData = preload("res://scripts/game_data.gd")
const Format = preload("res://scripts/amateur_format.gd")
const MAPS := ["MIRAGE","INFERNO","ANCIENT","NUKE","ANUBIS"]
const PRIZE := 150
const TIME := 1080

static func state(c: Dictionary) -> Dictionary:
	var s := Data.state(c)
	if not s.get("amateur_circuit") is Dictionary: s["amateur_circuit"]={}
	var circuit: Dictionary=s["amateur_circuit"]
	if not circuit.get("event") is Dictionary: circuit["event"]={}
	if not circuit.get("archive") is Array: circuit["archive"]=[]
	if not circuit.has("next_registration"): circuit["next_registration"]=1
	return circuit

static func current(c: Dictionary) -> Dictionary:
	return c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{})

static func same(a: Array,b: Array) -> bool:
	return a.size()==b.size() and a.all(func(id): return id in b)

static func average(team: Array) -> float:
	var value := 0.0
	for p in team: value+=float(p.get("elo",650))
	return value/maxi(1,team.size())

# The inaugural Open Circuit Cup is a true entry-level event. Stronger
# ELO brackets become eligible after the first edition is archived.
static func rookie_lineup(players: Array) -> bool:
	if players.size()!=5: return false
	for person in players:
		if GameData.tier_for_elo(int(person.get("elo",650)))!="ROOKIE": return false
	return true

static func lineup(c: Dictionary,entry: Dictionary,day: int,check_busy: bool=true) -> Array:
	var key := str(entry.get("key",""))
	var own := key=="player"
	var ids: Array=entry.get("roster",[])
	if ids.size()!=5: return []
	var a: Dictionary=c.get("pro_career",{}).get("amateur",{})
	if own:
		if not R.active(c) or not same(ids,["you"]+a.get("roster",[])): return []
	else:
		var mix: Dictionary=c.get("living_world",{}).get("mixes",{}).get(key,{})
		if mix.is_empty() or not same(ids,mix.get("roster",[])): return []
	var world = load("res://scripts/faceit_world.gd")
	var live: Array=world.live_ids(c) if check_busy else []
	var used := {}
	var result: Array=[]
	for raw in ids:
		var id := str(raw)
		if used.has(id) or Staff.is_staff(id) or A.owner_id(id)!=id: return []
		used[id]=true
		if id=="you":
			if not own or Injuries.blocked(c,day): return []
			var player: Dictionary=world.player_profile(c)
			player["elo"]=int(A.primary(c,"elo",650))
			player["account_id"]="main"
			result.append(player)
			continue
		var p:=A.owner(c,id)
		if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)) or Injuries.blocked(p,day) or Moderation.banned(c,id): return []
		var life: Dictionary=p.get("career_life",{})
		if not str(life.get("club","")).is_empty() or str(life.get("mix",""))!=("" if own else key): return []
		if check_busy and Activity.fixture_unavailable(c,p,day,TIME,live): return []
		result.append(p)
	return result

# Use the same club-style roles in league fixtures and official amateur cups.
# Registration remains authoritative for membership; this is only a tactical plan.
static func _role_rows(players: Array) -> Array:
	var result: Array=[]
	for p in players:
		var row: Dictionary=p.duplicate()
		for key in ["role_skills","role_matches"]:
			if row.get(key) is Dictionary: row[key]=row[key].duplicate()
		result.append(row)
	# The match engine owns its subsequent deep snapshot; don't copy the
	# complete career history twice just to prepare the role plan.
	return result

static func _fixture_roles(c: Dictionary,entry: Dictionary,players: Array) -> Dictionary:
	var key:=str(entry.get("key",""))
	var record: Dictionary=c.get("pro_career",{}).get("amateur",{}) if key=="player" else c.get("living_world",{}).get("mixes",{}).get(key,{})
	var human_role:=str(c.get("preferred_role","")) if key=="player" else ""
	return ClubRoles.stable_plan(players,record,human_role)

static func candidates(c: Dictionary) -> Array:
	if not R.active(c) or not R.match_reason(c).is_empty(): return []
	var a: Dictionary=Data.state(c)["amateur"]
	var own: Array=lineup(c,{"key":"player","roster":["you"]+a["roster"]},int(c["day"]),false)
	if own.size()!=5: return []
	var elo:=average(own)
	var rookie_only: bool = state(c)["archive"].is_empty()
	var matches: Array=[]
	for key in c.get("living_world",{}).get("mixes",{}):
		var mix: Dictionary=c["living_world"]["mixes"][key]
		var entry: Dictionary={"key":str(key),"name":str(mix.get("name",key)),"roster":mix.get("roster",[]).duplicate()}
		var players:=lineup(c,entry,int(c["day"]),false)
		if players.size()!=5: continue
		if rookie_only and not rookie_lineup(players): continue
		entry["gap"]=absf(average(players)-elo)
		matches.append(entry)
	matches.sort_custom(func(x,y): return float(x["gap"])<float(y["gap"]) if x["gap"]!=y["gap"] else str(x["key"])<str(y["key"]))
	var result: Array=[]
	var used: Array=["you"]+a["roster"]
	for entry in matches:
		if entry["roster"].any(func(id): return id in used): continue
		used.append_array(entry["roster"])
		result.append(entry)
		if result.size()==3: break
	return result

static func next_saturday(day: int) -> int:
	return Format.next_saturday(day)

static func create_event(teams: Array,day: int) -> Dictionary:
	var event: Dictionary={"name":"Open Circuit Cup","start":day,"day":day,"round":0,"teams":teams,"results":[],"finalists":[],"reserved":{},"champion":-1,"final_bo":3}
	reserve(event,[0,1,2,3])
	return event

# Registration is open to the human until the Friday NPC field is finalized.
# The same bracket and match settlement run with or without the human.
static func auto_schedule(c: Dictionary) -> bool:
	var day:=int(c["day"])
	if Activity.weekday(day)!=4: return false
	var s:=state(c)
	if not s["event"].is_empty() or day<int(s["next_registration"]): return false
	var mixes: Dictionary=c.get("living_world",{}).get("mixes",{})
	var rookie_only: bool = s["archive"].is_empty()
	var keys: Array=mixes.keys()
	keys.sort_custom(func(a,b):
		var ha:=posmod((str(a)+"/cup/"+str(day)).hash(),2147483647)
		var hb:=posmod((str(b)+"/cup/"+str(day)).hash(),2147483647)
		return ha<hb if ha!=hb else str(a)<str(b))
	var teams: Array=[]
	var used := {}
	for key in keys:
		var mix: Dictionary=mixes[key]
		var entry: Dictionary={"key":str(key),"name":str(mix.get("name",key)),"roster":mix.get("roster",[]).duplicate()}
		if entry["roster"].any(func(id):return used.has(id)): continue
		var players := lineup(c,entry,day+1,false)
		if players.size()!=5: continue
		if rookie_only and not rookie_lineup(players): continue
		for id in entry["roster"]: used[id]=true
		teams.append(entry)
		if teams.size()==4: break
	if teams.size()!=4: return false
	s["event"]=create_event(teams,next_saturday(day))
	return true

static func register(c: Dictionary) -> bool:
	var s:=state(c)
	if not s["event"].is_empty() or int(c["day"])<int(s["next_registration"]) or not R.active(c): return false
	if not Data.state(c)["trial"].is_empty(): return false
	var opponents:=candidates(c)
	if opponents.size()!=3: return false
	var a: Dictionary=Data.state(c)["amateur"]
	var own := {"key":"player","name":a["name"],"roster":["you"]+a["roster"]}
	if s["archive"].is_empty() and not rookie_lineup(lineup(c,own,int(c["day"]),false)): return false
	var day:=next_saturday(int(c["day"]))
	s["event"]=create_event([own]+opponents,day)
	a["recruitment_v1"]=true
	return true

static func reserve(e: Dictionary,teams: Array) -> void:
	var ids := {}
	for index in teams:
		if int(index)<0: continue
		var team: Dictionary=e["teams"][int(index)]
		for id in team["roster"]:
			if id!="you": ids[id]="" if team["key"]=="player" else str(team["key"])
	e["reserved"]=ids

static func player_reserve(c: Dictionary,day: int) -> int:
	var e:=current(c)
	if not R.active(c): return 0
	return Format.player_reserve(e,day)

static func _settle(c: Dictionary,e: Dictionary,ia: int,ib: int,ours: Array,theirs: Array,result: Dictionary,day: int,seed: int) -> void:
	var won:=bool(result["won"])
	var rounds: int=result["rounds"].size()
	var map_name:=str(result["map"])
	var s:=Data.state(c)
	for row in result["scoreboard"]:
		var id:=str(row["id"])
		var victory: bool=won==(int(row["team"])==0)
		if id=="you":
			var a: Dictionary=s["amateur"]
			a["matches"]=int(a["matches"])+1
			a["wins"]=int(a["wins"])+int(victory)
			s["tournament_maps"]=int(s["tournament_maps"])+1
			s["reputation"]=minf(100.0,float(s["reputation"])+1.0)
			Memories.match_result(c,result,"AMATEUR")
			Attr.practice(c,map_name,str(row["role"]),float(row["rating"]),false,"AMATEUR",rounds,day)
			Roles.experience(Roles.player_data(c),str(row["role"]),0.35)
			Form.update(c,"MATCH",day,float(row["rating"]),victory,rounds)
		else:
			var p:=A.owner(c,id)
			var life: Dictionary=p["career_life"]
			life["amateur_maps"]=int(life.get("amateur_maps",0))+1
			life["amateur_rating_sum"]=float(life.get("amateur_rating_sum",0.0))+float(row["rating"])
			var record: Dictionary=row.duplicate()
			record["map"]=map_name
			Chronicle.match_result(p,record,day,"AMATEUR")
			Attr.practice(p,map_name,str(row["role"]),float(row["rating"]),true,"AMATEUR",rounds,day)
			Roles.experience(p,str(row["role"]),0.35)
			Form.update(p,"MATCH",day,float(row["rating"]),victory,rounds,true)
	for index in [ia,ib]:
		if e["teams"][index]["key"]=="player": continue
		var mix: Dictionary=c["living_world"]["mixes"][e["teams"][index]["key"]]
		mix["maps"]=int(mix["maps"])+1
		mix["wins"]=int(mix["wins"])+int(won==(index==ia))
	Chemistry.record(c,result,day)
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed
	load("res://scripts/living_world.gd").social_match(ours.filter(func(p):return p["id"]!="you"),theirs.filter(func(p):return p["id"]!="you"),won,rng,c,day)

static func _match(c: Dictionary,e: Dictionary,ia: int,ib: int,allow_player: bool) -> int:
	var day:=int(e["day"])
	var human:=Format.human_index(e)
	var ours: Array=lineup(c,e["teams"][ia],day) if ia>=0 and (ia!=human or allow_player) else []
	var theirs: Array=lineup(c,e["teams"][ib],day) if ib>=0 and (ib!=human or allow_player) else []
	var bo:=Format.best_of(e)
	var row: Dictionary={"day":day,"a":ia,"b":ib,"round":e["round"],"winner":-1,"kind":"FORFEIT","score":"","map":"","best_of":bo,"maps":[]}
	if ours.size()==5 and theirs.size()==5:
		var seed:=posmod(("%d/%d/%d/%d"%[int(e["start"]),int(e["round"]),ia,ib]).hash(),2147483647)
		var order:=Format.map_order(MAPS,seed)
		var wins_a:=0
		var wins_b:=0
		var elapsed:=0
		var world = load("res://scripts/faceit_world.gd")
		var plan_a:=_fixture_roles(c,e["teams"][ia],ours)
		var plan_b:=_fixture_roles(c,e["teams"][ib],theirs)
		for n in range(bo):
			# Refresh the player's snapshot after each real map; NPC dictionaries
			# already point to the settled profiles. No pre-rolled series winner.
			if n>0 and human in [ia,ib]:
				var side: Array=ours if ia==human else theirs
				for i in range(side.size()):
					if side[i]["id"]!="you": continue
					var player: Dictionary=world.player_profile(c)
					player["elo"]=int(A.primary(c,"elo",650))
					player["account_id"]="main"
					side[i]=player
			var map_seed:=posmod(seed+n*104729,2147483647)
			var map_name: String=order[n]
			var lobby: Dictionary={"ours":_role_rows(ours),"theirs":_role_rows(theirs),"our_avg":average(ours),"enemy_avg":average(theirs),"chemistry_official":true}
			ClubRoles.apply_plan(lobby["ours"],plan_a)
			ClubRoles.apply_plan(lobby["theirs"],plan_b)
			load("res://scripts/club_market.gd").prepare_lobby(lobby,map_name)
			Chemistry.freeze(c,lobby,day)
			var result: Dictionary=load("res://scripts/match_simulator.gd").new().simulate_match(c,map_name,map_seed,lobby)
			var duration:=Activity.LifeTime.map_minutes(result["rounds"].size())
			Activity.reserve_roster(c,result["scoreboard"],day,TIME+elapsed,duration,"TEAM MATCH DAY")
			elapsed+=duration
			_settle(c,e,ia,ib,ours,theirs,result,day,map_seed)
			var won:=bool(result["won"])
			wins_a+=int(won)
			wins_b+=int(not won)
			var score: String="%d:%d"%[int(result["our_score"]),int(result["enemy_score"])]
			row["maps"].append({"map":map_name,"score":score,"winner":ia if won else ib,"scoreboard":result["scoreboard"].duplicate(true),"duration_minutes":duration})
			row["participants"]=result["scoreboard"].map(func(p):return str(p["id"]))
			if Format.series_done(wins_a,wins_b,bo): break
		row["duration_minutes"]=elapsed
		row["kind"]="PLAYED"
		row["map"]=str(row["maps"][0]["map"]) if bo==1 else ""
		row["score"]=str(row["maps"][0]["score"]) if bo==1 else "%d:%d"%[wins_a,wins_b]
		row["winner"]=ia if wins_a>wins_b else ib
	elif ours.size()==5: row["winner"]=ia
	elif theirs.size()==5: row["winner"]=ib
	e["results"].append(row)
	return int(row["winner"])

static func finish(c: Dictionary,e: Dictionary,champion: int) -> void:
	var s:=state(c)
	if e.is_empty() or bool(e.get("payout_settled",false)): return
	var start_day := int(e.get("start",0))
	if start_day>0:
		for archived in s["archive"]:
			if archived is Dictionary and int(archived.get("start",-1))==start_day:
				e["payout_settled"]=true
				return
	e["payout_settled"]=true
	var player_prize := 0
	e["champion"]=champion
	e["reserved"]={}
	var participants := {}
	if champion>=0:
		for row in e["results"]:
			if row["kind"]=="PLAYED" and champion in [int(row["a"]),int(row["b"])]:
				for id in row.get("participants",[]): participants[id]=true
		var team: Dictionary=e["teams"][champion]
		for id in team["roster"]:
			if not participants.has(id): continue
			if id=="you":
				var pro:=Data.state(c)
				var before:=Memories.income(c)
				pro["amateur"]["titles"]=int(pro["amateur"]["titles"])+1
				pro["balance"]=int(pro["balance"])+PRIZE
				player_prize=PRIZE
				var museum:=Memories.museum(c)
				museum["amateur_income"]=int(museum.get("amateur_income",0))+PRIZE
				Memories.unlock(c,"FIRST_TROPHY",int(c["day"]),str(team["name"])+" · Open Circuit Cup")
				Memories.income_changed(c,before)
			else:
				var p:=A.owner(c,str(id))
				if not p.is_empty(): Chronicle.prize(p,int(c["day"]),"amateur/%d/%s"%[int(e["start"]),team["key"]],PRIZE)
		if team["key"]!="player" and not participants.is_empty() and c.get("living_world",{}).get("mixes",{}).has(team["key"]):
			var mix: Dictionary=c["living_world"]["mixes"][team["key"]]
			mix["titles"]=int(mix.get("titles",0))+1
	e["player_prize"]=player_prize
	s["archive"].push_front(e.duplicate(true))
	if s["archive"].size()>20: s["archive"].pop_back()
	s["event"]={}
	s["next_registration"]=int(c["day"])+1

# Called from the authoritative calendar at 18:00, even without the player.
# An event cannot be re-run by opening the UI, saving or loading.
static func advance(c: Dictionary,allow_player: bool) -> int:
	var e:=current(c)
	if e.is_empty() or int(e["day"])!=int(c["day"]): return 0
	var before:=int(Data.state(c)["amateur"].get("matches",0))
	if int(e["round"])==0:
		var first:=_match(c,e,0,1,allow_player)
		var second:=_match(c,e,2,3,allow_player)
		e["finalists"]=[first,second]
		e["round"]=1
		e["day"]=int(e["day"])+7
		reserve(e,e["finalists"])
	else:
		var winner:=_match(c,e,int(e["finalists"][0]),int(e["finalists"][1]),allow_player)
		finish(c,e,winner)
	return maxi(0,int(Data.state(c)["amateur"].get("matches",0))-before)
