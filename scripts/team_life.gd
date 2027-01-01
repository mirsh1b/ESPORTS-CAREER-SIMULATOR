extends RefCounted
const Slots = preload("res://scripts/scrim_slots.gd")
const Tryouts = preload("res://scripts/club_tryouts.gd")
const HistorySnapshot = preload("res://scripts/profile_history_snapshot.gd")
const CombatInputSnapshot = preload("res://scripts/match_input_snapshot.gd")
const AccountSuspicion=preload("res://scripts/identity_account_suspicion.gd")
# Sessions use the common calendar and real match engine, never ranked Elo or official results.
const A = preload("res://scripts/faceit_accounts.gd")
const Attr = preload("res://scripts/player_attributes.gd")
const Roles = preload("res://scripts/role_system.gd")
const Form = preload("res://scripts/player_form.gd")
const Chemistry = preload("res://scripts/team_chemistry.gd")
const Injuries = preload("res://scripts/player_injuries.gd")
const Adaptive = preload("res://scripts/npc_training_plan.gd")
const Dates = preload("res://scripts/career_dates.gd")
const LifeTime = preload("res://scripts/life_activity_time.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const TrainingDelta = preload("res://scripts/profile_training_delta.gd")
const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const TIME := 1080
const AmateurPlan=preload("res://scripts/amateur_schedule.gd")

static func state(c: Dictionary) -> Dictionary:
	if not c.get("team_life") is Dictionary: c["team_life"]={}
	var s: Dictionary=c["team_life"]
	if not s.get("plan") is Dictionary: s["plan"]={}
	if not s.get("teams") is Dictionary: s["teams"]={}
	if not s.get("pending_sessions") is Array: s["pending_sessions"]=[]
	if not s.get("pending_people") is Dictionary: s["pending_people"]={}
	return s

static func own_key(c: Dictionary) -> String:
	var p: Dictionary=c.get("pro_career",{})
	if not p.get("contract",{}).is_empty(): return str(p["contract"]["tag"])
	var a: Dictionary=p.get("amateur",{})
	if a.is_empty() or bool(a.get("archived",false)): return ""
	return str(a.get("origin_mix","player/%d/%s"%[int(a.get("created",1)),str(a.get("name",""))]))

static func summary(c: Dictionary,key: String) -> Dictionary:
	return state(c)["teams"].get(key,{})

static func next_session(c: Dictionary,day: int,minute: int=0,team_key: String="") -> Dictionary:
	var p: Dictionary=c.get("team_life",{}).get("plan",{})
	var best:=Slots.next(c,day,minute,team_key)
	if int(p.get("day",0))!=day or bool(p.get("settled",false)): return best
	for session in p.get("sessions",[]):
		var start:=int(session.get("start",TIME))
		if bool(session.get("done",false)) or start<minute: continue
		var found:=false
		for team in session["teams"]:
			if (team_key.is_empty() and "you" in team["ids"]) or (not team_key.is_empty() and str(team["key"])==team_key): found=true
		if found and (best.is_empty() or start<int(best.get("start",TIME))): best=session
	return best

static func scheduled(c: Dictionary,day: int) -> String:
	return str(next_session(c,day,int(c.get("calendar",{}).get("minute",0))).get("kind",""))

static func appointment(c: Dictionary,key: String,day: int) -> Dictionary:
	return next_session(c,day,int(c.get("calendar",{}).get("minute",0)),key)

static func day_sessions(c: Dictionary,key: String,day: int) -> Array:
	var p: Dictionary=c.get("team_life",{}).get("plan",{})
	var result: Array=[]
	for slot in Slots.on_day(c,day):
		if key==slot.club or key==slot.rival: result.append(slot)
	if int(p.get("day",0))!=day: return result
	for session in p.get("sessions",[]):
		if session["teams"].any(func(team):return str(team["key"])==key):
			result.append(session)
	result.sort_custom(func(a,b):return int(a.get("start",TIME))<int(b.get("start",TIME)))
	return result

static func focus_label(session: Dictionary,ru: bool=false) -> String:
	var focus:=str(session.get("focus",session.get("kind","TRAIN")))
	var labels: Dictionary={"TRAIN":["Тренировка","Practice"],"DEMO":["Разбор демо","Demo review"],"TACTICS":["Тактика","Tactics"],"OPPONENT":["Подготовка к сопернику","Opponent prep"],"BOOTCAMP":["Буткемп","Bootcamp"],"SCRIM":["Прак","Scrim"]}
	var names: Array=labels.get(focus,labels["TRAIN"])
	var label:=str(names[0 if ru else 1])
	if focus=="BOOTCAMP" and session.get("kind","")=="SCRIM": label+=" · "+("прак" if ru else "scrim")
	return label

static func session_spans(c: Dictionary,id: String,day: int,for_scrim: bool=false,except_slot: Dictionary={}) -> Array:
	var p: Dictionary=c.get("team_life",{}).get("plan",{})
	var spans: Array=[]
	for slot in Slots.on_day(c,day):
		if not is_same(slot,except_slot) and Slots.has(slot,id):
			spans.append(Vector2i(slot.start-Slots.BREAK_MINUTES,slot.start+Slots.LENGTH+Slots.BREAK_MINUTES) if for_scrim else Slots.span(slot))
	if int(p.get("day",0))!=day or bool(p.get("settled",false)): return spans
	var sessions: Array=p.get("sessions",[])
	var indices: Array=[]
	if not p.get("by_person") is Dictionary:
		# Rebuild legacy membership once rather than scan every lineup for
		# every presence query. Session completion flags remain live.
		var membership: Dictionary={}
		for i in range(sessions.size()):
			var seen: Dictionary={}
			for team in sessions[i]["teams"]:
				for member in team["ids"]:
					if seen.has(member): continue
					seen[member]=true
					if not membership.has(member): membership[member]=[]
					membership[member].append(i)
		if not p.is_read_only(): p["by_person"]=membership
		indices=membership.get(id,[])
	else:
		indices=p["by_person"].get(id,[])
	for index in indices:
		if int(index)<0 or int(index)>=sessions.size(): continue
		var session: Dictionary=sessions[int(index)]
		if bool(session.get("done",false)): continue
		var start:=int(session.get("start",TIME))
		var duration:=int(session.get("duration",100 if session["kind"]=="SCRIM" else 90))
		if for_scrim: spans.append(Vector2i(start-Slots.BREAK_MINUTES,start+duration+Slots.BREAK_MINUTES))
		else: spans.append(Vector2i(maxi(0,start-60),mini(1440,start+duration)))
	return spans

static func reserved(c: Dictionary,id: String,day: int,minute: int,background: bool=false) -> bool:
	var life: Dictionary=c.get("team_life",Slots.EMPTY)
	if life.has("scrim_slots") and Slots.reserved(c,id,day,minute,background): return true
	var p: Dictionary=life.get("plan",Slots.EMPTY)
	if int(p.get("day",0))!=day or bool(p.get("settled",false)): return false
	if not p.has("by_person"):
		for span in session_spans(c,id,day):
			if background or (minute>=span.x and minute<span.y): return true
		return false
	var indexes: Variant=p["by_person"].get(id,Slots.NONE)
	if indexes.is_empty(): return false
	var sessions: Array=p.get("sessions",Slots.NONE)
	for index in indexes:
		if int(index)<0 or int(index)>=sessions.size(): continue
		var session: Dictionary=sessions[int(index)]
		if bool(session.get("done",false)): continue
		var start:=int(session.get("start",TIME))
		var duration:=int(session.get("duration",100 if session["kind"]=="SCRIM" else 90))
		if background or (minute>=maxi(0,start-60) and minute<mini(1440,start+duration)): return true
	return false

static func boundaries(c: Dictionary,day: int) -> Array:
	var p: Dictionary=c.get("team_life",{}).get("plan",{})
	if int(p.get("day",0))!=day or bool(p.get("settled",false)): return []
	var result: Array=[]
	for session in p.get("sessions",[]):
		var at:=int(session.get("start",TIME))
		if not bool(session.get("done",false)) and not at in result: result.append(at)
	return result

# Calendar queries don't need to allocate and deduplicate every start time.
# Read the live plan each call: an activity may change it during a clock step.
static func next_boundary(c: Dictionary,day: int,minute: int,limit: int) -> int:
	var p: Dictionary=c.get("team_life",{}).get("plan",{})
	if int(p.get("day",0))!=day or bool(p.get("settled",false)): return limit
	var next:=limit
	for session in p.get("sessions",[]):
		if bool(session.get("done",false)): continue
		var at:=int(session.get("start",TIME))
		if at>minute and at<next: next=at
	return next

static func has_boundary(c: Dictionary,day: int,minute: int) -> bool:
	var p: Dictionary=c.get("team_life",{}).get("plan",{})
	if int(p.get("day",0))!=day or bool(p.get("settled",false)): return false
	for session in p.get("sessions",[]):
		if not bool(session.get("done",false)) and int(session.get("start",TIME))==minute: return true
	return false

# An agreed team appointment is not a request to enter the ranked queue.
# Real obligations and recovery still win; queue preference/limits do not
# turn an otherwise free evening into an automatic cancellation.
static func available(c: Dictionary,p: Dictionary,day: int,planning: bool=false,minute: int=TIME) -> bool:
	return _availability_reason(c,p,day,planning,minute).is_empty()

static func _activity_reason(status: String) -> String:
	return {
		"RETIRED":"завершил карьеру", "RECOVERING":"восстанавливается", "SLEEPING":"спит",
		"IN MATCH":"играет матч FACEIT", "TRAINING":"на тренировке", "TEAM PRACTICE":"на командной тренировке",
		"TEAM MATCH DAY":"командный матч", "STREAMING":"ведёт стрим", "DEATHMATCH":"играет DM",
		"AIM DUEL":"играет дуэль AIM", "IN TOURNAMENT":"играет на турнире",
		"PREPARING FOR TOURNAMENT":"готовится к турниру", "INJURED":"травма"
	}.get(status,"занят другой активностью")

static func _availability_reason(c: Dictionary,p: Dictionary,day: int,planning: bool,minute: int) -> String:
	var activity=load("res://scripts/npc_activity.gd")
	if p.is_empty(): return "профиль не найден"
	if p.has("retired_day"): return "завершил карьеру"
	if Injuries.blocked(p,day): return "травма"
	if not activity.work_status(p,day,minute).is_empty(): return "работа или учёба"
	if minute>=activity.LifeTime.PREP_START and (not activity.pending_club_fixture(c,p,day).is_empty() or activity.pending_amateur_maps(c,p,day)>0 or activity.pending_mix_fixture(c,p,day)): return "готовится к командному матчу"
	# Midnight fatigue/queue occupancy cannot decide the evening lineup.
	if planning: return ""
	if activity.personal_day_off(p,day) and activity.category(p) not in activity.PRO_KINDS: return "выходной"
	var block: String=activity.Presence.fixture_block(c,p,day,minute,[])
	if not block.is_empty(): return block
	var status: String=activity.routine_status(c,p,day,minute,false,true,true)
	if status not in ["ONLINE","OFFLINE","ON BREAK"]: return _activity_reason(status)
	return "" if activity.available_fatigue(p,day,minute)<60.0 else "слишком высокая усталость"

# Resolve exactly as Accounts.owner, with a lazy first-slot index for the
# noncanonical IDs that become common after generations replace the seed
# roster. The caller owns a synchronous slice: after a frame handoff it must
# clear this scope. Canonical slots have precedence over legacy duplicates.
static func _planning_owner(c: Dictionary,id: String,scope: Variant=null) -> Dictionary:
	if scope==null or A.owner_id(id)!=id: return A.owner(c,id)
	var players: Array=c.get("faceit_players",[])
	var number:=id.trim_prefix("npc_")
	if id.begins_with("npc_") and number.is_valid_int():
		var slot:=int(number)
		if slot>=900000: slot=1000+slot-900000
		if slot>=0 and slot<players.size() and players[slot]["id"]==id: return players[slot]
	# Only the fallback needs a population scan. Borrow Market's first map
	# when supplied, but keep physical slots to validate the actual live row.
	if not is_same(scope.get("players"),players) or int(scope.get("size",-1))!=players.size():
		scope.clear()
		scope["players"]=players
		scope["size"]=players.size()
	if bool(scope.get("invalid",false)): return A.owner(c,id)
	if not scope.has("slots"):
		var slots: Dictionary={}
		for i in players.size():
			var row: Variant=players[i]
			if not row is Dictionary or not row.get("id") is String:
				scope["invalid"]=true
				return A.owner(c,id)
			if not slots.has(row["id"]): slots[row["id"]]=i
		scope["slots"]=slots
	var at:=int(scope["slots"].get(id,-1))
	if at<0 or at>=players.size(): return A.owner(c,id)
	var live: Dictionary=players[at]
	if live.get("id")!=id: return A.owner(c,id)
	if scope.has("first"):
		var known: Dictionary=scope["first"].get(id,{})
		if not is_same(live,known): return A.owner(c,id)
	return live

static func entry(c: Dictionary,key: String,tier: String,lineup: Array,day: int,minute: int=TIME,owner_scope: Variant=null) -> Dictionary:
	if lineup.size()!=5: return {}
	var ids: Array=[]
	var roles: Dictionary={}
	for snapshot in lineup:
		var id:=str(snapshot["id"])
		if id in ids or bool(snapshot.get("medical_standin",false)): return {}
		ids.append(id)
		roles[id]=str(snapshot.get("role",snapshot.get("preferred_role","ENTRY")))
		if id=="you":
			if Injuries.blocked(c,day): return {}
			continue
		var p:=_planning_owner(c,id,owner_scope)
		if not available(c,p,day,true,minute): return {}
	return {"key":key,"tier":tier,"ids":ids,"roles":roles}

# History query only. Prior sessions do not prevent today's booking.
static func completed_this_week(c: Dictionary,key: String,day: int,kind: String) -> bool:
	for event in summary(c,key).get("history",[]):
		if Dates.week(int(event.get("day",0)))!=Dates.week(day): continue
		if event.get("kind","")==kind: return true
	return false

static func plan(c: Dictionary,day: int,_clocked: bool=false,tree: SceneTree=null) -> void:
	var s:=state(c)
	if int(s["plan"].get("day",0))==day: return
	var p: Dictionary={"day":day,"sessions":[],"by_person":{},"reserved":{},"ends":{},"settled":false,"invites_checked":true}
	s["plan"]=p
	Slots.release_conflicts(c)
	var activity=load("res://scripts/npc_activity.gd")
	var weekday: int=activity.weekday(day)
	# A day may be created by an instant skip before the live clock resumes.
	# Settlement timing differs, but both paths need the same appointments.
	if tree!=null:
		await _plan_pro_day(c,p,day,weekday,tree)
		await AmateurPlan.plan_day(c,p,day,weekday,tree)
	else:
		_plan_pro_day(c,p,day,weekday)
		AmateurPlan.plan_day(c,p,day,weekday)

# Both advance bookings and the daily plan must agree about days off.
static func pro_schedule(c: Dictionary,tag: String,day: int) -> Dictionary:
	var activity=load("res://scripts/npc_activity.gd")
	var fixture:=Slots.official(c,tag,day)
	var bootcamp: bool=posmod(activity.week(day)+posmod(tag.hash(),6),6)==0 and activity.weekday(day) in [0,1,2]
	var target:=0 if fixture or activity.LifePhase.offseason(day) else Slots.target(tag,day,bootcamp)
	return {"fixture":fixture,"bootcamp":bootcamp,"target":target,"rest_day":not fixture and target==0}

# Professional calendar: discrete slots, not a weekly hard cap. Each scrim
# is a real separate map; the later slot is revalidated against overtime.
static func _plan_pro_day(c: Dictionary,p: Dictionary,day: int,weekday: int,tree: SceneTree=null) -> void:
	var activity=load("res://scripts/npc_activity.gd")
	if activity.LifePhase.offseason(day): return
	var market=load("res://scripts/club_market.gd")
	var deal: Dictionary=c.get("pro_career",{}).get("contract",{})
	var buckets: Dictionary={"T1":[],"T2":[],"T3":[]}
	var seen: Dictionary={}
	# One roster/medical-cover context for the entire stable daily selection pass.
	var lineup_context: Dictionary=market.lineup_context(c)
	var players: Array=c.get("faceit_players",[])
	var owner_scope: Dictionary={"players":players,"size":players.size(),"first":lineup_context["first"]}
	var plan_budget:=Time.get_ticks_usec()
	for tag in lineup_context["clubs"]:
		if tree!=null and Time.get_ticks_usec()-plan_budget>=4000:
			await tree.process_frame
			owner_scope.clear()
			plan_budget=Time.get_ticks_usec()
		var club: Dictionary=lineup_context["clubs"][tag]
		var tier: String=["T3","T2","T1"][int(club["tier"])]
		var human:=str(deal.get("tag",""))==str(tag) and int(c.get("pro_career",{}).get("bench_since",0))==0
		var e:=entry(c,str(tag),tier,market.lineup(c,str(tag),human,Callable(),lineup_context,true),day,720,owner_scope)
		if e.is_empty() or e["ids"].any(func(id):return seen.has(id)): continue
		for id in e["ids"]: seen[id]=true
		var schedule:=pro_schedule(c,tag,day)
		e["fixture"]=schedule.fixture
		e["bootcamp"]=schedule.bootcamp
		e["rest_day"]=schedule.rest_day
		e["played"]=0
		e["remaining"]=schedule.target if Slots.participant_reason(c,day,e.ids).is_empty() else 0
		for slot in Slots.on_day(c,day):
			if tag==slot.club or tag==slot.rival:
				e.remaining-=1
				e.played+=1
		# Four maps already cost 80 energy. Avoid another 28 before the block.
		e["full_block"]=maxi(schedule.target,e.played)>=Slots.STARTS.size()
		e["training_start"]=675+15*activity.LifePhase.roll({"id":str(tag)},"club-training-start/%d"%day,5)
		e["training_length"]=30+15*activity.LifePhase.roll({"id":str(tag)},"club-training-length/%d"%day,5)
		e["prefer_demo"]=activity.LifePhase.roll({"id":str(tag)},"club-focus/%d"%day,100)<45
		buckets[tier].append(e)
	for tier in buckets:
		var teams: Array=buckets[tier]
		teams.sort_custom(func(a,b):return str(a["key"])<str(b["key"]))
		for team in teams:
			var fixture:=bool(team["fixture"])
			if fixture or (not team.full_block and not bool(team["rest_day"]) and (weekday in [0,1,3,4] or bool(team["bootcamp"]))):
				var focus: String="OPPONENT" if fixture else ("BOOTCAMP" if bool(team["bootcamp"]) else ("DEMO" if bool(team["prefer_demo"]) else "TACTICS"))
				var duration:=int(team["training_length"])
				if focus=="BOOTCAMP": duration=90
				if not _held(c,p,[team],"TRAIN",team.training_start,duration):
					_book(p,"TRAIN",[team],int(team["training_start"]),duration,focus)
		_plan_scrims(c,p,teams)

static func guest_resting(c: Dictionary,team: Dictionary,day: int) -> bool:
	var person:=A.owner(c,team.trial_id)
	var activity=load("res://scripts/npc_activity.gd")
	return activity.personal_day_off(person,day) or activity.rating_reaction(person,day)=="REST"

static func _plan_scrims(c: Dictionary,p: Dictionary,teams: Array) -> void:
	var opponents: Dictionary={}
	for team in teams: opponents[team.key]=[]
	for slot in Slots.on_day(c,p.day):
		if opponents.has(slot.club): opponents[slot.club].append(slot.rival)
		if opponents.has(slot.rival): opponents[slot.rival].append(slot.club)
	for index in Slots.STARTS.size():
		var at: int=Slots.STARTS[index]
		var left:=Slots.STARTS.size()-index
		var free: Array=[]
		for t in teams:
			if t.remaining<=0 or Slots.conflicts(c,p.day,[t],at,Slots.LENGTH,true): continue
			t.order=Slots.Phase.roll({"id":t.key},"pair/%d/%d"%[p.day,at],1000000)
			free.append(t)
		# Give a team left unmatched in an odd pool priority next round.
		free.sort_custom(func(a,b):
			if a.played!=b.played: return a.played<b.played
			if (a.remaining>=left)!=(b.remaining>=left): return a.remaining>=left
			return a.order<b.order)
		# A lone high-volume club should not lose two windows waiting for
		# the last round. Each willing NPC can add at most one extra map.
		if free.size()%2==1 and (free.size()==1 or free.back().remaining>=left or free.back().played==0):
			var spare: Dictionary={}
			for i in teams.size():
				var t: Dictionary=teams[posmod(p.day+index+i,teams.size())]
				if t.played<=0 or t.played>=Slots.STARTS.size() or t.remaining!=0: continue
				if t.fixture or t.rest_day or "you" in t.ids or Slots.conflicts(c,p.day,[t],at,Slots.LENGTH,true): continue
				if spare.is_empty(): spare=t
				if t.key not in opponents[free.back().key]:
					spare=t
					break
			if not spare.is_empty(): free.append(spare)
		# Keep the priority order for byes, then pair within the even pool.
		var limit:=free.size()-free.size()%2
		for i in range(0,limit,2):
			var home: Dictionary=free[i]
			var seen: Array=opponents[home.key]
			var choice:=i+1
			for j in range(i+1,limit):
				if free[j].key not in seen:
					choice=j
					break
				if seen.back()!=free[j].key: choice=j
			var away: Dictionary=free[choice]
			free[choice]=free[i+1]
			seen.append(away.key)
			opponents[away.key].append(home.key)
			var pair:=[home,away]
			for side in pair.size():
				pair[side].remaining-=1
				pair[side].played+=1
				var visiting:=Tryouts.visiting(c,pair[side],p.day)
				if visiting.has("trial_id") and not guest_resting(c,visiting,p.day) and Slots.participant_reason(c,p.day,[visiting.trial_id]).is_empty():
					pair[side]=visiting
			if _held(c,p,pair,"SCRIM",at,Slots.LENGTH): continue
			_book(p,"SCRIM",pair,at,Slots.LENGTH,"BOOTCAMP" if pair[0].bootcamp and pair[1].bootcamp else "SCRIM")

# A proposed human pairing is an invitation only. A confirmed booking
# takes precedence over routine practice generated at midnight.
static func _held(c: Dictionary,p: Dictionary,teams: Array,kind: String,start: int,length: int) -> bool:
	if kind=="SCRIM":
		for team in teams:
			if not Slots.participant_reason(c,p.day,team.ids).is_empty(): return true
	elif start+length>LifeTime.PREP_START:
		for team in teams:
			for id in team.ids:
				if preload("res://scripts/battle_schedule.gd").maps(c,p.day,id)>0: return true
	if Slots.conflicts(c,p.day,teams,start,length,kind=="SCRIM"): return true
	if kind!="SCRIM" or not teams.any(func(t):return "you" in t.ids): return false
	var ours: int=0 if "you" in teams[0].ids else 1
	var opponent: Dictionary=teams[1-ours]
	if not p.has("invites"): p["invites"]=[]
	p.invites.append({"club":teams[ours].key,"rival":opponent.key,"day":p.day,
		"name":team_snapshot(c,opponent).name,"start":start,
		"teams":[{"key":opponent.key,"tier":opponent.tier,"ids":opponent.ids}],
		"map":Attr.MAPS[posmod(("%s/%d/%d"%[opponent.key,p.day,start]).hash(),Attr.MAPS.size())]})
	return true

static func migrate_invitations(c: Dictionary) -> void:
	var p: Dictionary=c.get("team_life",{}).get("plan",{})
	if p.get("day")!=c.day or p.get("invites_checked",false): return
	for session in p.get("sessions",[]):
		if session.kind!="SCRIM" or session.get("done",false) or session.teams.size()!=2: continue
		if not session.teams.any(func(t):return "you" in t.ids): continue
		_held(c,p,session.teams,"SCRIM",session.get("start",TIME),100)
		session["done"]=true
	p["invites_checked"]=true

static func _book(p: Dictionary,kind: String,teams: Array,start: int,duration: int,focus: String) -> void:
	var index: int=p["sessions"].size()
	for team in teams:
		for id in team["ids"]:
			if not p["by_person"].has(id): p["by_person"][id]=[]
			p["by_person"][id].append(index)
			if id=="you": continue
			p["reserved"][id]=true
			p["ends"][id]=maxi(int(p["ends"].get(id,0)),start+duration)
	p["sessions"].append({"kind":kind,"teams":teams,"start":start,"duration":duration,"focus":focus})

static func _lineup_failure(failure: Dictionary,id: String,p: Dictionary,why: String) -> Array:
	failure["id"]=id
	failure["nick"]=str(p.get("name","")).strip_edges()
	failure["reason"]=why
	return []

static func lineup(c: Dictionary,t: Dictionary,day: int,live: Array,minute: int=TIME,failure: Dictionary={}) -> Array:
	var world=load("res://scripts/faceit_world.gd")
	var activity=load("res://scripts/npc_activity.gd")
	var result: Array=[]
	var key:=str(t["key"])
	var own:=own_key(c)
	for raw in t["ids"]:
		var id:=str(raw)
		var p: Dictionary=c if id=="you" else A.owner(c,id)
		if p.is_empty(): return _lineup_failure(failure,id,p,"профиль не найден")
		# A former player's current activities do not explain a roster change.
		if id!="you" and t["tier"]!="AMATEUR":
			if id==t.get("trial_id"):
				if not Tryouts.valid(c,t,day): return _lineup_failure(failure,id,p,"просмотр больше не действует")
			elif p.get("career_life",{}).get("club","")!=key:
				return _lineup_failure(failure,id,p,"больше не в составе клуба")
		if Injuries.blocked(p,day): return _lineup_failure(failure,id,p,"травма")
		if p.has("retired_day"): return _lineup_failure(failure,id,p,"завершил карьеру")
		var fatigue:=float(Form.ensure(p)["fatigue"]) if id=="you" else float(activity.available_fatigue(p,day,minute))
		if fatigue>=60.0: return _lineup_failure(failure,id,p,"слишком высокая усталость")
		if id=="you":
			if own!=key: return _lineup_failure(failure,id,p,"больше не в команде")
			var status:=LifeTime.status(c,day,minute)
			if not status.is_empty(): return _lineup_failure(failure,id,p,_activity_reason(status))
			if t["tier"]!="AMATEUR" and int(c.get("pro_career",{}).get("bench_since",0))>0: return _lineup_failure(failure,id,p,"в запасе")
			if t["tier"]=="AMATEUR" and not t.has("expected"):
				var issue: String=load("res://scripts/amateur_roster.gd").match_reason(c)
				if not issue.is_empty(): return _lineup_failure(failure,id,p,"неполный состав" if issue=="INCOMPLETE" else "состав команды изменился")
			p=world.player_profile(c)
		else:
			if id in live: return _lineup_failure(failure,id,p,"матч FACEIT")
			if activity.dm_busy(c,id,day,minute): return _lineup_failure(failure,id,p,"играет DM")
			if activity.aim_busy(p,day,minute): return _lineup_failure(failure,id,p,"дуэль AIM")
			var why:=_availability_reason(c,p,day,false,minute)
			if not why.is_empty(): return _lineup_failure(failure,id,p,why)
			var life: Dictionary=p.get("career_life",{})
			if t["tier"]=="AMATEUR":
				if not str(life.get("club","")).is_empty(): return _lineup_failure(failure,id,p,"перешёл в профессиональный клуб")
				if "you" in t["ids"]:
					var amat: Dictionary=c.get("pro_career",{}).get("amateur",{})
					if id not in amat.get("roster",[]) and id not in amat.get("reserves",[]): return _lineup_failure(failure,id,p,"больше не в составе команды")
				elif str(life.get("mix",""))!=key: return _lineup_failure(failure,id,p,"покинул микс")
		var snapshot:=CombatInputSnapshot.profile(p)
		if id=="you":
			snapshot["elo"]=int(A.primary(c,"elo",650))
			snapshot["account_id"]="main"
		snapshot["role"]=t["roles"][id]
		result.append(snapshot)
	return result

# A small identity snapshot keeps old match history readable after a roster changes.
# It is historical evidence only; it never feeds the match engine or career ratings.
static func team_snapshot(c: Dictionary,t: Dictionary) -> Dictionary:
	var key:=str(t.get("key",""))
	var team_name: String=""
	var mixes: Dictionary=c.get("living_world",{}).get("mixes",{})
	var mix: Dictionary=mixes.get(key,{})
	if not str(mix.get("name","")).is_empty(): team_name=str(mix["name"])
	var amateur: Dictionary=c.get("pro_career",{}).get("amateur",{})
	if team_name.is_empty() and key==own_key(c) and not amateur.is_empty() and c.get("pro_career",{}).get("contract",{}).is_empty(): team_name=str(amateur.get("name",""))
	if team_name.is_empty():
		var club: Dictionary=load("res://scripts/pro_career.gd").team(key)
		team_name=str(club.get("name",key))
	var members: Array=[]
	for raw_id in t.get("ids",[]):
		var id:=str(raw_id)
		var person: Dictionary=c if id=="you" else A.owner(c,id)
		if person.is_empty(): continue
		members.append({"id":id,"name":str(person.get("player_name",person.get("name",id))),"role":str(t.get("roles",{}).get(id,person.get("preferred_role","")))})
	return {"key":key,"name":team_name,"tier":str(t.get("tier","")),"members":members}

static func _scrim_board(result: Dictionary,side: int) -> Array:
	var board: Array=[]
	for raw in result.get("scoreboard",[]):
		if not raw is Dictionary or int(raw.get("team",-1))!=side: continue
		var row: Dictionary={}
		for field in ["id","name","role","rating","kills","deaths","assists","damage","headshots","rounds"]:
			if raw.has(field): row[field]=raw[field]
		board.append(row)
	board.sort_custom(func(a,b):return float(a.get("rating",0.0))>float(b.get("rating",0.0)))
	return board

static func remember(c: Dictionary,t: Dictionary,day: int,kind: String,detail: String,report: Dictionary={}) -> void:
	var teams: Dictionary=state(c)["teams"]
	var key:=str(t["key"])
	var log: Dictionary=teams.get(key,{"training":0,"scrims":0,"missed":0,"history":[]})
	var counter: String="cup_maps" if kind=="CUP" else "training" if kind=="TRAIN" else "scrims" if kind=="SCRIM" else "missed"
	log[counter]=int(log.get(counter,0))+1
	var snapshot: Dictionary=report.get("own_team",{})
	if snapshot.is_empty(): snapshot=team_snapshot(c,t)
	var event: Dictionary={"day":day,"kind":kind,"detail":detail,"team":snapshot}
	if not report.is_empty(): event["report"]=report
	var previous_history_size:=int(log["history"].size())
	log["history"].push_front(event)
	# Keep the complete team chronicle. The UI paginates it instead of deleting
	# older matches and practices after an arbitrary number of events.
	if not log.has("history_full_since"):
		log["history_full_since"]=day
		if previous_history_size>=20: log["history_may_be_truncated_before"]=day
	teams[key]=log
	if t.get("tier","")=="AMATEUR":
		AmateurPlan.record(c,t,kind,day,str(report.get("map","")),bool(report.get("won",false)))

# Store a compact, side-correct report for both teams. Scrims remain separate
# from ranked Elo and official HLTV statistics.
static func _scrim_round_log(result: Dictionary,side: int) -> Array:
	var history: Array=[]
	for raw in result.get("rounds",[]):
		if not raw is Dictionary: continue
		var alive: Array=raw.get("alive_counts",[])
		var winner:=str(raw.get("winner",""))
		var own_won: bool=(winner=="YOU") if side==0 else (winner=="OPPONENT")
		var own_alive:=int(alive[side]) if alive.size()>side else -1
		var enemy_alive:=int(alive[1-side]) if alive.size()>1-side else -1
		var raw_side:=str(raw.get("side",""))
		var own_side:=raw_side
		if side==1:
			if raw_side=="CT": own_side="T"
			elif raw_side=="T": own_side="CT"
		history.append({
			"number":int(raw.get("number",history.size()+1)),
			"won":own_won,
			"own_score":int(raw.get("our_score",0) if side==0 else raw.get("enemy_score",0)),
			"enemy_score":int(raw.get("enemy_score",0) if side==0 else raw.get("our_score",0)),
			"own_kills":int(raw.get("our_kills",0) if side==0 else raw.get("enemy_kills",0)),
			"enemy_kills":int(raw.get("enemy_kills",0) if side==0 else raw.get("our_kills",0)),
			"own_alive":own_alive,
			"enemy_alive":enemy_alive,
			"side":own_side,
			"site":str(raw.get("site","")),
			"reason":str(raw.get("reason","")),
			"note":str(raw.get("note",""))
		})
	return history

static func scrim_report(result: Dictionary,side: int,opponent: String,own_team: Dictionary={},opponent_team: Dictionary={},round_count: int=0) -> Dictionary:
	return {
		"map":str(result.get("map","")),
		"opponent":opponent,
		"opponent_key":opponent,
		"start_minute":int(result.get("start_minute",-1)),
		"won":bool(result.get("won",false))==(side==0),
		"own":int(result.get("our_score",0) if side==0 else result.get("enemy_score",0)),
		"enemy":int(result.get("enemy_score",0) if side==0 else result.get("our_score",0)),
		"rounds":round_count,
		"round_log":_scrim_round_log(result,side),
		"board":_scrim_board(result,side),
		"opponent_board":_scrim_board(result,1-side),
		"own_team":own_team.duplicate(true),
		"opponent_team":opponent_team.duplicate(true)
	}

# Result settlement is separate from reserving the participants. Store only
# actual match evidence required by training, chemistry and the scrim report.
# The personal part of a team session has no cross-person writes. Keep
# exactly the existing progression, fatigue, RNG and history operations.
static func _train_member_core(person: Dictionary,role: String,day: int,duration: int,focus: String,human: bool,efficiency: float=1.0) -> void:
	for n in range(maxi(1,floori(float(duration)/30.0))):
		var credit:=Attr.train_team_focus(person,role,focus,day,efficiency)
		if credit>0.0: Roles.train(Roles.player_data(person) if human else person,role,0.9*Attr.practice_quality(person)*credit/float(Attr.SOURCE_UNITS["ROLE"]))
	Form.update(person,"TRAIN",day,1.0,false,24,not human,480,duration)
	Adaptive.practice(person,day,duration)

# Prepare only one complete, independent NPC lineup. Keep the reservation
# and pending session in place until the coordinator receives every result.
# The native growth path stays on its established coordinator; this new
# GDScript path remains opt-in until exact settlement parity is measured.
static func _prepare_training_batch(c: Dictionary,t: Dictionary,day: int,duration: int,focus: String,tree: SceneTree) -> Dictionary:
	if tree==null or OS.get_thread_caller_id()!=OS.get_main_thread_id(): return {}
	if OS.get_environment("NR_ENABLE_PARALLEL_TEAM_TRAINING")!="1" or not c.has(Checkpoint.CALENDAR_KEY): return {}
	if Attr.native_growth_enabled or Scheduler.capacity()<2: return {}
	var ids: Variant=t.get("ids")
	var roles: Variant=t.get("roles")
	if not ids is Array or ids.size()!=5 or not roles is Dictionary: return {}
	var seen: Dictionary={}
	var jobs: Array=[]
	for raw_id in ids:
		if not raw_id is String: return {}
		var id: String=raw_id
		if not id.begins_with("npc_") or id.begins_with("npc_alt_") or A.owner_id(id)!=id or seen.has(id): return {}
		if not roles.has(id): return {}
		var role:=str(roles[id])
		if not role in Roles.ROLES: return {}
		var person:=A.owner(c,id)
		if person.is_empty() or str(person.get("id",""))!=id: return {}
		seen[id]=true
		jobs.append({"id":id,"role":role,"person":person})
	# No await between roster validation and freezing every input.
	for i in range(jobs.size()):
		var job: Dictionary=jobs[i]
		var person: Dictionary=job["person"]
		job["before"]=HistorySnapshot.profile(person)
		job.erase("person")
	var results: Array=[]
	results.resize(jobs.size())
	var lock:=Mutex.new()
	var execute:=func(i: int):
		var item: Dictionary=jobs[i]
		var before: Dictionary=item["before"]
		var owned:=TrainingDelta.working_copy(before)
		_train_member_core(owned,str(item["role"]),day,duration,focus,false)
		var delta:=TrainingDelta.build(before,owned)
		lock.lock()
		results[i]=delta
		lock.unlock()
	await Scheduler.run_cooperative(execute,jobs.size(),Scheduler.capacity(),tree,Scheduler.WORLD,"Independent team training")
	var prepared: Dictionary={}
	for i in range(jobs.size()):
		if not results[i] is Array: continue
		var item: Dictionary=jobs[i]
		prepared[item["id"]]={"before":item["before"],"delta":results[i],"role":item["role"],"day":day,"duration":duration,"focus":focus}
	return prepared

static func _settle_training(c: Dictionary,t: Dictionary,day: int,duration: int=90,focus: String="TRAIN",prepared: Dictionary={}) -> void:
	var activity=load("res://scripts/npc_activity.gd")
	var professional: bool = str(t.get("tier","")) in activity.PRO_KINDS
	var focus_key: String=""
	match focus:
		"DEMO": focus_key="pro_demo"
		"TACTICS": focus_key="pro_tactics"
		"OPPONENT": focus_key="pro_opponent"
		"BOOTCAMP": focus_key="pro_bootcamp"
	for id in t["ids"]:
		var person: Dictionary=c if id=="you" else A.owner(c,str(id))
		if person.is_empty(): continue
		var role:=str(t["roles"][id])
		var patch: Dictionary=prepared.get(str(id),{})
		if id!="you" and not patch.is_empty() and patch.get("role")==role and patch.get("day")==day and patch.get("duration")==duration and patch.get("focus")==focus and person==patch.get("before"):
			TrainingDelta.commit(person,patch["delta"])
		else:
			# A changed profile or failed worker is always recomputed with
			# the real engine; no progress is discarded or credited twice.
			_train_member_core(person,role,day,duration,focus,id=="you",AmateurPlan.efficiency(t.ids.size()) if not professional else 1.0)
		if professional:
			activity.record_calendar(person,day,"pro_team_sessions")
			activity.record_calendar(person,day,"pro_team_minutes",duration)
			if not focus_key.is_empty(): activity.record_calendar(person,day,focus_key)
	Chemistry.record_practice(c,t["ids"],day,duration)
	var details:="%s · %d min"%[focus,duration]
	if not professional:
		details="Тренировка · %d мин · %d/5 · %d%%"%[duration,t.ids.size(),roundi(100*AmateurPlan.efficiency(t.ids.size()))]
		if not str(t.get("fallback_reason","")).is_empty(): details+=" · "+str(t.fallback_reason)
		if not t.get("absent",{}).is_empty(): details+=" · "+AmateurPlan.reason(c,t)
	remember(c,t,day,"TRAIN",details)
	AccountSuspicion.team_conversation(c,t["ids"],"practice:%s:%d"%[str(t["key"]),day],day)

static func _settle_scrim(c: Dictionary,teams: Array,result: Dictionary,round_count: int,day: int) -> void:
	var activity=load("res://scripts/npc_activity.gd")
	var professional:=teams.size()==2
	for team in teams:
		if not team is Dictionary or not (str(team.get("tier","")) in activity.PRO_KINDS):
			professional=false
			break
	var map_name:=str(result["map"])
	for row in result["scoreboard"]:
		var id:=str(row["id"])
		var person: Dictionary=c if id=="you" else A.owner(c,id)
		if person.is_empty(): continue
		var won: bool=bool(result["won"])==(int(row["team"])==0)
		var team: Dictionary=teams[int(row["team"])]
		var source:="TRIAL" if professional and team.get("trial_id")==id else "SCRIM"
		var tier:=str(team["tier"])
		if tier=="AMATEUR" and teams[1-int(row["team"])].tier=="T3": tier="T3"
		Attr.ProGame.record(Attr.ensure(person,"you" if id=="you" else ""),tier,round_count,source)
		if id=="you": Form.ControllerRules.record_match(c,day,float(row.rating),won)
		Attr.practice(person,map_name,str(row["role"]),float(row["rating"]),id!="you","TEAM",round_count,day)
		Roles.experience(Roles.player_data(c) if id=="you" else person,str(row["role"]),0.35)
		Form.update(person,"MATCH",day,float(row["rating"]),won,round_count,id!="you")
		if professional: activity.record_calendar(person,day,"pro_scrims")
	Chemistry.record(c,result,day)
	for side in teams.size(): Tryouts.record(c,teams[side],side,result,day)
	var first_snapshot:=team_snapshot(c,teams[0])
	var second_snapshot:=team_snapshot(c,teams[1])
	remember(c,teams[0],day,"SCRIM","%s · %d:%d"%[map_name,result["our_score"],result["enemy_score"]],scrim_report(result,0,str(teams[1]["key"]),first_snapshot,second_snapshot,round_count))
	remember(c,teams[1],day,"SCRIM","%s · %d:%d"%[map_name,result["enemy_score"],result["our_score"]],scrim_report(result,1,str(teams[0]["key"]),second_snapshot,first_snapshot,round_count))
	for t in teams:
		AccountSuspicion.team_conversation(c,t["ids"],"scrim:%s:%d"%[str(t["key"]),day],day)

static func _compact_scrim(result: Dictionary) -> Dictionary:
	var compact: Dictionary={}
	compact["rounds"]=[]
	for r in result.get("rounds",[]):
		var summary_row: Dictionary={}
		for field in ["number","winner","our_score","enemy_score","our_kills","enemy_kills","alive_counts","side","site","reason"]:
			if r.has(field): summary_row[field]=r[field]
		compact.rounds.append(summary_row)
	for key in ["start_minute","map","scoreboard","won","our_score","enemy_score","chemistry_evidence","incidents","round_balance_model","chemistry_recorded"]:
		if result.has(key): compact[key]=result[key]
	compact["lobby"]={"chemistry":result.get("lobby",{}).get("chemistry",{})}
	return compact.duplicate(true)

static func next_finish(c: Dictionary,at: int) -> int:
	var next:=LifeTime.NONE
	for job in c.get("team_life",{}).get("pending_sessions",[]):
		if not job is Dictionary: continue
		var end:=int(job.get("end",LifeTime.NONE))
		if end>at and (next==LifeTime.NONE or end<next): next=end
	return next

static func finish_due(c: Dictionary,at: int,tree: SceneTree=null) -> void:
	var pending: Array=c.get("team_life",{}).get("pending_sessions",[])
	if pending.is_empty(): return
	# Settlement is ordered even when detached training is computed in the pool.
	# Keep unfinished jobs across save/load and midnight; remove each only once.
	pending.sort_custom(func(a,b):return int(a.get("end",LifeTime.NONE))<int(b.get("end",LifeTime.NONE)))
	while not pending.is_empty():
		var job: Dictionary=pending[0]
		if int(job.get("end",LifeTime.NONE))>at: break
		var day:=int(job["day"])
		var teams: Array=job["teams"]
		var prepared: Dictionary={}
		if tree!=null and str(job["kind"])=="TRAIN" and teams.size()==1:
			prepared=await _prepare_training_batch(c,teams[0],day,int(job.get("duration",90)),str(job.get("focus","TRAIN")),tree)
		for team in teams:
			for id in team["ids"]: c["team_life"].get("pending_people",{}).erase(str(id))
		if str(job["kind"])=="TRAIN":
			for t in teams: _settle_training(c,t,day,int(job.get("duration",90)),str(job.get("focus","TRAIN")),prepared)
		elif str(job["kind"])=="SCRIM":
			_settle_scrim(c,teams,job["result"],int(job["round_count"]),day)
		pending.pop_front()

# Fixed, disjoint physical rosters are the only safe scrim batching unit.
# Alias slots, a human, malformed plans and immediate settlement are barriers.
static func _parallel_scrim_ids(session: Dictionary) -> Array:
	if session.get("kind")!="SCRIM": return []
	var teams: Variant=session.get("teams")
	if not teams is Array or teams.size()!=2: return []
	var ids: Array=[]
	var keys: Dictionary={}
	for team in teams:
		if not team is Dictionary or team.has("trial_id") or not team.get("ids") is Array or team["ids"].size()!=5: return []
		var key: String=str(team.get("key",""))
		if key.is_empty() or keys.has(key): return []
		keys[key]=true
		for id in team["ids"]:
			if not id is String or not id.begins_with("npc_") or id.begins_with("npc_alt_") or id in ids: return []
			ids.append(id)
	return ids

static func _publish_scrim(c: Dictionary,p: Dictionary,pending: Array,teams: Array,result: Dictionary,day: int,minute: int,defer_settlement: bool) -> int:
	var activity=load("res://scripts/npc_activity.gd")
	var duration: int=activity.LifeTime.map_minutes(result["rounds"].size())
	result["start_minute"]=minute
	activity.reserve_roster(c,result["scoreboard"],day,minute,duration,"TEAM PRACTICE")
	for row in result["scoreboard"]:
		p["ends"][str(row["id"])]=minute+duration
	var round_count: int=result["rounds"].size()
	if defer_settlement:
		for row in result["scoreboard"]: state(c)["pending_people"][str(row["id"])]=LifeTime.stamp(day,minute+duration)
		pending.append({"kind":"SCRIM","day":day,"end":LifeTime.stamp(day,minute+duration),"teams":teams.duplicate(true),"round_count":round_count,"result":_compact_scrim(result)})
	else: _settle_scrim(c,teams,result,round_count,day)
	return duration

static func _flush_scrims(c: Dictionary,p: Dictionary,pending: Array,queued: Array,day: int,minute: int,tree: SceneTree=null) -> void:
	if queued.is_empty(): return
	var engines: Array=[]
	for entry in queued: engines.append(entry["engine"])
	var compute: Script=load("res://scripts/match_compute_group.gd")
	if tree!=null: await compute.finish_group_cooperative(engines,tree)
	else: compute.finish_group(engines)
	# Settlement and chronological reservations stay on the coordinator.
	for entry in queued:
		_publish_scrim(c,p,pending,entry["teams"],entry["engine"].result,day,minute,true)
	queued.clear()

# Readiness checks only project recovery. Commit it once both fives are
# confirmed, before the match takes its snapshots. Never change a UI probe.
static func recover_lineups(c: Dictionary,lineups: Array,day: int,minute: int) -> void:
	var activity=load("res://scripts/npc_activity.gd")
	for members in lineups:
		for snapshot in members:
			var id:=str(snapshot["id"])
			if id=="you": continue
			var person:=A.owner(c,id)
			activity.recover_break(person,day,minute)
			snapshot["condition"]=CombatInputSnapshot.field("condition",Form.ensure(person))

# A scheduled five can go stale between the daily draw and check-in.
# Cover one missing professional with a free, contracted reserve only.
# Keep the other four roles, future plans and signed invitations intact.
static func _cover(c: Dictionary,t: Dictionary,missing: String,day: int,minute: int,duration: int,live: Array,slot: Dictionary={},planning: bool=false) -> Dictionary:
	if t.tier not in ["T1","T2","T3"] or t.ids.size()!=5 or missing=="you" or missing not in t.ids: return {}
	if t.has("trial_id") and slot.is_empty(): return {}
	var role:=str(t.roles.get(missing,""))
	if role not in Roles.ROLES: return {}
	var club: Dictionary=c.get("club_market",{}).get("clubs",{}).get(t.key,{})
	var transfers=load("res://scripts/club_market/transfers.gd")
	var candidates: Array=[]
	for contract in club.get("roster",[]):
		var id:=str(contract.id)
		if id=="you" or id in t.ids or A.owner_id(id)!=id or id in live: continue
		if not slot.is_empty() and slot.teams.any(func(other):return other.key!=t.key and id in other.ids): continue
		var person:=A.owner(c,id)
		if person.get("career_life",{}).get("club")!=t.key: continue
		if not transfers.pro_age_eligible(person,day) or transfers._ac_excluded(person) or not transfers.LinkConnections.npc_pro_linkable(person): continue
		if not Slots.participant_reason(c,day,[id]).is_empty(): continue
		if session_spans(c,id,day,not slot.is_empty(),slot).any(func(span):return span.x<minute+duration and span.y>minute): continue
		var at:=LifeTime.stamp(day,minute)
		if LifeTime.entries(person).any(func(row):return row is Dictionary and row.get("start",at+duration)<at+duration and row.get("end",at)>at): continue
		var activity=load("res://scripts/npc_activity.gd")
		if activity.cup_overlaps(person,day,minute,duration): continue
		if not slot.is_empty() and activity.Fixtures._pending_blocks(c,person,day,true).any(func(block):return block.span.x<minute+duration and block.span.y>minute): continue
		var work:=false
		for clock in range(minute,minute+duration,15):
			if not activity.work_status(person,day,clock).is_empty():
				work=true
				break
		if work: continue
		if planning:
			if not available(c,person,day,true,minute): continue
		else:
			var probe:={"key":t.key,"tier":t.tier,"ids":[id],"roles":{id:role}}
			if lineup(c,probe,day,live,minute).size()!=1: continue
		var candidate:={"person":person,"contract":contract.role,"form":contract.get("form",1.0)}
		if missing==t.get("trial_id") and id==t.get("backup_id"):
			candidates=[candidate]
			break
		candidates.append(candidate)
	var picks: Array=transfers.ClubRoles.select_cover(candidates,[role])
	if picks.is_empty(): return {}
	var replacement:=str(picks[0].person.id)
	var updated:=t.duplicate(true)
	if missing==updated.get("trial_id"):
		for field in ["trial_id","issued","backup_id","fallback"]: updated.erase(field)
	elif replacement==updated.get("backup_id"):
		updated.erase("backup_id")
	updated.ids[updated.ids.find(missing)]=replacement
	updated.roles.erase(missing)
	updated.roles[replacement]=role
	return updated

static func _absence(c: Dictionary,t: Dictionary,issue: Dictionary,day: int,minute: int) -> String:
	var id:=str(issue.get("id",""))
	var name:=str(issue.get("nick","")).strip_edges()
	if id=="you": name=str(c.get("player_name","Ты"))
	var label:=str(t.key)
	if not name.is_empty(): label+=" · "+name
	if id in t.get("roles",{}): label+=" ("+str(t.roles[id])+")"
	var reason:=str(issue.get("reason","состав %d из 5"%t.ids.size()))
	if id!="":
		var person: Dictionary=c if id=="you" else A.owner(c,id)
		var now:=LifeTime.stamp(day,minute)
		for span in LifeTime.entries(person):
			if not span is Dictionary or span.get("start",now+1)>now or span.get("end",now)<=now: continue
			var end:=int(span.end)-LifeTime.stamp(day,0)
			if end<1440: reason+=" · занят до %02d:%02d"%[end/60,end%60]
			break
	return label+" — "+reason

static func advance(c: Dictionary,day: int,allow_human: bool,tree: SceneTree=null,defer_settlement: bool=false,minute: int=TIME) -> Dictionary:
	var p: Dictionary=state(c)["plan"]
	if int(p.get("day",0))!=day or bool(p.get("settled",false)): return {}
	# Older saved plans predate the per-person end times. Only actual
	# reservations below populate them, without replaying settled sessions.
	if not p.has("ends"): p["ends"]={}
	var world=load("res://scripts/faceit_world.gd")
	var activity=load("res://scripts/npc_activity.gd")
	var live: Array=world.live_ids(c)
	var human_result: Dictionary={}
	var pending: Array=state(c)["pending_sessions"]
	# Parallel only for deferred, disjoint physical rosters. Immediate or
	# human-dependent settlements remain barriers. Headless callers retain
	# their legacy default unless explicitly opting into the parallel path.
	var scrim_mode:=OS.get_environment("NR_ENABLE_PARALLEL_SCRIMS")
	var parallel:=defer_settlement and (scrim_mode=="1" or (tree!=null and scrim_mode!="0")) and OS.get_thread_caller_id()==OS.get_main_thread_id()
	var queued: Array=[]
	var reserved_ids: Dictionary={}
	var scheduled: Array=p["sessions"].duplicate()
	var cursor:=0
	while cursor<scheduled.size():
		var session: Dictionary=scheduled[cursor]
		cursor+=1
		if bool(session.get("done",false)) or int(session.get("start",TIME))!=minute: continue
		if session.kind=="SCRIM" and not Slots.day_reason(c,day,session.teams).is_empty():
			session["done"]=true
			session["cancelled"]=true
			continue
		var candidate:=_parallel_scrim_ids(session) if parallel else []
		# Never batch malformed owner references or repeated team identities.
		for id in candidate:
			if A.owner(c,id).get("id")!=id:
				candidate=[]
				break
		var overlap:=false
		for id in candidate:
			if reserved_ids.has(id):
				overlap=true
				break
		if not candidate.is_empty():
			for t in session["teams"]:
				if reserved_ids.has("team:"+str(t["key"])): overlap=true
		# Flush before anything that might depend on previous occupancy.
		if candidate.is_empty() or overlap or queued.size()>=12:
			await _flush_scrims(c,p,pending,queued,day,minute,tree)
			reserved_ids.clear()
		session["done"]=true
		# Do not expose a half-published batch to UI/save callbacks.
		if tree!=null and queued.is_empty(): await tree.process_frame
		var teams: Array=session["teams"]
		if session.get("flexible",false):
			await _flush_scrims(c,p,pending,queued,day,minute,tree)
			reserved_ids.clear()
			candidate=[]
			for original in teams:
				for id in original.ids: p["reserved"].erase(id)
			var count: int=p.sessions.size()
			teams=AmateurPlan.resolve(c,p,session,day,minute,live,allow_human)
			# An incomplete squad can still train while its opponent plays
			# a substitute team. Process that booking at this same boundary.
			for i in range(count,p.sessions.size()):
				if p.sessions[i].start==minute: scheduled.append(p.sessions[i])
			if teams.is_empty(): continue
			session["teams"]=teams
		if session.kind=="SCRIM" and session.get("flexible",false) and not Slots.day_reason(c,day,teams).is_empty(): continue
		var lineups: Array=[]
		var issues:=PackedStringArray()
		var human:=false
		for t in teams:
			var includes: bool="you" in t["ids"]
			human=human or includes
			var reduced: bool=session.get("flexible",false) and session.kind=="TRAIN"
			var failure: Dictionary={}
			var members:=lineup(c,t,day,live,minute,failure) if not includes or allow_human else []
			if includes and not allow_human:
				failure={"id":"you","reason":"не смог присоединиться к занятию"}
			if reduced and members.size()>=3:
				lineups.append(members)
				continue
			if members.size()!=5 and t.has("fallback") and (not includes or allow_human):
				t=t.fallback
				teams[lineups.size()]=t
				failure={}
				members=lineup(c,t,day,live,minute,failure)
				if session.kind=="SCRIM":
					var conflict:=Slots.day_reason(c,day,[t])
					if not conflict.is_empty(): issues.append(str(t.key)+" — "+conflict)
			if members.size()!=5 and failure.has("id") and t.tier!="AMATEUR":
				# A substitute was not part of the disjoint batch proof.
				await _flush_scrims(c,p,pending,queued,day,minute,tree)
				reserved_ids.clear()
				candidate=[]
				var cover:=_cover(c,t,str(failure.id),day,minute,int(session.get("duration",Slots.LENGTH)),live)
				if not cover.is_empty():
					var checked:=lineup(c,cover,day,live,minute)
					if checked.size()==5:
						teams[lineups.size()]=cover
						members=checked
			if members.size()!=5: issues.append(_absence(c,t,failure,day,minute))
			lineups.append(members)
		# A malformed roster or alias must not occupy two seats. Check actual
		# physical owners, not just the planned account strings.
		var physical: Dictionary={}
		for members in lineups:
			for member in members:
				var owner_id:=A.owner_id(str(member.get("id","")))
				if owner_id.is_empty() or physical.has(owner_id): issues.append("Не удалось подтвердить уникальность состава")
				physical[owner_id]=true
		if not issues.is_empty():
			await _flush_scrims(c,p,pending,queued,day,minute,tree)
			reserved_ids.clear()
			var title:="Прак" if session.kind=="SCRIM" else "Тренировка"
			var detail:="%s %02d:%02d · %s"%[title,minute/60,minute%60," · ".join(issues)]
			for t in teams:
				remember(c,t,day,"MISSED",detail)
				for id in t["ids"]: p["reserved"].erase(id)
			continue
		recover_lineups(c,lineups,day,minute)
		if session["kind"]=="TRAIN":
			var length:=int(session.get("duration",90))
			var focus:=str(session.get("focus","TRAIN"))
			for t in teams:
				for id in t["ids"]:
					var person: Dictionary=c if id=="you" else A.owner(c,str(id))
					if id=="you": LifeTime.reserve(c,day,minute,length,"TEAM PRACTICE")
					else: activity.reserve_activity(person,day,minute,length,"TEAM PRACTICE")
					p["ends"][id]=minute+length
			if defer_settlement:
				for t in teams:
					for id in t["ids"]: state(c)["pending_people"][str(id)]=LifeTime.stamp(day,minute+length)
				pending.append({"kind":"TRAIN","day":day,"end":LifeTime.stamp(day,minute+length),"teams":teams.duplicate(true),"duration":length,"focus":focus})
			else:
				for t in teams: _settle_training(c,t,day,length,focus)
			if human: human_result={"kind":"TRAIN","minutes":length}
		else:
			var ours: Array=lineups[0]
			var theirs: Array=lineups[1]
			# The real match engine expects the human on side zero.
			if "you" in teams[1]["ids"]:
				var swap:=ours; ours=theirs; theirs=swap
				teams=[teams[1],teams[0]]
			var seed:=posmod((str(teams[0]["key"])+"/"+str(teams[1]["key"])+"/"+str(day)+"/"+str(minute)).hash(),2147483647)
			var map_name: String=Attr.MAPS[posmod(seed,Attr.MAPS.size())]
			var lobby: Dictionary={"ours":ours,"theirs":theirs,"our_avg":load("res://scripts/amateur_circuit.gd").average(ours),"enemy_avg":load("res://scripts/amateur_circuit.gd").average(theirs),"chemistry_official":true}
			if teams[0]["tier"]!="AMATEUR": lobby["pro_tier"]=teams[0]["tier"]
			load("res://scripts/club_market.gd").prepare_lobby(lobby,map_name)
			Chemistry.freeze(c,lobby,day)
			AmateurPlan.tactics(c,lobby,teams,map_name)
			var simulator=load("res://scripts/match_simulator.gd").new()
			var actual_ids: Array=(ours+theirs).map(func(member): return str(member.get("id",""))) if not candidate.is_empty() else []
			if not candidate.is_empty() and not human and actual_ids==candidate:
				# Initialization (including any lazy role caches) remains serial.
				# Each initialized engine owns its detached match inputs and RNG.
				simulator.start_match({},map_name,seed,lobby)
				queued.append({"engine":simulator,"teams":teams})
				for id in candidate: reserved_ids[id]=true
				for t in teams: reserved_ids["team:"+str(t["key"])]=true
			else:
				await _flush_scrims(c,p,pending,queued,day,minute,tree)
				reserved_ids.clear()
				var result: Dictionary
				if tree!=null:
					simulator.start_match(c if human else {},map_name,seed,lobby)
					var compute: Script=load("res://scripts/match_compute_group.gd")
					await compute.finish_one_cooperative(simulator,tree,0 if human else 1)
					result=simulator.result
				else:
					result=simulator.simulate_match(c if human else {},map_name,seed,lobby)
				var duration:=_publish_scrim(c,p,pending,teams,result,day,minute,defer_settlement)
				if human: human_result={"kind":"SCRIM","minutes":duration,"map":map_name,"score":"%d:%d"%[result["our_score"],result["enemy_score"]]}
	await _flush_scrims(c,p,pending,queued,day,minute,tree)
	p["settled"]=p["sessions"].all(func(session):return bool(session.get("done",false)))
	return human_result
