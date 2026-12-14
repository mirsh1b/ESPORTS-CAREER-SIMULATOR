extends RefCounted

# Host-side transaction for the launcher editor. The private round never owns
# the writer or a live profile, and cannot submit its scores or lobby settings.
const Attributes = preload("res://scripts/player_attributes.gd")
const Trial = preload("res://scripts/practice/round.gd")
const Dialogue = preload("res://scripts/social_dialogue.gd")

static func _limits(source: Dictionary) -> Dictionary:
	var limits := {"consistency":100.0}
	for key in Trial.DM.SKILL_KEYS:
		limits[key]=Attributes.attribute_limit(source.development,key)
	return limits

static func attach(game,view: CanvasLayer,stats: Dictionary) -> void:
	var saves = game.get_node_or_null("/root/SaveManager")
	var permit = game.get_node_or_null("/root/PracticePermit")
	if not is_instance_valid(permit) or not permit.available():
		view.queue_free()
		return
	if not is_instance_valid(saves):
		view.call("present",stats)
		return
	var source: Dictionary=game.career
	var slot := int(saves.active_slot)
	var path := str(saves.save_path)
	var account := _current_account(source)
	var submit := func(base: Dictionary,values: Dictionary):
		var message := await _commit(game,view,source,slot,path,base,values)
		_finish(game,view,message,values)
	var relationships := func():
		var message := await _commit_relations(game,view,source,slot,path,account)
		_finish(game,view,message,{})
	var read := func(query: String,position: int):
		if not _allowed(game,view,source,slot,path,false): return
		view.call("skills_result",_lookup(source,query,position))
	view.connect("career_requested",submit)
	view.connect("relations_requested",relationships)
	view.connect("skills_requested",read)
	var count := _profiles(source,true).size() if not account.is_empty() else 0
	view.call("present",stats,_limits(source),count)

static func _finish(game,view: CanvasLayer,message: String,values: Dictionary) -> void:
	if not is_instance_valid(view): return
	view.call("save_result",message,values)
	if message.is_empty() and not view.has_meta("refresh_on_exit"):
		view.set_meta("refresh_on_exit",true)
		view.tree_exited.connect(Callable(game.browser_shell,"refresh"),CONNECT_ONE_SHOT|CONNECT_DEFERRED)

# Re-check the launcher's existing grant at each read AND each write.
# A matching in-game nickname is never a substitute for the grant.
static func _allowed(game,view: CanvasLayer,source: Dictionary,slot: int,path: String,writing: bool=true) -> bool:
	if not is_instance_valid(game) or not is_instance_valid(view) or not view.is_inside_tree(): return false
	if game.get_node_or_null("DrillStudio")!=view or not view.call("editor_ready",writing): return false
	var permit = game.get_node_or_null("/root/PracticePermit")
	var saves = game.get_node_or_null("/root/SaveManager")
	if not is_instance_valid(permit) or not permit.available() or not is_instance_valid(saves): return false
	if not is_same(game.career,source) or slot!=int(saves.active_slot) or path!=str(saves.save_path): return false
	if game.activity_busy or game.match_busy or game.planner_running or game.room_open or game.dm_waiting: return false
	if not game.startup_complete or game.clock_step_active or game._player_boundary_pending: return false
	if game.close_requested or game.closing_career or game._returning_to_menu or game._close_save_failed: return false
	return Trial.free_lane()

static func _profiles(source: Dictionary,contacts_only: bool) -> Array:
	var result := []
	var seen := {}
	for person in source.get("faceit_players",[]):
		if not person is Dictionary: continue
		var id := str(person.get("id",""))
		if id.is_empty() or id=="you" or id.begins_with("npc_alt_") or seen.has(id): continue
		if person.has("retired_day") or bool(person.get("retired",false)) or bool(person.get("is_alias",false)): continue
		if contacts_only and bool(person.get("faceit_no_account",false)): continue
		seen[id]=true
		result.append(person)
	return result

# Detached numeric data only. No ensure(), scouting gains, fake games,
# social transitions, secret account links or cached global visibility.
static func _numbers(data: Dictionary) -> Dictionary:
	var values := {}
	if not data.get("attributes") is Dictionary: return values
	for key in Attributes.MECHANICS+Attributes.MENTAL:
		var value: Variant=data.attributes.get(key)
		if typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)):
			values[key]=float(value)
	if values.size()==Attributes.MECHANICS.size()+Attributes.MENTAL.size():
		values["ovr"]=Attributes.overall(data)
	var consistency: Variant=data.get("consistency")
	if typeof(consistency) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(consistency)):
		values["consistency"]=float(consistency)
	return values

