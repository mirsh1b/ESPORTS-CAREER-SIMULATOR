extends "res://scripts/match_modal.gd"

const Art=preload("res://scripts/visual_assets.gd")
const K=preload("res://scripts/open_circuit_stats/kit.gd")
const Live=preload("res://scripts/pro_live_match_ui.gd")
const Cal=preload("res://scripts/career_calendar.gd")
var fast:=false

static func _window(ui: Control,live:=false):
	var popup:=new()
	popup.name="ScrimCheckIn"
	popup.broadcast_mode=live
	ui.add_child(popup)
	return popup

static func ask(ui: Control,slot: Dictionary,reminder: bool,reason: String) -> bool:
	var popup=_window(ui)
	popup._check_in(slot,ui.career.calendar,reminder,reason)
	popup.popup_centered()
	var choice: bool=await popup.decided
	popup.hide()
	popup.name="Finished%d"%popup.get_instance_id()
	popup.queue_free()
	return choice

func _check_in(slot: Dictionary,calendar: Dictionary,reminder: bool,reason: String) -> void:
	desired_size=Vector2(812,456)
	var header:=Desk.h(_body,10)
	_icon(header,"slashes",26,MINT)
	_text(header,"КОМАНДНЫЙ ПРАК",22,MINT,true)
	var status:="СБОР КОМАНДЫ"
	if reminder: status="ДО НАЧАЛА   %d МИН"%maxi(0,int(slot.start)-int(calendar.minute))
	elif not reason.is_empty(): status="ПРАК НЕДОСТУПЕН"
	_status(header,status,GOLD if reason.is_empty() else RED)
	_opponent(slot)
	_energy(calendar.energy,Cal.MATCH_ENERGY,"За карту")
	var hint:="Обе команды готовы. Подтверди участие, чтобы начать карту."
	if reminder: hint="Сохрани энергию для прака. В начале матча подтверди участие."
	if not reason.is_empty(): hint=reason
	var notice:=_text(_body,hint,22,PALE if reason.is_empty() else RED)
	notice.name="ScrimNotice"
	if reminder or not reason.is_empty():
		var ok:=_button(_actions,"Понятно",true)
		ok.name="ScrimAcknowledge"
		ok.pressed.connect(_finish.bind(false))
		close_requested.connect(_finish.bind(false))
		return
	var decline:=_button(_actions,"Пропустить",false)
	decline.name="ScrimDecline"
	var refuse:=func():
		if decline.has_meta("sure"):
			_finish(false)
			return
		decline.set_meta("sure",true)
		decline.text="Да, пропустить"
		_mark_skip(decline)
		decline.tooltip_text=decline.text
		notice.text="После неявки будет сложнее договориться о следующем праке."
		notice.add_theme_color_override("font_color",GOLD)
		scroll.ensure_control_visible.call_deferred(notice)
	decline.pressed.connect(refuse)
	close_requested.connect(refuse)
	var join:=_button(_actions,"Подтвердить и играть",true)
	join.name="ScrimConfirm"
	join.pressed.connect(_finish.bind(true))

func _opponent(slot: Dictionary) -> void:
	var hero:=PanelContainer.new()
	hero.custom_minimum_size.y=194
	hero.clip_contents=true
	hero.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	_body.add_child(hero)
	var map:=Fonts.texture(hero,Art.map_art(slot.map))
	map.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var shade:=GradientTexture2D.new()
	shade.width=512
	shade.height=4
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0.0,0.38,0.74,1.0])
	shade.gradient.colors=PackedColorArray([Color("#081525ff"),Color("#0c192bee"),Color("#08142955"),Color("#101b290a")])
	shade.fill_from=Vector2(0,0.5)
	shade.fill_to=Vector2(1,0.5)
	Fonts.texture(hero,shade).stretch_mode=TextureRect.STRETCH_SCALE
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",Desk.box(Color.TRANSPARENT,Color("#415672"),24,20,0))
	hero.add_child(frame)
	var content:=Desk.v(frame,18)
	content.alignment=BoxContainer.ALIGNMENT_CENTER
	var team:=Desk.h(content,18)
	var logo:=Fonts.texture(team,Art.logo(slot.rival))
	logo.custom_minimum_size=Vector2(84,84)
	logo.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var info:=Desk.v(team,1)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	_text(info,"СОПЕРНИК",17,PALE,true)
	var rival:=_text(info,slot.name,40,Color.WHITE,true)
	rival.name="ScrimOpponent"
	rival.max_lines_visible=2
	rival.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	rival.tooltip_text=slot.name
	rival.mouse_filter=Control.MOUSE_FILTER_PASS
	var details:=Desk.h(content,12)
	_icon(details,"calendar",24,MINT)
	for item in [Cal.clock_text(slot.start),slot.map,"5 × 5"]:
		if details.get_child_count()>1:
			var divider:=ColorRect.new()
			divider.color=Color("#778ba8")
			divider.custom_minimum_size=Vector2(2,18)
			divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			details.add_child(divider)
		var label:=_text(details,item,24,INK,true)
		label.autowrap_mode=TextServer.AUTOWRAP_OFF
		label.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN


