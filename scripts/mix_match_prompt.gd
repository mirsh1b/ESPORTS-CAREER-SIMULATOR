extends "res://scripts/match_modal.gd"

const PREFERRED_SIZE := Vector2(740,410)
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
	popup.accent=Desk.ACCENT
	popup.desired_size=PREFERRED_SIZE
	popup.name="MixMatchPrompt"
	ui.add_child(popup)
	popup._build(fixture,warning,reason)
	popup.popup_centered()
	var join: bool=await popup.decided
	popup.hide()
	popup.queue_free()
	return join

func _build(f: Dictionary,warning: bool,reason: String) -> void:
	scroll.name="MixMatchPromptScroll"
	_actions.name="MixMatchPromptActions"
	var body:=_body
	var bar:=Desk.h(body)
	Desk.glyph(bar,"EVENTS",26,Desk.MINT)
	_text(bar,"LINK   /   "+str(f.team),22,Desk.ACCENT,true)
	if f.has("candidates"):
		_build_cover(f,bar,body)
		return
	_status(bar,"ЧЕРЕЗ ЧАС" if warning else "НАЧАЛО МАТЧА",MINT if reason.is_empty() else GOLD)
	var details:=Desk.card(body,1.0,Desk.LIFT,18)
	_text(details,f.title,32,INK,true)
	_text(details,f.details,22,PALE)
	_energy(f.energy,f.cost,"За матч")
	if warning:
		_text(body,reason if not reason.is_empty() else "Не начинай долгую игру, чтобы успеть на сбор команды.",22,GOLD if not reason.is_empty() else PALE)
		var acknowledge:=_button(_actions,"Понял",true)
		acknowledge.name="MixMatchPromptAcknowledge"
		acknowledge.pressed.connect(_finish.bind(true))
		close_requested.connect(_finish.bind(true))
	elif not reason.is_empty():
		var message:=reason
		if not f.has("consequence"):
			message+=" Миксу засчитают неявку." if f.cup else " Команда пропустит скрим."
		_text(body,message,22,GOLD)
		var proceed:=_button(_actions,"Продолжить",true)
		proceed.name="MixMatchPromptContinue"
		proceed.pressed.connect(_finish.bind(false))
		close_requested.connect(_finish.bind(false))
	else:
		var notice:=_text(body,str(f.get("consequence","Команда ждёт тебя. Подтверди участие в матче.")),22,PALE)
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
			_mark_skip(decline)
			decline.tooltip_text=decline.text
			var consequence: String=f.get("consequence","При отказе команда получит техническое поражение." if f.get("cup",false) else "Команда пропустит скрим.")
			notice.text=consequence+" Пропустить?"
			notice.add_theme_color_override("font_color",Color("#ffb17a"))
			scroll.ensure_control_visible.call_deferred(notice)
		decline.pressed.connect(refuse)
		close_requested.connect(refuse)

func _build_cover(f:Dictionary,bar:Control,body:Control)->void:
	_columns=f.candidates.size()
	desired_size=Vector2(maxi(710,464*_columns+44),792 if _columns else 370)
	_text(bar,"%s   /   BO%d"%[f.title,f.bo],18,Desk.MINT).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_text(body,"Выбери замену на серию",32,Desk.TEXT,true)
	var details:=Desk.h(body,14)
	_text(details,"%s не сыграет · %s"%[f.missing,f.why],18,Color("#ffb17a"))
	var average:=_text(details,"Среднее ELO   %d"%f.avg,18,Desk.DIM)
	var limit:=_text(details,"Лимит   %d ELO"%f.limit,18,Desk.MINT)
	for stat in [average,limit]:
		stat.autowrap_mode=TextServer.AUTOWRAP_OFF
		stat.size_flags_horizontal=Control.SIZE_SHRINK_END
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
		_focus_buttons.append(button)
		if i==0: _safe_button=button
	var notice:=_text(_actions,"Статистика за последние 20 матчей FACEIT. Замена действует одну серию.",18,PALE)
	notice.custom_minimum_size.x=180
	var skip:=_button(_actions,"Отказаться от замены",false)
	skip.size_flags_horizontal=Control.SIZE_SHRINK_END
	skip.name="CoverDecline"
	var refuse:=func():
		if skip.has_meta("confirm"):
			_finish(false)
			return
		skip.set_meta("confirm",true)
		skip.text="Да, отказаться"
		_mark_skip(skip)
		skip.tooltip_text=skip.text
		notice.text="Без замены команда не выйдет на матч. Подтвердить отказ?"
		notice.add_theme_color_override("font_color",Color("#ffb17a"))
	skip.pressed.connect(refuse)
	close_requested.connect(refuse)

func _pick(f:Dictionary,id:String)->void:
	if not visible or _finished: return
	f["selected"]=id
	_finish(true)

func _layout() -> void:
	super._layout()
	if _cards!=null: _cards.columns=clampi(floori((_panel.size.x-54)/420.0),1,_columns)
