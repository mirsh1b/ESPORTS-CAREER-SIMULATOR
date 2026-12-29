extends RefCounted
const Plan=preload("res://scripts/amateur_schedule.gd")
const Staff = preload("res://scripts/club_staff.gd")
# Persistent four-team circuit. Every played score comes from MatchSimulator.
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
const Ballot = preload("res://scripts/mix_ballot.gd")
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
	return _resolve(c,entry,day,check_busy,{}).get("players",[])

const Cover=preload("res://scripts/amateur_cover.gd")

static func _used(e:Dictionary)->Dictionary:
	var used:={}
	for team in e.teams:
		for id in team.roster: used[id]=true
	for previous in e.results:
		for change in previous.get("changes",[]): used[change["in"]]=true
	return used

# Only the calendar yields. The actual match revalidates every chosen ID
# against the same three-person shortlist before recording any results.
static func captain_choices(c:Dictionary,prompt:Callable)->Dictionary:
	var e:=current(c)
	var index:=Format.human_index(e)
	var choices:={}
	if not prompt.is_valid() or index<0 or Ballot.captain(c)!="you" or player_reserve(c,int(c.day))==0: return choices
	for slot in 4:
		var side:=_resolve(c,e.teams[index],int(e.day),true,e,_used(e),choices)
		if not side.has("offer"): break
		var offer:Dictionary=side.offer
		var selected:String=await prompt.call(offer)
		choices[offer.out]=selected
		if selected.is_empty() or not offer.candidates.any(func(row):return row.id==selected): break
	return choices

static func _resolve(c: Dictionary,entry: Dictionary,day: int,check_busy: bool,e: Dictionary,used: Dictionary={},choices: Dictionary={}) -> Dictionary:
	var key:=str(entry.get("key",""))
	var own:=key=="player"
	var ids: Array=entry.get("roster",[])
	var invalid:={"reason":"состав не совпадает с заявкой"}
	if ids.size()!=5: return invalid
	var a: Dictionary=c.get("pro_career",{}).get("amateur",{})
	if own:
		if not R.active(c) or not same(ids,["you"]+a.get("roster",[])): return invalid
	else:
		var mix: Dictionary=c.get("living_world",{}).get("mixes",{}).get(key,{})
		if mix.is_empty() or not same(ids,mix.get("roster",[])): return invalid
	var world=load("res://scripts/faceit_world.gd")
	var live: Array=world.live_ids(c) if check_busy else []
	var seen:={}
	var result: Array=[]
	var changes: Array=[]
	for raw in ids:
		var id:=str(raw)
		if seen.has(id) or Staff.is_staff(id) or A.owner_id(id)!=id: return invalid
		seen[id]=true
		if id=="you":
			if not own: return invalid
			if Injuries.blocked(c,day): return {"reason":"вы травмированы"}
			var player: Dictionary=world.player_profile(c)
			player["elo"]=int(A.primary(c,"elo",650))
			player["account_id"]="main"
			result.append(player)
			continue
		var p:=A.owner(c,id)
		if p.is_empty(): return {"reason":"нет профиля участника"}
		var nick:=str(p.get("name",id))
		if p.has("retired_day") or bool(p.get("retired",false)): return {"reason":nick+" завершил карьеру"}
		if Moderation.banned(c,id,day): return {"reason":nick+" — блокировка"}
		var life: Dictionary=p.get("career_life",{})
		if not str(life.get("club","")).is_empty() or str(life.get("mix",""))!=("" if own else key): return {"reason":nick+" сменил команду"}
		var why:="травма" if Injuries.blocked(p,day) else ""
		if check_busy and why.is_empty(): why=Activity.Presence.fixture_block(c,p,day,TIME,live)
		if not why.is_empty():
			if e.is_empty(): return {"reason":nick+" — "+why}
			var offer:=Cover.offer(c,e,entry,p,why,live,used)
			var manual:=own and Ballot.captain(c)=="you"
			var failure:=nick+" — "+why
			if manual and not choices.has(id): return {"offer":offer,"reason":failure+", замена не выбрана"}
			if offer.candidates.is_empty(): return {"reason":failure+", нет замены"}
			var selected:=str(choices[id] if manual else offer.candidates[0].id)
			if selected.is_empty(): return {"reason":failure+", капитан отказался от замены"}
			if not offer.candidates.any(func(row):return row.id==selected): return {"reason":failure+", замена недоступна"}
			var replacement:=A.owner(c,selected)
			used[selected]=true
			changes.append({"out":id,"in":replacement.id,"note":"%s вместо %s (%s)"%[replacement.name,nick,why]})
			p=replacement
		result.append(p)
	return {"players":result,"changes":changes}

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
	if players.any(func(p):return not p.id in entry.roster): record=record.duplicate()
	return ClubRoles.stable_plan(players,record,human_role)

