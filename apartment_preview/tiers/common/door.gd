extends Node3D
## This is an explicitly marked private floor selector, not access to
## the outside of the map and not an unlock in the FTL career.
signal choose_from_door(actor:CharacterBody3D)
var rules:Dictionary

func _enter_tree() -> void:
	add_to_group("apt_station")

func get_apt_station() -> Dictionary:
	return {"id":"tier_select","kind":"travel","target":rules.front,"approach":rules.front_approach,
		"radius":1.18,"label":"Перейти в другую квартиру · тест"}

func apt_interact(actor:Node3D) -> bool:
	if not is_instance_valid(actor) or not actor is CharacterBody3D or actor.get("mode")!="walk":return false
	var p:Vector3=actor.global_position
	var floor_point:Vector3=rules.front_approach
	if Vector2(p.x-floor_point.x,p.z-floor_point.z).length()>.96:return false
	choose_from_door.emit(actor)
	return true
