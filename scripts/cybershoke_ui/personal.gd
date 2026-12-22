extends "res://scripts/cybershoke_ui/kit.gd"

const Comparison = preload("res://scripts/cybershoke_ui/comparison.gd")

static func _session_rhythm(_ui,root: Control,s: Dictionary) -> void:
	var last: Dictionary = s["last_session"]
	var review := RhythmView.render(root,last,SessionReportUI.visit_clock(last))
	if review.is_empty(): return
	studio_tree(review["table"])
	var box: Control=review["box"]
	var timeline: Array=review["rows"]
	Studio.title(box,"Фраги в минуту","Последние 12 сохранённых отрезков. Под столбцом указана минута окончания.")
	# Wrap at the actual width rather than stretching a narrow statistics tab.
	var bars := HFlowContainer.new()
	bars.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bars.add_theme_constant_override("h_separation",7)
	bars.add_theme_constant_override("v_separation",6)
	box.add_child(bars)
	var start := maxi(0,timeline.size()-12)
	var max_rate := 1.0
	for i in range(start,timeline.size()):
		max_rate=maxf(max_rate,float(timeline[i]["pace"]))
	for i in range(start,timeline.size()):
		var part: Dictionary=timeline[i]
		var rate := float(part["pace"])
		var col := Studio.tile(bars,ALT,8)
		var card := col.get_parent() as Control
		card.size_flags_horizontal=Control.SIZE_FILL
		card.custom_minimum_size.x=77
		var tint := GREEN if part["peak"] else ICE
		Studio.copy(col,str(part["cells"][7]),19,tint,true)
		var bar := studio_bar(col,maxf(0.0,rate)/max_rate,tint)
		if rate<0: bar.modulate.a=0.0
		Studio.copy(col,"%d мин"%int(part["end"]),14,MUTED)

static func _personal_tabs(tabs: TabContainer) -> void:
	tabs.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	tabs.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	tabs.add_theme_font_size_override("font_size",16)
	tabs.add_theme_color_override("font_selected_color",GREEN)
	tabs.add_theme_color_override("font_unselected_color",MUTED)
	tabs.add_theme_color_override("font_hovered_color",WHITE)
	tabs.add_theme_constant_override("h_separation",10)
	for state in ["tab_selected","tab_unselected","tab_hovered"]:
		var ink := GREEN if state=="tab_selected" else EDGE
		var bg := Color("#16352f") if state=="tab_selected" else (ALT if state=="tab_hovered" else PANEL)
		var cap := style(bg,ink,7)
		cap.content_margin_left=16
		cap.content_margin_right=16
		cap.set_border_width_all(0)
		cap.border_width_bottom=2
		cap.set_corner_radius_all(3)
		tabs.add_theme_stylebox_override(state,cap)