const ROTATION_CUPS := 5

# The archive is newest first. Count appearances, never wins or maps.
static func _recent_entries(archive: Array) -> Dictionary:
	var counts := {}
	for i in range(mini(ROTATION_CUPS,archive.size())):
		for team in archive[i].get("teams",[]):
			var key:=str(team.get("key",""))
			if key.is_empty() or key=="player": continue
			counts[key]=int(counts.get(key,0))+1
	return counts

static func _draw_before(x: Dictionary,y: Dictionary) -> bool:
	if x.gap!=y.gap: return x.gap<y.gap
	if x.final_busy!=y.final_busy: return x.final_busy<y.final_busy
	if x.entries!=y.entries: return x.entries<y.entries
	if x.draw!=y.draw: return x.draw<y.draw
	return x.team.key<y.team.key

# Draw from real, distinct fives. Prioritize a similar rating for the
# player's bracket and rotate NPC-only fields without consuming match RNG.
static func field(c: Dictionary,start: int,with_player: bool) -> Array:
	var archive: Array=state(c)["archive"]
	var rookie:=archive.is_empty()
	var recent:=_recent_entries(archive)
	var teams: Array=[]
	var used: Dictionary={}
	var target:=0.0
	if with_player:
		if not Ballot.entry_reason(c,start).is_empty(): return []
		var a:=Ballot.team(c)
		var own:={"key":"player","name":a.name,"roster":["you"]+a.roster}
		var players:=lineup(c,own,start,false)
		if players.size()!=5 or (rookie and not rookie_lineup(players)): return []
		target=average(players)
		teams.append(own)
		for id in own.roster: used[id]=true
	var pool: Array=[]
	for key in c.get("living_world",{}).get("mixes",{}):
		var mix: Dictionary=c.living_world.mixes[key]
		var entry:={"key":str(key),"name":str(mix.get("name",key)),"roster":mix.get("roster",[]).duplicate()}
		var players:=lineup(c,entry,start,false)
		if players.size()!=5 or (rookie and not rookie_lineup(players)): continue
		if players.any(func(p): return not Activity.work_status(p,start,TIME).is_empty()): continue
		# Prefer a full starting five on both dates, without closing the
		# bracket to a team that may need cover in the final.
		var final_busy:=players.filter(func(p):return not Activity.work_status(p,start+1,TIME).is_empty()).size()
		var draw:=hash([start,str(key)])
		var gap:=floori(absf(average(players)-target)/100.0) if with_player else 0
		pool.append({"team":entry,"gap":gap,"draw":draw,"final_busy":final_busy,"entries":recent.get(entry.key,0)})
	pool.sort_custom(_draw_before)
	for row in pool:
		if row.team.roster.any(func(id):return used.has(id)): continue
		for id in row.team.roster: used[id]=true
		teams.append(row.team)
		if teams.size()==4: break
	return teams

static func create_event(teams: Array,day: int) -> Dictionary:
	var event:=Format.edition(day)
	event.merge({"day":day,"round":0,"teams":teams,"results":[],"finalists":[],"reserved":{},"champion":-1})
	reserve(event,[0,1,2,3])
	return event

# Close entries the evening before play, after the previous BO3. A future
# application never blocks an earlier tournament or reserves NPCs twice.
static func auto_schedule(c: Dictionary) -> bool:
	var start:=int(c["day"])+1
	if start%2!=1 or int(c.get("calendar",{}).get("minute",0))<Format.CLOSE: return false
	var s:=state(c)
	if not s.event.is_empty() or start<int(s.next_registration) or int(s.get("drawn",0))>=start: return false
	s["drawn"]=start
	var applied: bool=Ballot.decision(c,start).get("status","")=="ENTER"
	var teams:=field(c,start,applied)
	var eligible:=applied and not teams.is_empty()
	if applied and not eligible: teams=field(c,start,false)
	if teams.size()<4:
		load("res://scripts/living_world.gd").recruit_for_cup(c,start,4-teams.size(),s.archive.is_empty())
		teams=field(c,start,eligible)
	var accepted:=eligible and teams.size()==4
	if teams.size()==4:
		s.event=create_event(teams,start)
		s.event["rookie"]=s.archive.is_empty()
		if accepted: Ballot.team(c)["recruitment_v1"]=true
	Ballot.close(c,start,accepted)
	return teams.size()==4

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
		var person:=c if id=="you" else A.owner(c,id)
		if person.is_empty(): continue
		Attr.ProGame.record(Attr.ensure(person,"you" if id=="you" else ""),"AMATEUR",rounds,"CUP")
		if id=="you": Form.ControllerRules.record_match(c,day,float(row.rating),victory)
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
	var team=load("res://scripts/team_life.gd")
	var cup_sides:=Plan.cup_teams(c,e,ia,ib,ours,theirs)
	for side in 2:
		var t: Dictionary=cup_sides[side]
		for row in result.scoreboard:
			if int(row.team)==side: t.roles[row.id]=row.role
		var other: Dictionary=cup_sides[1-side]
		var report: Dictionary=team.scrim_report(result,side,other.key,team.team_snapshot(c,t),team.team_snapshot(c,other),rounds)
		team.remember(c,t,day,"CUP","%s · %d:%d"%[map_name,report.own,report.enemy],report)
	Chemistry.record(c,result,day)
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed
	load("res://scripts/living_world.gd").social_match(ours.filter(func(p):return p["id"]!="you"),theirs.filter(func(p):return p["id"]!="you"),won,rng,c,day)

