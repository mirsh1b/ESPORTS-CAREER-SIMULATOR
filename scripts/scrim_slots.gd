extends RefCounted

# A booking is owned by both fives. Its calendar index survives replacing the
# one-day team plan, midnight and JSON save/load (including string day keys).
const Notice=preload("res://scripts/scrim_notice.gd")
const BUFFER:=100
const LENGTH:=100
const LEAD:=90
const DAYS:=7
const STARTS:=[855,990,1125,1260]
const BREAK_MINUTES:=30
const Phase=preload("res://scripts/npc_life_phase.gd")
const Dates=preload("res://scripts/career_dates.gd")
const EMPTY: Dictionary={}
const NONE: Array=[]

# A club keeps its rhythm across saves. Only the extra map varies by date.
static func target(tag: String,day: int,bootcamp: bool=false) -> int:
	var club:={"id":tag}
	var style:=Phase.roll(club,"club-intensity",100)
	if not bootcamp and style<85 and Dates.weekday(day)==Phase.roll(club,"club-rest",7): return 0
	var extra:=Phase.roll(club,"club-day/%d"%day,100)
	var count:=1
	if style>=85: count=4 if extra<style-35 else 3
	elif style>=50: count=3 if extra<style-45 else 2
	elif extra<style: count=2
	return maxi(2,count) if bootcamp else count

static func on_day(c: Dictionary,day: int) -> Array:
	var index: Dictionary=c.get("team_life",EMPTY).get("scrim_slots",EMPTY)
	if index.is_empty(): return NONE
	return index.get(str(day),NONE)

static func daily_count(c: Dictionary,club: String,day: int) -> int:
	var count:=on_day(c,day).size()
	for event in c.get("team_life",EMPTY).get("scrim_log",NONE):
		if event.club==club and event.day==day and event.state=="PLAYED": count+=1
	return count

# One day-wide gate for manual requests, invitations, automatic draws and
# already saved slots. Keep official preparation and non-scrim activities separate.
static func official(c: Dictionary,tag: String,day: int) -> bool:
	if tag.is_empty(): return false
	var fixtures=load("res://scripts/npc_activity/fixtures.gd")
	var person:={"career_life":{"club":tag}}
	if not fixtures.pending_club_fixture(c,person,day).is_empty(): return true
	# Pending fixtures disappear at kick-off. A completed game still owns the date.
	var cups: Dictionary=c.get("tournaments",EMPTY)
	if day<=int(cups.get("last_day",-1)):
		if not fixtures.regular_fixture(c,day,tag).is_empty(): return true
		for e in cups.get("events",NONE)+cups.get("archive",NONE):
			if day<int(e.get("start",0))-1 or day>int(e.get("end",day)): continue
			for m in e.get("matches",NONE):
				if int(m.get("day",-1))==day and tag in [m.get("a",""),m.get("b","")]: return true
	# Before the draw resolves, every direct invite plays both opening days.
	for e in cups.get("events",NONE):
		if e.get("format","")!="GSL_16" or e.get("status","")=="CANCELLED": continue
		if day in [int(e.start),int(e.start)+1] and (tag in e.get("direct",NONE) or tag in e.get("teams",NONE)): return true
	return false

