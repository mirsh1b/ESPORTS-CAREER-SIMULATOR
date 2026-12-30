extends RefCounted

# A booking is owned by both fives. Its calendar index survives replacing the
# one-day team plan, midnight and JSON save/load (including string day keys).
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

static func has(slot: Dictionary,id: String) -> bool:
	return slot.teams[0].roles.has(id) or slot.teams[1].roles.has(id)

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

static func log_event(c: Dictionary,slot: Dictionary,state: String,detail: String) -> void:
	var life: Dictionary=c.team_life
	if not life.has("scrim_log"): life["scrim_log"]=[]
	var log: Array=life.scrim_log
	log.push_front({"id":slot.id,"club":slot.club,"rival":slot.rival,"name":slot.name,
		"day":slot.day,"start":slot.start,"map":slot.map,"state":state,"detail":detail,
		"at":int(c.day)*1440+int(c.calendar.minute)})
	# Today's played maps still count after many negotiations. Retain them
	# until midnight even when a run of declines fills the visible history.
	if log.size()>40:
		var oldest:=log.size()-1
		while oldest>0 and log[oldest].day==c.day and log[oldest].state=="PLAYED":
			oldest-=1
		log.remove_at(oldest)

static func close(c: Dictionary,slot: Dictionary,state: String,detail: String) -> void:
	var list:=on_day(c,slot.day)
	for i in list.size():
		if list[i].id!=slot.id: continue
		list.remove_at(i)
		if list.is_empty(): c.team_life.scrim_slots.erase(str(slot.day))
		if c.team_life.scrim_slots.is_empty(): c.team_life.erase("scrim_slots")
		log_event(c,slot,state,detail)
		return

static func reconcile(c: Dictionary,club: String) -> void:
	var index: Dictionary=c.get("team_life",EMPTY).get("scrim_slots",EMPTY)
	for day in index.keys():
		for slot in index[day].duplicate():
			if slot.club!=club:
				close(c,slot,"CANCEL","Смена команды")
			elif slot.day<c.day or (slot.day==c.day and slot.start<c.calendar.minute):
				close(c,slot,"MISSED","Время подтверждения прошло")
