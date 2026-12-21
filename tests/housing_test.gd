extends SceneTree
const Housing=preload("res://scripts/housing.gd")
const Dates=preload("res://scripts/career_dates.gd")

func _initialize() -> void:
	var store:=preload("res://scripts/save_manager.gd").new()
	store.save_path="user://housing-test-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var accept:=store.stage_career
	var reject:=func(_career:Dictionary):return false
	var jan:=Dates.day_from_date(Vector3i(2027,1,31))
	var feb:=Dates.day_from_date(Vector3i(2027,2,28))
	var mar:=Dates.day_from_date(Vector3i(2027,3,31))
	var c:={"player_name":"Player","elo":1670,"day":jan,"pro_career":Housing.Contract.fresh()}
	c.pro_career.balance=480
	var original:=c.duplicate(true)
	assert(Housing.current(c)=="starter" and not c.has("housing"))
	assert(not Housing.move_in(c,"high","buy",accept))
	assert(not Housing.move_in(c,"middle","move",accept))
	assert(not Housing.move_in(c,"middle","rent",reject))
	assert(c==original)
	assert(Housing.move_in(c,"middle","rent",accept))
	assert(not Housing.move_in(c,"middle","rent",accept))
	assert(c.housing.due==feb and Housing.balance(c)==240)
	c=_round_trip(store,c)
	assert(Housing.current(c)=="middle" and c.housing.due==feb and Housing.balance(c)==240)
	c.day=feb
	Housing.renew(c)
	Housing.renew(c)
	assert(c.housing.due==mar and Housing.balance(c)==0)
	c.day=mar
	Housing.renew(c)
	assert(Housing.current(c)=="starter" and Housing.balance(c)==0)
	c.pro_career.balance=70000
	assert(Housing.move_in(c,"high","rent",accept))
	assert(Housing.move_in(c,"high","buy",accept))
	assert(not c.housing.has("due") and Housing.owns(c,"high"))
	assert(not Housing.move_in(c,"high","buy",accept))
	assert(Housing.move_in(c,"starter","move",accept))
	assert(Housing.move_in(c,"high","move",accept))
	assert(Housing.balance(c)==15050)
	var restored:=_round_trip(store,c)
	assert(Housing.balance(restored)==15050 and not restored.housing.has("due"))
	assert(Housing.current(restored)=="high" and Housing.owns(restored,"high"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.save_path))
	store.free()
	print("Housing OK")
	quit()

func _round_trip(store:Node,c:Dictionary) -> Dictionary:
	var saved:bool=store.save_career(c)
	assert(saved)
	return store._read(store.save_path)