static func _build_personal(ui,root: Control,s: Dictionary) -> void:
	# The personal page was more than two screens tall. Keep every statistic
	# but place it in an explicit viewport-sized section with local scrolling.
	var views := ViewportFit.tabs(ui,root,"DMPersonalView",[
		"Динамика","История",
		"Подготовка","Сравнение",
		"Игроки DM"])
	var tabs := root.get_node("DMPersonalViewViews") as TabContainer
	_personal_tabs(tabs)
	var focus := SessionReportUI.refresh_focus(ui,tabs)
	ProgressUI.build(ui,views[0],s,focus)
	var box := studio_panel(views[1])
	var header := row(box,8)
	var total := SessionReportUI.personal_view(s)
	var source := "Итоги за карьеру и до 20 последних тренировок."
	if total["archive"]: source="Только по сохранённым тренировкам (до 20). Общего итога нет."
	elif total["incomplete"]: source="Итог за карьеру сохранился не полностью. В списке до 20 тренировок."
	elif total["sessions"]<0: source="Здесь появятся итоги тренировок и до 20 последних отчётов."
	Studio.title(header,"История тренировок",source+" Двойной щелчок по строке открывает отчёт.")
	var profile_link := studio_button(header,"Мой профиль DM  ›",Callable(ui,"_dm_open_platform_profile").bind("you"),"DMOwnProfileLink")
	profile_link.size_flags_horizontal=Control.SIZE_FILL
	profile_link.custom_minimum_size.x=206
	var metrics := row(box)
	for value in [["Сессии",Period.label(int(total["sessions"]))],["Время",total["elapsed"]],["K / D",Period.score(total)],["K/D",Period.ratio(total)],["HS%",Period.heads(total)]]:
		var measure := Studio.metric(metrics,str(value[0]),str(value[1]),GREEN if value[0]=="K/D" else WHITE)
		measure.mouse_filter=Control.MOUSE_FILTER_STOP
		measure.tooltip_text="%s: %s"%[value[0],value[1]]
	if total["partial_time"]:
		Studio.copy(box,SessionClock.PARTIAL_HINT,14,MUTED,false,true)
	var gains: Dictionary=total["gain"]
	var gain_line := row(box,8)
	for key in Attributes.MECHANICS:
		var chip := server_strong("%s    %s"%[skill_name(ui,key),SessionReportUI.gain_label(gains,key)],16,GREEN)
		chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		chip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		chip.add_theme_stylebox_override("normal",style(Color("#10332e"),Color("#23574e"),9))
		gain_line.add_child(chip)
	var history := _table(box,["Начало","Карта","Оружие","Время","K","D","K/D","HS%"],"DMHistory",410 if DM.tier(ui.career)!="FREE" else 590)
	studio_tree(history)
	history.select_mode=Tree.SELECT_ROW
	history.set_column_expand_ratio(0,3)
	for col in [1,2,3]: history.set_column_expand_ratio(col,2)
	for col in history.columns: history.set_column_custom_minimum_width(col,[165,92,110,93,42,42,67,61][col])
	var head := history.create_item()
	for session in s["history"]:
		if not session is Dictionary or session.is_empty(): continue
		var item := history.create_item(head)
		item.set_metadata(0,session)
		var k := Period.count(session,"k")
		var d := Period.count(session,"d")
		var data := [SessionReportUI.visit_stamp(session),DM.Maps.history_label(session),SessionReport.loadout_title(session),
			SessionReportUI.visit_clock(session)["elapsed"],Period.label(k),Period.label(d),DMScores.ratio(k,d),Period.heads(session)]
		var hint := "Открыть отчёт  ·  "+SessionReport.end_text(session)
		for j in range(data.size()):
			_cell(item,j,str(data[j]),GREEN if j==6 and d>0 and k>d else WHITE)
			item.set_selectable(j,true)
			item.set_tooltip_text(j,hint)
	var expired := SessionReportUI.restore_history(history,head,focus)
	if head.get_child_count()==0:
		history.hide()
		Studio.empty(box,ui,"DMHistoryEmpty","Сессий пока нет","Заверши первую тренировку. Здесь появятся карта, время и результаты сессии.")
	else:
		var show_visit := func(): SessionReportUI.selected_visit(ui,history)
		history.item_activated.connect(show_visit)
		if expired:
			Studio.copy(box,"Не удалось найти выбранную тренировку среди последних 20. Показана самая новая.",14,Studio.GOLD,false,true)
		var open_visit := studio_button(header,"Отчёт  ›",show_visit,"DMHistoryReport",true)
		open_visit.size_flags_horizontal=Control.SIZE_FILL
		open_visit.custom_minimum_size.x=105
		open_visit.tooltip_text="Открыть отчёт по выделенной строке"
	_session_rhythm(ui,views[2],s)
	if DM.tier(ui.career)!="FREE":
		var totals := DM.weapon_history(ui.career)
		if not totals.is_empty():
			var breakdown := studio_panel(views[1])
			Studio.copy(breakdown,"Оружие за последние 20 сессий",19,WHITE,true)
			var stats := _table(breakdown,["Оружие","Время","K / D","K/D","K/min","HS%"],"DMEquipmentHistory",mini(212,52+totals.size()*34))
			studio_tree(stats)
			var root_item := stats.create_item()
			for w in totals:
				var stat: Dictionary=totals[w]
				var ticks := -1 if bool(stat.get("missing_time",false)) else int(stat.get("observed_ticks",0))
				var values := [str(w),SessionClock.split_time(stat),"%d / %d"%[int(stat["k"]),int(stat["d"])],DMScores.ratio(int(stat["k"]),int(stat["d"])),SessionClock.per_minute(int(stat["k"]),ticks),_live_hs(stat)]
				var item := stats.create_item(root_item)
				for i in range(values.size()): _cell(item,i,str(values[i]),ICE if i==3 else WHITE)
			Studio.copy(breakdown,"Только сессии с сохранённой разбивкой. «≥» означает неполное время, темп по нему не считаем.",14,MUTED,false,true)
		elif not s["history"].is_empty():
			box.add_child(label("Разбивка по оружию появится после новых тренировок.",15,MUTED))
	if views[2].get_child_count()==0:
		Studio.empty(views[2],ui,"DMPrepEmpty","Пока нет разбора сессии","После тренировки появится разбор по отрезкам: фокус, темп и число соперников.",s.get("program",{}).is_empty())
	_program_card(ui,views[2],s)
	Comparison._comparison_card(ui,views[3],s)
	var directory := studio_layout(ui,views[4])
	Comparison._legends_card(ui,directory,s)
	var contacts := stack(directory,0)
	var show_contacts := func(index: int):
		if index!=4: return
		for child in contacts.get_children():
			contacts.remove_child(child)
			child.queue_free()
		_personal_contacts(ui,contacts,focus)
	tabs.tab_changed.connect(show_contacts)
	show_contacts.call(tabs.current_tab)