static func participant_reason(c: Dictionary,day: int,ids: Array,slot: Dictionary=EMPTY) -> String:
	var battle: Dictionary=c.get("streamers_battle",EMPTY)
	if not battle.is_empty():
		var schedule=load("res://scripts/battle_schedule.gd")
		for id in ids:
			if schedule.maps(c,day,id,true)>0: return Notice.tournament(c,slot,id,"играет в Streamers Battle")
		for row in battle.get("matches",NONE):
			if int(row.day)!=day: continue
			for lineup in row.get("lineups",NONE):
				for id in ids:
					if id in lineup: return Notice.tournament(c,slot,id,"играл в Streamers Battle")
	var amateur: Dictionary=c.get("pro_career",EMPTY).get("amateur_circuit",EMPTY)
	var event: Dictionary=amateur.get("event",EMPTY)
	if int(event.get("day",-1))==day:
		if "you" in ids and preload("res://scripts/amateur_format.gd").player_reserve(event,day)>0:
			return "В этот день команда играет в любительском кубке."
		for id in ids:
			if event.get("reserved",EMPTY).has(id): return Notice.tournament(c,slot,id,"играет в любительском кубке")
	# After a semifinal the current event already points at the final.
	var archive: Array=amateur.get("archive",NONE)
	for cup in [event,archive[0] if not archive.is_empty() else EMPTY]:
		for result in cup.get("results",NONE):
			if int(result.get("day",-1))!=day: continue
			for id in ids:
				if id in result.get("participants",NONE): return Notice.tournament(c,slot,id,"играл в любительском кубке")
	for reg in c.get("aim_hub",EMPTY).get("daily_cups",NONE):
		if reg.get("status","") in ["CANCELLED","CANCELED"] or int(reg.get("close",-1))/1440!=day-1: continue
		for id in ids:
			if id in reg.get("roster",NONE): return Notice.tournament(c,slot,id,"играет в кубке AIM")
	return ""

static func day_reason(c: Dictionary,day: int,teams: Array,slot: Dictionary=EMPTY) -> String:
	for team in teams:
		if team.get("tier","")!="AMATEUR" and official(c,team.key,day):
			if slot.is_empty(): return "В день официального матча команда не играет праки."
			return Notice.official(slot,team.key==slot.club)
		var reason:=participant_reason(c,day,team.ids,slot)
		if not reason.is_empty(): return reason
	return ""

static func release_conflicts(c: Dictionary) -> void:
	var index: Dictionary=c.get("team_life",EMPTY).get("scrim_slots",EMPTY)
	for slots in index.values():
		for slot in slots.duplicate():
			var reason: String=load("res://scripts/team_scrims.gd").booking_reason(c,slot)
			if not reason.is_empty(): close(c,slot,"CANCEL",reason)

static func has(slot: Dictionary,id: String) -> bool:
	for team in slot.teams:
		if team.roles.has(id) or team.get("backup_id")==id: return true
	return false

# A later, optional solo signup cannot take a player from a confirmed five.
static func blocks_aim(c: Dictionary,id: String,draw: int) -> bool:
	var day:=draw/1440+1
	if reserved(c,id,day,0,true): return true
	var plan: Dictionary=c.get("team_life",EMPTY).get("plan",EMPTY)
	if int(plan.get("day",0))!=day: return false
	var sessions: Array=plan.get("sessions",NONE)
	for index in plan.get("by_person",EMPTY).get(id,NONE):
		if int(index)<0 or int(index)>=sessions.size(): continue
		var session: Dictionary=sessions[int(index)]
		if session.kind=="SCRIM" and not session.get("done",false) and not session.get("cancelled",false): return true
	return false

static func span(slot: Dictionary) -> Vector2i:
	return Vector2i(int(slot.start)-BUFFER,int(slot.start)+LENGTH)

static func reserved(c: Dictionary,id: String,day: int,minute: int,background: bool) -> bool:
	for slot in on_day(c,day):
		if (background or (minute>=int(slot.start)-BUFFER and minute<int(slot.start)+LENGTH)) and has(slot,id): return true
	return false

static func next(c: Dictionary,day: int,minute: int,key: String="") -> Dictionary:
	for slot in on_day(c,day):
		if slot.start>=minute and (key.is_empty() or key==slot.club or key==slot.rival): return slot
	return {}

static func reminder(slot: Dictionary) -> int:
	var teams: Array=slot.get("teams",[])
	var amateur: bool=not teams.is_empty() and teams[0].get("tier","")=="AMATEUR"
	return int(slot.start)-(60 if amateur else 30)