static func _lookup(source: Dictionary,query: String,position: int) -> Dictionary:
	var matches := []
	var needle := query.strip_edges()
	var own := str(source.get("player_name","Игрок"))
	if needle.is_empty() or own.findn(needle)>=0: matches.append(source)
	for person in _profiles(source,false):
		if needle.is_empty() or str(person.get("name","")).findn(needle)>=0:
			matches.append(person)
	if matches.is_empty(): return {}
	var index := posmod(position,matches.size())
	var selected: Dictionary=matches[index]
	var day := maxi(1,int(source.get("day",1)))
	var data: Dictionary=selected.development if selected.get("development") is Dictionary else {}
	var previous := Attributes.history_at(data,day-1) if day>1 else {}
	return {"name":own+" (вы)" if is_same(selected,source) else str(selected.get("name","—")),
		"index":index,"total":matches.size(),"day":day,"values":_numbers(data),"previous":_numbers(previous)}

static func _current_account(source: Dictionary) -> String:
	if not source.get("faceit_accounts") is Dictionary: return ""
	var accounts: Dictionary=source.faceit_accounts
	if not accounts.get("own") is Dictionary: return ""
	var active := str(accounts.get("active",""))
	var own: Dictionary=accounts.get("own",{})
	if active.is_empty() or not own.get(active) is Dictionary: return ""
	return str(own[active].get("account_uid",active))

static func _commit_relations(game,view: CanvasLayer,source: Dictionary,slot: int,path: String,account: String) -> String:
	if not _allowed(game,view,source,slot,path) or account.is_empty() or account!=_current_account(source):
		return "Текущий аккаунт недоступен. Откройте редактор заново."
	var live: Variant=source.get("faceit_social")
	if not live is Dictionary or live.is_read_only() or not live.get("bonds",{}) is Dictionary or not live.get("relationships",{}) is Dictionary:
		return "Данные отношений недоступны. Карьера не изменена."
	var candidate := source.duplicate()
	var social: Dictionary=live.duplicate()
	candidate["faceit_social"]=social
	social["bonds"]=live.get("bonds",{}).duplicate(true)
	social["relationships"]=live.get("relationships",{}).duplicate()
	# Only the active account's own bond ledger. Do not edit LINK, NPC
	# friendships, team chemistry, pairing history, blocks or invitations.
	for person in _profiles(source,true):
		var id := str(person.id)
		if not social.bonds.get(id,{}) is Dictionary: return "Проверьте данные отношений."
		var bond := Dialogue.bond(social,id)
		Dialogue.adjust(social,id,100-int(bond.trust),100-int(bond.chemistry),-int(bond.tension))
		# FaceitRules.after_match caps the separate signed affinity at +10.
		social.relationships[id]=10
	if social.bonds==live.get("bonds",{}) and social.relationships==live.get("relationships",{}):
		return "Отношения уже на максимуме."
	var error := await _write(game,source,candidate,slot,path)
	if not error.is_empty(): return error
	live["bonds"]=social.bonds
	live["relationships"]=social.relationships
	return ""

static func _commit(game,view: CanvasLayer,source: Dictionary,slot: int,path: String,base: Dictionary,values: Dictionary) -> String:
	if not _allowed(game,view,source,slot,path): return "Сохранение недоступно. Откройте редактор заново."
	if not Trial.valid(values) or base!=Trial.baseline(source) or values==base:
		return "Характеристики изменились. Откройте редактор заново."
	if source.is_read_only() or source.development.is_read_only() or source.development.attributes.is_read_only():
		return "Эта карьера доступна только для чтения."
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
	var error := await _write(game,source,candidate,slot,path)
	if not error.is_empty(): return error
	for key in Trial.DM.SKILL_KEYS: source.development.attributes[key]=values[key]
	for key in ["consistency","peak_ovr","history_v1","history_version"]:
		source.development[key]=data[key]
	source["skill"]=overall
	return ""

static func _write(game,source: Dictionary,candidate: Dictionary,slot: int,path: String) -> String:
	var saves = game.get_node_or_null("/root/SaveManager")
	if not await saves.queue_settled_save(candidate):
		return "Не удалось подготовить запись. Карьера не изменена."
	if not await saves.flush_queued_saves():
		return "Запись не подтверждена. Проверьте свободное место и повторите."
	if not is_instance_valid(game) or not is_same(game.career,source) or slot!=int(saves.active_slot) or path!=str(saves.save_path):
		return "Слот сменился. Загляните в исходную карьеру."
	return ""
