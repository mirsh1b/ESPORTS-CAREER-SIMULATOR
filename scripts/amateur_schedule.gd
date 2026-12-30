extends RefCounted

# A separate day planner for amateur teams. The actual engine, reservations,
# activity costs and settlement remain the shared TeamLife/Calendar paths.
const Dates=preload("res://scripts/career_dates.gd")
const Slots=preload("res://scripts/scrim_slots.gd")
const Owners=preload("res://scripts/faceit_accounts.gd")
const Health=preload("res://scripts/player_injuries.gd")
const Moderation=preload("res://scripts/faceit_moderation.gd")
const DEFAULT_WEEK:=["SCRIM","SCRIM","SCRIM","SCRIM","SCRIM","SCRIM","OFF"]
const START:=960
const END:=1380
const LABELS:={"OFF":"Выходной","SOLO":"Индивидуально","TRAIN":"Тренировка","SCRIM":"Прак"}
const DAYS:=["Пн","Вт","Ср","Чт","Пт","Сб","Вс"]

static func week(a: Dictionary) -> Array:
	var result:=DEFAULT_WEEK.duplicate()
	var saved: Variant=a.get("week_v1")
	if saved is Array and saved.size()==7:
		for i in 7:
			if LABELS.has(saved[i]): result[i]=saved[i]
	return result

static func preferred(a: Dictionary) -> int:
	return clampi(int(a.get("preferred_time",1080)),START,END-120)

static func windows(wanted: int,length: int) -> Array:
	var slots: Array=[]
	for minute in range(START,END-length+1,30): slots.append(minute)
	slots.sort_custom(func(a,b): return absi(a-wanted)<absi(b-wanted) if absi(a-wanted)!=absi(b-wanted) else a<b)
	return slots

static func conflict(c: Dictionary,person: Dictionary,id: String,day: int,minute: int,length: int) -> String:
	var activity=load("res://scripts/npc_activity.gd")
	if person.is_empty() or person.has("retired_day") or person.get("retired",false): return "игрок выбыл"
	if Health.blocked(person,day): return "травма"
	if id=="you": return ""
	if preload("res://scripts/club_staff.gd").is_staff(id): return "сотрудник клуба"
	if Moderation.banned(c,id,day): return "блокировка"
	if activity.personal_day_off(person,day): return "выходной"
	if activity.pending_amateur_maps(c,person,day)>0 or activity.pending_mix_fixture(c,person,day): return "турнир или матч команды"
	if activity.cup_overlaps(person,day,minute,length): return "кубок AIM"
	var ledger: Dictionary=person.get("npc_activity",{})
	var at:=int(activity.LifeTime.stamp(day,minute))
	if int(ledger.get("sleep_plan_day",-1))==day and at<int(ledger.get("sleep_plan_end",0)) and at+length>int(ledger.get("sleep_plan_start",0)): return "сон"
	for t in range(minute,minute+length,15):
		if not activity.work_status(person,day,t).is_empty(): return "работа"
		if not activity.LifeTime.status(person,day,t).is_empty() or activity.LifePhase.event_busy(person,day,t,true): return "другое занятие"
	return ""

