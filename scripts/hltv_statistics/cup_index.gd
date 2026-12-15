extends RefCounted

## Statistics used to merge every edition by event title. Keep this projection
## in the validated UI archive only. Never initialise or alter a tournament,
## replay a map or use a pending job's unannounced result.
const Stats=preload("res://scripts/pro_stats.gd")
const Cups=preload("res://scripts/tournaments.gd")
const FIXTURES:=["Regular club fixture","OFFICIAL"]
const ALL:="all"

static func _list(value:Variant)->Array:
	return value if value is Array else []

static func _num(value:Variant)->int:
	if not (value is int or value is float) or not is_finite(float(value)):return -1
	if float(value)<0 or floorf(float(value))!=float(value):return -1
	return int(value)

static func _text(value:Variant)->String:
	return value.strip_edges() if value is String else ""

static func _series(raw:Dictionary,live:bool)->Dictionary:
	# A live job's maps and wins contain only settled map receipts. Its result,
	# future winner, participants, start/end and RNG state are not for display.
	var a:=_text(raw.get("a"))
	var b:=_text(raw.get("b"))
	var winner:="" if live else _text(raw.get("winner"))
	return {"day":_num(raw.get("day")),"a":a,"b":b,"live":live,
		"a_maps":_num(raw.get("wins_a" if live else "a_maps")),
		"b_maps":_num(raw.get("wins_b" if live else "b_maps")),
		"winner":winner if winner in [a,b] else "","final":raw.get("final")==true,
		"forfeit":not live and raw.get("forfeit")==true,"maps":_list(raw.get("maps"))}

static func _snapshot(raw:Dictionary)->Dictionary:
	var title:=_text(raw.get("name"))
	var tier:=_text(raw.get("tier"))
	var edition:=_num(raw.get("edition"))
	var start:=_num(raw.get("start"))
	if title.is_empty() or title in FIXTURES or raw.get("regular")==true or tier.is_empty() or edition<1 or start<1:return {}
	var teams:=_list(raw.get("teams"))
	var table:Variant=raw.get("table")
	var finished:bool=raw.get("finished")==true and raw.get("recovery_blocked")!=true
	var champion:=_text(raw.get("champion")) if finished else ""
	if not teams.is_empty() and champion not in teams:champion=""
	var series:Array=[]
	for row in _list(raw.get("matches")):
		if row is Dictionary and row.get("settlement_rejected")!=true:
			series.append(_series(row,false))
	return {"key":"cup:%s:%d:%d:%s"%[tier,edition,start,title],"name":title,"tier":tier,
		"edition":edition,"start":start,"teams":teams,"table":table if table is Dictionary else {},
		"finalists":_list(raw.get("finalists")),"matches":series,"champion":champion,
		"finished":finished,"blocked":raw.get("recovery_blocked")==true}

static func _day_key(title:String,tier:String,day:int)->String:
	return "%d:%s:%s"%[day,tier,title]

static func _same_pair(a:String,b:String,m:Dictionary)->bool:
	return (a==m.a and b==m.b) or (a==m.b and b==m.a)

static func _matches_map(series:Dictionary,tile:Dictionary,m:Dictionary)->bool:
	if _text(tile.get("map"))!=str(m.map) or not _same_pair(series.a,series.b,m):return false
	var day:=int(m.day)
	# A clocked BO3 can cross midnight; never group on completion date.
	if day!=int(series.day) and not (series.final and day==int(series.day)+1):return false
	var same:bool=series.a==m.a
	return _num(tile.get("a"))==int(m.score_a if same else m.score_b) and _num(tile.get("b"))==int(m.score_b if same else m.score_a)

static func report_id(records:Array,series:Dictionary,tile:Dictionary)->int:
	var found:=-1
	for m in records:
		if _matches_map(series,tile,m):
			if found!=-1:return -1
			found=int(m.id)
	return found

static func _belongs(cup:Dictionary,m:Dictionary)->bool:
	if not cup.teams.is_empty() and (m.a not in cup.teams or m.b not in cup.teams):return false
	for series in cup.matches:
		for tile in series.maps:
			if tile is Dictionary and _matches_map(series,tile,m):return true
		if series.maps.is_empty() and not series.forfeit and int(m.day)==int(series.day) and _same_pair(series.a,series.b,m):return true
	# Some older editions only retained standings. An exact window, title,
	# tier and roster can still identify one edition, but not a series score.
	return cup.matches.is_empty() and cup.teams.size()==3 and int(m.day)>=int(cup.start) and int(m.day)<=int(cup.start)+3

