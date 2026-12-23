extends Window

const Desk=preload("res://scripts/link_workspace_ui.gd")
signal decided(join: bool)

static func ask(ui: Control,fixture: Dictionary,warning: bool,reason: String) -> bool:
	var popup:=new()
	popup.visible=false
	popup.name="MixMatchPrompt"
	popup.title="LINK   /   "+str(fixture.team)
	popup.transient=true
	popup.exclusive=true
	popup.unresizable=true
	popup.borderless=true
	popup.wrap_controls=true
	ui.add_child(popup)
	popup._build(fixture,warning,reason)
	popup.popup_centered(Vector2i(640,370))
	var join: bool=await popup.decided
	popup.hide()
	popup.queue_free()
	return join

func _build(f: Dictionary,warning: bool,reason: String) -> void:
	var panel:=PanelContainer.new()
	panel.custom_minimum_size.x=630
	panel.add_theme_stylebox_override("panel",Desk.box(Desk.SURFACE,Desk.ACCENT,28,24,16))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body:=Desk.v(panel,15)
	var bar:=Desk.h(body)
	Desk.glyph(bar,"EVENTS",26,Desk.MINT)
	_text(bar,"LINK   /   "+str(f.team),17,Desk.ACCENT)
	Desk.line(bar,"ЧЕРЕЗ ЧАС" if warning else "НАЧАЛО МАТЧА",15,Desk.MINT,false)
	_text(body,f.title,29,Desk.TEXT)
	var details:=Desk.card(body,1.0,Desk.WELL,16)
	_text(details,f.details,20,Desk.TEXT)
	_text(details,"Энергия для участия — %d   ·   Сейчас %d"%[f.cost,f.energy],16,Desk.MINT if f.energy>=f.cost else Color("#ffb17a"))
	if warning:
		_text(body,"Освободи вечер к 18:00. Не начинай долгую игру, чтобы успеть на сбор команды.",17,Desk.DIM)
		_button(body,"Понял",true).pressed.connect(_finish.bind(true))
	elif not reason.is_empty():
		_text(body,reason+" "+("Миксу засчитают неявку." if f.cup else "Команда пропустит скрим."),17,Color("#ffb17a"))
		_button(body,"Продолжить",true).pressed.connect(_finish.bind(false))
	else:
		var notice:=_text(body,"Команда ждёт тебя. Подтверди участие в матче.",17,Desk.DIM)
		var actions:=Desk.h(body,12)
		var decline:=_button(actions,"Пропустить",false)
		_button(actions,"Присоединиться к матчу",true).pressed.connect(_finish.bind(true))
		decline.pressed.connect(func():
			if decline.has_meta("confirm"):
				_finish(false)
				return
			decline.set_meta("confirm",true)
			decline.text="Да, пропустить"
			notice.text="При отказе команда получит техническое поражение. Пропустить?" if f.cup else "Команда пропустит скрим. Подтвердить?"
			notice.add_theme_color_override("font_color",Color("#ffb17a")))

func _finish(join: bool) -> void:
	if visible: decided.emit(join)

func _text(parent: Control,value: String,px: int,tint: Color) -> Label:
	var label:=Desk.line(parent,value,px,tint)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.clip_text=false
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	return label

func _button(parent: Control,value: String,primary: bool) -> Button:
	var b:=Button.new()
	b.text=value
	parent.add_child(b)
	Desk.action(b,primary)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y=50
	if primary: b.grab_focus.call_deferred()
	return b
