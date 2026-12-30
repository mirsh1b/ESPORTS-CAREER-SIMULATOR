extends Window

const Desk=preload("res://scripts/link_workspace_ui.gd")
signal decided(join: bool)
const PREFERRED_SIZE := Vector2i(640,410)
const SCREEN_MARGIN := 24
var _actions: BoxContainer
var _finished := false
var _cover:=false
var _columns:=0
var _cards:GridContainer
const Card=preload("res://scripts/mix_cover_card.gd")

static func choose(ui:Control,offer:Dictionary,career:Dictionary={})->String:
	var request:=offer.duplicate(true)
	request["career"]=career
	var confirmed:=await ask(ui,request,false,"")
	return str(request.get("selected","")) if confirmed else ""


static func ask(ui: Control,fixture: Dictionary,warning: bool,reason: String) -> bool:
	var popup:=new()
	popup.visible=false
	popup.name="MixMatchPrompt"
	popup.title="LINK   /   "+str(fixture.team)
	popup.transient=true
	popup.exclusive=true
	popup.unresizable=true
	popup.borderless=true
	# A full-rect Control anchored in a wrapping Window creates a feedback
	# loop: every content minimum-size change can expand the Window again.
	# Keep the viewport-bounded window authoritative and scroll the body.
	popup.wrap_controls=false
	ui.add_child(popup)
	popup._build(fixture,warning,reason)
	var target:=popup._fit_size()
	popup.size=target
	popup.popup_centered(target)
	# Embedded Windows may clamp the initial popup rect before it is shown.
	# Enforce the measured size once it belongs to its actual viewport.
	popup._resize_to_parent()
	ui.get_viewport().size_changed.connect(popup._resize_to_parent)
	var join: bool=await popup.decided
	popup.hide()
	popup.queue_free()
	return join

func _build(f: Dictionary,warning: bool,reason: String) -> void:
	var panel:=PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Desk.box(Desk.SURFACE,Desk.ACCENT,28,24,16))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout:=Desk.v(panel,15)
	var scroll:=ScrollContainer.new()
	scroll.name="MixMatchPromptScroll"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus=true
	layout.add_child(scroll)
	var body:=Desk.v(scroll,15)
	# The decision buttons are not part of the scrollable body. Even a very
	# long team name, title or reason must never hide the only exit.
	_actions=BoxContainer.new()
	_actions.name="MixMatchPromptActions"
	_actions.add_theme_constant_override("separation",12)
	layout.add_child(_actions)
	var bar:=Desk.h(body)
	Desk.glyph(bar,"EVENTS",26,Desk.MINT)
	_text(bar,"LINK   /   "+str(f.team),17,Desk.ACCENT)
	if f.has("candidates"):
		_cover=true
		_build_cover(f,bar,body,scroll)
		return
	Desk.line(bar,"ЧЕРЕЗ ЧАС" if warning else "НАЧАЛО МАТЧА",15,Desk.MINT,false)
	_text(body,f.title,29,Desk.TEXT)
	var details:=Desk.card(body,1.0,Desk.WELL,16)
	_text(details,f.details,20,Desk.TEXT)
	_text(details,"Энергия для участия — %d   ·   Сейчас %d"%[f.cost,f.energy],16,Desk.MINT if f.energy>=f.cost else Color("#ffb17a"))
	if warning:
		_text(body,reason if not reason.is_empty() else "Не начинай долгую игру, чтобы успеть на сбор команды.",17,Color("#ffb17a") if not reason.is_empty() else Desk.DIM)
		var acknowledge:=_button(_actions,"Понял",true)
		acknowledge.name="MixMatchPromptAcknowledge"
		acknowledge.pressed.connect(_finish.bind(true))
		close_requested.connect(_finish.bind(true))
	elif not reason.is_empty():
		var message:=reason
		if not f.has("consequence"):
			message+=" Миксу засчитают неявку." if f.cup else " Команда пропустит скрим."
		_text(body,message,17,Color("#ffb17a"))
		var proceed:=_button(_actions,"Продолжить",true)
		proceed.name="MixMatchPromptContinue"
		proceed.pressed.connect(_finish.bind(false))
		close_requested.connect(_finish.bind(false))
	else:
		var notice:=_text(body,str(f.get("consequence","Команда ждёт тебя. Подтверди участие в матче.")),17,Desk.DIM)
		var decline:=_button(_actions,"Пропустить",false)
		decline.name="MixMatchPromptDecline"
		var join:=_button(_actions,"Присоединиться к матчу",true)
		join.name="MixMatchPromptJoin"
		join.pressed.connect(_finish.bind(true))
		var refuse:=func():
			if decline.has_meta("confirm"):
				_finish(false)
				return
			decline.set_meta("confirm",true)
			decline.text="Да, пропустить"
			var consequence: String=f.get("consequence","При отказе команда получит техническое поражение." if f.get("cup",false) else "Команда пропустит скрим.")
			notice.text=consequence+" Пропустить?"
			notice.add_theme_color_override("font_color",Color("#ffb17a"))
			scroll.ensure_control_visible.call_deferred(notice)
		decline.pressed.connect(refuse)
		close_requested.connect(refuse)

