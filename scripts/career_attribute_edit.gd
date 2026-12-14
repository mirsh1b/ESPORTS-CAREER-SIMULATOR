extends RefCounted

# Host-side transaction for the launcher editor. The private round never owns
# the writer or a live profile, and cannot submit its scores or lobby settings.
const Attributes = preload("res://scripts/player_attributes.gd")
const Trial = preload("res://scripts/practice/round.gd")

static func _limits(source: Dictionary) -> Dictionary:
	var limits := {"consistency":100.0}
	for key in Trial.DM.SKILL_KEYS:
		limits[key]=Attributes.attribute_limit(source.development,key)
	return limits

static func attach(game,view: CanvasLayer,stats: Dictionary) -> void:
	var saves = game.get_node_or_null("/root/SaveManager")
	if not is_instance_valid(saves):
		view.call("present",stats)
		return
	var source: Dictionary=game.career
	var slot := int(saves.active_slot)
	var path := str(saves.save_path)
	var submit := func(base: Dictionary,values: Dictionary):
		var message := await _commit(game,view,source,slot,path,base,values)
		if not is_instance_valid(view): return
		view.call("save_result",message,values)
		if message.is_empty() and not view.has_meta("refresh_on_exit"):
			view.set_meta("refresh_on_exit",true)
			view.tree_exited.connect(Callable(game.browser_shell,"refresh"),CONNECT_ONE_SHOT|CONNECT_DEFERRED)
	view.connect("career_requested",submit)
	view.call("present",stats,_limits(source))

static func _can_commit(game,view: CanvasLayer,source: Dictionary,slot: int,path: String) -> bool:
	if not is_instance_valid(game) or not is_instance_valid(view) or not view.is_inside_tree(): return false
	if game.get_node_or_null("DrillStudio")!=view or not view.call("saving_edit"): return false
	var permit = game.get_node_or_null("/root/PracticePermit")
	var saves = game.get_node_or_null("/root/SaveManager")
	if not is_instance_valid(permit) or not permit.available() or not is_instance_valid(saves): return false
	if not is_same(game.career,source) or slot!=int(saves.active_slot) or path!=str(saves.save_path): return false
	if game.activity_busy or game.match_busy or game.planner_running or game.room_open or game.dm_waiting: return false
	if not game.startup_complete or game.clock_step_active or game._player_boundary_pending: return false
	if game.close_requested or game.closing_career or game._returning_to_menu or game._close_save_failed: return false
	return Trial.free_lane()

static func _commit(game,view: CanvasLayer,source: Dictionary,slot: int,path: String,base: Dictionary,values: Dictionary) -> String:
	if not _can_commit(game,view,source,slot,path): return "Сохранение недоступно. Откройте редактор заново."
	if not Trial.valid(values) or base!=Trial.baseline(source) or values==base:
		return "Характеристики изменились. Откройте редактор заново."
	var limits := _limits(source)
	for key in values:
		if values[key]!=base[key] and float(values[key])>float(limits[key]):
			return "Значение выше предела карьеры. Откройте редактор заново."

	# Prepare only the player's progress off to the side. Never clone the
	# full world or replace the live skill values before a verified write.
	var candidate := source.duplicate()
	var data: Dictionary=source.development.duplicate(true)
	candidate["development"]=data
	for key in ["age_exact","peak_age","potential","age_day","training_start_day","training_units"]:
		if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(data[key])):
			return "Данные развития неполны. Карьера не изменена."
	for key in Trial.DM.SKILL_KEYS: data.attributes[key]=values[key]
	data.consistency=values.consistency
	var day := maxi(1,int(source.get("day",1)))
	if Attributes.history_snapshot(data,day).is_empty(): return "Данные развития неполны. Карьера не изменена."
	var keys: Array=Attributes.MECHANICS+Attributes.MENTAL
	var gain := (Attributes.average(data.attributes,keys)-Attributes.average(source.development.attributes,keys))*keys.size()
	if gain>Attributes.AgeModel.growth_budget(source.development,keys)+0.0001:
		return "Превышен возрастной предел OVR. Уменьшите значения навыков."
	var overall := Attributes.overall(data)
	data["peak_ovr"]=maxf(float(data.get("peak_ovr",source.get("skill",overall))),overall)
	candidate["skill"]=overall
	Attributes.record_history(candidate,day)
	var saves = game.get_node_or_null("/root/SaveManager")
	if not await saves.queue_settled_save(candidate):
		return "Не удалось подготовить запись. Карьера не изменена."
	if not await saves.flush_queued_saves():
		return "Запись не подтверждена. Проверьте свободное место и повторите."
	if not is_instance_valid(game) or not is_same(game.career,source) or slot!=int(saves.active_slot) or path!=str(saves.save_path):
		return "Слот сменился. Загляните в исходную карьеру."
	for key in Trial.DM.SKILL_KEYS: source.development.attributes[key]=values[key]
	for key in ["consistency","peak_ovr","history_v1","history_version"]:
		source.development[key]=data[key]
	source["skill"]=overall
	return ""
