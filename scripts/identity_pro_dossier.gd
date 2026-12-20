extends RefCounted
const Evidence = preload("res://scripts/identity_pro_evidence.gd")

# Read-only public professional evidence; no FACEIT UID, slot, hidden owner,
# follower count, skill or current account stats contribute to this report.
static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _array(value: Variant) -> Array:
	return value if value is Array else []

static func _int(value: Variant) -> bool:
	if value is int: return true
	return value is float and is_finite(value) and value==floorf(value)

static func _nonnegative(value: Variant) -> int:
	return int(value) if _int(value) and float(value)>=0.0 else 0

static func _active(deal: Dictionary,day: int,start_key: String) -> bool:
	return _int(deal.get(start_key)) and _int(deal.get("end")) and int(deal[start_key])<=day and day<int(deal["end"])

static func _claim(claims: Dictionary,id: String,team: String,role: String) -> void:
	if claims.has(id): claims[id]={"status":"CONFLICT"}
	else: claims[id]={"status":"ACTIVE","team":team,"role":role}

static func memberships(c: Dictionary) -> Dictionary:
	var day := int(c.get("day",1))
	var clubs := _dict(_dict(c.get("club_market")).get("clubs"))
	var retired := _dict(_dict(c.get("npc_generations")).get("retired"))
	var claims := {}
	for tag in clubs:
		if not tag is String or tag.is_empty(): continue
		for raw in _array(_dict(clubs[tag]).get("roster")):
			var deal := _dict(raw)
			var id: Variant=deal.get("id")
			if not Evidence.person_id(id) or not _active(deal,day,"signed_day"): continue
			_claim(claims,id,tag,str(deal.get("role","")))
	var deal := _dict(_dict(c.get("pro_career")).get("contract"))
	var tag := str(deal.get("tag",""))
	if not tag.is_empty() and _active(deal,day,"start"):
		if not clubs.has(tag) or claims.has("you"): claims["you"]={"status":"CONFLICT"}
		else: _claim(claims,"you",tag,str(deal.get("role",c.get("preferred_role",""))))
	elif claims.has("you"): claims["you"]={"status":"CONFLICT"}
	for id in retired:
		if id!="you" and claims.has(id): claims[id]={"status":"CONFLICT"}
	for raw in _array(c.get("faceit_players")):
		var person := _dict(raw)
		var id := str(person.get("id",""))
		if id!="you" and person.has("retired_day") and claims.has(id): claims[id]={"status":"CONFLICT"}
	return claims

static func membership(c: Dictionary,id: String) -> Dictionary:
	if not Evidence.person_id(id): return {"status":"UNKNOWN"}
	return _dict(memberships(c).get(id,{"status":"NONE"}))

# One read-only archive projection for HLTV and the person dossier.
# Ambiguous serials are excluded in their entirety, never rewritten.
static func valid_maps(c: Dictionary,inventory: Variant=null) -> Array:
	var maps := _array(_dict(c.get("pro_stats")).get("maps"))
	# A success proves the entire batch meets the same evidence rules. Native
	# never filters a row by itself: reordered or unusual saves get the full
	# validator below. Do not copy the career, including on the fallback.
	if maps.size()>=24 and OS.get_environment("NR_ENABLE_NATIVE_OFFICIAL_MAPS")=="1":
		if ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"official_maps_all_valid_v1"):
			if ClassDB.class_call_static(&"NRNativeCoreV1",&"official_maps_all_valid_v1",maps,int(c.get("day",1)))==true:
				# The original returns a new untyped list of the same dictionaries.
				var accepted: Array=[]
				accepted.append_array(maps)
				if inventory is Dictionary: _proven_inventory(accepted,inventory)
				return accepted
	var serials := {}
	var count_lists:=inventory is Dictionary
	var people: Dictionary={}
	var club_days: Dictionary={}
	for raw in maps:
		var m := _dict(raw)
		if _int(m.get("id")) and int(m["id"])>0:
			var serial := int(m["id"])
			serials[serial]=int(serials.get(serial,0))+1
	var out: Array=[]
	var today := int(c.get("day",1))
	# Only the pure String identity predicate is memoized within this
	# validation pass. Per-map duplicates, sides and evidence are still checked.
	var person_ids: Dictionary={}
	for raw in maps:
		var m := _dict(raw)
		if not _int(m.get("id")) or int(serials.get(int(m["id"]),0))!=1: continue
		if not _int(m.get("day")) or int(m["day"])<1 or int(m["day"])>today: continue
		if not _int(m.get("score_a")) or not _int(m.get("score_b")) or not _int(m.get("rounds")): continue
		var a := int(m["score_a"])
		var b := int(m["score_b"])
		if a<0 or b<0 or a==b or int(m["rounds"])!=a+b: continue
		var metadata_ok := true
		for key in ["a","b","tier","event","map"]:
			if not m.get(key) is String: metadata_ok=false
		if not metadata_ok or m["a"].is_empty() or m["b"].is_empty() or m["a"]==m["b"]: continue
		var rows := _array(m.get("rows"))
		if rows.size()!=10: continue
		# Validate the compact archival rows directly, using exactly the same
		# person, side, numeric and duplicate constraints as board_valid.
		# Avoid constructing 10 transient dictionaries for every official map.
		var seen := {}
		var side_a := 0
		var valid := true
		for p in rows:
			if not p is Array or p.size()<11 or not p[1] is String or not p[10] is String:
				valid=false
				break
			var id: Variant=p[0]
			var side: Variant=p[2]
			var rating: Variant=p[9]
			if not id is String or seen.has(id) or not _int(side) or (int(side)!=0 and int(side)!=1):
				valid=false
				break
			var public_id: Variant=person_ids.get(id)
			if public_id==null:
				public_id=Evidence.person_id(id)
				person_ids[id]=public_id
			if not public_id or not (rating is int or rating is float) or not is_finite(float(rating)) or float(rating)<0.0:
				valid=false
				break
			for i in range(3,9):
				# Official rows already store these counters as ints. Integral
				# finite floats from imported/JSON archives follow the same rule.
				var counter: Variant=p[i]
				if counter is int:
					if counter>=0: continue
				elif counter is float and counter>=0.0 and is_finite(counter) and counter==floorf(counter):
					continue
				valid=false
				break
			if not valid: break
			seen[id]=true
			if int(side)==0: side_a+=1
		if not valid or side_a!=5: continue
		out.append(m)
		if count_lists:
			# Merge the already checked IDs only for a map accepted in full.
			# The header needs counts, not a second complete ratings table.
			people.merge(seen)
			var day:=int(m["day"])
			var home: String=m["a"]
			var away: String=m["b"]
			club_days[home]=maxi(int(club_days.get(home,0)),day)
			club_days[away]=maxi(int(club_days.get(away,0)),day)
	if count_lists:
		_publish_inventory(inventory,people.size(),club_days)
	return out