static func _side(c: Dictionary,e: Dictionary,index: int,missed: String,used: Dictionary,choices: Dictionary) -> Dictionary:
	if index<0: return {"reason":"нет участника после полуфинала"}
	var team: Dictionary=e.teams[index]
	if team.key=="player" and not missed.is_empty(): return {"reason":missed}
	return _resolve(c,team,int(e.day),true,e,used,choices)

static func _match(c: Dictionary,e: Dictionary,ia: int,ib: int,allow_player: bool,reason: String="",choices: Dictionary={},broadcast: Callable=Callable()) -> int:
	var day:=int(e["day"])
	var human:=Format.human_index(e)
	var used:=_used(e)
	var missed:="" if allow_player else (reason if not reason.is_empty() else "вы пропустили матч")
	var sides:={}
	for index in ([ib,ia] if ib==human and human>=0 else [ia,ib]):
		sides[index]=_side(c,e,index,missed,used,choices)
	var left:Dictionary=sides[ia]
	var right:Dictionary=sides[ib]
	var ours: Array=left.get("players",[])
	var theirs: Array=right.get("players",[])
	var bo:=Format.best_of(e)
	var row: Dictionary={"day":day,"a":ia,"b":ib,"round":e["round"],"winner":-1,"kind":"FORFEIT","score":"","map":"","best_of":bo,"maps":[]}
	if ours.size()==5 and theirs.size()==5:
		var changes: Array=[]
		for index in [ia,ib]:
			for change in (left if index==ia else right).changes:
				change["team"]=index
				changes.append(change)
		if not changes.is_empty(): row["changes"]=changes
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
			Plan.tactics(c,lobby,Plan.cup_teams(c,e,ia,ib,ours,theirs),map_name)
			var simulator=load("res://scripts/match_simulator.gd").new()
			var result: Dictionary
			if human in [ia,ib] and broadcast.is_valid():
				simulator.start_match(c,map_name,map_seed,lobby)
				# Keep bracket order and simulation state intact, even when the player is B.
				await broadcast.call({
					"simulator":simulator,"map":map_name,"mix_cup":true,"tier":e.name,
					"stage":"Финал" if int(e.round)==1 else "Полуфинал",
					"best_of":bo,"map_number":n+1,"wins_a":wins_a,"wins_b":wins_b,
					"human_side":0 if human==ia else 1,"opponent":e.teams[ib if ia==human else ia].name,
					"team_meta":{"0":{"name":e.teams[ia].name,"mark":"A"},"1":{"name":e.teams[ib].name,"mark":"B"}}
				})
				# A skipped broadcast must finish the same map before settlement.
				while not simulator.finished: simulator.play_round()
				result=simulator.result
			else:
				result=simulator.simulate_match(c,map_name,map_seed,lobby)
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
	else:
		var notes:=PackedStringArray()
		for index in [ia,ib]:
			var side: Dictionary=left if index==ia else right
			if side.has("reason"):
				var name:=str(e.teams[index].name) if index>=0 else "Финал"
				notes.append(name+" — "+str(side.reason))
		row["reason"]=" · ".join(notes)
		if ours.size()==5: row["winner"]=ia
		elif theirs.size()==5: row["winner"]=ib
	e["results"].append(row)
	return int(row["winner"])