static func _personal_contacts(ui,root: Control,focus: Dictionary) -> void:
	var prefs: Dictionary=focus.get("contacts",{})
	focus["contacts"]=prefs
	var people := ContactView.directory(ui.career,prefs)
	if people.is_empty():
		var note := ContactView.RULES if ContactView.Accounts.signed_in(ui.career) else "Войди в FACEIT, чтобы увидеть знакомых этого аккаунта."
		var empty := studio_panel(root,ALT)
		empty.name="DMPeopleEmpty"
		Studio.title(empty,"Знакомые по DM",note)
		if ContactView.Accounts.signed_in(ui.career):
			var servers := studio_button(empty,"Выбрать сервер  ›",Callable(ui,"_dm_tab").bind("SERVERS"),"DMPeopleEmptyServers",true)
			servers.disabled=ui.activity_busy or ui.match_busy
			if servers.disabled: servers.tooltip_text="Сначала заверши текущее действие."
		return
	var viewer: Array=prefs["viewer"]
	var panel_box := studio_panel(root)
	Studio.title(panel_box,"Знакомые по DM",ContactView.RULES)
	var tools: Control=stack(panel_box) if UISizes.workspace_size(ui).x<530 else row(panel_box)
	var search := studio_field(LineEdit.new())
	search.name="DMContactSearch"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.placeholder_text="Ник в DM"
	search.clear_button_enabled=true
	search.text=str(prefs.get("query",""))
	tools.add_child(search)
	var order := studio_picker(OptionButton.new(),194)
	order.name="DMContactOrder"
	for caption in ContactView.HEADINGS: order.add_item(caption)
	order.select(clampi(int(prefs.get("order",0)),0,order.item_count-1))
	tools.add_child(order)
	ContactView.ordered(people,order.selected)
	var nav := row(panel_box,6)
	var counts := Studio.copy(nav,"",14,STUDIO_MUTE,true,true)
	var pages := studio_picker(OptionButton.new(),116)
	pages.name="DMContactPages"
	var previous := studio_button(nav,"‹",func(): pages.item_selected.emit(pages.selected-1),"DMContactPrevious")
	nav.add_child(pages)
	var following := studio_button(nav,"›",func(): pages.item_selected.emit(pages.selected+1),"DMContactNext")
	for arrow in [previous,following]:
		arrow.size_flags_horizontal=Control.SIZE_FILL
		arrow.custom_minimum_size.x=38
	previous.tooltip_text="Предыдущая страница"
	following.tooltip_text="Следующая страница"
	var body := stack(panel_box,5)
	var draw := func(target: int):
		for child in body.get_children():
			body.remove_child(child)
			child.queue_free()
		if Compare.viewer(ui.career)!=viewer or not ContactView.Accounts.signed_in(ui.career):
			nav.hide()
			tools.hide()
			Studio.copy(body,"Войди в FACEIT и заново открой список знакомых.",16,STUDIO_MUTE,false,true)
			return
		var results := ContactView.matches(ui.career,people,search.text)
		var total := results.size()
		var count := maxi(1,ceili(float(total)/ContactView.PAGE))
		if target<0:
			target=0
			for i in total:
				if results[i]["id"]==prefs.get("anchor",""):
					target=floori(float(i)/ContactView.PAGE)
					break
		var page := clampi(target,0,count-1)
		var first := page*ContactView.PAGE
		var last := mini(first+ContactView.PAGE,total)
		prefs["anchor"]=results[first]["id"] if total>0 else ""
		pages.clear()
		for i in count: pages.add_item("%d из %d"%[i+1,count])
		pages.select(page)
		for control in [previous,pages,following]: control.visible=count>1
		previous.disabled=page==0
		following.disabled=page+1>=count
		counts.text="%d–%d из %d"%[first+1,last,total] if total>0 else "Нет совпадений"
		if total==0:
			Studio.copy(body,"Проверь ник в DM или очисти поиск.",16,STUDIO_MUTE,false,true)
			return
		Studio.copy(body,"Личный счёт: ты : соперник. Только зачтённые заходы.",14,STUDIO_MUTE,false,true)
		for i in range(first,last):
			_contact_row(ui,body,viewer,results[i],i-first)
	pages.item_selected.connect(draw)
	search.text_changed.connect(func(value: String):
		prefs["query"]=value
		draw.call(0))
	order.item_selected.connect(func(index: int):
		prefs["order"]=index
		ContactView.ordered(people,index)
		draw.call(0))
	draw.call(-1)

