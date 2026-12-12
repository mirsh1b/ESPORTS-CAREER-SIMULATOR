extends RefCounted
# Historical account IDs only; never infer premades from today's friends.
const COLORS := [Color("#73c7ff"),Color("#d9a1ff"),Color("#f6cf73"),Color("#7de3aa")]

# Missing metadata is unknown, not a solo-only lobby.
static func _group(raw: Variant,teams: Dictionary) -> Array:
	if not raw is Array or raw.size()<2 or raw.size()>5: return []
	var members: Array=[]
	var side := -1
	for id in raw:
		if not id is String or not teams.has(id) or id in members: return []
		if side<0: side=int(teams[id])
		if int(teams[id])!=side: return []
		members.append(id)
	return members

static func _key(group: Array) -> String:
	var sorted := group.duplicate()
	sorted.sort()
	return JSON.stringify(sorted)

# Retain valid, non-conflicting groups even if another old group is damaged.
# Missing/partial data is never evidence that every other player queued solo.
static func capture(source: Dictionary,board: Array) -> Dictionary:
	if board.size()!=10: return {}
	var teams := {}
	var sides := [0,0]
	for row in board:
		if not row is Dictionary or not row.get("id") is String: return {}
		var id: String=row["id"]
		var side := int(row.get("team",-1))
		if id.is_empty() or teams.has(id) or side not in [0,1]: return {}
		teams[id]=side
		sides[side]+=1
	if sides!=[5,5]: return {}
	var origin: Dictionary=source
	if not source.has("party_groups") and source.get("lobby") is Dictionary:
		origin=source["lobby"]
	var groups: Variant=origin.get("party_groups")
	var complete := groups is Array and bool(origin.get("party_groups_complete",true))
	var candidates: Array=[]
	var keys := {}
	if groups is Array:
		for raw in groups:
			var group := _group(raw,teams)
			if group.is_empty():
				complete=false
				continue
			var key := _key(group)
			if not keys.has(key):
				keys[key]=true
				candidates.append(group)
	var human: Variant=origin.get("party_ids",source.get("party_ids"))
	if human is Array and not human.is_empty():
		var human_group := _group(["you"]+human,teams)
		if human_group.is_empty():
			complete=false
		elif not keys.has(_key(human_group)):
			complete=false
			candidates.append(human_group)
	var usage := {}
	for group in candidates:
		for id in group: usage[id]=int(usage.get(id,0))+1
	var frozen: Array=[]
	for group in candidates:
		if group.any(func(id): return int(usage[id])>1):
			complete=false
			continue
		frozen.append(group)
	if frozen.size()>COLORS.size() or (frozen.is_empty() and not complete): return {}
	return {"party_groups":frozen,"party_groups_complete":complete}

static func merge_evidence(base: Dictionary,extra: Dictionary,board: Array) -> Dictionary:
	var known := capture(base,board)
	var other := capture(extra,board)
	if other.is_empty(): return known
	if known.is_empty(): return other
	if bool(known["party_groups_complete"]): return known
	var groups: Array=known["party_groups"].duplicate(true)
	var keys := {}
	var used := {}
	for group in groups:
		keys[_key(group)]=true
		for id in group: used[id]=true
	var incoming := {}
	for group in other["party_groups"]:
		var key := _key(group)
		incoming[key]=true
		if keys.has(key): continue
		if group.any(func(id): return used.has(id)): return known
		groups.append(group.duplicate())
	if bool(other["party_groups_complete"]):
		for key in keys:
			if not incoming.has(key): return known
		return other
	return capture({"party_groups":groups,"party_groups_complete":false},board)

static func roster_board(lobby: Dictionary) -> Array:
	var board: Array=[]
	for side in range(2):
		var roster: Variant=lobby.get("ours" if side==0 else "theirs")
		if not roster is Array: return []
		for raw in roster:
			if not raw is Dictionary: return []
			board.append({"id":raw.get("id"),"name":raw.get("name",raw.get("id","")),"team":side})
	return board

static func team_note(board: Array,side: int,info: Dictionary,ru: bool) -> String:
	var unknown := 0
	var groups := {}
	var solos := 0
	for row in board:
		if not row is Dictionary or int(row.get("team",-1))!=side: continue
		var member: Dictionary=info.get(str(row.get("id","")),{})
		if member.is_empty(): unknown+=1
		elif int(member.get("number",0))==0: solos+=1
		else: groups[int(member["number"])]=int(member.get("size",0))
	var labels := PackedStringArray()
	for number in groups:
		labels.append("P%d · %d/5"%[number,groups[number]])
	if solos>0: labels.append(("Соло: %d" if ru else "Solo: %d")%solos)
	if unknown>0: labels.append(("Нет данных о пати: %d" if ru else "Party unknown: %d")%unknown)
	return "  |  ".join(labels)

static func short_label(info: Dictionary,ru: bool) -> String:
	if info.is_empty(): return ""
	return ("СОЛО" if ru else "SOLO") if int(info.get("number",0))==0 else ("ПАТИ %d/5" if ru else "PARTY %d/5")%int(info.get("size",0))

static func index(source: Dictionary,board: Array,ru: bool) -> Dictionary:
	var record := capture(source,board)
	var out := {}
	if record.is_empty(): return out
	var names := {}
	for row in board:
		names[row["id"]]=str(row.get("name",row["id"]))
	if bool(record["party_groups_complete"]):
		for id in names:
			out[id]={"number":0,"size":1,"prefix":"","tooltip":"Играл без пати" if ru else "Queued solo","color":Color("#a9a9a9")}
	var groups: Array=record["party_groups"]
	for i in range(groups.size()):
		var members: Array=groups[i]
		var listed := PackedStringArray()
		for id in members: listed.append(str(names[id]))
		var title := ("Пати %d · %d игроков" if ru else "Party %d · %d players")%[i+1,members.size()]
		for id in members:
			out[id]={"number":i+1,"size":members.size(),"prefix":"[P%d] "%(i+1),"tooltip":title+"\n"+", ".join(listed),"color":COLORS[i]}
	return out

static func prefix(info: Dictionary) -> String:
	return str(info.get("prefix",""))

static func tooltip(info: Dictionary,ru: bool) -> String:
	return str(info.get("tooltip","Состав пати не сохранён" if ru else "Party data not recorded"))

static func decorate(control: Control,info: Dictionary,ru: bool) -> void:
	control.tooltip_text+="\n"+tooltip(info,ru)
	if info.is_empty(): return
	control.set_meta("match_party",int(info["number"]))
	if int(info["number"])>0:
		control.add_theme_color_override("font_color",info["color"])