static func match_note(row: Dictionary) -> String:
	if row.get("kind")=="FORFEIT":
		return str(row.get("reason","Причина не записана"))
	var notes:=PackedStringArray()
	for change in row.get("changes",[]):
		if change is Dictionary and change.has("note"): notes.append(str(change.note))
	return "" if notes.is_empty() else "Замены · "+" · ".join(notes)

static func result_notice(row: Dictionary,human: int) -> String:
	var info:=match_note(row)
	if info.is_empty(): return ""
	if row.kind=="FORFEIT":
		var outcome:="Техническая победа" if int(row.winner)==human else "Техническое поражение"
		if int(row.winner)<0: outcome="Обе команды выбыли"
		return " "+outcome+". "+info
	return " "+info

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
	var prize:=int(e.get("prize",PRIZE))
	var player_prize := 0
	e["champion"]=champion
	e["reserved"]={}
	var participants := {}
	if champion>=0:
		for row in e["results"]:
			if row["kind"]=="PLAYED" and champion in [int(row["a"]),int(row["b"])]:
				for id in row.get("participants",[]): participants[id]=true
		var team: Dictionary=e["teams"][champion]
		# One payout per registered slot. If the starter never played, the
		# last stand-in who actually covered that slot receives its prize.
		var cover:={}
		for row in e.results:
			for change in row.get("changes",[]):
				if int(change.team)==champion: cover[change.out]=change["in"]
		for starter in team["roster"]:
			var id:=str(starter if participants.has(starter) else cover.get(starter,""))
			if not participants.has(id): continue
			if id=="you":
				var pro:=Data.state(c)
				var before:=Memories.income(c)
				pro["amateur"]["titles"]=int(pro["amateur"]["titles"])+1
				Form.ControllerRules.milestone(c,"AMATEUR",int(c.day))
				# A trophy opens the next scouting review, never a guaranteed deal.
				var life=load("res://scripts/team_life.gd")
				var summary: Dictionary=life.summary(c,life.own_key(c))
				summary["scout_reputation"]=mini(100,int(summary.get("scout_reputation",0))+10)
				pro["cup_scout_day"]=int(c.day)
				pro["next_scout"]=mini(int(pro.next_scout),int(c.day)+1)
				pro["balance"]=int(pro["balance"])+prize
				player_prize=prize
				var museum:=Memories.museum(c)
				museum["amateur_income"]=int(museum.get("amateur_income",0))+prize
				Memories.unlock(c,"FIRST_TROPHY",int(c["day"]),str(team["name"])+" · "+str(e.get("name","Open Circuit Cup")))
				Memories.income_changed(c,before)
			else:
				var p:=A.owner(c,str(id))
				if not p.is_empty(): Form.ControllerRules.milestone(p,"AMATEUR",int(c.day))
				if not p.is_empty(): Chronicle.prize(p,int(c["day"]),"amateur/%d/%s"%[int(e["start"]),team["key"]],prize)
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
static func advance(c: Dictionary,allow_player: bool,reason: String="",choices: Dictionary={},broadcast: Callable=Callable()) -> int:
	var e:=current(c)
	if e.is_empty() or int(e["day"])!=int(c["day"]): return 0
	var before:=int(Data.state(c)["amateur"].get("matches",0))
	if int(e["round"])==0:
		var first:=await _match(c,e,0,1,allow_player,reason,choices,broadcast)
		var second:=await _match(c,e,2,3,allow_player,reason,choices,broadcast)
		e["finalists"]=[first,second]
		e["round"]=1
		e["day"]=Format.final_day(e)
		reserve(e,e["finalists"])
		var human:=Format.human_index(e)
		if human>=0 and R.active(c):
			var note:=result_notice(e.results[0 if human<2 else 1],human)
			if human in e.finalists:
				Ballot.post(c,"Вышли в финал %s! %s. Оставьте время на всю серию."%[e.name,Format.fixture(e)]+note,e)
			else: Ballot.post(c,"Выбыли из %s. Финал %s пройдёт без нас."%[e.name,Format.Dates.date_text(int(e.day))]+note,e)
	else:
		var winner:=await _match(c,e,int(e["finalists"][0]),int(e["finalists"][1]),allow_player,reason,choices,broadcast)
		var human:=Format.human_index(e)
		finish(c,e,winner)
		if human>=0 and human in e.finalists and R.active(c):
			var result: String="Победа в %s!"%e.name if winner==human else "Финал %s завершён."%e.name
			result+=result_notice(e.results.back(),human)
			if int(e.player_prize)>0: result+=" Твои призовые — $%d."%int(e.player_prize)
			Ballot.post(c,result,e)
	return maxi(0,int(Data.state(c)["amateur"].get("matches",0))-before)
