extends Window

const U=preload("res://scripts/scrim_design.gd")
const K=preload("res://scripts/open_circuit_stats/kit.gd")
const Live=preload("res://scripts/pro_live_match_ui.gd")
const Cal=preload("res://scripts/career_calendar.gd")
signal decided(join: bool)
var fast:=false

static func _window(ui: Control):
	var popup:=new()
	popup.visible=false
	popup.name="ScrimCheckIn"
	popup.title="Праки"
	popup.transient=true
	popup.exclusive=true
	popup.unresizable=true
	popup.borderless=true
	ui.add_child(popup)
	return popup

static func ask(ui: Control,slot: Dictionary,reminder: bool,reason: String) -> bool:
	var popup=_window(ui)
	popup.min_size=Vector2i(mini(620,int(ui.get_viewport_rect().size.x)-30),350)
	var body:=U.card(popup,U.DARK,U.MINT,18)
	body.get_parent().set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar:=U.row(body)
	U.label(bar,"PRACTICE ROOM    /    ПРАКИ",14,U.MINT,true,true)
	U.label(bar,"ЧЕРЕЗ %d МИНУТ"%(int(slot.start)-int(ui.career.calendar.minute)) if reminder else "СБОР КОМАНДЫ",14,U.GOLD,true)
	var tile:=U.cover(body,slot.map,146)
	U.label(tile,"%s   /   %s   ·   5 × 5"%[Cal.clock_text(slot.start),slot.map],15,U.MINT,true)
	var rival:=U.row(tile,12)
	U.logo(rival,slot.rival,38)
	U.label(rival,slot.name,26,U.INK,true,true)
	U.label(tile,"Энергия   %d / %d   ·   Стоимость карты   %d"%[ui.career.calendar.energy,100,Cal.MATCH_ENERGY],14,U.DIM)
	var notice:=U.note(body,reason if not reason.is_empty() else ("Оставь время и энергию на матч. Участие нужно подтвердить при старте." if reminder else "Обе пятёрки на связи. Подтверди участие, чтобы начать карту."),U.RED if not reason.is_empty() else U.INK)
	var actions:=U.row(body,10)
	if reminder or not reason.is_empty():
		U.button(actions,"Понятно",popup.decided.emit.bind(false),false,true,true)
		popup.close_requested.connect(popup.decided.emit.bind(false))
	else:
		var decline:=U.button(actions,"Пропустить",func():pass,false,false,true)
		var refuse:=func():
			if decline.has_meta("sure"):
				popup.decided.emit(false)
				return
			decline.set_meta("sure",true)
			decline.text="Да, пропустить"
			notice.text="Неявка снизит шансы договориться о следующем праке."
		decline.pressed.connect(refuse)
		popup.close_requested.connect(refuse)
		U.button(actions,"Подтвердить и играть",popup.decided.emit.bind(true),false,true,true).name="ScrimConfirm"
	popup.popup_centered(popup.min_size)
	var choice: bool=await popup.decided
	popup.hide()
	popup.name="Finished%d"%popup.get_instance_id()
	popup.queue_free()
	return choice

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
	var popup=_window(ui)
	popup.name="BattleLive" if session.get("battle",false) else "MixCupLive"
	popup.title=str(session.tier)
	popup.wrap_controls=false
	var frame:=PanelContainer.new()
	frame.add_theme_stylebox_override("panel",K.skin(K.BG,K.EDGE))
	popup.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body:=K.column(frame,0)
	var bar:=K.row(K.margin(body,22,12),16)
	K.icon(bar,"brand",29,K.tint(0))
	K.txt(bar,"HLTV",24,K.FG,true)
	K.icon(bar,"next",17,K.MUTED)
	K.icon(bar,"trophy",20,K.GOLD)
	var caption:=_cup_title(session,session.wins_a,session.wins_b)
	var title:=K.txt(bar,caption,20,K.FG,true,true)
	var status:=K.txt(bar,"ДО СТАРТА",16,K.MUTED,true)
	var finish:=K.btn(bar,"К результату","Завершить показ раундов текущей карты",func():popup.fast=true,"LiveMapAction",K.FG,K.ROW_ALT,17,210)
	popup.close_requested.connect(func():popup.fast=true)
	var scroll:=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var stage:=K.column(K.margin(scroll,20,0),0)
	popup.min_size=Vector2i(ui.get_viewport_rect().size*0.94)
	popup.popup_centered(popup.min_size)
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
