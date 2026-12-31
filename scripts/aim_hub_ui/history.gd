extends "res://scripts/aim_hub_ui/kit.gd"

const Duels = preload("res://scripts/aim_hub_ui/duels.gd")

static func _history_page_size(area: Vector2) -> int:
	return 5 if area.y<730.0 else (8 if area.y<960.0 else 10)

# Heat only the usual visible public portraits, one per existing result frame.
# No result is published here. If the screen closes or the timer wins, stop;
# row construction always resolves the current identity and texture normally.
static func warm_history_portraits(ui,opponent: String) -> void:
	var session: Dictionary=ui.aim_live_session
	var source: Array=ui.career.get("aim_hub",{}).get("history",[])
	var limit:=_history_page_size(UISizes.workspace_size(ui))
	var ids: Array[String]=[opponent]
	for i in mini(source.size(),limit-1):
		if not source[i] is Dictionary: continue
		var id:=str(source[i].get("b",""))
		if not ids.has(id): ids.append(id)
	for id in ids:
		if id.is_empty() or id=="you" or id.begins_with("npc_alt_"): continue
		await ui.get_tree().process_frame
		if not is_instance_valid(ui) or not ui.is_inside_tree() or ui.active_page!="AIM": return
		if not is_same(ui.aim_live_session,session) or session.get("phase","")!="FINISHED": return
		Assets.account_avatar(ui.career,id)

static func _empty_history_panel(panel_node: Control) -> void:
	for child in panel_node.get_children():
		panel_node.remove_child(child)
		child.queue_free()

# Local clicks at the same settled minute keep the surrounding site, challenges
# and controls. A different ledger, clock boundary or layout uses the full route.
static func refresh_history(ui) -> bool:
	if ui.active_page!="AIM" or ui.aim_tab!="HISTORY" or ui.match_busy or ui.activity_busy or not is_instance_valid(ui.page_container): return false
	var host:=ui.page_container.find_child("AimHistoryBody",true,false) as Control
	if not is_instance_valid(host) or host.is_queued_for_deletion() or not host.has_meta("aim_archive"): return false
	var view: Dictionary=host.get_meta("aim_archive")
	var s: Dictionary=ui.career.get("aim_hub",{})
	if not is_same(s.get("history"),view["source"]) or int(s.get("serial",0))!=view["serial"]: return false
	var source: Array=view["source"]
	if source.size()!=view["size"] or Duels._queue_stamp(ui.career)!=view["stamp"] or UISizes.workspace_size(ui)!=view["area"]: return false
	if ui.aim_history_filter!=view["filter"]:
		_empty_history_panel(host)
		_history(ui,host,s)
		UISizes.stabilize_layout(host)
		return true
	var picked:=int(ui.aim_history_index)
	if ui.aim_history_page!=view["page"] or picked<0:
		var content:=view["content"] as Control
		if not is_instance_valid(content): return false
		_empty_history_panel(content)
		_history_page(ui,content,view)
		UISizes.stabilize_layout(content)
		return true
	var previous:=int(view["picked"])
	var rows: Dictionary=view["rows"]
	var detail:=view["detail"] as Control
	if not rows.has(previous) or not rows.has(picked) or not is_instance_valid(detail): return false
	if not source[picked] is Dictionary: return false
	if previous==picked: return true
	_mark_history_row(rows[previous],false)
	_mark_history_row(rows[picked],true)
	view["picked"]=picked
	_empty_history_panel(detail)
	_history_detail(ui,detail,source[picked])
	UISizes.stabilize_layout(detail)
	return true

