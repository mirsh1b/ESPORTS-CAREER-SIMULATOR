extends "res://scripts/npc_activity/common.gd"

# The complete event is reserved, including group-stage off-days and
# the final day. Archives also cover queries during clock catch-up.
static func tournament(c: Dictionary, p: Dictionary, day: int) -> String:
	var club := str(p.get("career_life",{}).get("club",""))
	if club.is_empty():
		return ""
	var cups: Dictionary = c.get("tournaments",{})
	# Do not allocate a merged archive for every player; filter by date first.
	var planned_format := CupSchedule.enabled(cups) and day>=int(cups["pro_calendar"]["first_anchor"])-1
	for events in [cups.get("events",[]),cups.get("archive",[])]:
		for event in events:
			if not event is Dictionary: continue
			if CupSchedule.is_playoff(event):
				if CupSchedule.maps_on(event,club,day)>0: return str(event["name"])
				continue
			var stage := day-int(event.get("start",-100))
			if stage>=0 and stage<CUP_DAYS and club in event.get("teams",[]):
				return str(event.get("name","Club tournament"))
	if planned_format: return ""
	var upcoming := int(cups.get("next_start",-1))
	if upcoming>0: upcoming=cup_start_on_or_after(upcoming)
	if upcoming>0 and day>=upcoming:
		var cycle:=0
		while day>=upcoming+CUP_INTERVAL:
			upcoming=cup_start_on_or_after(upcoming+CUP_INTERVAL)
			cycle+=1
		var stage:=day-upcoming
		if stage>=0 and stage<CUP_DAYS:
			_load_clubs()
			var tier := Data.current_tier(c,club,str(tiers.get(club,"")))
			if club in entrants(_division(c,tier),int(cups.get("edition",0))+1+cycle):
				return str(CUP_NAMES.get(tier,"Club tournament"))
	return ""

static func club_day(c: Dictionary, p: Dictionary, day: int) -> bool:
	return not tournament(c,p,day).is_empty()

static func amateur_day(p: Dictionary, day: int) -> bool:
	return weekend(day) and not str(p.get("career_life",{}).get("mix","")).is_empty() and str(p.get("career_life",{}).get("club","")).is_empty()

# Every division uses the same deterministic rotating schedule, whether or
# not the human has a contract. Wednesday is the midweek round; weekends
# have two rounds. Existing cup days remain protected from double-booking.
static func cup_start_on_or_after(day: int) -> int:
	# Only the weekday and fixed calendar breaks determine this conversion.
	# Do not memoize tournament entries, standings, bookings, or matchdays.
	var cache: Variant=_memo_cache("cup_start")
	if not cache is Dictionary: return LifePhase.cup_start(day)
	if cache.has(day): return int(cache[day])
	var start:=LifePhase.cup_start(day)
	if cache.size()>=64: cache.clear()
	cache[day]=start
	return start

static func regular_matchday(c: Dictionary,day: int) -> bool:
	if CupSchedule.Circuit.dedicated(c.get("tournaments",{}),day): return not CupSchedule.Circuit.fixtures(c.tournaments,day).is_empty()
	if weekday(day) not in [2,5,6] or LifePhase.offseason(day): return false
	var cups: Dictionary=c.get("tournaments",{})
	if CupSchedule.enabled(cups) and day>=int(cups["pro_calendar"]["first_anchor"])-1:
		for tier: String in CupSchedule.TIERS:
			if CupSchedule.regular_allowed(cups,tier,day): return true
		return false
	for e in cups.get("events",[]):
		if CupSchedule.is_playoff(e): continue
		var stage := day-int(e.get("start",day+1))
		if stage>=0 and stage<CUP_DAYS: return false
	for e in cups.get("archive",[]):
		if CupSchedule.is_playoff(e): continue
		var stage := day-int(e.get("start",day+1))
		if stage>=0 and stage<CUP_DAYS: return false
	# Dictionary.get evaluates a fallback eagerly, even for known schedules.
	var next := int(cups["next_start"]) if cups.has("next_start") else cup_start_on_or_after(int(c.get("day",1))+2)
	next=cup_start_on_or_after(next)
	while day>=next+CUP_INTERVAL: next=cup_start_on_or_after(next+CUP_INTERVAL)
	return day<next or day-next>=CUP_DAYS