# Use only the roster's own physical people. Do not recruit strangers into
# a match. Substitutes are extra registered volunteers and never duplicate a seat.
static func select(c: Dictionary,base: Dictionary,day: int,at: int,length: int,live: Array=[],now: bool=false) -> Dictionary:
	var team=load("res://scripts/team_life.gd")
	var activity=load("res://scripts/npc_activity.gd")
	var roster=load("res://scripts/amateur_roster.gd")
	var own: bool="you" in base.ids
	var a: Dictionary=c.get("pro_career",{}).get("amateur",{})
	var ids: Array=[]
	var roles: Dictionary={}
	var missing: Dictionary=base.get("absent",{}).duplicate()
	var seats: Array=[]
	var extras: Array=a.get("reserves",[]).duplicate() if own else []
	for id in base.ids: extras.erase(id)
	for raw in base.ids+extras:
		if ids.size()==5 or (own and missing.has("you") and ids.size()==4): break
		var id:=str(raw)
		if id in ids or Owners.owner_id(id)!=id: continue
		var person:=c if id=="you" else Owners.owner(c,id)
		var why:=""
		if id!="you":
			if own:
				if (id not in a.get("roster",[]) and id not in a.get("reserves",[])) or not roster.membership_reason(c,id).is_empty(): why="смена состава"
			elif str(person.get("career_life",{}).get("mix",""))!=base.key or not str(person.get("career_life",{}).get("club","")).is_empty(): why="смена состава"
		elif team.own_key(c)!=base.key: why="смена команды"
		if why.is_empty(): why=conflict(c,person,id,day,at,length)
		if now and why.is_empty():
			if id in live: why="матч FACEIT"
			elif id=="you":
				if not activity.LifeTime.status(c,day,at).is_empty(): why="другое занятие"
				elif float(c.get("condition",{}).get("fatigue",0.0))>=60.0: why="усталость"
			elif activity.available_fatigue(person,day,at)>=60.0: why="усталость"
			elif not team.available(c,person,day,false,at): why="игрок занят"
		if not why.is_empty():
			if id in base.ids:
				missing[id]=why
				seats.append(base.roles.get(id,"RIFLER"))
			continue
		ids.append(id)
		roles[id]=seats.pop_front() if id in extras and not seats.is_empty() else base.roles.get(id,person.get("preferred_role","RIFLER"))
	return {"key":base.key,"tier":"AMATEUR","ids":ids,"roles":roles,"absent":missing,"expected":base.get("expected",base.ids).duplicate()}

static func raw_team(c: Dictionary,key: String,ids: Array) -> Dictionary:
	var roles: Dictionary={}
	for id in ids:
		var person:=c if id=="you" else Owners.owner(c,id)
		roles[id]=str(person.get("preferred_role","RIFLER"))
	return {"key":key,"tier":"AMATEUR","ids":ids.duplicate(),"roles":roles}

static func _has_slot(c: Dictionary,plan: Dictionary,t: Dictionary,at: int,length: int) -> bool:
	if Slots.conflicts(c,plan.day,[t],at,length): return true
	for id in t.ids:
		for i in plan.by_person.get(id,[]):
			var item: Dictionary=plan.sessions[i]
			if not item.get("done",false) and int(item.start)<at+length+60 and int(item.start)+int(item.duration)>at-60: return true
	return false

static func _book(plan: Dictionary,kind: String,teams: Array,start: int,length: int) -> void:
	var team=load("res://scripts/team_life.gd")
	team._book(plan,kind,teams,start,length,kind)
	plan.sessions.back()["flexible"]=true

