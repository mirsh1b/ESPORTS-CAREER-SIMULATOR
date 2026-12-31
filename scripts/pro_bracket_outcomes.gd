extends RefCounted

# A completed double forfeit supplies no winner (and no loser in GSL).
# Absence of a receipt is different: never advance on a pending source.
static func double_forfeit(m: Dictionary) -> bool:
	return m.get("forfeit")==true and m.get("winner")=="" and not m.get("settlement_rejected",false) and not m.get("bye",false) and m.get("a","")!="" and m.get("b","")!="" and m.a!=m.b and m.get("maps") is Array

static func annotate(box: Dictionary,played: Dictionary) -> Dictionary:
	if box.from.size()!=2 or (box.a!="" and box.b!=""): return box
	for side in 2:
		var parent: Variant=played.get(box.from[side])
		if not parent is Dictionary or parent.get("settlement_rejected",false): return box
		if (box.a if side==0 else box.b)!="": continue
		var loser: bool=box.stage=="LOWER" or (box.stage=="DECIDER" and side==0)
		if double_forfeit(parent): continue
		if parent.get("bye")!=true or parent.get("forfeit")!=true or not parent.get("maps") is Array or not parent.maps.is_empty(): return box
		if parent.get("a","")!="" and parent.get("b","")!="": return box
		if not loser and parent.get("winner")!="": return box
	box["vacancy"]=true
	if box.state=="WAITING": box.state="BYE"
	return box

# A routing receipt is not a series. It cannot consume time or create
# player stats, a map ID, a series win, or a loser for another branch.
static func advance(box: Dictionary) -> Dictionary:
	if not box.get("vacancy",false) or box.get("state")!="BYE": return {}
	return {"id":box.id,"day":box.day,"stage":box.stage,"slot":box.slot,"best_of":box.best_of,
		"a":box.a,"b":box.b,"winner":box.b if box.a=="" else box.a,
		"a_maps":0,"b_maps":0,"round_diff":0,"maps":[],"duration_minutes":0,
		"forfeit":true,"bye":true,"final":box.stage=="FINAL","player_tag":""}

static func valid_bye(m: Dictionary,box: Dictionary) -> bool:
	if not box.get("vacancy",false) or m.get("bye")!=true or m.get("forfeit")!=true: return false
	if m.get("a")!=box.a or m.get("b")!=box.b or (box.a!="" and box.b!=""): return false
	if m.get("winner")!=(box.b if box.a=="" else box.a): return false
	if m.get("player_tag")!="" or m.get("duration_minutes")!=0 or m.get("round_diff")!=0: return false
	return m.get("maps") is Array and m.maps.is_empty() and m.get("a_maps")==0 and m.get("b_maps")==0 and not m.get("settlement_rejected",false)
