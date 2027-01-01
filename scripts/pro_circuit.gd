extends RefCounted
const Outcomes=preload("res://scripts/pro_bracket_outcomes.gd")

const Dates=preload("res://scripts/career_dates.gd")
const Phase=preload("res://scripts/npc_life_phase.gd")
const FORMAT:="GSL_16"
const TIERS:=["T1","T2","T3"]
const LABELS:=["Открытие групп","Верхняя и нижняя сетки","Решающие матчи групп","1/4 финала","Полуфинал","Финал"]
const STAGES:={"OPEN":"Открытие","UPPER":"Верхняя сетка","LOWER":"Нижняя сетка","DECIDER":"Решающий матч","QF":"1/4 финала","SF":"Полуфинал","FINAL":"Финал"}

static func active(e:Dictionary)->bool:
	return e.get("format","")==FORMAT

static func major(first:int)->bool:
	var date:=Dates.date(first)
	return int(date.month) in [6,11] and int(date.day)<=7

# The second Thursday of even months is reserved for the media circuit.
static func media_week(first:int)->bool:
	var date:=Dates.date(first)
	return Dates.weekday(first)==3 and int(date.month)%2==0 and int(date.day) in range(8,15)

static func anchor(day:int)->int:
	var first:=day+posmod(3-Dates.weekday(day),7)
	while true:
		var eligible:=not media_week(first)
		for delta in range(-1,6):
			if Phase.offseason(first+delta): eligible=false
		if eligible: return first
		first+=7
	return first

static func configure(e:Dictionary)->void:
	var first:=int(e.calendar_cycle)
	e.format=FORMAT
	e.start=first
	e.end=first+5
	e.days=range(first,first+6)
	e.start_minutes=[1020,1020,1020,1020,1020,990]
	e.major=e.tier=="T1" and major(first)
	if e.major:
		e.name=("IEM Cologne Major" if Dates.date(first).month==6 else "PGL Major Singapore")+" "+str(Dates.date(first).year)
		e.prize=1250000
	e.direct=[]
	e.feeds=[]
	e.invite_ranks={}
	e.invite_points={}

static func _qualifier(e:Dictionary,x:String,y:String,lower:Dictionary={}) -> void:
	var pair:=[x,y]
	pair.sort()
	var id:="%s/qualifier/%s/%s"%[e.id,pair[0],pair[1]]
	e.qualifiers.append({"id":id,"day":e.qualifier_day,"a":pair[0],"b":pair[1],"status":"PENDING","winner":"","map_id":0})
	if not lower.is_empty(): lower.feeds.append(id)

# Border matches are played once. The loser plays the lower event.
# On open weeks the leading challenger also gets a direct wildcard.
static func draw(events:Array,rankings:Array)->void:
	var pool:={"T1":[],"T2":[],"T3":[]}
	var by_tier:={}
	for e in events:
		by_tier[e.tier]=e
		for row in rankings:
			e.invite_ranks[row.tag]=int(row.rank)
			e.invite_points[row.tag]=int(row.points)
	# Three 16-team brackets and one extra qualifier in the middle draw.
	# A club's world tier (10/10/29) is independent of the event it enters.
	var middle_end:=rankings.size()-16
	for row in rankings:
		var rank:=int(row.rank)
		var bracket:="T1" if rank<=16 else ("T2" if rank<=middle_end else "T3")
		pool[bracket].append(row.tag)
	var wildcard:bool=int(events[0].edition)%2==0 or major(int(events[0].start))
	for i in 2:
		var high:Dictionary=by_tier[TIERS[i]]
		var low:Dictionary=by_tier[TIERS[i+1]]
		var upper:Array=pool[high.tier]
		var lower:Array=pool[low.tier]
		if wildcard:
			high.direct.append(lower.pop_front())
			low.direct.append(upper.pop_back())
		for j in 2:
			_qualifier(high,upper.pop_back(),lower.pop_front(),low)
	# T2 has one extra club. The last two remaining seeds play for one seat.
	if pool.T2.size()+by_tier.T2.direct.size()+by_tier.T2.feeds.size()+by_tier.T2.qualifiers.size()==17:
		_qualifier(by_tier.T2,pool.T2.pop_back(),pool.T2.pop_back())
	for e in events:
		e.direct.append_array(pool[e.tier])

static func field(e:Dictionary)->Array:
	var tags:Array=e.direct.duplicate()
	for q in e.qualifiers:
		if q.status not in ["PLAYED","WALKOVER"] or q.winner not in [q.a,q.b]: return []
		tags.append(q.winner)
	for id in e.feeds:
		if not e.get("lower_seeds",{}).has(id): return []
		tags.append(e.lower_seeds[id])
	if tags.size()!=16: return []
	var seen:={}
	for tag in tags:
		if seen.has(tag) or not e.invite_ranks.has(tag): return []
		seen[tag]=true
	tags.sort_custom(func(a,b):return e.invite_ranks[a]<e.invite_ranks[b])
	return tags