# Static tables are seed data only. Another save may have promoted a
# different eight clubs, including in the same simulated week.
static func _division(c: Dictionary,tier: String) -> Array:
	return Data.division_slots(c,tier,division_tags.get(tier,[]))

# Circle rotation: each club has exactly one symmetric opponent per round;
# an odd division has a rotating bye instead of a duplicated participant.
static func regular_opponent(tag: String,day: int,c: Dictionary={}) -> String:
	_load_clubs()
	var pool := _division(c,Data.current_tier(c,tag,str(tiers.get(tag,""))))
	var index := pool.find(tag)
	if index<0 or pool.size()<2: return ""
	var size := pool.size()+posmod(pool.size(),2)
	var rotation := week(day)*3+([2,5,6].find(weekday(day)))
	var slot := 0 if index==0 else 1+posmod(index-1-rotation,size-1)
	var other_slot := size-1-slot
	var other := 0 if other_slot==0 else 1+posmod(other_slot-1+rotation,size-1)
	return str(pool[other]) if other<pool.size() else ""

static func regular_fixture(c: Dictionary,day: int,club: String = "") -> Dictionary:
	var tag := club
	if tag.is_empty():
		var deal: Dictionary=c.get("pro_career",{}).get("contract",{})
		tag=str(deal.get("tag",""))
		if tag.is_empty() or day<int(deal.get("start",1)) or day>=int(deal.get("end",0)): return {}
	var cups:Dictionary=c.get("tournaments",{})
	if CupSchedule.Circuit.dedicated(cups,day):
		for f in CupSchedule.Circuit.fixtures(cups,day):
			if f.tag==tag: return f
			if f.opponent==tag: return {"tag":tag,"opponent":f.tag,"tier":f.tier}
		return {}
	if not regular_matchday(c,day): return {}
	_load_clubs()
	var tier := Data.current_tier(c,tag,str(tiers.get(tag,"")))
	if not CupSchedule.regular_allowed(c.get("tournaments",{}),tier,day): return {}
	var opponent := regular_opponent(tag,day,c)
	if opponent.is_empty(): return {}
	return {"tag":tag,"opponent":opponent,"tier":tier}

static func regular_fixtures(c: Dictionary,day: int) -> Array:
	if CupSchedule.Circuit.dedicated(c.get("tournaments",{}),day):
		return CupSchedule.Circuit.fixtures(c.tournaments,day)
	var fixtures: Array = []
	if not regular_matchday(c,day): return fixtures
	_load_clubs()
	var cups: Dictionary = c.get("tournaments",{})
	for tier in ["T1","T2","T3"]:
		if not CupSchedule.regular_allowed(cups,tier,day): continue
		for tag in _division(c,tier):
			var other := regular_opponent(str(tag),day,c)
			if not other.is_empty() and str(tag)<other:
				fixtures.append({"tag":str(tag),"opponent":other,"tier":tier})
	return fixtures

# The group stage has three actual pairings, not four days of blanket lockout.
# Future finals are tentative until all group results exist.
static func _cup_maps_for(club: String,tags: Array,stage: int,event: Dictionary={}) -> int:
	if tags.size()<3 or not club in tags: return 0
	if stage>=0 and stage<3:
		var pair: Array=[[0,1],[1,2],[0,2]][stage]
		return 1 if club in [tags[pair[0]],tags[pair[1]]] else 0
	if stage==3:
		if event.get("matches",[]).size()>=3:
			var cup=load("res://scripts/tournaments.gd")
			return 3 if club in cup.standings(event).slice(0,2) else 0
		return 3
	return 0

