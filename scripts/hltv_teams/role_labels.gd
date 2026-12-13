extends RefCounted

## Current HLTV views only. Historical protocols read their saved role instead.
## The source is a coach's actual five or a contract, never a FACEIT match row.
const Role=preload("res://scripts/role_choice.gd")
const Plan=preload("res://scripts/club_role_plan.gd")
const Lookup=preload("res://scripts/roster_lookup.gd")

static func primary(c:Dictionary,id:String)->String:
	if id=="you": return Role.preferred(c)
	if id.is_empty() or id.begins_with("npc_alt_"): return "—"
	var players:Variant=c.get("faceit_players",[])
	if not players is Array: return "—"
	var profile:=Lookup.active(players,id)
	if profile.is_empty() or profile.has("retired_day"): return "—"
	# Same stable identity and generated-player guard as the coach. No
	# assignment, skill initialization, or mutation of the person's record.
	var role:=Plan.preferred(profile) if profile.get("development",{}) is Dictionary else Role.preferred(profile)
	return role if role in Role.ROLES else "—"

static func describe(c:Dictionary,id:String,source:Dictionary,starter:bool=false)->Dictionary:
	var main:=primary(c,id)
	var slot:=Role.recorded(source)
	if not starter and id=="you":
		# Older contract projections can substitute the human preference.
		# A missing contract field is not evidence of an assignment.
		var career:Variant=c.get("pro_career",{})
		var deal:Variant=career.get("contract",{}) if career is Dictionary else {}
		slot=Role.recorded(deal) if deal is Dictionary else "—"
	var scope:="В пятёрке" if starter else "В клубе"
	var primary_name:=Role.title(main,true)
	var slot_name:=Role.title(slot,true)
	var assignment:=scope+": "+slot_name
	var different:=main in Role.ROLES and slot in Role.ROLES and slot!=main
	var heading:=primary_name if main in Role.ROLES else (assignment if slot in Role.ROLES else "Роль не указана")
	if main in Role.ROLES and not slot in Role.ROLES: heading="Осн.: "+primary_name
	return {"main":main,"slot":slot,"heading":heading,"assignment":assignment if different else "",
		"hint":"Основная роль в игре: %s\n%s"%[primary_name,assignment],
		"ink":Role.ink(main if main in Role.ROLES else slot)}