static func _history(ui, page: Control, s: Dictionary) -> void:
	var source: Array = s["history"]
	var indices: Array[int] = []
	var wins := 0
	var elo_change := 0
	for i in source.size():
		if not source[i] is Dictionary: continue
		if ui.aim_history_filter!="ALL" and str(source[i].get("mode",""))!=ui.aim_history_filter: continue
		indices.append(i)
		wins += int(bool(source[i].get("won",false)))
		if bool(source[i].get("ranked",false)): elo_change += int(source[i].get("elo_delta",0))
	var area := UISizes.workspace_size(ui)
	var wide := area.x>=1140.0
	var count := indices.size()
	Duels._record_line(page,"История дуэлей",[
		["Дуэлей в архиве" if ui.aim_history_filter=="ALL" else "Дуэлей   ·   "+str(ui.aim_history_filter),count,ORANGE],
		["Победы",wins,GREEN],["Поражения",count-wins,RED],["Винрейт",winrate(wins,count),WHITE],
		["Изменение AIM Elo","%+d"%elo_change if elo_change else "0",WHITE if not elo_change else (GREEN if elo_change>0 else RED)]],wide)
	if int(s.get("played",0))>source.size():
		page.add_child(label("Не сохранились в ранних версиях игры: %d дуэлей."%(int(s["played"])-source.size()),14,MUTED,true))
	var content: Control = row(page,12) if wide else column(page)
	# Retain the filtered offsets only for this open view; never in a save.
	var view := {"source":source,"size":source.size(),"serial":int(s.get("serial",0)),
		"stamp":Duels._queue_stamp(ui.career),"area":area,"filter":ui.aim_history_filter,
		"indices":indices,"content":content}
	page.set_meta("aim_archive",view)
	_history_page(ui,content,view)