static func resolve(events:Array)->void:
	var losers:={}
	for e in events:
		for q in e.qualifiers:
			if q.status in ["PLAYED","WALKOVER"] and q.winner in [q.a,q.b]:
				losers[q.id]=q.b if q.winner==q.a else q.a
	for e in events:
		if e.status!="QUALIFYING": continue
		e.lower_seeds={}
		for id in e.feeds:
			if losers.has(id): e.lower_seeds[id]=losers[id]
		e.teams=field(e)
		if e.teams.is_empty(): continue
		e.status="BRACKET"
		for tag in e.teams: e.table[tag]={"wins":0,"losses":0,"round_diff":0}
		reserve(e)

static func reserve(e:Dictionary)->void:
	var dates:={}
	for box in bracket(e):
		if box.state not in ["READY","DONE"] or box.get("vacancy",false): continue
		var key:=str(int(box.day))
		if not dates.has(key): dates[key]={}
		dates[key][box.a]=box.best_of
		dates[key][box.b]=box.best_of
	e.reservations=dates

static func _id(e:Dictionary,stage:String,slot:int)->String:
	return "%s/%s/%d"%[e.id,stage.to_lower(),slot+1]

static func _next(played:Dictionary,id:String,loser:bool)->String:
	var m:Dictionary=played.get(id,{})
	if not m.has_all(["a","b","winner"]) or m.winner not in [m.a,m.b] or str(m.winner).is_empty(): return ""
	if loser: return str(m.b if m.winner==m.a else m.a)
	return str(m.winner)

static func _box(e:Dictionary,played:Dictionary,stage:String,slot:int,phase:int,bo:int,source:Array=[],a:String="",b:String="")->Dictionary:
	var id:=_id(e,stage,slot)
	if not source.is_empty():
		a=_next(played,source[0],stage=="LOWER" or stage=="DECIDER")
		b=_next(played,source[1],stage=="LOWER")
	var state:="DONE" if played.has(id) else ("VOID" if e.finished else ("READY" if a!="" and b!="" else "WAITING"))
	return Outcomes.annotate({"id":id,"stage":stage,"slot":slot,"day":int(e.days[phase]),"minute":int(e.start_minutes[phase]),
		"best_of":bo,"from":source,"a":a,"b":b,"state":state,"winner":played.get(id,{}).get("winner","")},played)

static func bracket(e:Dictionary)->Array:
	if e.get("days",[]).size()!=6 or e.get("start_minutes",[]).size()!=6: return []
	var played:={}
	for m in e.matches:
		if m is Dictionary and m.has("id"): played[m.id]=m
	var boxes:=[]
	var teams:Array=e.teams if e.teams.size()==16 else ["","","","","","","","","","","","","","","",""]
	for g in 4:
		var bo:=3 if e.tier=="T3" else 1
		boxes.append(_box(e,played,"OPEN",2*g,0,bo,[],teams[g],teams[15-g]))
		boxes.append(_box(e,played,"OPEN",2*g+1,0,bo,[],teams[7-g],teams[8+g]))
	for g in 4:
		var src:=[_id(e,"OPEN",2*g),_id(e,"OPEN",2*g+1)]
		boxes.append(_box(e,played,"UPPER",g,1,1 if e.tier=="T1" else 3,src))
		boxes.append(_box(e,played,"LOWER",g,1,3,src))
	for g in 4:
		boxes.append(_box(e,played,"DECIDER",g,2,3,[_id(e,"UPPER",g),_id(e,"LOWER",g)]))
	# Keep both qualifiers from one group in opposite halves.
	for g in 4:
		boxes.append(_box(e,played,"QF",g,3,3,[_id(e,"UPPER",g),_id(e,"DECIDER",3-g)]))
	for i in 2:
		boxes.append(_box(e,played,"SF",i,4,3,[_id(e,"QF",2*i),_id(e,"QF",2*i+1)]))
	boxes.append(_box(e,played,"FINAL",0,5,5 if e.major else 3,[_id(e,"SF",0),_id(e,"SF",1)]))
	return boxes

static func fixtures(s:Dictionary,day:int)->Array:
	var result:=[]
	for e in s.get("events",[]):
		if not e is Dictionary or not active(e) or e.get("recovery_blocked",false) or e.get("status")=="CANCELLED": continue
		if day==int(e.qualifier_day):
			for q in e.qualifiers:
				result.append({"tag":q.a,"opponent":q.b,"tier":e.tier})
		elif e.get("days",[]).size()==6 and day==int(e.days[3]):
			# Group exits play a placement fixture, never a second cup match.
			for stage in ["LOWER","DECIDER"]:
				var out:={}
				for m in e.matches:
					if m.stage==stage and not m.get("bye",false) and m.winner in [m.a,m.b]: out[int(m.slot)]=m.b if m.a==m.winner else m.a
				for i in [0,2]:
					if out.has(i) and out.has(i+1):
						result.append({"tag":out[i],"opponent":out[i+1],"tier":e.tier})
	return result

