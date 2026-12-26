extends RefCounted

## Read-only series receipts. The cup edition + scheduled fixture identifies
## the BO3; a validated pro_stats serial identifies just one map. No replay.
const Cups=preload("res://scripts/hltv_statistics/cup_index.gd")
const Meta=preload("res://scripts/hltv_statistics/map_meta.gd")
const Stats=preload("res://scripts/pro_stats.gd")

static func key(edition:String,series:Dictionary)->String:
	var a:=str(series.a)
	var b:=str(series.b)
	return JSON.stringify([edition,int(series.day),bool(series.final),a if a<b else b,b if a<b else a])

static func _latest(a:Dictionary,b:Dictionary)->bool:
	if int(a.day)!=int(b.day):return int(a.day)>int(b.day)
	if int(a.stamp)!=int(b.stamp):return int(a.stamp)>int(b.stamp)
	if int(a.id)!=int(b.id):return int(a.id)>int(b.id)
	return str(a.key)<str(b.key)

static func _index_map(m:Dictionary,edition:String,registries:Dictionary)->void:
	var serial:=int(m.id)
	registries.records[serial]=m
	if not edition.begins_with("cup:"):return
	if not registries.editions.has(edition):registries.editions[edition]=[]
	registries.editions[edition].append(m)

static func _fixture(cup:Dictionary,s:Dictionary,records:Array)->Dictionary:
	# Titles alone are never evidence for a series. Bind the exact edition,
	# known sides, scheduled day, phase, score and unique map receipt.
	var games:Array=[]
	for tile in s.maps:
		var id:=Cups.report_id(records,s,tile)
		games.append({"id":id,"map":str(tile.map),"a":int(tile.a),"b":int(tile.b)})
	return {"key":key(cup.key,s),"cup_key":cup.key,"event":cup.name,"tier":cup.tier,
		"day":int(s.day),"scheduled_day":int(s.day),"stamp":-1,"a":str(s.a),"b":str(s.b),
		"a_maps":int(s.a_maps),"b_maps":int(s.b_maps),"games":games,"winner":str(s.winner),
		"length":3 if s.final else 1,"final":bool(s.final),"id":0,"map":""}

static func _single(m:Dictionary)->Dictionary:
	var won:=int(m.score_a)>int(m.score_b)
	var id:=int(m.id)
	return {"key":"map:%d"%id,"cup_key":"","event":str(m.event),"tier":str(m.tier),
		"day":Meta.end_day(m),"scheduled_day":int(m.day),"stamp":-1,"a":str(m.a),"b":str(m.b),
		"a_maps":int(won),"b_maps":int(not won),"games":[{"id":id,"map":str(m.map),"a":int(m.score_a),"b":int(m.score_b)}],
		"winner":m.a if won else m.b,"length":1,"final":false,"id":id,"map":str(m.map)}

static func _confirm_maps(s:Dictionary,registries:Dictionary,claims:Dictionary)->void:
	var usable:=0
	var last:Dictionary={}
	for game in s.games:
		var id:=int(game.id)
		# Two tiles claiming the same serial (including across different
		# fixtures) do not get two votes or a guessed replacement.
		if id<=0 or int(claims.get(id,0))!=1 or not registries.records.has(id):
			game.id=-1
			continue
		usable+=1
		var m:Dictionary=registries.records[id]
		if last.is_empty() or Meta.latest_first(m,last):last=m
	s.present=usable
	s.ended=usable>0 and usable==s.games.size() and usable==int(s.a_maps)+int(s.b_maps)
	if not last.is_empty():
		if s.ended:
			s.day=Meta.end_day(last)
			s.stamp=Meta.Order.end_stamp(last)
		s.id=int(last.id)
		s.map=str(last.map)
	elif not s.games.is_empty():
		s.map=str(s.games[0].map)