static func _cup_key(m:Dictionary,days:Dictionary)->String:
	var fallback:="maps:"+str(m.event)
	if m.event in FIXTURES:return fallback
	var lookup:=_day_key(str(m.event),str(m.get("tier","")),int(m.day))
	var found:=""
	for cup in days.get(lookup,[]):
		if not _belongs(cup,m):continue
		if not found.is_empty():return fallback
		found=str(cup.key)
	return found if not found.is_empty() else fallback

static func catalog(c:Dictionary,cache:Dictionary)->Dictionary:
	var raw:Variant=c.get("tournaments",{})
	var source:Dictionary=raw if raw is Dictionary else {}
	var cups:Dictionary={}
	for field in ["archive","events"]:
		for item in _list(source.get(field)):
			if not item is Dictionary:continue
			var cup:=_snapshot(item)
			# The retained archive is authoritative over a stale live copy.
			if not cup.is_empty() and not cups.has(cup.key):
				cup.today=int(c.get("day",1))
				cups[cup.key]=cup
	for job in _list(source.get("pending_series")):
		if not job is Dictionary or job.get("regular")==true:continue
		for cup in cups.values():
			if cup.finished or cup.blocked or cup.tier!=job.get("tier") or int(cup.edition)!=_num(job.get("edition")):continue
			cup.matches.append(_series(job,true))
			break
	# Map revision is already part of archive_cache. A forfeit, qualification
	# or champion can change without another map; include public cup facts too.
	var revision:=hash(cups)
	if cache.get("cup_revision")==revision and cache.get("cup_index") is Dictionary and cache.cup_index.has("by_serial") and cache.cup_index.has("days"):
		return cache.cup_index
	var days:Dictionary={}
	for cup in cups.values():
		for i in range(5):
			var key:=_day_key(cup.name,cup.tier,int(cup.start)+i)
			if not days.has(key):days[key]=[]
			days[key].append(cup)
	var index:={"cups":cups,"days":days,"by_map":{},"by_serial":{},"groups":[],"by_key":{},"no_maps":[]}
	for m in cache.valid:
		var serial:=int(m.id)
		index.by_map[serial]=_cup_key(m,days)
		# Store references, not copies: archive_cache already validated unique serials.
		index.by_serial[serial]=m
	# The first live BO1 and a cup decided entirely by forfeits have no
	# official maps yet. Show the real bracket, not fictional map receipts.
	for cup in cups.values():
		var no_maps:bool=not cup.matches.is_empty()
		for series in cup.matches:
			if not series.maps.is_empty() or (not series.live and not series.forfeit):
				no_maps=false
				break
		if no_maps and not stages(cup).is_empty():index.no_maps.append(cup)
	index.groups=groups(index,cache.valid)
	for row in index.groups:index.by_key[row.cup_key]=row
	cache.cup_revision=revision
	cache.cup_index=index
	return index

static func groups(index:Dictionary,maps:Array,filters:Dictionary={})->Array:
	var buckets:Dictionary={}
	for m in maps:
		var key:=str(index.by_map.get(int(m.id),"maps:"+str(m.event)))
		if not buckets.has(key):buckets[key]=[]
		buckets[key].append(m)
	var result:Array=[]
	for key in buckets:
		var records:Array=buckets[key]
		var row:Dictionary=Stats.groups(records,"event")[0]
		row.cup_key=key
		row.cup=index.cups.get(key,{})
		row.records=records
		result.append(row)
	if filters.get("map","")=="" and filters.get("team","")=="" and int(filters.get("days",0))==0:
		for cup in index.no_maps:
			if buckets.has(cup.key) or filters.get("event","") not in ["",cup.name] or filters.get("tier","") not in ["",cup.tier]:continue
			result.append({"cup":cup,"cup_key":cup.key,"name":cup.name,"tier":cup.tier,
				"maps":0,"rounds":0,"players":{},"last_day":0,"records":[]})
	result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		var da:=int(a.last_day) if a.last_day else int(a.cup.get("start",0))
		var db:=int(b.last_day) if b.last_day else int(b.cup.get("start",0))
		if da!=db:return da>db
		if a.name!=b.name:return a.name<b.name
		return a.cup_key<b.cup_key)
	return result