static func plan_day(c: Dictionary,plan: Dictionary,day: int,weekday: int,tree: SceneTree=null) -> void:
	var circuit=load("res://scripts/amateur_circuit.gd")
	var team=load("res://scripts/team_life.gd")
	c.team_life.erase("notice")
	var career: Dictionary=c.get("pro_career",{})
	var a: Dictionary=career.get("amateur",{})
	var own_kind:=str(week(a)[weekday])
	var key:=str(team.own_key(c))
	var pool: Array=[]
	var taken: Dictionary={}
	for slot in Slots.on_day(c,day):
		taken[slot.club]=true
		taken[slot.rival]=true
	if not a.is_empty() and not a.get("archived",false) and career.get("contract",{}).is_empty() and own_kind in ["TRAIN","SCRIM"] and not taken.has(key) and circuit.player_reserve(c,day)==0:
		pool.append(raw_team(c,key,["you"]+a.get("roster",[])))
	var targets: Dictionary={}
	if not pool.is_empty(): targets[key]=1 if a.has("week_v1") else maxi(1,Slots.target(key,day))
	var mixes: Dictionary=c.get("living_world",{}).get("mixes",{})
	var keys:=mixes.keys()
	keys.sort()
	if not keys.is_empty():
		var offset:=posmod(day,keys.size())
		keys=keys.slice(offset)+keys.slice(0,offset)
	for tag in keys:
		var ids: Array=mixes[tag].get("roster",[])
		if taken.has(tag) or ids.size()<3 or ids.size()>5: continue
		targets[tag]=Slots.target(tag,day)
		if targets[tag]>0: pool.append(raw_team(c,str(tag),ids))
	var mark:=Time.get_ticks_usec()
	var candidates: Dictionary={}
	var pairs: Array=[]
	for base in pool:
		if tree!=null and Time.get_ticks_usec()-mark>4000:
			await tree.process_frame
			mark=Time.get_ticks_usec()
		var human: bool="you" in base.ids
		var kind:=own_kind if human else "SCRIM"
		if kind=="SCRIM" and not Slots.participant_reason(c,day,base.ids).is_empty(): continue
		if taken.has(base.key) or kind not in ["TRAIN","SCRIM"]: continue
		var best: Dictionary={}
		var best_at:=-1
		var paired:=false
		for at in windows(preferred(a) if human else 1080,100 if kind=="SCRIM" else 90):
			var cache_key:="%s/%d/%s"%[base.key,at,kind]
			if not candidates.has(cache_key): candidates[cache_key]=select(c,base,day,at,100 if kind=="SCRIM" else 90)
			var t: Dictionary=candidates[cache_key]
			if human and "you" not in t.ids: continue
			if t.ids.size()<3 or _has_slot(c,plan,t,at,90): continue
			if best.is_empty() or t.ids.size()>best.ids.size():
				best=t
				best_at=at
			if kind=="TRAIN" and best.ids.size()==5: break
			if kind!="SCRIM" or t.ids.size()!=5 or _has_slot(c,plan,t,at,100): continue
			for other in pool:
				if other.key==base.key or taken.has(other.key) or "you" in other.ids or other.ids.size()!=5: continue
				if not Slots.participant_reason(c,day,other.ids).is_empty(): continue
				var rival_key:="%s/%d/SCRIM"%[other.key,at]
				if not candidates.has(rival_key): candidates[rival_key]=select(c,other,day,at,100)
				var rival: Dictionary=candidates[rival_key]
				if rival.ids.size()!=5 or _has_slot(c,plan,rival,at,100) or rival.ids.any(func(id):return id in t.ids): continue
				_book(plan,"SCRIM",[t,rival],at,100)
				if targets[base.key]>1 and targets[other.key]>1: pairs.append([base,other])
				taken[other.key]=true
				taken[base.key]=true
				paired=true
				break
			if paired: break
		if paired or best.is_empty(): continue
		taken[base.key]=true
		_book(plan,"TRAIN",[best],best_at,90)
		if kind=="SCRIM": plan.sessions.back()["fallback_reason"]="Не нашлось свободной пятёрки"

	# Evening-only squads can add a rematch when both full fives have time.
	for pair in pairs:
		var remaining:=mini(targets[pair[0].key],targets[pair[1].key])-1
		for at in windows(1080,Slots.LENGTH):
			if remaining<=0: break
			if _has_slot(c,plan,pair[0],at,Slots.LENGTH) or _has_slot(c,plan,pair[1],at,Slots.LENGTH): continue
			var home:=select(c,pair[0],day,at,Slots.LENGTH)
			var away:=select(c,pair[1],day,at,Slots.LENGTH)
			if home.ids.size()!=5 or away.ids.size()!=5 or home.ids.any(func(id):return id in away.ids): continue
			if "you" in pair[0].ids and "you" not in home.ids: continue
			_book(plan,"SCRIM",[home,away],at,Slots.LENGTH)
			remaining-=1