static func dedicated(s:Dictionary,day:int)->bool:
	for e in s.get("events",[]):
		if e is Dictionary and active(e) and day>=int(e.get("qualifier_day",0)) and day<=int(e.get("end",0)): return true
	return false


# Validate the actual bracket, including lower-bracket feeds, before any
# stored results can affect a rolling rank or a promotion checkpoint.
static func valid(e:Dictionary,ids:Dictionary)->bool:
	if not e.has_all(["tier","start","end","edition","calendar_cycle","qualifier_day","id","major","days","start_minutes","direct","feeds","teams","invite_ranks","invite_points","qualifiers","matches","champion","runner_up"]): return false
	if e.get("status")!="COMPLETE" or not e.get("finished",false) or e.get("recovery_blocked",false): return false
	var first:=int(e.calendar_cycle)
	if first<1 or e.tier not in TIERS or int(e.start)!=first or int(e.qualifier_day)!=first-1: return false
	if e.id!="pro-cup/v1/%d/%s"%[first,str(e.tier).to_lower()] or e.major!=(e.tier=="T1" and major(first)): return false
	for key in ["days","start_minutes","direct","feeds","teams","qualifiers","matches"]:
		if not e[key] is Array: return false
	if not e.invite_ranks is Dictionary or not e.invite_points is Dictionary or not e.get("lower_seeds",{}) is Dictionary: return false
	if e.days.size()!=6 or e.start_minutes.size()!=6 or e.teams.size()!=16 or e.matches.size()!=27: return false
	var rank_ids:={}
	for tag in e.invite_ranks:
		var rank:=int(e.invite_ranks[tag])
		if rank<1 or rank>e.invite_ranks.size() or rank_ids.has(rank) or not e.invite_points.has(tag): return false
		rank_ids[rank]=true
	var last:=first-1
	for day in e.days:
		if int(day)<=last: return false
		last=int(day)
	if last!=int(e.end): return false
	for q in e.qualifiers:
		if not q is Dictionary or not q.has_all(["a","b","day","winner","id","status","map_id"]): return false
		if not e.invite_ranks.has(q.a) or not e.invite_ranks.has(q.b) or q.a>=q.b or q.id!="%s/qualifier/%s/%s"%[e.id,q.a,q.b] or int(q.day)!=first-1: return false
		if q.status=="PLAYED":
			if int(q.map_id)<=0 or ids.has(int(q.map_id)): return false
			ids[int(q.map_id)]=true
		elif q.status!="WALKOVER" or int(q.map_id)!=0: return false
	if field(e)!=e.teams: return false
	var receipts:={}
	for m in e.matches:
		if not m is Dictionary or not m.has_all(["id","stage","slot","a","b","day","best_of","a_maps","b_maps","maps","winner","round_diff","final"]): return false
		if receipts.has(m.id) or m.get("settlement_rejected",false) or not m.maps is Array: return false
		receipts[m.id]=m
	var played:=false
	for box in bracket(e):
		if not receipts.has(box.id): return false
		var m:Dictionary=receipts[box.id]
		if m.get("bye",false) or box.a=="" or box.b=="":
			if not Outcomes.valid_bye(m,box): return false
		elif m.a==m.b or m.a not in [box.a,box.b] or m.b not in [box.a,box.b] or (m.winner not in [m.a,m.b] and not Outcomes.double_forfeit(m)): return false
		if m.stage!=box.stage or m.slot!=box.slot or m.day!=box.day or m.best_of!=box.best_of or m.final!=(box.stage=="FINAL"): return false
		var target:=int((int(box.best_of)+1)/2)
		var a:=int(m.a_maps)
		var b:=int(m.b_maps)
		if a<0 or b<0 or mini(a,b)>=target or maxi(a,b)>target or a+b!=m.maps.size(): return false
		if not m.get("forfeit",false) and (maxi(a,b)!=target or m.winner!=(m.a if a>b else m.b)): return false
		var wins:=0
		var diff:=0
		for map in m.maps:
			if not map is Dictionary or int(map.get("map_id",0))<=0 or ids.has(int(map.map_id)): return false
			if not map.has_all(["a","b"]) or int(map.a)==int(map.b): return false
			wins+=int(int(map.a)>int(map.b))
			diff+=int(map.a)-int(map.b)
			ids[int(map.map_id)]=true
			played=true
		if wins!=a or diff!=int(m.round_diff): return false
		if m.final and (m.winner=="" or m.winner!=e.champion or e.runner_up!=(m.b if m.winner==m.a else m.a)): return false
	return played