func _build_cover(f:Dictionary,bar:Control,body:Control,_scroll:ScrollContainer)->void:
	_columns=f.candidates.size()
	Desk.line(bar,"%s   /   BO%d"%[f.title,f.bo],16,Desk.MINT,false)
	_text(body,"Выбери замену на серию",32,Desk.TEXT)
	var details:=Desk.h(body,14)
	_text(details,"%s не сыграет · %s"%[f.missing,f.why],18,Color("#ffb17a"))
	Desk.line(details,"Среднее ELO   %d"%f.avg,17,Desk.DIM,false)
	Desk.line(details,"Лимит   %d ELO"%f.limit,17,Desk.MINT,false)
	var empty:bool=f.candidates.is_empty()
	if empty:
		_text(body,"Среди друзей и знакомых команды нет свободных игроков, подходящих по ELO и правилам турнира. Команда не сможет выйти на матч.",18,Desk.DIM)
		var ok:=_button(_actions,"Понятно",true)
		ok.name="CoverUnavailable"
		ok.pressed.connect(_finish.bind(false))
		close_requested.connect(_finish.bind(false))
		return
	_cards=GridContainer.new()
	_cards.add_theme_constant_override("h_separation",18)
	_cards.add_theme_constant_override("v_separation",16)
	body.add_child(_cards)
	for i in _columns:
		var candidate:Dictionary=f.candidates[i]
		var button:=Card.build(_cards,f.get("career",{}),candidate,i)
		button.pressed.connect(_pick.bind(f,candidate.id))
		if i==0: button.grab_focus.call_deferred()
	var notice:=_text(_actions,"Статистика за последние 20 матчей FACEIT. Замена действует одну серию.",16,Desk.DIM)
	var skip:=_button(_actions,"Отказаться от замены",false)
	skip.size_flags_horizontal=Control.SIZE_SHRINK_END
	skip.name="CoverDecline"
	var refuse:=func():
		if skip.has_meta("confirm"):
			_finish(false)
			return
		skip.set_meta("confirm",true)
		skip.text="Да, отказаться"
		notice.text="Без замены команда не выйдет на матч. Подтвердить отказ?"
		notice.add_theme_color_override("font_color",Color("#ffb17a"))
	skip.pressed.connect(refuse)
	close_requested.connect(refuse)

func _pick(f:Dictionary,id:String)->void:
	if not visible or _finished: return
	f["selected"]=id
	_finish(true)

func _fit_size() -> Vector2i:
	var available:=get_parent().get_viewport().get_visible_rect().size
	var preferred:=Vector2i(maxi(710,464*_columns+44),761 if _columns else 370) if _cover else PREFERRED_SIZE
	var target:=Vector2i(mini(preferred.x,maxi(1,int(available.x)-SCREEN_MARGIN*2)),mini(preferred.y,maxi(1,int(available.y)-SCREEN_MARGIN*2)))
	if _cards!=null: _cards.columns=clampi(floori((target.x-44)/420.0),1,_columns)
	_actions.vertical=target.x<560
	return target

func _resize_to_parent() -> void:
	if not visible: return
	size=_fit_size()
	move_to_center()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()

func _finish(join: bool) -> void:
	if not visible or _finished: return
	_finished=true
	decided.emit(join)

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