static func broadcast(ui: Control,cmd) -> void:
	var view:=preload("res://scripts/scrim_live.gd").new()
	await view.play(ui,cmd)
	# The calendar settles the booking synchronously after this callback.
	ui.call_deferred("_show_page","CALENDAR" if ui.planner_running else "SCRIMS")

static func _cup_title(session: Dictionary,a: int,b: int) -> String:
	var series:="BO%d"%session.best_of
	if session.best_of>1:
		series+="   ·   Счёт серии %d:%d   ·   Карта %d"%[a,b,session.map_number]
	return "%s   /   %s   ·   %s"%[session.tier,session.stage,series]

static func broadcast_session(ui: Control,session: Dictionary) -> void:
	var simulator=session.simulator
	var popup=_window(ui,true)
	popup.name="BattleLive" if session.get("battle",false) else "MixCupLive"
	if session.get("official",false): popup.name="OfficialLive"
	var frame:PanelContainer=popup._panel
	frame.add_theme_stylebox_override("panel",K.skin(K.BG,K.EDGE))
	var body:=K.column(frame,0)
	var bar:=K.row(K.margin(body,22,12),16)
	K.icon(bar,"brand",29,K.tint(0))
	K.txt(bar,"HLTV",24,K.FG,true)
	K.icon(bar,"next",17,K.MUTED)
	K.icon(bar,"trophy",20,K.GOLD)
	var match_title:=_cup_title(session,session.wins_a,session.wins_b)
	var title:=K.txt(bar,match_title,20,K.FG,true,true)
	var status:=K.txt(bar,"ДО СТАРТА",16,K.MUTED,true)
	var finish:=K.btn(bar,"К результату","Завершить показ раундов текущей карты",func():popup.fast=true,"LiveMapAction",K.FG,K.ROW_ALT,17,210)
	popup.close_requested.connect(func():popup.fast=true)
	var live_scroll:=ScrollContainer.new()
	live_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(live_scroll)
	var stage:=K.column(K.margin(live_scroll,20,0),0)
	stage.set_meta("match_broadcast",true)
	finish.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	finish.add_theme_font_override("font",ModalText.overlay_font(true))
	popup._safe_button=finish
	popup.popup_centered()
	Live.build(ui,stage,session,"PRE-MATCH")
	await ui.get_tree().create_timer(0.45).timeout
	status.text="●  В ЭФИРЕ"
	status.add_theme_color_override("font_color",Live.RED)
	while not simulator.finished:
		simulator.play_round()
		if popup.fast: continue
		Live.refresh(ui,stage,session,"LIVE · ROUND %d"%simulator.result.rounds.size())
		await ui.get_tree().create_timer(0.52*maxf(0.1,ui.match_pacing_scale)).timeout
	Live.refresh(ui,stage,session,"FINAL")
	status.text="ЗАВЕРШЕНО"
	status.add_theme_color_override("font_color",K.LIME)
	finish.text="Закрыть"
	var won:=bool(simulator.result.won)
	var a:=int(session.wins_a)+int(won)
	var b:=int(session.wins_b)+int(not won)
	title.text=_cup_title(session,a,b)
	if not preload("res://scripts/amateur_format.gd").series_done(a,b,session.best_of):
		finish.text="Следующая карта"
	finish.tooltip_text=finish.text
	finish.accessibility_name=finish.text
	finish.pressed.connect(popup.decided.emit.bind(true))
	popup.close_requested.connect(popup.decided.emit.bind(true))
	await popup.decided
	popup.hide()
	popup.name="Finished%d"%popup.get_instance_id()
	popup.queue_free()