static func title(row:Dictionary)->String:
	var name:=str(row.get("event",row.get("name","")))
	var cup:Dictionary=row.get("cup",{})
	if not cup.is_empty():return "%s  ·  #%d"%[name,cup.edition]
	return name if not name.is_empty() else "Без названия"

static func champion(row:Dictionary)->String:
	return str(row.get("cup",{}).get("champion",""))

# Only render the known series format. A partial/malformed old series
# still keeps its original map reports in the archive below the fallback.
static func _valid_series(series:Dictionary)->bool:
	var target:=2 if series.final else 1
	var a:=int(series.a_maps)
	var b:=int(series.b_maps)
	if a<0 or b<0 or maxi(a,b)>target or a+b>2*target-1:return false
	if series.live or series.forfeit:
		if maxi(a,b)>=target:return false
	elif maxi(a,b)!=target or series.winner!=(series.a if a>b else series.b):return false
	if series.maps.is_empty():return true
	if series.maps.size()!=a+b:return false
	var wins:=0
	for tile in series.maps:
		if not tile is Dictionary or _text(tile.get("map")).is_empty():return false
		var x:=_num(tile.get("a"))
		var y:=_num(tile.get("b"))
		if x<0 or y<0 or x==y:return false
		wins+=int(x>y)
	return wins==a

# The current professional format is three round-robin BO1s and one BO3.
# Use the model's actual pair order and tie-break, not aggregate map wins.
static func stages(cup:Dictionary)->Dictionary:
	if cup.is_empty() or cup.teams.size()!=3 or cup.blocked or cup.matches.is_empty():return {}
	var seen:Dictionary={}
	for tag in cup.teams:
		if _text(tag).is_empty() or seen.has(tag):return {}
		seen[tag]={"wins":0,"losses":0}
		var record:Variant=cup.table.get(tag)
		if not record is Dictionary or _num(record.get("wins"))<0 or _num(record.get("losses"))<0:return {}
		var diff:Variant=record.get("round_diff")
		if not (diff is int or diff is float) or not is_finite(float(diff)) or float(diff)!=floorf(float(diff)):return {}
	var group:Array=[]
	var final:Dictionary={}
	for i in range(Cups.PAIRS.size()):
		var pair:Array=Cups.PAIRS[i]
		var a:=str(cup.teams[int(pair[0])])
		var b:=str(cup.teams[int(pair[1])])
		group.append({"a":a,"b":b,"day":int(cup.start)+i,"scheduled":true})
	for series in cup.matches:
		if series.a not in seen or series.b not in seen or series.a==series.b or not _valid_series(series):return {}
		if series.final:
			if not final.is_empty() or int(series.day)!=int(cup.start)+3:return {}
			final=series
		else:
			var slot:=int(series.day)-int(cup.start)
			if slot<0 or slot>=group.size() or not group[slot].has("scheduled"):return {}
			if not _same_pair(series.a,series.b,group[slot]):return {}
			group[slot]=series
			if not series.live:
				for tag in [series.a,series.b]:
					if tag==series.winner:seen[tag].wins+=1
					else:seen[tag].losses+=1
	# Do not display a made-up future fixture for a missing historic round.
	for tag in seen:
		if seen[tag].wins!=cup.table[tag].wins or seen[tag].losses!=cup.table[tag].losses:return {}
	if cup.finished and (final.is_empty() or final.live):return {}
	if not cup.finished and not final.is_empty() and not final.live:return {}
	if not cup.champion.is_empty() and cup.champion!=final.get("winner"):return {}
	if final.is_empty() and int(cup.today)>int(cup.start)+3:return {}
	for row in group:
		if row.has("scheduled") and (not final.is_empty() or int(row.day)<int(cup.today)):return {}
		if row.get("live",false) and (cup.finished or not final.is_empty()):return {}
	var order:=Cups.standings(cup)
	var qualified:Array=cup.finalists
	if not final.is_empty():qualified=[final.a,final.b]
	if qualified.size()==2:
		if not (order[0] in qualified and order[1] in qualified):return {}
		qualified=order.slice(0,2)
	else:qualified=[]
	return {"group":group,"order":order,"qualified":qualified,"final":final}