static func _contact_row(ui,parent: Control,viewer: Array,item: Dictionary,index: int) -> void:
	var person := ContactView.current(ui.career,viewer,item)
	if person.is_empty(): return
	var id := str(item["id"])
	var line := row(Studio.tile(parent,ALT,7),8)
	line.add_child(Art.view(Art.portrait(id),Vector2(48,48)))
	var info := stack(line,2)
	var open := func():
		if ContactView.current(ui.career,viewer,item).is_empty(): return
		ui._dm_open_platform_profile(id)
	var link := studio_button(info,str(item["name"])+"  ›",open,"DMContact%d"%index)
	link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	link.tooltip_text="Профиль DM  ·  "+str(item["name"])
	if ui.activity_busy or ui.match_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting:
		link.tooltip_text+="\nКраткая карточка без выхода из занятия."
	var life: Variant=person.get("career_life")
	if not item["retired"] and life is Dictionary and not str(life.get("club","")).is_empty():
		var habit := DM.pro_window(ui.career,person,int(ui.career.get("day",1)))
		link.tooltip_text+="\nОбычное окно DM: "+Calendar.clock_text(habit.x)+"–"+Calendar.clock_text(habit.y)
		if habit.y<habit.x: link.tooltip_text+=" (+1 день)"
	var stamp := Calendar.date_text(int(item["last"])) if int(item["last"])>0 else "—"
	var detail := "%d дн.  ·  Последний зачёт: %s"%[int(item["days"]),stamp]
	if item["retired"]: detail+="  ·  Архив"
	Studio.copy(info,detail,14,STUDIO_MUTE,false,true)
	var score := Studio.copy(line,str(item["score"]),17,GREEN if int(item["total"])>=0 else STUDIO_MUTE,true)
	score.clip_text=true
	score.custom_minimum_size.x=112
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	score.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	score.tooltip_text="Ты : соперник  ·  %s\nДуэлей за зачтённые заходы: %d"%[str(item["score"]),int(item["total"])] if int(item["total"])>=0 else "Полный счёт не сохранился"
	score.mouse_filter=Control.MOUSE_FILTER_PASS