static func reason(c: Dictionary,t: Dictionary) -> String:
	var details: Array=[]
	for id in t.get("absent",{}):
		var player:=Owners.owner(c,str(id)) if id!="you" else {}
		details.append("%s — %s"%["Ты" if id=="you" else player.get("name",id),t.absent[id]])
	return ", ".join(details)

static func efficiency(size: int) -> float:
	return 1.0 if size>=5 else (0.85 if size==4 else (0.65 if size==3 else 0.0))

static func _alternative(c: Dictionary,p: Dictionary,teams: Array,day: int,minute: int,live: Array) -> Dictionary:
	for key in c.get("living_world",{}).get("mixes",{}):
		if key==teams[0].key or key==teams[1].key: continue
		var ids: Array=c.living_world.mixes[key].get("roster",[])
		if ids.size()!=5 or ids.any(func(id):return id in teams[0].ids or id in teams[1].ids): continue
		var candidate:=raw_team(c,str(key),ids)
		if _has_slot(c,p,candidate,minute,100): continue
		var ready:=select(c,candidate,day,minute,100,live,true)
		if ready.ids.size()==5: return ready
	return {}

# Called only on the calendar boundary, after the original plan was marked done.
# Return the exact participants, or queue one later booking and consume this one.
static func resolve(c: Dictionary,p: Dictionary,session: Dictionary,day: int,at: int,live: Array,allow_human: bool) -> Array:
	var team=load("res://scripts/team_life.gd")
	var active: Array=[]
	var problem:=false
	var tired:=false
	var length:=int(session.duration)
	for base in session.teams:
		var t:=select(c,base,day,at,length,live,true)
		if "you" in base.ids and not allow_human:
			t.absent["you"]="усталость" if float(c.get("condition",{}).get("fatigue",0.0))>=60 else "занят или не хватает энергии"
			t.ids.erase("you")
		if "усталость" in t.absent.values(): tired=true
		if t.ids.size()<base.ids.size(): problem=true
		active.append(t)
	if problem and tired and not session.get("retry",false):
		for delay in [60,90,120]:
			if at+delay+length>END: break
			var possible:=true
			for base in session.teams:
				if _has_slot(c,p,base,at+delay,length) or select(c,base,day,at+delay,length).ids.size()<base.ids.size():
					possible=false
					break
			if not possible: continue
			_book(p,session.kind,session.teams,at+delay,length)
			p.sessions.back()["retry"]=true
			for t in active:
				if "you" in t.expected:
					team.state(c)["notice"]="Сбор перенесён на %02d:%02d из-за усталости"%[floori((at+delay)/60.0),(at+delay)%60]
			return []
	if session.kind=="SCRIM" and active.size()==2:
		# A full five can look for another opponent from either side. Keep
		# the player's own partial practice when their lineup falls short.
		var missing:=0 if active[0].ids.size()<5 else 1
		var short_team:Dictionary=active[missing]
		if short_team.ids.size()<5 and active[1-missing].ids.size()==5 and "you" not in short_team.expected:
			var replacement:=_alternative(c,p,active,day,at,live)
			if not replacement.is_empty():
				if short_team.ids.size()>=3:
					_book(p,"TRAIN",[short_team],at,90)
					p.sessions.back()["fallback_reason"]="Неполный состав на прак"
				else:
					team.remember(c,short_team,day,"MISSED",reason(c,short_team))
				active[missing]=replacement
		if active[0].ids.size()==5 and active[1].ids.size()==5: return active
		session["kind"]="TRAIN"
		session["focus"]="TRAIN"
		session["duration"]=90
		session["fallback_reason"]="Соперник или состав недоступен"
	var result: Array=[]
	for t in active:
		if t.ids.size()<3 or ("you" in t.expected and "you" not in t.ids):
			team.remember(c,t,day,"MISSED",reason(c,t))
			continue
		if "you" in t.ids and session.has("fallback_reason"):
			var calendar=load("res://scripts/career_calendar.gd")
			var state: Dictionary=calendar.state(c)
			if int(state.energy)<calendar.TRAIN_ENERGY or maxi(int(state.training),calendar.recent_count(c,"TRAIN"))>=calendar.MAX_TRAINING or team.Attr.remaining_practice(c)<=0.00001:
				team.remember(c,t,day,"MISSED","Недостаточно энергии или исчерпан лимит тренировок")
				continue
		t["fallback_reason"]=session.get("fallback_reason","")
		result.append(t)
	return result