static func boundary(c: Dictionary,day: int,minute: int,limit: int) -> int:
	for slot in on_day(c,day):
		var start:=int(slot.start)
		var warning:=reminder(slot)
		if minute<warning: return mini(limit,warning)
		if minute<start: return mini(limit,start)
	return limit

# Keep the longer queue reservation, but leave the same recovery gap
# between two scrims regardless of which one was booked first.
static func conflicts(c: Dictionary,day: int,teams: Array,start: int,length: int,scrim: bool=false) -> bool:
	var before:=BREAK_MINUTES if scrim else BUFFER
	var after:=BREAK_MINUTES if scrim else 0
	for slot in on_day(c,day):
		if start+length<=slot.start-before or start>=slot.start+LENGTH+after: continue
		for team in teams:
			if team.key==slot.club or team.key==slot.rival: return true
			for id in team.ids:
				if has(slot,id): return true
	return false

static func add(c: Dictionary,slot: Dictionary) -> void:
	var life: Dictionary=c.team_life
	if not life.has("scrim_slots"): life["scrim_slots"]={}
	var key:=str(slot.day)
	if not life.scrim_slots.has(key): life.scrim_slots[key]=[]
	var list: Array=life.scrim_slots[key]
	list.append(slot)
	list.sort_custom(func(a,b):return a.start<b.start)

static func log_event(c: Dictionary,slot: Dictionary,state: String,detail: String,confirmed_miss: bool=false) -> void:
	var life: Dictionary=c.team_life
	if not life.has("scrim_log"): life["scrim_log"]=[]
	var log: Array=life.scrim_log
	log.push_front({"id":slot.id,"club":slot.club,"rival":slot.rival,"name":slot.name,
		"day":slot.day,"start":slot.start,"map":slot.map,"state":state,"detail":detail,
		"at":int(c.day)*1440+int(c.calendar.minute)})
	if state=="MISSED" and confirmed_miss: log[0]["confirmed_miss"]=true
	# Today's played maps still count after many negotiations. Retain them
	# until midnight even when a run of declines fills the visible history.
	if log.size()>40:
		var oldest:=log.size()-1
		while oldest>0 and log[oldest].day==c.day and log[oldest].state=="PLAYED":
			oldest-=1
		log.remove_at(oldest)

static func close(c: Dictionary,slot: Dictionary,state: String,detail: String,confirmed_miss: bool=false) -> void:
	var list:=on_day(c,slot.day)
	for i in list.size():
		if list[i].id!=slot.id: continue
		list.remove_at(i)
		if list.is_empty(): c.team_life.scrim_slots.erase(str(slot.day))
		if c.team_life.scrim_slots.is_empty(): c.team_life.erase("scrim_slots")
		log_event(c,slot,state,detail,confirmed_miss)
		if state in ["CANCEL","MISSED"] and slot.get("captain_id","") not in ["","you"]:
			var subject:="SCRIM_CANCELLED" if state=="CANCEL" else "SCRIM_MISSED"
			var message:="Прак с %s · %s в %02d:%02d · %s\n\n%s"%[slot.name,Dates.date_text(slot.day),int(slot.start)/60,int(slot.start)%60,slot.map,detail]
			var mail=load("res://scripts/player_mail.gd")
			var key:="scrim-closed:"+str(slot.id)
			mail.send(c,key,"CAREER","Команда",subject,message,slot.club)
		return

static func reconcile(c: Dictionary,club: String) -> void:
	release_conflicts(c)
	var index: Dictionary=c.get("team_life",EMPTY).get("scrim_slots",EMPTY)
	for day in index.keys():
		for slot in index[day].duplicate():
			if slot.club!=club:
				close(c,slot,"CANCEL","Смена команды")
			elif slot.day<c.day or (slot.day==c.day and slot.start<c.calendar.minute):
				close(c,slot,"MISSED","Время подтверждения прошло")
