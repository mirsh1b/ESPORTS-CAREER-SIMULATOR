extends SceneTree
## Only synthetic controls. No career, network, player account or save required.
const UI = preload("res://scripts/decision_ui.gd")
const MatchOffer = preload("res://scripts/faceit/match_offer.gd")
const Conflict = preload("res://scripts/faceit/incident_dialog.gd")
var failures := 0

class ConflictHost extends Control:
	var ui_language := "ru"
	var incident_window:Control
	var incident_waiting:=true
	var incident_event:={"round":15,"speaker_index":1,"target_index":0,"variant":72,"speaker_kd":"17/5"}
	var room_result:={"map":"MIRAGE","our_score":6,"enemy_score":9,"scoreboard":[
		{"id":"you","name":"Falcon","kills":4,"deaths":12},
		{"id":"npc_9001","name":"Player","kills":17,"deaths":5}]}
	var selected: String
	func _choose_incident(key:String) -> void:
		selected=key

func _check_conflict() -> void:
	var host:=ConflictHost.new()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for restricted in [false,true]:
		host.incident_event["grief_forbidden"]=restricted
		Conflict.open(host)
		for frame in 8: await process_frame
		var overlay:=host.incident_window
		var actions:=overlay.find_children("ConflictChoice_*","Button",true,false)
		_check(actions.size()==(4 if restricted else 5),"Missing conflict response")
		_check((overlay.find_child("ConflictChoice_GRIEF",true,false)==null)==restricted,"Grief restriction ignored")
		var scroll:=overlay.find_children("*","ScrollContainer",true,false)[0] as ScrollContainer
		for action:Button in actions:
			_check(scroll.get_global_rect().grow(1).encloses(action.get_global_rect()),"Response outside visible list")
			for line:Label in action.find_children("*","Label",true,false):
				_check(action.get_global_rect().grow(1).encloses(line.get_global_rect()),"Response text outside button")
			action.pressed.emit()
			_check("ConflictChoice_"+host.selected==action.name,"Wrong response selected")
	host.queue_free()
	await process_frame

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,reason: String) -> void:
	if not ok:
		failures+=1
		push_error(reason)

func _label(text: String,px: int,ink: Color,_strong: bool) -> Label:
	var label := Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	if text.length()>32: label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

func _check_bounds(dialog: ConfirmationDialog) -> void:
	for i in 5: await process_frame
	var bounds := Rect2(Vector2.ZERO,Vector2(dialog.size))
	_check(dialog.size.x<=950 and dialog.size.y<950,"Oversized popup: "+str(dialog.size))
	if DisplayServer.get_name()!="headless":
		_check(root.get_visible_rect().encloses(Rect2(Vector2(dialog.position),bounds.size)),"Dialog outside the game")
	for button in [dialog.get_ok_button(),dialog.get_cancel_button()]:
		_check(button.is_visible_in_tree() and bounds.encloses(button.get_global_rect()),"Button clipped")
		_check(button.size.y>=42 and not button.text in ["OK","Cancel"],"Action style or caption")
	_check(not dialog.get_ok_button().get_global_rect().intersects(dialog.get_cancel_button().get_global_rect()),"Actions overlap")

func _run() -> void:
	root.gui_embed_subwindows=true
	root.mode=Window.MODE_WINDOWED
	for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		root.size=resolution
		await process_frame
		var dialog := ConfirmationDialog.new()
		root.add_child(dialog)
		dialog.title="Подтверждение сделки"
		var signals: Array[int]=[0,0]
		dialog.confirmed.connect(func(): signals[0]+=1)
		dialog.canceled.connect(func(): signals[1]+=1)
		for count in [6,1]:
			var message := "Предмет и рейтинг останутся на этом аккаунте. ".repeat(count)
			dialog.dialog_text=message
			UI.ask(dialog,"ПРОВЕРКА",UI.MINT,"Подтвердить")
			await _check_bounds(dialog)
			_check(dialog.dialog_text==message and dialog.size.x<=560,"Wrapped message changed the width")
			if count==6: dialog.get_cancel_button().pressed.emit()
			else: dialog.get_ok_button().pressed.emit()
			await process_frame
		_check(signals==[1,1],"Repeated presentation duplicated actions")
		dialog.queue_free()
		var form := ConfirmationDialog.new()
		var body := VBoxContainer.new()
		form.title="Договориться о катке"
		form.ok_button_text="Предложить"
		root.add_child(form)
		form.add_child(body)
		var description := _label("Выбери участника и игровое время. Приглашённый игрок может отказаться.",16,Color.WHITE,false)
		body.add_child(description)
		for n in 3:
			var field := OptionButton.new()
			field.add_item("Сегодня")
			body.add_child(field)
		UI.form(form,body,"LINK",UI.VIOLET)
		await _check_bounds(form)
		_check(body.get_global_rect().end.y<=form.get_ok_button().get_global_rect().position.y,"Overlapping form")
		form.hide()
		form.queue_free()
		var match_dialog := ConfirmationDialog.new()
		var offer := MatchOffer.new()
		offer.build(match_dialog,Vector2(2133,1200),900,"FACEIT",_label,{"queue_accepted":9},"MIRAGE")
		root.add_child(match_dialog)
		await MatchOffer.present(match_dialog,900)
		await _check_bounds(match_dialog)
		_check(offer.frame.get_global_rect().end.y<=match_dialog.get_ok_button().get_global_rect().position.y,"Map overlaps actions")
		match_dialog.hide()
		match_dialog.queue_free()
		await _check_conflict()
		print("Decision surfaces ",resolution," failures: ",failures)
	quit(1 if failures else 0)
