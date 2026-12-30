extends RefCounted

const Circuit=preload("res://scripts/pro_circuit.gd")
const Slots=preload("res://scripts/scrim_slots.gd")
const DAYS:=[0,1,4]
const KEY:="streamers_battle"
const EMPTY:={}
const START:=1080
const PREP:=960

static func date_of(e:Dictionary,i:int)->int:
	if i<0 or i>=3: return -1
	return int(e.dates[i]) if e.has("dates") else int(e.start)+DAYS[i]

static func maps(c:Dictionary,day:int,id:String="you",future:bool=false)->int:
	var e:Dictionary=c.get(KEY,EMPTY)
	if e.is_empty() or int(e.round)>=3 or day<int(e.start) or day>date_of(e,2): return 0
	var phase:=int(e.round)
	if future:
		while phase<3 and day>date_of(e,phase): phase+=1
	if day!=date_of(e,phase): return 0
	if id=="you":
		if e.answer!="ACCEPTED" or e.human not in e.alive: return 0
	elif e.has("booked"):
		if not e.booked.has(id): return 0
	else:
		var found:=false
		for i in e.alive:
			if id in e.teams[int(i)].ids: found=true
		if not found: return 0
	return 3 if phase==2 else 1

static func refresh(e:Dictionary)->void:
	e.booked={}
	if e.round>=3: return
	for i in e.alive:
		for id in e.teams[int(i)].ids: e.booked[id]=true

static func clash(c:Dictionary,day:int)->bool:
	var s:Dictionary=c.get("tournaments",EMPTY)
	if day==int(c.day) and not s.get("pending_series",[]).is_empty(): return true
	for event in s.get("events",[]):
		if event.get("finished",false): continue
		if day==int(event.get("qualifier_day",-1)): return true
		if day>=int(event.start) and day<=int(event.get("end",int(event.start)+3)): return true
	if day==int(c.get("pro_career",EMPTY).get("amateur_circuit",EMPTY).get("event",EMPTY).get("day",-1)): return true
	if not s.has("next_start"): return false
	var next:=int(s.next_start)
	if day<next-1: return false
	while next+5<day: next=Circuit.anchor(next+7)
	return day>=next-1

# Published legacy draws and unfinished series take precedence. Find open
# weekday evenings outside both the regular league and cup windows.
static func schedule(c:Dictionary,e:Dictionary,first:int)->bool:
	var dates:=[]
	for i in 3:
		var day:=date_of(e,i)
		if i>=int(e.round):
			day=maxi(day,first)
			while day<=int(e.start)+51 and (Circuit.Dates.weekday(day) in [2,5,6] or clash(c,day)): day+=1
			if day>int(e.start)+51: return false
			first=day+1
		dates.append(day)
	e.dates=dates
	return true

static func release_scrims(c:Dictionary,e:Dictionary)->void:
	for i in range(int(e.round),3):
		for slot in Slots.on_day(c,date_of(e,i)).duplicate():
			if int(slot.start)+Slots.LENGTH<=PREP: continue
			if e.booked.has("you") and Slots.has(slot,"you"):
				Slots.close(c,slot,"CANCEL","Освобождено время для Streamers Battle")
