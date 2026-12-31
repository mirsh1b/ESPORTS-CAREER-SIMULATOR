extends RefCounted
const EvidenceRules=preload("res://scripts/ranked_match_rules.gd")

# Read-only adapter for personal encounters. Private stamps authenticate the
# participant and account keys; the projection contains only scoreboard facts.
const Recognition = preload("res://scripts/identity_recognition.gd")
const Rating = preload("res://scripts/match_rating_v2.gd")
const ColdArchive = preload("res://scripts/cold_match_archive.gd")

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _key(value: Variant) -> bool:
	return value is String and not value.is_empty() and value==value.strip_edges()

static func _day(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=1.0 and float(value)<=2147483647.0 and floor(float(value))==float(value)

# Only complete, stamped, positive-day archive cards are accepted. No guesses
# from names or current inventory; partial/old cards remain unknown.
static func read_match(c: Dictionary, observer: String, event: String, as_of_day: int) -> Dictionary:
	if not _key(observer): return {}
	# This prepared value is fresh and may be consumed without copying it.
	return _observer_view(_prepare_match(c,event,as_of_day),observer,false)

# Internal settlement-only snapshot. Authenticate and decode the ten rows
# once, before projecting separate observer views. Never persist this value
# or expose its operator lookup to the UI.
static func _prepare_match(c: Dictionary,event: String,as_of_day: int,score_targets: Dictionary={}) -> Dictionary:
	if not event.is_valid_int() or int(event)<1 or str(int(event))!=event: return {}
	var archive:=_dict(c.get("profile_match_archive"))
	var card:=_dict(_dict(archive.get("maps")).get(event))
	var archived: Dictionary={}
	if card.is_empty():
		archived=ColdArchive.record_for(archive,event)
		card=_dict(archived.get("card"))
	if card.is_empty() or EvidenceRules.invalid_legacy(card): return {}
	var day: Variant=card.get("day")
	if not _day(day) or int(day)>as_of_day: return {}
	var board: Variant=card.get("scoreboard")
	var stamps:=_dict(archived.get("identity")) if not archived.is_empty() else _dict(_dict(archive.get("identity_by_match")).get(event))
	if not board is Array or board.size()!=10 or stamps.size()!=10: return {}
	var ids: Dictionary={}
	var operators: Dictionary={}
	var accounts: Dictionary={}
	var sides: Array[int]=[0,0]
	var board_uids: Array[String]=[]
	# Prior-match comparisons only read the current board's accounts.
	# Authenticate the entire previous board, including unrelated opponents,
	# but keep just their side for operator lookup and duplicate detection.
	var scores_only:=not score_targets.is_empty()
	var fields:=["rating","kills","headshots"] if scores_only else ["rating","kills","deaths","assists","damage","headshots"]
	for raw in board:
		if not raw is Dictionary: return {}
		var id: Variant=raw.get("id")
		var name: Variant=raw.get("name")
		var team: Variant=raw.get("team")
		if not _key(id) or not _key(name) or ids.has(id): return {}
		if not (team is int or team is float) or (float(team)!=0.0 and float(team)!=1.0): return {}
		ids[id]=true
		sides[int(team)]+=1
		var stamp:=_dict(stamps.get(id))
		var uid: Variant=stamp.get("account_uid")
		var operator: Variant=stamp.get("operator_id")
		if not _key(uid) or not _key(operator) or accounts.has(uid) or operators.has(operator): return {}
		if not _key(stamp.get("nick")) or stamp["nick"]!=name: return {}
		operators[operator]=uid
		if scores_only and not score_targets.has(uid):
			accounts[uid]={"team":int(team)}
			continue
		var role: Variant=raw.get("role","")
		var visible: Dictionary={"name":name,"role":role if _key(role) else "","team":int(team)}
		for key in fields:
			var value: Variant=raw.get(key)
			if (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0: visible[key]=float(value)
		var version:=Rating.recorded_version(raw)
		if visible.has("rating") and version>0: visible["rating_model_version"]=version
		else: visible.erase("rating")
		accounts[uid]=visible
		if not scores_only: board_uids.append(uid)
	if sides!=[5,5]: return {}
	# Only teammates heard a team incident. No silence-based inference,
	# no enemy replies, hidden effects, or private operator information.
	var replies: Variant=archived.get("dialogue",[]) if not archived.is_empty() else _dict(archive.get("dialogue_by_match")).get(event,[])
	if not scores_only and replies is Array:
		for reply in replies:
			if not reply is Array or reply.size()!=4: continue
			if not _index(reply[0]) or not _index(reply[1]) or reply[0]==reply[1] or not _day(reply[2]): continue
			var speaker: String=board_uids[int(reply[0])]
			var target: String=board_uids[int(reply[1])]
			if accounts[speaker]["team"]!=accounts[target]["team"]: continue
			var action: Variant=reply[3]
			if not action is String or not action in ["FOCUS","CALM","RUDE","GRIEF","DUEL"]: continue
			var observed: Array=accounts[target].get("responses",[])
			if not observed.has(action): observed.append(action)
			accounts[target]["responses"]=observed
	var map_name: Variant=card.get("map","")
	return {"event":event,"day":int(day),"map":map_name if _key(map_name) else "","accounts":accounts,"operators":operators}

# Each consumer gets a detached projection when sharing a prepared match.
# The opposing team's private responses and the observer's own row never
# cross this boundary, just as in the original single-observer reader.
static func _observer_view(prepared: Dictionary,observer: String,detached: bool=true) -> Dictionary:
	if prepared.is_empty() or not _key(observer): return {}
	var own_uid: String=prepared["operators"].get(observer,"")
	if own_uid.is_empty(): return {}
	var source: Dictionary=prepared["accounts"]
	var own_team: int=source[own_uid]["team"]
	var accounts: Dictionary=source.duplicate(true) if detached else source
	accounts.erase(own_uid)
	for uid in accounts:
		var row: Dictionary=accounts[uid]
		if int(row["team"])!=own_team: row.erase("responses")
	return {"event":prepared["event"],"day":prepared["day"],"map":prepared["map"],"accounts":accounts,"own_team":own_team}

# Cache exists only on the stack of a single settled match, with a fixed
# as_of_day. Failed authentication is cached as an empty dictionary too.
static func _settlement_view(c: Dictionary,observer: String,event: String,as_of_day: int,cache: Dictionary) -> Dictionary:
	if not cache.has(event): cache[event]=_prepare_match(c,event,as_of_day)
	return _observer_view(cache[event],observer)

# Private diary inference only needs scoreboard fields for actual teammates
# who played with this observer again. Do not copy all ten accounts and
# their dialogue into a temporary public view for every past encounter.
static func _sample_teammates(c: Dictionary,observer: String,event: String,as_of_day: int,cache: Dictionary,targets: Dictionary,score_targets: Dictionary={}) -> void:
	if not cache.has(event): cache[event]=_prepare_match(c,event,as_of_day,score_targets)
	var prepared: Dictionary=cache[event]
	if prepared.is_empty() or not _key(observer): return
	var own: String=prepared["operators"].get(observer,"")
	if own.is_empty(): return
	var accounts: Dictionary=prepared["accounts"]
	var side: int=accounts[own]["team"]
	for uid in targets:
		if uid==own or not accounts.has(uid): continue
		var row: Dictionary=accounts[uid]
		if row["team"]!=side: continue
		# All projected fields other than responses are immutable scalars.
		var sample:=row.duplicate()
		sample.erase("responses")
		sample["map"]=prepared["map"]
		targets[uid][prepared["day"]]=sample

static func _index(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0 and float(value)<=9.0 and floor(float(value))==float(value)

# Callers supply their own recent history (human/NPC). Even a foreign history
# entry cannot grant access: read_match rechecks the frozen observer operator.
static func recent(c: Dictionary, observer: String, history: Array, as_of_day: int) -> Array:
	var result: Array=[]
	var seen: Dictionary={}
	for raw in history:
		if not raw is Dictionary: continue
		var event: Variant=raw.get("profile_match_id")
		if not _key(event) or seen.has(event): continue
		seen[event]=true
		var match_view:=read_match(c,observer,event,as_of_day)
		if not match_view.is_empty(): result.append(match_view)
	return result

# A comparison is an on-demand projection, not a second persistent knowledge
# store. Same-map/role similarity is weak; simultaneous appearances only
# oppose the hypothesis of one operator, never common account ownership.
static func compare(c: Dictionary, observer: String, history: Array, first: String, second: String, as_of_day: int) -> Dictionary:
	var observations: Array=[]
	if first==second or not _key(first) or not _key(second): return Recognition.summary(observations,observer,first,second,as_of_day)
	var first_by_style: Dictionary={}
	var second_by_style: Dictionary={}
	for view in recent(c,observer,history,as_of_day):
		var accounts: Dictionary=view["accounts"]
		var event: String=view["event"]
		var day: int=view["day"]
		if accounts.has(first) and accounts.has(second):
			Recognition.record(observations,Recognition.clue(observer,first,second,"match:"+event,day,"MATCH_STYLE","COUNTER"))
			continue
		for uid in [first,second]:
			if not accounts.has(uid): continue
			var role: String=accounts[uid]["role"]
			if role.is_empty() or str(view["map"]).is_empty(): continue
			var key:=JSON.stringify([view["map"],role])
			var styles: Dictionary=first_by_style if uid==first else second_by_style
			# One weak clue per distinct observed map/role, not every pair of
			# games. Earliest representative is deterministic across reloads.
			var old:=_dict(styles.get(key))
			if old.is_empty() or day<int(old["day"]) or (day==int(old["day"]) and int(event)<int(old["event"])):
				styles[key]={"event":event,"day":day}
	for key in first_by_style:
		if not second_by_style.has(key): continue
		var a: Dictionary=first_by_style[key]
		var b: Dictionary=second_by_style[key]
		var pair: Array[String]=[a["event"],b["event"]]
		pair.sort()
		Recognition.record(observations,Recognition.clue(observer,first,second,"style:"+pair[0]+":"+pair[1],maxi(int(a["day"]),int(b["day"])),"MATCH_STYLE","SUPPORT"))
	return Recognition.summary(observations,observer,first,second,as_of_day)