static func record(c: Dictionary,t: Dictionary,kind: String,day: int,map_name: String="",won: bool=false) -> void:
	var life=load("res://scripts/team_life.gd")
	var stats: Dictionary=life.summary(c,t.key)
	if stats.is_empty(): return
	var attendance: Dictionary=stats.get("attendance",{})
	var everyone: Array=t.get("expected",t.ids).duplicate()
	for id in t.ids:
		if id not in everyone: everyone.append(id)
	for id in everyone:
		var row: Dictionary=attendance.get(id,{"present":0,"planned":0})
		row.planned=int(row.planned)+1
		if kind!="MISSED" and id in t.ids: row.present=int(row.present)+1
		attendance[id]=row
	stats["attendance"]=attendance
	if kind=="MISSED" or t.ids.size()!=5: return
	var ids: Array=t.ids.duplicate()
	ids.sort()
	var key: String=",".join(ids)
	var lineups: Dictionary=stats.get("lineups",{})
	var five: Dictionary=lineups.get(key,{"sessions":0,"maps":{},"last":day})
	five.sessions=int(five.sessions)+1
	five.last=day
	if not map_name.is_empty():
		five.maps[map_name]=mini(100,int(five.maps.get(map_name,0))+2+int(won))
	lineups[key]=five
	stats["lineups"]=lineups
	if kind=="CUP":
		stats["scout_reputation"]=mini(100,int(stats.get("scout_reputation",0))+2+4*int(won))

static func current_five(c: Dictionary) -> Dictionary:
	var team=load("res://scripts/team_life.gd")
	var ids: Array=["you"]+c.get("pro_career",{}).get("amateur",{}).get("roster",[])
	ids.sort()
	return team.summary(c,team.own_key(c)).get("lineups",{}).get(",".join(ids),{})

# Apply team tactics only to the same five, on the same map, and only to
# the frozen team inputs. Never change OVR, chemistry history or FACEIT.
static func tactics(c: Dictionary,lobby: Dictionary,teams: Array,map_name: String) -> void:
	var scores: Array=lobby.get("chemistry",{}).get("scores",[])
	if scores.size()!=100: return
	for side in teams.size():
		var t: Dictionary=teams[side]
		if t.get("tier","")!="AMATEUR": continue
		var ids: Array=t.ids.duplicate()
		ids.sort()
		var five: Dictionary=c.get("team_life",{}).get("teams",{}).get(t.key,{}).get("lineups",{}).get(",".join(ids),{})
		var bonus:=minf(2.0,float(five.get("sessions",0))*0.1)+minf(3.0,float(five.get("maps",{}).get(map_name,0))*0.03)
		for i in range(side*5,side*5+5):
			for j in range(side*5,side*5+5):
				if i!=j: scores[i*10+j]=clampf(float(scores[i*10+j])+bonus,25.0,85.0)

static func cup_teams(c: Dictionary,e: Dictionary,ia: int,ib: int,ours: Array,theirs: Array) -> Array:
	var result: Array=[]
	for i in [ia,ib]:
		var entry: Dictionary=e.teams[i]
		var key:=str(entry.key)
		if key=="player": key=load("res://scripts/team_life.gd").own_key(c)
		var players:=ours if i==ia else theirs
		var t:=raw_team(c,key,players.map(func(p):return str(p.id)))
		t["expected"]=entry.roster.duplicate()
		result.append(t)
	return result
