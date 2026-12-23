extends RefCounted
const Dates = preload("res://scripts/career_dates.gd")

static func next_saturday(day: int) -> int:
	return day+1+posmod(5-Dates.weekday(day+1),7)

static func human_index(e: Dictionary) -> int:
	var teams: Array = e.get("teams",[])
	for i in range(teams.size()):
		if teams[i].get("key","")=="player": return i
	return -1

static func best_of(e: Dictionary) -> int:
	return 3 if int(e.get("round",0))==1 and int(e.get("final_bo",1))==3 else 1

static func player_reserve(e: Dictionary,day: int) -> int:
	if e.is_empty() or int(e.get("day",-1))!=day: return 0
	var human := human_index(e)
	if human<0: return 0
	if int(e.get("round",0))==1 and not human in e.get("finalists",[]): return 0
	return best_of(e)

static func map_order(maps: Array,seed: int) -> Array:
	var result := maps.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in range(result.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var old: Variant = result[i]
		result[i]=result[j]
		result[j]=old
	return result

static func series_done(wins_a: int,wins_b: int,bo: int) -> bool:
	return maxi(wins_a,wins_b)>=floori(float(bo)/2.0)+1

static func reserved_mix(e: Dictionary,key: String,day: int) -> bool:
	return not key.is_empty() and int(e.get("day",-1))==day and key in e.get("reserved",{}).values()

# A missing offset identifies a saved weekend bracket.
static func final_day(event: Dictionary) -> int:
	return int(event.get("start",0))+int(event.get("final_offset",7))

const CLOSE := 22*60
const SERIES := ["FACEIT Community Cup","ESEA Open","ESL Open Cup","FACEIT Fast Cup","FACEIT Community Clash","Challengermode Cup"]
const AWARDS := [150,90,240,150,90,240]

static func edition(start: int) -> Dictionary:
	var index:=posmod(floori(float(start-3)/2.0),SERIES.size())
	return {"name":SERIES[index],"start":start,"prize":AWARDS[index],"final_offset":1,"final_bo":1 if index in [3,4] else 3}

static func upcoming(c: Dictionary) -> Array:
	var day:=int(c["day"])
	var first:=day+1
	if int(c.get("calendar",{}).get("minute",0))>=CLOSE: first+=1
	var current: Dictionary=c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{})
	if not current.is_empty(): first=maxi(first,final_day(current)+1)
	first+=posmod(1-first,2)
	return [first,first+2,first+4]

static func fixture(e: Dictionary) -> String:
	var human:=human_index(e)
	var final:=int(e.get("round",0))==1
	var other:=human^1
	if final:
		var pair: Array=e.get("finalists",[])
		other=int(pair[1] if int(pair[0])==human else pair[0]) if pair.size()==2 else -1
	var rival: String=str(e["teams"][other]["name"]) if other>=0 and other<e.get("teams",[]).size() else "соперник не определён"
	return "%s BO%d  ·  %s 18:00  ·  %s"%["Финал" if final else "Полуфинал",best_of(e),Dates.date_text(int(e["day"])),rival]