static func _program_card(ui,root: Control,s: Dictionary) -> void:
	var p: Dictionary = s.get("program",{})
	if p.is_empty():
		return
	var card := studio_panel(root,PANEL,EDGE,12)
	var layout := studio_layout(ui,card)
	var box := stack(layout,4)
	box.name="DMProgram"
	Studio.copy(box,"Программа первых дуэлей",19,WHITE,true)
	var before := int(p.get("baseline_w",0))+int(p.get("baseline_l",0))
	var after := int(p.get("review_w",0))+int(p.get("review_l",0))
	var baseline := 100.0*float(p.get("baseline_w",0))/maxf(1.0,float(before))
	var follow := 100.0*float(p.get("review_w",0))/maxf(1.0,float(after))
	box.add_child(label("Исходный матч: %d / %d первых дуэлей (%.0f%%)"%[int(p.get("baseline_w",0)),before,baseline],13,MUTED,true))
	if p.get("status","")=="TRAINING":
		var track := stack(layout,7)
		track.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		track.add_child(server_strong("Дней с зачётом: %d / %d"%[int(p.get("sessions",0)),DM.OPENING_DAYS],16,GREEN,true))
		studio_bar(track,float(p.get("sessions",0))/float(DM.OPENING_DAYS))
		box.add_child(label("За один заход: от %d мин. с AK-47 в режиме «%s» при двух и более соперниках. Весь заход до %d полных минут. Один зачёт в день."%[DM.OPENING_REQUIRED,style_name(ui,"TAP"),DM.OPENING_MAX],14,MUTED,true))
		var info := label("",14,Studio.ICE,true)
		info.name="DMOpeningStatus"
		track.add_child(info)
		_opening_status(ui,info,p,s["session"])
		if ui.dm_tab=="SERVERS" and s["session"].is_empty():
			var duration := root.find_child("DMDuration",true,false) as OptionButton
			if is_instance_valid(duration):
				duration.item_selected.connect(func(_index: int):
					if is_instance_valid(info): _opening_status(ui,info,p,{}))
		var prepare := studio_button(layout,"Выбрать тренировку",Callable(ui,"_open_analysis_dm").bind({}),"DMPrepareProgram")
		prepare.custom_minimum_size.x=240
		prepare.size_flags_horizontal=Control.SIZE_FILL
		prepare.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		prepare.disabled = ui.activity_busy or ui.match_busy or ui.planner_running
		prepare.tooltip_text="Сначала заверши текущее действие." if prepare.disabled else "Настроить профиль и лимит времени без подключения к серверу."
	else:
		var completed := str(p.get("status",""))=="COMPLETE"
		box.add_child(label("Повторная проверка: %d матчей, %d / %d дуэлей (%.0f%%)"%[int(p.get("review_matches",0)),int(p.get("review_w",0)),after,follow] if after>0 else "Сыграй следующие матчи FACEIT для сравнения.",14,GREEN,true))
		box.add_child(label("Наблюдаемая разница: %+.1f п.п. Это не доказательство эффекта тренировки."%(follow-baseline) if completed else "Нужно ≥3 матчей и ≥12 первых дуэлей после программы.",12,MUTED,true))
