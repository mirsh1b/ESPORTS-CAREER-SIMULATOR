extends SceneTree
# Modal presentation only. No clock advancement, match or save.
const Prompt=preload("res://scripts/scrim_prompt.gd")
const UI=preload("res://scripts/interface_ui.gd")
class Host extends Control:
	var career:={"calendar":{"minute":1095,"energy":85}}
var game:=Host.new()
var slot:={"start":1125,"map":"ANUBIS","rival":"VRS041","name":"BESTIA"}
var decisions:Array[bool]=[]

func _initialize() -> void:
	_run.call_deferred()

func _settle() -> void:
	for frame in 5: await process_frame

func _request(reminder:bool,reason:String) -> void:
	decisions.append(await Prompt.ask(game,slot,reminder,reason))

func _open(reminder:=false,reason:="") -> Prompt:
	decisions.clear()
	_request(reminder,reason)
	await _settle()
	var dialog:=game.get_node("ScrimCheckIn") as Prompt
	assert(dialog._owns_modal_input() and dialog.get_viewport()==root)
	assert(root.get_visible_rect().encloses(dialog._panel.get_global_rect()))
	assert(dialog._panel.get_global_rect().encloses(dialog._actions.get_global_rect()))
	assert(dialog._safe_button.has_focus())
	assert(dialog.find_child("MatchEnergy",true,false).value==game.career.calendar.energy)
	assert(dialog.find_child("ScrimOpponent",true,false).text==slot.name)
	return dialog

func _run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.add_child(game)
	game.theme=UI.make_theme()
	game.add_child(UI.TextReadability.new())
	for dims in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(1600,1000)]:
		root.size=dims
		await _settle()
		var prompt:=await _open()
		assert(not prompt.scroll.get_v_scroll_bar().visible)
		var cancel:=InputEventAction.new()
		cancel.action="ui_cancel"
		cancel.pressed=true
		root.push_input(cancel)
		await _settle()
		assert(decisions.is_empty() and prompt.visible)
		assert(prompt.find_child("ScrimDecline",true,false).text=="Да, пропустить")
		root.push_input(cancel)
		await _settle()
		assert(decisions==[false] and not game.has_node("ScrimCheckIn"))
		prompt=await _open(true)
		prompt.find_child("ScrimAcknowledge",true,false).pressed.emit()
		await _settle()
		assert(decisions==[false])
		prompt=await _open()
		prompt.find_child("ScrimConfirm",true,false).pressed.emit()
		await _settle()
		assert(decisions==[true])
		print("PASS scrim check-in, reminder, Escape and join ",dims)
	game.career.calendar.energy=8
	slot.name="Очень длинное название команды ".repeat(5)
	var blocked:=await _open(false,"Недостаточно энергии для участия в матче. ".repeat(30))
	assert(blocked.scroll.get_v_scroll_bar().visible)
	assert(blocked.find_child("ScrimConfirm",true,false)==null)
	blocked.close_requested.emit()
	await _settle()
	assert(decisions==[false])
	print("PASS long reason, long team name and blocked check-in")
	quit()