static func pending_club_fixture(c: Dictionary,p: Dictionary,day: int) -> Dictionary:
	var club:=str(p.get("career_life",{}).get("club",""))
	if club.is_empty(): return {}
	var cups: Dictionary=c.get("tournaments",{})
	if day<=int(cups.get("last_day",-2147483648)): return {}
	for event in cups.get("events",[]):
		if not event is Dictionary or bool(event.get("finished",false)) or bool(event.get("recovery_blocked",false)): continue
		if CupSchedule.is_playoff(event):
			var knockout_maps := CupSchedule.maps_on(event,club,day)
			if knockout_maps>0: return {"kind":"IN TOURNAMENT","maps":knockout_maps}
			continue
		var stage:=day-int(event.get("start",day+1))
		if stage<0 or stage>=CUP_DAYS: continue
		var maps:=_cup_maps_for(club,event.get("teams",[]),stage,event)
		if maps>0: return {"kind":"IN TOURNAMENT","maps":maps}
	if CupSchedule.enabled(cups) and day>=int(cups["pro_calendar"]["first_anchor"])-1:
		if not regular_fixture(c,day,club).is_empty(): return {"kind":"TEAM MATCH DAY","maps":1}
		return {}
	var upcoming:=int(cups.get("next_start",-2147483648))
	if upcoming!=-2147483648: upcoming=cup_start_on_or_after(upcoming)
	if upcoming!=-2147483648 and day>=upcoming:
		var cycle:=0
		while day>=upcoming+CUP_INTERVAL:
			upcoming=cup_start_on_or_after(upcoming+CUP_INTERVAL)
			cycle+=1
		var stage:=day-upcoming
		if stage<CUP_DAYS:
			_load_clubs()
			var tier := Data.current_tier(c,club,str(tiers.get(club,"")))
			var tags:=entrants(_division(c,tier),int(cups.get("edition",0))+1+cycle)
			var maps:=_cup_maps_for(club,tags,stage)
			if maps>0: return {"kind":"IN TOURNAMENT","maps":maps}
	if not regular_fixture(c,day,club).is_empty(): return {"kind":"TEAM MATCH DAY","maps":1}
	return {}

static func pending_amateur_maps(c: Dictionary,p: Dictionary,day: int) -> int:
	var life: Dictionary=p.get("career_life",_EMPTY_READ)
	if not str(life.get("club","")).is_empty(): return 0
	var event: Dictionary=c.get("pro_career",_EMPTY_READ).get("amateur_circuit",_EMPTY_READ).get("event",_EMPTY_READ)
	if int(event.get("day",-2147483648))!=day: return 0
	var id:=str(p.get("id",""))
	var reserved: Dictionary=event.get("reserved",_EMPTY_READ)
	if reserved.has(id) and str(life.get("mix",""))==str(reserved[id]):
		return 3 if int(event.get("round",0))==1 and int(event.get("final_bo",1))==3 else 1
	return 0

# A weekend mix is booked only if its actual pairing exists. Do not book
# teams already entered in the amateur cup, or replay legacy daily fixtures.
static func pending_mix_fixture(c: Dictionary,p: Dictionary,day: int) -> bool:
	if not amateur_day(p,day): return false
	var world: Dictionary=c.get("living_world",{})
	if day<=int(c.get("day",day)) and int(world.get("mix_fixture_pending_day",LifeTime.NONE))!=day: return false
	var event: Dictionary=c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{})
	var reserved: Array=event.get("reserved",{}).values() if int(event.get("day",LifeTime.NONE))==day else []
	var tag:=str(p.get("career_life",{}).get("mix",""))
	var keys: Array=world.get("mixes",{}).keys().filter(func(key):return not str(key) in reserved)
	var index:=keys.find(tag)
	return index>=0 and (index%2==1 or index+1<keys.size())

# Only for one read-only fixture scan between yields. These keys describe
# team-wide bookings, not eligibility. Callers must still read each person's
# current club/mix, bench flag, reservations and condition before deciding.
class FixtureView:
	var clubs: Dictionary = {}
	var paired_mixes: Dictionary = {}
	var mixes_ready := false
	var mixes_canonical := true

static func fixture_view(minute: int) -> FixtureView:
	return FixtureView.new() if minute>=LifeTime.PREP_START and minute<1440 else null

static func _projected_club(c: Dictionary,p: Dictionary,day: int,view: FixtureView) -> Dictionary:
	var club:=str(p.get("career_life",_EMPTY_READ).get("club",""))
	if club.is_empty(): return _EMPTY_READ
	if not view.clubs.has(club): view.clubs[club]=pending_club_fixture(c,p,day)
	return view.clubs[club]