# Only reached after proving every row valid. Gather real, unique IDs and
# last home/away appearances from the same records, not the current roster.
static func _proven_inventory(maps: Array,inventory: Dictionary) -> void:
	var people: Dictionary={}
	var club_days: Dictionary={}
	for m: Dictionary in maps:
		for row: Array in m["rows"]:
			people[row[0]]=true
		var day:=int(m["day"])
		var home: String=m["a"]
		var away: String=m["b"]
		club_days[home]=maxi(int(club_days.get(home,0)),day)
		club_days[away]=maxi(int(club_days.get(away,0)),day)
	_publish_inventory(inventory,people.size(),club_days)

static func _publish_inventory(inventory: Dictionary,people: int,club_days: Dictionary) -> void:
	var clubs:=club_days.keys()
	# Identical to the team's archive grouping: last day, then tag.
	clubs.sort_custom(func(a:String,b:String)->bool:
		return int(club_days[a])>int(club_days[b]) if club_days[a]!=club_days[b] else a<b)
	inventory["players"]=people
	inventory["teams"]=clubs

# Membership and honours are career-wide, even when a profile shows a
# filtered subset of the validated archive. This step does not walk any maps.
static func career_context(c: Dictionary,id: String) -> Dictionary:
	if not Evidence.person_id(id): return {}
	var stats := _dict(c.get("pro_stats"))
	var out := {"maps":0,"verified_maps":0,"legacy_maps":0,"wins":0,"rating_sum":0.0,"rating":0.0,"tiers":{"T1":0,"T2":0,"T3":0},"discarded":_nonnegative(stats.get("discarded")),"membership":membership(c,id),"honors":{}}
	var honors := _dict(_dict(_dict(c.get("annual_awards")).get("honors")).get(id))
	for key in ["titles","mvps","top20","number_one"]:
		out["honors"][key]=_nonnegative(honors.get(key))
	return out

static func build(c: Dictionary,id: String) -> Dictionary:
	var out:=career_context(c,id)
	if out.is_empty(): return {}
	for m in valid_maps(c):
		for personal in m["rows"]:
			if personal[0]!=id: continue
			out["maps"]+=1
			var verified: bool=_int(m.get("person_evidence_version")) and int(m["person_evidence_version"])==1
			out["verified_maps"]+=int(verified)
			out["legacy_maps"]+=int(not verified)
			out["wins"]+=int((int(personal[2])==0)==(int(m["score_a"])>int(m["score_b"])))
			out["rating_sum"]+=float(personal[9])
			var tier := str(m.get("tier",""))
			if out["tiers"].has(tier): out["tiers"][tier]+=1
			break
	if int(out["maps"])>0: out["rating"]=float(out["rating_sum"])/float(out["maps"])
	return out
