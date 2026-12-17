extends RefCounted

const Staff = preload("res://scripts/club_staff.gd")
const Academy = preload("res://scripts/club_academy.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const Connections = preload("res://scripts/link_faceit_connections.gd")

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

# Only edit current membership. Match lobbies, tournament snapshots, past
# salaries, transfers, messages and account histories keep their original IDs.
static func _remove(team: Dictionary,key: String="roster") -> bool:
	var rows: Variant=team.get(key)
	if not rows is Array: return false
	var changed:=false
	for i in range(rows.size()-1,-1,-1):
		var entry: Variant=rows[i]
		var id:=str(entry.get("id","")) if entry is Dictionary else str(entry)
		if not Staff.is_staff(id): continue
		rows.remove_at(i)
		changed=true
	var plan: Variant=team.get("role_plan_v1")
	if plan is Dictionary:
		for id in plan.keys():
			if Staff.is_staff(str(id)): plan.erase(id)
	if Staff.is_staff(str(team.get("captain",""))):
		team.erase("captain")
		if not rows.is_empty() and rows[0] is String:
			team["captain"]=rows[0]
		else:
			for deal in rows:
				if deal is Dictionary and deal.get("role")=="IGL" and deal.has("id"):
					team["captain"]=deal.id
					break
	return changed

static func _clubs(ledger: Dictionary) -> void:
	var clubs: Variant=ledger.get("clubs")
	if not clubs is Dictionary: return
	for tag in clubs:
		if not clubs[tag] is Dictionary: continue
		var club: Dictionary=clubs[tag]
		Staff.assign(club,str(tag))
		_remove(club)
		var academy: Variant=club.get("academy_v1")
		if academy is Dictionary and Staff.is_staff(str(academy.get("id",""))):
			club.erase("academy_v1")
	ledger["staff_slots_v1"]=true

static func ensure(c: Dictionary) -> void:
	var day:=int(c.get("day",1))
	var world:=_dict(c.get("living_world"))
	var market:=_dict(c.get("club_market"))
	_clubs(world)
	_clubs(market)
	for mix in _dict(world.get("mixes")).values():
		if mix is Dictionary and _remove(mix): mix["vacant_since"]=day
	var pro:=_dict(c.get("pro_career"))
	var amateur:=_dict(pro.get("amateur"))
	if not amateur.get("archived",false): _remove(amateur)
	_remove(_dict(pro.get("amateur_draft")),"members")
	var scouting:=_dict(market.get("scouting_v1"))
	for board in _dict(scouting.get("boards")).values():
		if not board is Dictionary: continue
		for role in board: _remove(board,str(role))
	for p in c.get("faceit_players",[]):
		if not p is Dictionary or not Staff.is_staff(str(p.get("id",""))): continue
		var life:=_dict(p.get("career_life"))
		if not life.is_empty():
			if not str(life.get("club","")).is_empty() and p.has("career_chronicle"):
				Chronicle.team(p,day,"")
			life["club"]=""
			life["club_role"]=""
			life.erase("club_tier")
			life["offer"]={}
			life["mix"]=""
		if p.get("academy_v1") is Dictionary:
			Academy.finish(p,str(p["academy_v1"].get("club","")),day,"CONFLICT")
		Connections.release_team_auto_binding(p)