static func catalog(c:Dictionary,cache:Dictionary,cup_index:Dictionary={})->Dictionary:
	var cups:Dictionary=cup_index if not cup_index.is_empty() else cache.get("cup_index",{})
	if cups.is_empty():cups=Cups.catalog(c,cache)
	var known:Dictionary=cache.get("series_reports",{})
	if not known.is_empty() and is_same(known.cup_source,cups):return known
	var registry:={"cup_source":cups,"by_key":{},"result_keys":{},"by_club":{},"records":{},"editions":{}}
	for m in cache.valid:
		_index_map(m,str(cups.by_map.get(int(m.id),"")),registry)
	for m in Stats.ClubMaps.reserve(cache,int(c.get("day",1))):
		# The club reserve cannot contribute to global statistics. Use it
		# only as a report, and only if the exact edition is still provable.
		_index_map(m,Cups._cup_key(m,cups.get("days",{})),registry)

	var rows:Array=[]
	var claimed_maps:Dictionary={}
	var fixtures:Dictionary={}
	for cup:Dictionary in cups.cups.values():
		if cup.blocked:continue
		for s:Dictionary in cup.matches:
			if s.live or s.forfeit or not Cups._valid_series(s):continue
			if int(s.day)<int(cup.start) or int(s.day)>int(c.get("day",1)):continue
			if str(s.a).is_empty() or str(s.b).is_empty() or s.a==s.b:continue
			if s.a not in cup.teams or s.b not in cup.teams:continue
			var known_key:=key(cup.key,s)
			fixtures[known_key]=int(fixtures.get(known_key,0))+1
			var entry:=_fixture(cup,s,registry.editions.get(cup.key,[]))
			rows.append(entry)
			for game in entry.games:
				var id:=int(game.id)
				if id>0:claimed_maps[id]=int(claimed_maps.get(id,0))+1

	# Regular pro fixtures are always BO1. Unknown legacy records without
	# a confirmed cup entry stay in the separately available map archive.
	for m:Dictionary in registry.records.values():
		if m.event not in Cups.FIXTURES or claimed_maps.has(int(m.id)):continue
		rows.append(_single(m))
		claimed_maps[int(m.id)]=1
	for s:Dictionary in rows:
		if int(fixtures.get(s.key,1))!=1:continue
		_confirm_maps(s,registry,claimed_maps)
		registry.by_key[s.key]=s
		for tile in s.games:
			if int(tile.id)>0:registry.result_keys[int(tile.id)]=s.key
		for tag in [s.a,s.b]:
			if not registry.by_club.has(tag):registry.by_club[tag]=[]
			registry.by_club[tag].append(s)
	for entries:Array in registry.by_club.values():entries.sort_custom(_latest)
	cache.series_reports=registry
	return registry

static func playable_maps(registry:Dictionary,s:Dictionary)->Array:
	var result:Array=[]
	if s.is_empty() or s.games.is_empty() or int(s.a_maps)+int(s.b_maps)!=s.games.size():return result
	var seen:Dictionary={}
	for tile in s.games:
		var id:=int(tile.id)
		if id<=0 or seen.has(id) or not registry.records.has(id):return []
		seen[id]=true
		result.append(registry.records[id])
	return result

static func for_club(registry:Dictionary,tag:String,limit:int=-1)->Array:
	var result:Array=[]
	var entries:Array=registry.by_club.get(tag,[])
	for i in range(entries.size() if limit<0 else mini(limit,entries.size())):
		var s:Dictionary=entries[i]
		var home:bool=s.a==tag
		var view:=s.duplicate()
		view.opponent=s.b if home else s.a
		view.won=s.winner==tag
		view.score="%d:%d"%[s.a_maps if home else s.b_maps,s.b_maps if home else s.a_maps]
		view.time=Meta.time_text(registry.records[s.id]) if s.ended and int(s.id)>0 else "—"
		var games:Array=[]
		for game in s.games:
			var own:=int(game.a if home else game.b)
			var other:=int(game.b if home else game.a)
			games.append({"id":game.id,"map":game.map,"score":"%d:%d"%[own,other],"won":own>other})
		view.games=games
		result.append(view)
	return result

static func optional_counts(records:Array,tag:String)->Dictionary:
	var players:Dictionary={}
	for m:Dictionary in records:
		var side:=0 if m.a==tag else 1
		for row:Array in m.rows:
			if int(row[Stats.SIDE])!=side:continue
			var id:=str(row[Stats.ID])
			if not players.has(id):players[id]={}
			var totals:Dictionary=players[id]
			for col in [Stats.OPENING_WINS,Stats.OPENING_LOSSES,Stats.MULTI,Stats.CLUTCH_WINS,Stats.FLASH_ASSISTS]:
				var previous:Variant=totals.get(col,0)
				var value:Variant=row[col] if row.size()>col else null
				var valid:bool=(value is int or value is float) and is_finite(float(value)) and float(value)>=0.0 and floorf(float(value))==float(value)
				totals[col]=int(previous)+int(value) if previous!=null and valid else null
	return players
