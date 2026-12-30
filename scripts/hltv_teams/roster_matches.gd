extends RefCounted

## Read-only, page-local membership snapshot. Never infer yesterday's roster
## from a nickname, FACEIT slot, the original seed five or a current teammate.
const Dossier = preload("res://scripts/identity_pro_dossier.gd")
const Stats = preload("res://scripts/pro_stats.gd")
const Cups = preload("res://scripts/tournaments.gd")

var _current: Dictionary = {}

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _array(value: Variant) -> Array:
	return value if value is Array else []

static func _number(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)): return -1
	return int(value) if float(value) == floorf(float(value)) else -1

func _init(career: Dictionary) -> void:
	var day := _number(career.get("day"))
	if day < 1: return
	var claims := Dossier.memberships(career)
	var clubs := _dict(_dict(career.get("club_market")).get("clubs"))
	for tag in clubs:
		for raw in _array(_dict(clubs[tag]).get("roster")):
			var deal := _dict(raw)
			var id := str(deal.get("id",""))
			var start := _number(deal.get("signed_day"))
			# Renewals keep signed_day; a new transfer, even back, resets it.
			if start < 1 or start > day or _number(deal.get("end")) <= day: continue
			if _dict(claims.get(id)).get("team") == tag:
				_current[id] = {"tag":tag,"start":start}
	var human := _dict(claims.get("you"))
	if human.get("status") != "ACTIVE": return
	var since := _human_start(career,str(human.team),day)
	if since > 0: _current["you"] = {"tag":human.team,"start":since}

func start_for(tag:String,id:String)->int:
	var stint:=_dict(_current.get(id))
	return int(stint.start) if stint.get("tag")==tag else 0

static func _human_start(career: Dictionary,tag: String,day: int) -> int:
	var pro := _dict(career.get("pro_career"))
	var start := _number(_dict(pro.get("contract")).get("start"))
	if start < 1 or start > day: return 0
	if not _dict(pro.get("loan")).is_empty(): return start
	# On return, the parent contract is restored with its *old* start.
	# Never count the period before a loan or guess its end from a duration.
	var last_loan := _number(pro.get("last_loan_day"))
	var returned := 0
	for raw in _array(_dict(career.get("dynamic_career")).get("events")):
		var event := _dict(raw)
		if event.get("kind") != "LOAN ENDED" or event.get("detail") != tag: continue
		var date := _number(event.get("day"))
		if date >= start and date <= day: returned = maxi(returned,date)
	if last_loan >= start and returned < last_loan: return 0
	return maxi(start,returned)

# Index references once per existing validated HLTV archive revision. Membership
# is deliberately NOT cached here: same-day transfers need a fresh start date.
static func _index(cache: Dictionary) -> Dictionary:
	var archive := _dict(cache.get("archive"))
	if not archive.get("maps") is Array: return {}
	var raw: Array = archive.maps
	var maps: Array = cache.valid
	var serial := _number(archive.get("serial",raw.size()))
	var discarded := _number(archive.get("discarded",0))
	if serial < 0 or discarded < 0 or (raw.is_empty() and not archive.has("serial")): return {}
	var by_club := {}
	var valid_ids := {}
	var first_day := 2147483647
	for m in maps:
		first_day = mini(first_day,int(m.day))
		if raw.size() != maps.size(): valid_ids[int(m.id)] = true
		for tag in [m.a,m.b]:
			if not by_club.has(tag): by_club[tag] = []
			by_club[tag].append(m)
	# The rolling map limit can split the first retained day, even a BO3.
	# A missing middle/suffix is not equivalent to a known discarded prefix.
	if serial > raw.size() + discarded: return {}
	var cutoff := first_day if discarded > 0 else 0
	var uncertain := {}
	if raw.size() != maps.size():
		for record in raw:
			var m := _dict(record)
			if valid_ids.has(_number(m.get("id"))): continue
			var date := _number(m.get("day"))
			if date < 1: date = 2147483647
			if not m.get("a") is String or not m.get("b") is String or m.a.is_empty() or m.b.is_empty():
				cutoff = maxi(cutoff,date)
			else:
				for tag in [m.a,m.b]: uncertain[tag] = maxi(int(uncertain.get(tag,0)),date)
	return {"clubs":by_club,"cutoff":cutoff,"uncertain":uncertain}

static func _fixture(m: Dictionary,side: int) -> String:
	# A saved series identifier outranks the schedule. pro_stats.id itself
	# identifies just one map. Both regular paths are strictly single-map.
	for field in ["series_id","match_id"]:
		var id: Variant = m.get(field)
		if id is String and not id.strip_edges().is_empty(): return field+":"+id
		if _number(id) > 0: return field+":"+str(int(id))
	if m.event in ["OFFICIAL","Regular club fixture"]: return "bo1:"+str(int(m.id))
	# Cups._start creates one event per tier; PAIRS plays one pair per day.
	# The BO3 final is a separate day, and may use a different five on each map.
	var opponent := str(m.b if side == 0 else m.a)
	var key := "%s/%s/%d/%s" % [m.event,m.tier,int(m.day),opponent]
	return ("cup:" if m.event in Cups.TITLES else "legacy:")+key

func annotate(cache: Dictionary,tag: String,lineup: Array) -> void:
	if not cache.has("roster_fixtures"): cache["roster_fixtures"] = _index(cache)
	var index: Dictionary = cache.roster_fixtures
	if index.is_empty(): return
	var cutoff := maxi(int(index.cutoff),int(index.uncertain.get(tag,0)))
	var seen := {}
	for member in lineup:
		var start:=start_for(tag,member.id)
		if start==0: continue
		member.stint_start = start
		if start > cutoff: seen[member.id] = {}
	if seen.is_empty(): return
	for m in index.clubs.get(tag,[]):
		var side := 0 if m.a == tag else 1
		var fixture := _fixture(m,side)
		for row in m.rows:
			var id: String = row[Stats.ID]
			if int(row[Stats.SIDE]) != side or not seen.has(id): continue
			if int(m.day) < int(_current[id].start): continue
			# Unknown legacy formats cannot distinguish a replay from a BO3.
			if fixture.begins_with("legacy:") and seen[id].has(fixture):
				seen.erase(id)
				continue
			seen[id][fixture] = true
	for member in lineup:
		if seen.has(member.id): member.club_matches = seen[member.id].size()