static func _projected_mix(c: Dictionary,p: Dictionary,day: int,view: FixtureView) -> bool:
	if not amateur_day(p,day): return false
	var world: Dictionary=c.get("living_world",_EMPTY_READ)
	if day<=int(c.get("day",day)) and int(world.get("mix_fixture_pending_day",LifeTime.NONE))!=day: return false
	if not view.mixes_ready:
		view.mixes_ready=true
		var event: Dictionary=c.get("pro_career",_EMPTY_READ).get("amateur_circuit",_EMPTY_READ).get("event",_EMPTY_READ)
		var reserved: Array=event.get("reserved",_EMPTY_READ).values() if int(event.get("day",LifeTime.NONE))==day else []
		var count:=0
		var last: String=""
		for key in world.get("mixes",_EMPTY_READ):
			# Retain Variant comparison semantics for noncanonical saves.
			if not key is String:
				view.mixes_canonical=false
				view.paired_mixes.clear()
				break
			if key in reserved: continue
			view.paired_mixes[key]=true
			last=key
			count+=1
		# The original even/odd test excludes only the final unpaired team.
		if count%2==1: view.paired_mixes.erase(last)
	if not view.mixes_canonical: return pending_mix_fixture(c,p,day)
	return view.paired_mixes.has(str(p.get("career_life",_EMPTY_READ).get("mix","")))

static func _pending_blocks(c: Dictionary,p: Dictionary,day: int,ignore_team_reservation: bool=false) -> Array:
	var blocks: Array=[]
	var battle:=preload("res://scripts/battle_schedule.gd").maps(c,day,str(p.get("id","")))
	if battle>0: blocks.append({"kind":"TEAM MATCH DAY","span":Vector2i(LifeTime.PREP_START,1080+battle*100)})
	var fixture:=pending_club_fixture(c,p,day)
	var phase: Dictionary=p.get("life_phase_v1",{})
	var bench:=int(phase.get("day",0))==day and bool(phase.get("bench",false))
	var maps:=0 if bench else int(fixture.get("maps",0))
	if maps>0:
		blocks.append({"kind":str(fixture["kind"]),"span":Vector2i(LifeTime.PREP_START,mini(1440,CupSchedule.club_time(c,day)+maps*100))})
	var amateur:=pending_amateur_maps(c,p,day)
	if amateur>0 or pending_mix_fixture(c,p,day): blocks.append({"kind":"TEAM MATCH DAY","span":Vector2i(LifeTime.PREP_START,mini(1440,LifeTime.FIXTURE_TIME+maxi(1,amateur)*100))})
	var id:=str(p.get("id",""))
	if not ignore_team_reservation:
		for span in TeamLife.session_spans(c,id,day):
			blocks.append({"kind":"TEAM PRACTICE","span":span})
	var personal: Dictionary=p.get("npc_activity",{})
	if int(personal.get("training_plan_day",LifeTime.NONE))==day:
		var start:=int(personal.get("training_plan_minute",0))
		blocks.append({"kind":"TRAINING","span":Vector2i(start,start+LifeTime.TRAIN_MINUTES)})
	if int(personal.get("sleep_plan_day",LifeTime.NONE))==day:
		var day_start:=LifeTime.stamp(day,0)
		var left:=maxi(0,int(personal.get("sleep_plan_start",day_start))-day_start)
		var right:=mini(1440,int(personal.get("sleep_plan_end",day_start))-day_start)
		if left<right: blocks.append({"kind":"SLEEPING","span":Vector2i(left,right)})
	return blocks

# Keep the half-open interval shared with the status/priority path below.
# A plan can start on the previous day and its wake credit can change the
# right edge during this very poll. Never infer a bedtime from the hour.
static func _reserved_sleep(personal: Dictionary,day: int,minute: int,background: bool) -> bool:
	if int(personal.get("sleep_plan_day",LifeTime.NONE))!=day: return false
	var day_start:=LifeTime.stamp(day,0)
	var left:=maxi(0,int(personal.get("sleep_plan_start",day_start))-day_start)
	var right:=mini(1440,int(personal.get("sleep_plan_end",day_start))-day_start)
	return left<right and (background or (minute>=left and minute<right))

# Borrow the tournament ledger for one synchronous admission pass. Re-enter
# after each yield. Missing legacy team indexes must first run the ordinary
# availability code that builds them. No person's eligibility is cached.
static func sleep_guard(c: Dictionary,day: int) -> Variant:
	var teams: Variant=c.get("team_life",_EMPTY_READ)
	var cups: Variant=c.get("tournaments",_EMPTY_READ)
	if not teams is Dictionary or not cups is Dictionary: return null
	var plan: Variant=teams.get("plan",_EMPTY_READ)
	if not plan is Dictionary or (int(plan.get("day",0))==day and not bool(plan.get("settled",false)) and not plan.has("by_person")): return null
	var pending: Variant=cups.get("pending_people",_EMPTY_READ)
	return pending if pending is Dictionary else null