static func _history_page(ui,content: Control,view: Dictionary) -> void:
	var area: Vector2=view["area"]
	var full:=area.x>=1590.0
	var source: Array=view["source"]
	var indices: Array[int]=view["indices"]
	var count:=indices.size()
	var history := panel(content,"",LINE,PANEL,14)
	history.get_parent().size_flags_stretch_ratio = 1.17
	history.add_theme_constant_override("separation",6)
	var tools := row(history)
	var title := strong_label("Матчи",21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(title)
	var filter := OptionButton.new()
	filter.name = "AimHistoryFilter"
	filter.custom_minimum_size = Vector2(220,40)
	filter.add_theme_font_size_override("font_size",16)
	for mode in FILTERS:
		filter.add_item("Все дисциплины" if mode=="ALL" else mode)
	filter.select(maxi(0,FILTERS.find(ui.aim_history_filter)))
	filter.item_selected.connect(Callable(ui,"_aim_filter_history"))
	tools.add_child(filter)
	var page_size := _history_page_size(area)
	var pages := maxi(1,ceili(float(count)/float(page_size)))
	ui.aim_history_page = clampi(ui.aim_history_page,0,pages-1)
	var start: int = ui.aim_history_page*page_size
	var visible := indices.slice(start,start+page_size)
	if not int(ui.aim_history_index) in visible:
		ui.aim_history_index = int(visible[0]) if not visible.is_empty() else -1
	var rows: Dictionary={}
	view["page"]=int(ui.aim_history_page)
	view["picked"]=int(ui.aim_history_index)
	view["rows"]=rows
	var picked := int(ui.aim_history_index)
	var picked_portrait: Texture2D
	if not visible.is_empty():
		_history_row(ui,history,{},-1,full,rows)
		for idx in visible:
			var portrait:=_history_row(ui,history,source[idx],idx,full,rows)
			if idx==picked: picked_portrait=portrait
		history.add_spacer(false)
		_history_pager(ui,history,start,visible.size(),count,pages)
	else:
		var message := "После первой дуэли здесь появится счёт и разбор раундов." if source.is_empty() else "Нет дуэлей в дисциплине "+str(ui.aim_history_filter)+". Выбери другой фильтр."
		const Notice=preload("res://scripts/workspace_notice.gd")
		var blank:=Notice.show_in(history,"aim/rifle.webp",ORANGE,"Дуэлей пока нет" if source.is_empty() else "Нет дуэлей по фильтру",message,340)
		if source.is_empty(): Notice.action(blank,"К дуэлям",ORANGE,Callable(ui,"_aim_switch_tab").bind("DUELS"))
	var detail := panel(content,"",LINE,PANEL,14)
	detail.name = "AimHistoryDetail"
	view["detail"]=detail
	detail.add_theme_constant_override("separation",12)
	if ui.aim_history_index < 0:
		detail.add_child(strong_label("Разбор дуэли",21))
		detail.add_child(label("После матча выбери дуэль в списке слева." if area.x>=1140 else "После матча выбери дуэль в списке выше.",16,MUTED,true))
		for item in ["Счёт по раундам","Карта и дисциплина","Изменение рейтинга"]:
			var item_box:=panel(detail,"",LINE,INPUT,14)
			item_box.add_child(strong_label(item,17))
		return
	# Both views are built synchronously from this page's selected row.
	_history_detail(ui,detail,source[ui.aim_history_index],picked_portrait if ui.aim_history_index==picked else null)

static func _duel_type(result: Dictionary) -> String:
	if bool(result.get("ranked",false)): return "Рейтинг"
	if result.has("money_stake"): return "Денежная"
	if bool(result.get("friendly_challenge",false)): return "Товарищеская"
	return "Кубок"

static func _history_cell(parent: Control,caption: String,width: int,ink: Color,heavy: bool=false) -> Label:
	var item := strong_label(caption,16,ink) if heavy else label(caption,15,ink)
	item.custom_minimum_size.x = width
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(item)
	return item

static func _mark_history_row(refs: Dictionary,selected: bool) -> void:
	var normal := _flat(ACTIVE if selected else INPUT,7)
	normal.border_color = ORANGE
	normal.border_width_left = 3 if selected else 0
	refs["report"].add_theme_stylebox_override("normal",normal)
	refs["date"].add_theme_color_override("font_color",ORANGE if selected else MUTED)
	refs["arrow"].add_theme_color_override("font_color",ORANGE if selected else MUTED)

# A single hit area for the report. The nickname above it remains a separate
# profile link. The same layout builds the headings and all data rows.
static func _history_row(ui,parent: Control,result: Dictionary,index: int,full: bool,rows: Dictionary) -> Texture2D:
	var public_portrait: Texture2D
	var heading_row := index<0
	var selected: bool = not heading_row and index==ui.aim_history_index
	var tint := GREEN if bool(result.get("won",false)) else RED
	var mode := str(result.get("mode","—"))
	var day := int(result.get("day",1))
	var score := "%d : %d"%[int(result.get("our_score",0)),int(result.get("enemy_score",0))]
	var nickname := str(result.get("name","—"))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	card.custom_minimum_size.y = 34 if heading_row else 51
	parent.add_child(card)
	var report: Button
	if not heading_row:
		report = action(card,"",Callable(ui,"_aim_pick_history").bind(index),false,selected,48)
		report.name = "AimHistoryReport%d"%index
		report.accessibility_name = "Разбор дуэли: %s, %s, %s"%[nickname,mode,score]
		report.tooltip_text = "Открыть разбор   ·   День %d   ·   %s   ·   %s"%[day,_duel_type(result),str(result.get("map","—"))]
	var cells := row(card,8)
	cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var date_label:=_history_cell(cells,"Дата" if heading_row else Calendar.date_text(day),110,ORANGE if selected else MUTED)
	if heading_row:
		var opponent := label("Соперник",15,MUTED)
		opponent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cells.add_child(opponent)
	else:
		var id := str(result.get("b",""))
		var portrait:=Assets.account_avatar(ui.career,id)
		cells.add_child(Assets.view(portrait,Vector2(34,34)))
		# An alternate account keeps its own resolution path in the report.
		if selected and id.begins_with("npc_") and not id.begins_with("npc_alt_"): public_portrait=portrait
		profile_link(ui,cells,id,nickname,16).add_theme_font_override("font",BOLD)
	if full:
		_history_cell(cells,"Тип" if heading_row else _duel_type(result),140,MUTED)
		_history_cell(cells,"Карта" if heading_row else str(result.get("map","—")),177,MUTED)
	_history_cell(cells,"Режим" if heading_row else mode,75,MUTED if heading_row else Duels._duel_ink(mode),not heading_row)
	_history_cell(cells,"Счёт" if heading_row else score,82,MUTED if heading_row else tint,not heading_row)
	var delta := int(result.get("elo_delta",0))
	var ranked := bool(result.get("ranked",false))
	_history_cell(cells,"Elo" if heading_row else ("%+d"%delta if ranked else "—"),55,tint if ranked and delta!=0 else MUTED)
	var arrow:=_history_cell(cells,"" if heading_row else "›",25,ORANGE if selected else MUTED,true)
	if not heading_row:
		rows[index]={"report":report,"date":date_label,"arrow":arrow}
		_mark_history_row(rows[index],selected)
	return public_portrait

static func _history_pager(ui, parent: Control, start: int, shown: int, count: int, pages: int) -> void:
	var pager := row(parent,6)
	var scope := label("%d–%d из %d"%[start+1,start+shown,count],15,MUTED)
	scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pager.add_child(scope)
	var current := int(ui.aim_history_page)
	for spec in [["«","Самые новые дуэли",-current],["‹","Предыдущая страница",-1],["›","Следующая страница",1],["»","Самые ранние дуэли",pages-1-current]]:
		if spec[0]=="›": pager.add_child(fixed_label("%d / %d"%[current+1,pages],16,WHITE,92))
		var delta := int(spec[2])
		var nav := action(pager,str(spec[0]),Callable(ui,"_aim_history_turn").bind(delta),false,false,38)
		nav.name = "AimHistory"+str({"«":"First","‹":"Previous","›":"Next","»":"Last"}[spec[0]])
		nav.size_flags_horizontal = Control.SIZE_SHRINK_END
		nav.custom_minimum_size.x = 48
		nav.tooltip_text = spec[1]
		nav.add_theme_font_size_override("font_size",21)
		nav.disabled = delta==0 or current+delta<0 or current+delta>=pages

# Open the existing history report over LINK. Never switch to the personal
# AIM tab or follow identity links from a public snapshot.
static func open_calendar_duel(ui,last: Dictionary) -> void:
	if not is_instance_valid(ui) or last.is_empty(): return
	var host: Control=ui.page_container
	if not is_instance_valid(host) or not host.is_inside_tree() or host.has_node("AimCalendarDuelReport") or host.has_node("DMVisitReport"): return
	var available := host.get_viewport_rect().size
	var area := Vector2i(mini(760,int(available.x*0.93)),mini(348 if round_report(last).is_empty() else 735,int(available.y*0.88)))
	var dialog := AcceptDialog.new()
	dialog.name="AimCalendarDuelReport"
	dialog.title="AIM HUB   /   Разбор дуэли"
	dialog.ok_button_text="Закрыть"
	dialog.exclusive=true
	dialog.add_theme_stylebox_override("panel",surface(BG,LINE,10))
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	host.add_child(dialog)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	dialog.add_child(scroll)
	var sheet := column(scroll,9)
	_history_detail(ui,sheet,last,null,float(area.x)-36.0)
	dialog.popup_centered(area)

static func _calendar_duelist(parent: Control,id: String,caption: String) -> void:
	if not id.is_empty() and not id.begins_with("npc_alt_"):
		var portrait := Assets.view(Assets.avatar(id),Vector2(56,56))
		portrait.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		parent.add_child(portrait)
	var nickname := strong_label(caption,17,WHITE,true)
	nickname.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	nickname.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(nickname)

static func _history_detail(ui,detail: Control,last: Dictionary,known_portrait: Texture2D=null,report_width: float=INF) -> void:
	var snapshot := is_finite(report_width)
	var drawn := snapshot and int(last.get("our_score",-1))==int(last.get("enemy_score",-2))
	var tint := MUTED if drawn else (GREEN if bool(last.get("won",false)) else RED)
	var header := row(detail)
	var title := strong_label("Разбор дуэли",21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var day := int(last.get("day",1))
	header.add_child(fixed_label("День %d   ·   %s"%[day,Calendar.date_text(day)],15,MUTED))
	var result := panel(detail,"",Color.TRANSPARENT,INPUT,14)
	var field := row(result)
	var mode := str(last.get("mode","—"))
	field.add_child(fixed_label(mode,15,Duels._duel_ink(mode)))
	var map_name := label(str(last.get("map","—")),15,MUTED)
	map_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_child(map_name)
	var kind := str(last.get("calendar_kind","")) if snapshot else _duel_type(last)
	if not kind.is_empty(): field.add_child(fixed_label(kind,15,ORANGE))
	var duel := row(result)
	var own := column(duel,5)
	if snapshot:
		_calendar_duelist(own,str(last.get("a","")),str(last.get("a_name","—")))
	else:
		avatar(own,ui,"you",62)
		profile_link(ui,own,"you",name_for(ui,"you"),17).alignment = HORIZONTAL_ALIGNMENT_CENTER
	var center := column(duel,3)
	var our := maxi(0,int(last.get("our_score",0)))
	var enemy := maxi(0,int(last.get("enemy_score",0)))
	var score := strong_label("%d : %d"%[our,enemy],36,WHITE)
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(score)
	var outcome := strong_label("НИЧЬЯ" if drawn else ("ПОБЕДА" if bool(last.get("won",false)) else "ПОРАЖЕНИЕ"),16,tint)
	outcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(outcome)
	result_ribbon(center,our,enemy,5)
	var opponent := column(duel,5)
	var id := str(last.get("b",""))
	if snapshot:
		_calendar_duelist(opponent,id,str(last.get("name","—")))
	else:
		if known_portrait==null:
			avatar(opponent,ui,id,62)
		else:
			opponent.add_child(Assets.view(known_portrait,Vector2(62,62)))
		profile_link(ui,opponent,id,str(last.get("name","—")),17).alignment = HORIZONTAL_ALIGNMENT_CENTER
	if int(last.get("best_of",1))==3:
		line(result,"Финал · BO3","Карта %d · серия %s" % [int(last.get("series_map",1)),str(last.get("series_score",""))],ORANGE)
	var ranked := bool(last.get("ranked",false))
	var delta := int(last.get("elo_delta",0))
	var elo_text := "%+d"%delta if ranked else "Без изменений"
	if snapshot and (not last.get("ranked") is bool or (ranked and not last.has("elo_delta"))): elo_text="—"
	Duels._duel_stat(row(result),"AIM Elo",elo_text,tint if ranked and delta!=0 else MUTED)
	if last.has("money_stake"):
		var profit := int(last.get("money_profit",0))
		line(result,"Взнос $%d   ·   чистый результат"%int(last.get("money_stake",0)),("+$%d"%profit) if profit>=0 else ("-$%d"%absi(profit)),GREEN if profit>=0 else RED)
	_round_breakdown(ui,detail,last,report_width)

# Derive every insight from the recorded round sequence; old incomplete records
# retain the final score but never get invented momentum or streak statistics.
static func round_report(result: Dictionary) -> Dictionary:
	var rounds: Variant = result.get("rounds",[])
	if not rounds is Array or rounds.is_empty(): return {}
	var scores := [0,0]
	var points: Array = []
	var streaks := [0,0]
	var run := 0
	var previous := -1
	var lead := 0
	var deficit := 0
	for raw in rounds:
		if not (raw is int or raw is float) or (raw!=0 and raw!=1): return {}
		var side := int(raw)
		scores[side] += 1
		run = run+1 if previous==side else 1
		previous = side
		streaks[side] = maxi(int(streaks[side]),run)
		var difference: int = scores[0]-scores[1]
		lead = maxi(lead,difference)
		deficit = maxi(deficit,-difference)
		points.append({"a":scores[0],"b":scores[1],"side":side,"diff":difference})
	if scores[0]!=int(result.get("our_score",-1)) or scores[1]!=int(result.get("enemy_score",-1)): return {}
	return {"points":points,"lead":lead,"deficit":deficit,"streaks":streaks}

class DuelMomentum extends Control:
	var points: Array = []
	var ru := false
	func _ready() -> void:
		custom_minimum_size = Vector2(0,134)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = " "
		resized.connect(queue_redraw)
	func _draw() -> void:
		if points.is_empty(): return
		var font := TYPE
		var area := Rect2(60,15,maxf(1.0,size.x-75),maxf(1.0,size.y-44))
		var bound := 1
		for p in points: bound = maxi(bound,absi(int(p["diff"])))
		var zero := area.get_center().y
		for tick in [-bound,0,bound]:
			var y := zero-float(tick)/bound*area.size.y*0.5
			draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),LINE if tick!=0 else MUTED.darkened(0.25),1.0,true)
			draw_string(font,Vector2(2,y+4),"%+d"%tick if tick!=0 else "0",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		var last := Vector2(area.position.x,zero)
		for i in range(points.size()):
			var p: Dictionary = points[i]
			var point := Vector2(area.position.x+area.size.x*float(i+1)/points.size(),zero-float(p["diff"])/bound*area.size.y*0.5)
			var ink := GREEN if point.y<zero or (is_equal_approx(point.y,zero) and last.y<=zero) else RED
			var start_zero := is_equal_approx(last.y,zero)
			var end_zero := is_equal_approx(point.y,zero)
			# Round differences change by exactly one, so sign changes pass
			# through zero. Avoid duplicate vertices on those endpoints.
			if start_zero and not end_zero:
				draw_colored_polygon(PackedVector2Array([last,point,Vector2(point.x,zero)]),Color(ink,0.10))
			elif end_zero and not start_zero:
				draw_colored_polygon(PackedVector2Array([last,point,Vector2(last.x,zero)]),Color(ink,0.10))
			elif not start_zero and not end_zero:
				draw_colored_polygon(PackedVector2Array([last,point,Vector2(point.x,zero),Vector2(last.x,zero)]),Color(ink,0.10))
			draw_line(last,point,Color(ink,0.2),5.0,true)
			draw_line(last,point,ink,2.0,true)
			draw_circle(point,2.8,ink)
			last = point
		draw_string(font,Vector2(area.position.x,size.y-3),"0",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,MUTED)
		draw_string(font,Vector2(area.position.x,size.y-5),str(points.size()),HORIZONTAL_ALIGNMENT_RIGHT,area.size.x,CHART_FONT_SIZE,MUTED)
	func _get_tooltip(at: Vector2) -> String:
		if points.is_empty(): return ""
		var index := clampi(roundi((at.x-31)/maxf(1.0,size.x-46)*points.size())-1,0,points.size()-1)
		var p: Dictionary = points[index]
		return ("Раунд %d · %d:%d · отрыв %+d" if ru else "Round %d · %d:%d · lead %+d")%[index+1,int(p["a"]),int(p["b"]),int(p["diff"])]

static func _round_breakdown(ui,detail: Control,last: Dictionary,report_width: float=INF) -> void:
	var data := round_report(last)
	if data.is_empty():
		detail.add_child(label("Последовательность раундов этой дуэли не сохранилась.",16,MUTED,true))
		return
	var summary := row(detail,8)
	var lead := int(data["lead"])
	var deficit := int(data["deficit"])
	metric(summary,"Макс. отрыв","+%d"%lead if lead else "0",GREEN)
	metric(summary,"Макс. отставание","−%d"%deficit if deficit else "0",RED)
	metric(summary,"Серии побед / поражений","%d / %d"%data["streaks"])
	var plot := panel(detail,"",Color.TRANSPARENT,INPUT,10)
	plot.add_child(strong_label("Разница в счёте по раундам",16))
	var chart := DuelMomentum.new()
	chart.name = "AimMomentumChart"
	chart.points = data["points"]
	chart.ru = ui.ui_language=="ru"
	plot.add_child(chart)
	var heading_row := row(detail,12)
	var title := strong_label("Ход дуэли",17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_row.add_child(title)
	heading_row.add_child(fixed_label("+  Победа",14,GREEN))
	heading_row.add_child(fixed_label("−  Поражение",14,RED))
	# Wide cells keep scores like 13:12 legible. At normal width the second
	# half starts on a new line, just as in the actual 12-round break.
	var grid := GridContainer.new()
	grid.name = "AimRoundTimeline"
	var width := minf(UISizes.workspace_size(ui).x,report_width)
	grid.columns = 13 if width>=1560 or (width>=830 and width<1140) else 7
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	detail.add_child(grid)
	var skins := [_flat(PANEL.lerp(GREEN,0.12),5,1,6),_flat(PANEL.lerp(RED,0.12),5,1,6)]
	for i in data["points"].size():
		if i==12:
			while grid.get_child_count()%grid.columns!=0: grid.add_child(Control.new())
		var point: Dictionary = data["points"][i]
		var won := int(point["side"])==0
		var ink := GREEN if won else RED
		var block := PanelContainer.new()
		block.add_theme_stylebox_override("panel",skins[0 if won else 1])
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.tooltip_text = "Раунд %d · %s · счёт %d:%d"%[i+1,"Победа" if won else "Поражение",int(point["a"]),int(point["b"])]
		block.mouse_filter = Control.MOUSE_FILTER_STOP
		grid.add_child(block)
		var stack := column(block,1)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number := label("%d  %s"%[i+1,"+" if won else "−"],13,ink)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(number)
		var value := strong_label("%d:%d"%[int(point["a"]),int(point["b"])],14,WHITE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(value)
