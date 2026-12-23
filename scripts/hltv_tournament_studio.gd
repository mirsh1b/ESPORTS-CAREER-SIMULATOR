extends "res://scripts/hltv_tournament_studio/controls.gd"

func setup(owner_ui: Control, data: Array[Dictionary], day: int, mode: int, navigation: Callable, change_mode: Callable) -> void:
	ui = owner_ui
	events = data
	today = maxi(1,day)
	variant = clampi(mode,1,5)
	route = navigation
	mode_changed = change_mode
	selected_day = clampi(int(ui.get_meta("hltv_tours_calendar_day",today)),maxi(1,today-91),today+91)
	week_offset = floori(float(selected_day-today)/7.0)
	current_id = str(ui.get_meta("hltv_tours_entry",""))
	current_match = str(ui.get_meta("hltv_tours_match",""))
	if not events.is_empty():
		var selected:=_event(current_id)
		current_id=str(selected.id)
		current_match=str(_match(selected).get("id",""))
	status_filter = str(ui.get_meta("hltv_tours_filter","all"))
	selected_tier = str(ui.get_meta("hltv_tours_tier","all"))
	query = str(ui.get_meta("hltv_tours_query",""))
	var th := Theme.new()
	th.default_font = REG
	th.default_font_size = 17
	theme = th
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",0)
	name = "TournamentStudio"
	_render()

func _remember() -> void:
	ui.set_meta("hltv_tours_entry",current_id)
	ui.set_meta("hltv_tours_match",current_match)
	ui.set_meta("hltv_tours_calendar_day",selected_day)
	ui.set_meta("hltv_tours_filter",status_filter)
	ui.set_meta("hltv_tours_tier",selected_tier)
	ui.set_meta("hltv_tours_query",query)

func _event(id: String) -> Dictionary:
	for e in events:
		if e.id == id:
			return e
	for state in ["live","playing","next"]:
		var first: Dictionary={}
		for e in events:
			if e.state!=state: continue
			if first.is_empty() or int(e.start)<int(first.start): first=e
		if not first.is_empty(): return first
	return events[0] if not events.is_empty() else {}

func _all_series(e: Dictionary) -> Array:
	return e.get("qualifiers",[]) + e.series

func _match(e: Dictionary) -> Dictionary:
	for m in _all_series(e):
		if m.id == current_match:
			return m
	return _preferred_match(e)

func _preferred_match(e: Dictionary) -> Dictionary:
	var next: Dictionary={}
	var last: Dictionary={}
	for m in _all_series(e):
		if m.status=="live": return m
		if m.status=="next" and int(m.day)>=today and (next.is_empty() or int(m.day)<int(next.day)):
			next=m
		if m.status in ["done","technical"] and (last.is_empty() or int(m.day)>=int(last.day)):
			last=m
	if not next.is_empty() and e.origin!="archive": return next
	if not last.is_empty(): return last
	return e.series.front() if not e.series.is_empty() else {}

func change_view(i: int) -> void:
	if variant==i: return
	variant=i
	_render()

func _set_mode(i: int) -> void:
	mode_changed.call(i)

func _set_page(i: int) -> void:
	route.call("schedule" if i==1 else "results",_event(current_id),{}, "")

func choose(id: String) -> void:
	current_id = id
	current_match = str(_preferred_match(_event(id)).get("id",""))
	_remember()

func _select_event(id: String, go: int = -1) -> void:
	choose(id)
	if go >= 0:
		_set_page(go)
	else:
		restore_focus = "StudioBracketEdition_"+id if variant==4 else ("TournamentDivision_"+str(_event(id).tier) if variant==5 else "Select_"+id)
		_render()

func _select_match(id: String, go: int = -1) -> void:
	current_match = id
	_remember()
	if go >= 0:
		route.call("series",_event(current_id),_match(_event(current_id)),"Game_"+id)
	else:
		restore_focus = "Game_"+id
		_render()
		_reveal_series.call_deferred(id)

func _reveal_series(id: String) -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	if not is_inside_tree() or not is_visible_in_tree() or variant!=4 or current_match!=id: return
	var detail:=find_child("BracketDetail",true,false) as Control
	if is_instance_valid(detail): ui.page_scroll.ensure_control_visible(detail)

func _surface() -> VBoxContainer:
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel",Kit.skin(BG))
	add_child(stage)
	return _v(_m(stage,28,10),14)

func _render() -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	body = _surface()
	if events.is_empty():
		_page_title(body,"Турниры")
		_para(body,"Турниры пока не опубликованы.")
		return
	match variant:
		1:
			var catalog:=preload("res://scripts/hltv_tournament_studio/catalog.gd").new()
			body.add_child(catalog)
			catalog.build(self)
		2: _feature()
		3: _calendar()
		4: _bracket_home()
		5: _tiers()
	if not restore_focus.is_empty():
		var control_name:=restore_focus.validate_node_name()
		restore_focus = ""
		_focus_control.call_deferred(control_name)

func _focus_control(control_name: String) -> void:
	if not is_inside_tree(): return
	var node := find_child(control_name,true,false) as Control
	if is_instance_valid(node) and node.is_inside_tree() and node.is_visible_in_tree(): node.grab_focus()

func build_navigation(parent: Control, index: int, switch_page: Callable) -> void:
	var nav:=_m(parent,28,8)
	var rail:=Sheet.flow(nav,6)
	var home:=_btn(rail,"Турниры",switch_page.bind(0),"TournamentPage0",false,BLUE,48,24)
	home.icon=Kit.symbol("cup")
	home.add_theme_constant_override("icon_max_width",26)
	home.add_theme_color_override("icon_normal_color",GOLD)
	home.custom_minimum_size.x=197
	home.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	for i in range(1,8):
		var mode:=i<=5
		var text: String=MODES[i-1] if mode else PAGES[i-5]
		var selected: bool=(index==0 and variant==i) if mode else index==i-5
		var action:=_set_mode.bind(i) if mode else switch_page.bind(i-5)
		var key:="TournamentMode%d"%i if mode else "TournamentPage%d"%(i-5)
		var b:=_btn(rail,text,action,key,selected,BLUE,48,17)
		var normal:=Kit.skin(Kit.SELECTED if selected else BG)
		normal.border_width_bottom=3 if selected else 0
		normal.border_color=Kit.SKY
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_stylebox_override("hover",Kit.skin(Kit.HIGH))
		b.add_theme_stylebox_override("pressed",Kit.skin(Kit.SELECTED))
	_line(parent)

func _page_title(p: Node, label: String) -> void:
	var r:=Sheet.flow(p,16)
	_lbl(r,label,28,INK,true)
	_lbl(r,Dates.display_date(today),18,MUTED)

func _datum(p: Node,key: String,value: String,accent: Color = INK) -> VBoxContainer:
	var col := _v(p,2)
	_lbl(col,key,16,MUTED,true)
	_lbl(col,value,27,accent,true)
	return col

func _event_strip(p: Node) -> void:
	var r:=Sheet.flow(p,8)
	r.name="TournamentBracketEditions"
	var editable: Array[Dictionary]=[]
	var seen: Dictionary={}
	for entry in events:
		if seen.has(entry.tier): continue
		seen[entry.tier]=true
		editable.append(entry)
	var selected:=_event(current_id)
	for entry in editable:
		var key:=str(entry.id)
		var b:=_btn(r,"%s · %s %s"%[F.TIER_INFO[entry.tier][0],entry.name,entry.dates.left(5) if entry.tier=="AM" else str(entry.edition).replace("Выпуск ","№")],_select_event.bind(key),"StudioBracketEdition_"+key,key==selected.id,_tier(entry),48,16)
		b.custom_minimum_size.x=259.0
		b.tooltip_text="%s · %s · %s"%[entry.name,entry.edition,entry.dates]
		_wide(b)
	if editable.size()==events.size(): return
	var menu:=OptionButton.new()
	menu.name="TournamentBracketArchivePicker"
	menu.fit_to_longest_item=false
	menu.clip_text=true
	menu.add_theme_font_override("font",BOLD)
	menu.add_theme_font_size_override("font_size",19)
	menu.custom_minimum_size=Vector2(218,48)
	menu.add_theme_stylebox_override("normal",_style(SURFACE,EDGE,8,14))
	r.add_child(menu)
	menu.add_item("Все выпуски")
	for i in range(events.size()):
		var entry:=events[i]
		menu.add_item("%s · %s · %s"%[F.TIER_INFO[entry.tier][0],entry.name,entry.edition+" · "+entry.dates])
		if entry.id==selected.id and not entry in editable: menu.select(i+1)
	menu.item_selected.connect(func(i: int):
		if i>0: _select_event(str(events[i-1].id))
	)

func _participants(p: Node,e: Dictionary,columns: int = 2) -> void:
	if e.teams.is_empty():
		_para(p,"Составы ещё не объявлены. Дата и слот турнира показаны отдельно.",20,MUTED)
		return
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation",15)
	grid.add_theme_constant_override("v_separation",7)
	p.add_child(grid)
	for key in e.teams:
		if str(key).is_empty(): continue
		var box := _panel(grid,INSET,Color("#2b4059"),9)
		_wide(box)
		_team_row(_m(box,8,5),str(key))

func _cover(p: Node,map_name: String, height: int = 230, opacity: float = 1.0) -> TextureRect:
	var tex := TextureRect.new()
	tex.texture = Art.map_art(map_name)
	tex.custom_minimum_size.y = height
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.modulate = Color(1,1,1,opacity)
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(tex)
	return tex

func _match_query(e: Dictionary) -> bool:
	var q := query.strip_edges().to_lower()
	if q.is_empty():
		return true
	var bag: String = "%s %s %s %s %s %s" % [e.name,e.edition,e.tier,e.dates,F.TIER_INFO[e.tier][0],"миксы" if e.tier=="AM" else ""]
	for id in e.teams:
		bag += " "+_team_label(str(id))
	return q in bag.to_lower()

func _feature() -> void:
	_page_title(body,"Главное на сцене")
	var lead := _lead_event()
	var m := _preferred_match(lead)
	var hero := split(body,1240,16)
	var big := _panel(hero,Color("#182a40"),Color("#536793"))
	_wide(big,2.4)
	var stack := Control.new()
	stack.custom_minimum_size.y = 420
	big.add_child(stack)
	var maps: Array = m.get("maps",[])
	var has_map := not maps.is_empty()
	var image := _cover(stack,str(maps.back().name) if has_map else "Nuke",0,0.49)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := TextureRect.new()
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#101a30"),Color("#17263be6"),Color("#18233730")])
	gradient.offsets = PackedFloat32Array([0.0,0.47,1.0])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0,0.5)
	texture.fill_to = Vector2(1,0.5)
	layer.texture = texture
	stack.add_child(layer)
	var margins := _m(big,33,24)
	var h := _v(margins,7)
	var tags := Sheet.flow(h,11)
	_chip(tags,"ГЛАВНЫЙ МАТЧ" if not m.is_empty() else "НА СЦЕНЕ",LILAC,18,true)
	_status(tags,str(m.get("status",lead.state)))
	if not m.is_empty(): _chip(tags,(str(m.stage)+"  •  "+str(m.format)).to_upper(),SECOND,16)
	_lbl(h,str(lead.name),65,INK,true,true)
	_lbl(h,str(m.get("stage",lead.phase))+" · "+str(lead.edition),26,SECOND,true,true)
	if not m.is_empty():
		_series_score(h,m,true)
	if has_map:
		var back: Dictionary=maps.back()
		_lbl(h,"%s  •  %s:%s"%[str(back.name).to_upper(),back.a,back.b],21,MINT,true)
	else:
		_lbl(h,str(lead.dates),21,MINT,true)
	_spacer(h,5)
	var action := Sheet.flow(h,12)
	_btn(action,"Открыть серию  ›" if not m.is_empty() else "Открыть выпуск  ›",_open_series.bind(lead,m,"FeatureLive"),"FeatureLive",true,MINT,53,21)
	_btn(action,"Вся сетка",_select_event.bind(str(lead.id),1),"FeatureBracket",false,LILAC,53,21)
	var side := _block(hero,Color("#1b2b3f"),Color("#3c5774"),24,20,11)
	_wide(side.get_parent().get_parent(),1.0)
	_archive_card(side,_latest_archive(),"FeatureArchive",false)
	_strip_title(body,"ЛЕНТА","Следующие события",F.month(today)+" · игровая карьера")
	var next := split(body,1080,14)
	for upcoming in _upcoming(str(lead.id),3):
		var card := _block(next,SURFACE,EDGE,22,17,7)
		_wide(card.get_parent().get_parent())
		var hp := _h(card,9)
		_tier_pill(hp,upcoming)
		_wide(_lbl(hp,str(upcoming.dates),17,MUTED,true,true))
		_lbl(card,str(upcoming.name),31,INK,true,true)
		_lbl(card,money(upcoming)+(" / игрок" if upcoming.tier=="AM" else "")+"   ·   "+_n_team(upcoming),19,_tier(upcoming),true,true)
		_btn(card,"Расписание  ›",_select_event.bind(str(upcoming.id),1),"FeatureNext_"+str(upcoming.id),false,_tier(upcoming),42,18)
	if next.get_child_count()==0: _para(next,"Новые даты ещё не объявлены.",21,MUTED)

func _lead_event() -> Dictionary:
	for state in ["live","playing","next","done"]:
		for e in events:
			if e.state==state and not _all_series(e).is_empty(): return e
	return _event(current_id)

func _latest_archive() -> Dictionary:
	var archived: Dictionary={}
	for e in events:
		if e.origin=="archive" and (archived.is_empty() or int(e.end)>int(archived.end)):
			archived=e
	return archived

func _upcoming(exclude: String="", limit: int=3) -> Array[Dictionary]:
	var selected: Array[Dictionary]=[]
	for e in events:
		if e.id==exclude or e.state not in ["next","tbd"]: continue
		selected.append(e)
	selected.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var aa:=int(a.start)
		var bb:=int(b.start)
		return aa>0 and (bb<=0 or aa<bb)
	)
	return selected.slice(0,limit)

func _archive_card(p: Node, e: Dictionary, key: String, compact: bool) -> void:
	_strip_title(p,"АРХИВ","Последний чемпион" if compact else "Последний итог","",GOLD)
	if e.is_empty():
		_para(p,"Завершённых выпусков пока нет.",20,MUTED)
		return
	if compact:
		_team_row(p,str(e.champion),true)
	else:
		_icon(p,_optional_icon(TROPHY_PATH),51)
		_lbl(p,_team_label(str(e.champion)) if not str(e.champion).is_empty() else "Чемпион не сохранён",41,INK,true,true)
	_lbl(p,str(e.name)+" · "+str(e.edition),22,SECOND,true,true)
	var mvp:=str(e.get("mvp","")).strip_edges()
	if not mvp.is_empty():
		_line(p)
		_lbl(p,"MVP ТУРНИРА",16,MUTED,true)
		_lbl(p,mvp,25,GOLD,true,true)
	_btn(p,"Финал и карты  ›" if not compact else "Открыть архив  ›",_select_event.bind(str(e.id),2),key,false,GOLD,46,19)

func _for_date(day: int) -> Array:
	var result := []
	for e in events:
		for m in _all_series(e):
			if int(m.day)==day: result.append({"event":e,"match":m})
	return result

func _set_day(day: int) -> void:
	selected_day = day
	_remember()
	restore_focus = "TournamentDate_%d"%day
	_render()

func _move_week(offset: int) -> void:
	var target:=clampi(week_offset+offset,-13,13)
	week_offset=target
	_set_day(maxi(1,today+target*7))

func _calendar() -> void:
	_page_title(body,"Календарь турниров")
	var days := _block(body,Color("#172b3b"),Color("#385967"),20,16,10)
	var cap := Sheet.flow(days,10)
	var first:=maxi(1,today+week_offset*7)
	_lbl(cap,F.month(selected_day),30,INK,true)
	_btn(cap,"‹",_move_week.bind(-1),"TournamentWeekPrevious",false,MINT,40,20).disabled=first<=1 or week_offset<=-13
	_chip(cap,"НЕДЕЛЯ  "+Dates.date_text(first).left(5)+" – "+Dates.date_text(first+6).left(5),MINT,17)
	_btn(cap,"›",_move_week.bind(1),"TournamentWeekNext",false,MINT,40,20).disabled=week_offset>=13
	var rail := GridContainer.new()
	days.add_child(rail)
	rail.columns=7
	rail.add_theme_constant_override("h_separation",8)
	rail.add_theme_constant_override("v_separation",8)
	rail.resized.connect(func(): rail.columns=7 if rail.size.x>=1040 else (4 if rail.size.x>=620 else 2))
	for i in range(7):
		var key:=first+i
		var rows := _for_date(key)
		var card := _block(rail,Color("#203749") if key == selected_day else INSET,MINT.lerp(EDGE,0.43) if key == selected_day else EDGE,12,9,3)
		_wide(card.get_parent().get_parent())
		var top := _h(card,8)
		_lbl(top,Dates.weekday_text(key).left(2).to_upper(),15,MINT if key == selected_day else MUTED,true)
		_fill(top)
		if key==today: _lbl(top,"Сегодня",13,MINT,true)
		_wide(_btn(card,Dates.date_text(key).left(2),_set_day.bind(key),"TournamentDate_%d"%key,key==selected_day,MINT,47,26))
		_lbl(card,"Без серий" if rows.is_empty() else ("%d в сетке" % rows.size()),17,MUTED,true,true)
	var lane := split(body,1150,16)
	var stream := _block(lane,SURFACE,EDGE,20,16,11)
	_wide(stream.get_parent().get_parent(),1.72)
	var rows := _for_date(selected_day)
	_strip_title(stream,"ДАТА",Dates.date_text(selected_day).left(5)+" · Расписание","Матчей в сетке · "+str(rows.size()),MINT)
	if rows.is_empty():
		var plac := _block(stream,INSET,EDGE,22,30,9)
		_lbl(plac,"На этот день серий нет",29,INK,true)
		_para(plac,"Выбери другую дату или открой расписание ближайшего турнира.",21,MUTED)
	for wrapper in rows:
		var e: Dictionary = wrapper.event
		var m: Dictionary = wrapper.match
		var card := _block(stream,Color("#1c3041") if m.status=="live" else INSET, MINT.lerp(EDGE,0.35) if m.status=="live" else EDGE,14,12,8)
		var top := Sheet.flow(card,10)
		_tier_pill(top,e)
		_wide(_lbl(top,str(e.name),23,INK,true,true))
		_lbl(top,str(m.stage)+"  ·  "+str(m.format),17,MUTED,true)
		_status(top,str(m.status))
		var line := split(card,640,12)
		if m.status!="next": _datum(line,"ВРЕМЯ",str(m.time))
		var center := _v(line,3)
		_wide(center)
		_series_score(center,m,false)
		var focus:= "DateMatch_"+str(m.id)
		_btn(line,"Серия  ›",_open_series.bind(e,m,focus),focus,m.status=="live",MINT,49,18)
	var aside := _block(lane,Color("#192b3a"),EDGE,20,16,12)
	_wide(aside.get_parent().get_parent(),1.0)
	_strip_title(aside,"ДАЛЬШЕ","Скоро на сцене","",MINT)
	for e in _upcoming():
		var card := _block(aside,INSET,EDGE,14,11,5)
		var top := _h(card,8)
		_tier_pill(top,e)
		_wide(_lbl(top,str(e.dates),19,SECOND,true,true))
		_lbl(top,money(e)+(" / игрок" if e.tier=="AM" else ""),17,_tier(e),true)
		_lbl(card,str(e.name),27,INK,true,true)
		_btn(card,"Матчи и составы",_select_event.bind(str(e.id),1),"Calendar_"+str(e.id),false,_tier(e),39,17)
	if _upcoming().is_empty(): _para(aside,"Новые даты ещё не объявлены.",20,MUTED)
	_line(aside)
	var archive := _latest_archive()
	if not archive.is_empty(): _btn(aside,"Архив прошедших серий  ›",_select_event.bind(str(archive.id),2),"CalendarArchive",false,GOLD,40,18)

func _open_series(e: Dictionary, m: Dictionary, focus: String) -> void:
	current_id=str(e.id)
	current_match=str(m.get("id",""))
	_remember()
	route.call("series",e,m,focus)

func _bracket_home() -> void:
	_event_strip(body)
	var e:=_event(current_id)
	var banner:=poster(body,e)
	var top:=split(banner,1070,24)
	var info:=_v(top,8)
	_wide(info,1.8)
	var summary:=Sheet.flow(info,12)
	_tier_pill(summary,e)
	_status(summary,e.state)
	_lbl(summary,str(e.dates),18,INK,true)
	_para(info,str(e.name),36,INK).add_theme_font_override("font",BOLD)
	var facts:=Sheet.flow(top,24)
	facts.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_datum(facts,"НА ИГРОКА" if e.tier=="AM" else "ПРИЗОВОЙ ФОНД",money(e),GOLD)
	_datum(facts,"УЧАСТНИКИ",_n_team(e))
	var final:=_filtered_stage(e,"Финал")
	if not final.is_empty():
		var jump:=_btn(top,"К финалу  ↗",_open_series.bind(e,final[0],"BracketFinal"),"BracketFinal",true,BLUE,48,18)
		jump.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		primary(jump)
	banner.custom_minimum_size.y=103
	_bracket(body,e)
	var actions:=Sheet.flow(body,10)
	_btn(actions,"Расписание" if e.tier=="AM" else "Матчи и квалификация",_set_page.bind(1),"BracketSchedule",false,BLUE,44,17)
	if e.origin=="archive" or (e.origin=="active" and e.tier!="AM"):
		_btn(actions,"Итоги выпуска",_set_page.bind(2),"BracketResults",false,GOLD,44,17)
	if e.tier=="AM" and e.origin=="preview":
		_btn(actions,"Участие в турнире",route.bind("registration",e,{},""),"BracketRegistration",false,MINT,44,17)

func _tiers() -> void:
	_page_title(body,"Дивизионы")
	var region:=GridContainer.new()
	region.columns=2
	region.resized.connect(func(): region.columns=4 if region.size.x>=1480 else (2 if region.size.x>=720 else 1))
	region.add_theme_constant_override("h_separation",14)
	region.add_theme_constant_override("v_separation",14)
	body.add_child(region)
	var rank := 0
	var current := _event(current_id)
	for tier in ["AM","T3","T2","T1"]:
		var shortlist:=events.filter(func(e: Dictionary) -> bool: return e.tier==tier and e.origin!="archive")
		if shortlist.is_empty(): continue
		var e: Dictionary=current if current in shortlist else shortlist[0]
		var id:=str(e.id)
		rank += 1
		var cc := _tier(e)
		var col := _block(region,cc.lerp(SURFACE,0.92),cc.lerp(EDGE,0.4) if id==current.id else EDGE,19,16,9)
		_wide(col.get_parent().get_parent())
		var top := _h(col,9)
		_tier_pill(top,e)
		_fill(top)
		_lbl(top,"0%d / 04"%rank,17,MUTED,true)
		_lbl(col,str(F.TIER_INFO[e.tier][1]),26,INK,true,true)
		_line(col,cc.lerp(EDGE,0.58))
		var state := _h(col,7)
		_status(state,e.state)
		_lbl(col,str(e.name),32,INK,true,true)
		_lbl(col,str(e.dates),20,SECOND,true,true)
		_lbl(col,money(e)+(" / игрок" if e.tier=="AM" else ""),26,cc,true,true)
		_lbl(col,_n_team(e)+"  ·  "+str(e.edition),17,MUTED,true,true)
		var strip := _h(col,7)
		if e.teams.is_empty():
			_lbl(strip,"Участники уточняются",19,MUTED)
		else:
			var shown:=mini(4,e.teams.size())
			for i in range(shown):
				var tag:=str(e.teams[i])
				var box := _panel(strip,INSET,EDGE,8)
				if tag.begins_with("~"): _lbl(_m(box,5,5),_team_label(tag).left(2),17,SKY,true)
				else: _icon(_m(box,5,5),Art.logo(tag),27)
				box.tooltip_text=_team_label(tag)
			if e.teams.size()>shown: _lbl(strip,"+%d"%(e.teams.size()-shown),17,MUTED,true)
		_btn(col,"Выбранный выпуск" if id==current.id else "Выбрать выпуск  ›",_select_event.bind(id),"TournamentDivision_"+tier,id==current.id,cc,44,18)
	var dock := split(body,1180,16)
	var focus := _block(dock,Color("#1a293b"),_tier(current).lerp(EDGE,0.55),22,16,9)
	_wide(focus.get_parent().get_parent(),1.68)
	_strip_title(focus,"ВЫБРАНО",str(current.name),str(current.edition),_tier(current))
	_para(focus,str(current.format)+"  ·  "+str(current.notes),20,SECOND)
	var m:=_preferred_match(current)
	if not m.is_empty(): _series_score(focus,m,false)
	var a := Sheet.flow(focus,10)
	_btn(a,"К сетке и расписанию  ›",_set_page.bind(1),"TierSchedule",true,_tier(current),43,19)
	if current.origin=="archive" or current.tier!="AM": _btn(a,"Итоги",_set_page.bind(2),"TierResults",false,GOLD,43,19)
	var recent := _block(dock,Color("#1c2a3c"),EDGE,18,16,8)
	_wide(recent.get_parent().get_parent())
	_archive_card(recent,_latest_archive(),"TierArchive",true)

func _series_score(p: Node,m: Dictionary,large: bool = false) -> HBoxContainer:
	var r := _h(p,11)
	_wide(_team_row(r,str(m.a),large),1.0)
	var score := _chip(r,F.score(m),MINT if m.status=="live" else INK,24 if large else 20,m.status=="live")
	score.custom_minimum_size.x = 94 if large else 71
	_wide(_team_row(r,str(m.b),large),1.0)
	return r

func _filtered_stage(e: Dictionary,stage: String) -> Array:
	var result := []
	for m in e.series:
		if m.stage == stage:
			result.append(m)
	return result

func _match_tile(p: Control,m: Dictionary) -> void:
	var id:=str(m.id)
	var active:=id==current_match
	var tip:="%s — %s  ·  %s  ·  %s %s  ·  %s"%[_team_label(m.a),_team_label(m.b),m.format,m.date,m.time,F.STATUS[m.status][0]]
	var tile:=Kit.btn(p,tip,0,0,0,0,_select_match.bind(id),Kit.SELECTED if active else SURFACE,BLUE if active else EDGE,8)
	tile.name=("Game_"+id).validate_node_name()
	tile.custom_minimum_size.y=118
	var margin:=_m(tile,14,8)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box:=_v(margin,4)
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	var head:=_h(box,8)
	_lbl(head,str(m.date)+"   "+str(m.time),14,SECOND,true)
	_wide(_lbl(head,str(F.STATUS[m.status][0]),14,MINT if m.status=="live" else MUTED,true,true))
	_lbl(head,str(m.format),14,SKY,true)
	for key in ["a","b"]:
		var points:=F.points(m,key)
		var other:=F.points(m,"b" if key=="a" else "a")
		var won: bool=m.status=="done" and points.is_valid_int() and other.is_valid_int() and int(points)>int(other)
		var row:=_team_row(box,str(m[key]))
		_lbl(row,points,22,MINT if won else INK,true)
	pass_clicks(margin)

func _bracket(p: Control,e: Dictionary) -> void:
	var stages: Array=[]
	for stage in ["1/4 финала","Полуфинал","Финал"]:
		var matches:=_filtered_stage(e,stage)
		if not matches.is_empty(): stages.append(matches)
	if stages.size()<2 and not e.qualifiers.is_empty(): stages.push_front(e.qualifiers)
	var rounds:=split(p,1050 if stages.size()==3 else 720,0)
	rounds.name="TournamentRounds"
	for i in stages.size():
		var matches: Array=stages[i]
		var first: Dictionary=matches.front()
		if i>0:
			var connector:=_m(rounds,0,0)
			connector.add_theme_constant_override("margin_top",40)
			var link:=BracketLinks.new()
			connector.add_child(link)
			link.pairings=matches.size()
			link.modulate.a=1.0 if stages[i-1].size()==2*matches.size() else 0.0
			connector.visible=not rounds.vertical
			rounds.resized.connect(func(): connector.visible=not rounds.vertical)
		var col:=_v(rounds,0)
		_wide(col)
		var heading:=_h(col,6)
		heading.custom_minimum_size.y=40
		_wide(_lbl(heading,str(first.stage),21,GOLD if first.stage=="Финал" else INK,true,true))
		_lbl(heading,str(first.format),15,MUTED,true)
		for m in matches:
			var cell:=_v(col,0)
			cell.size_flags_vertical=Control.SIZE_EXPAND_FILL
			cell.alignment=BoxContainer.ALIGNMENT_CENTER
			cell.custom_minimum_size.y=130
			_match_tile(cell,m)
	_selected_series(p,e,_match(e))

func _selected_series(p: Control,e: Dictionary,m: Dictionary) -> void:
	var panel:=_block(p,SURFACE,EDGE,19,16,10)
	panel.name="BracketDetail"
	if m.is_empty():
		_para(panel,"Серии ещё не опубликованы.",18,MUTED)
		return
	var row:=split(panel,1000,24)
	var summary:=_v(row,10)
	_wide(summary,1.35)
	summary.alignment=BoxContainer.ALIGNMENT_CENTER
	var header:=Sheet.flow(summary,12)
	_status(header,m.status)
	_lbl(header,str(m.stage)+"  ·  "+str(m.format),18,INK,true)
	_lbl(header,str(m.date)+("   "+str(m.time) if m.status!="next" else ""),17,SKY,true)
	_series_score(summary,m,true)
	if str(m.stage)=="Финал" and not str(e.champion).is_empty():
		_para(summary,"Победитель   ·   "+_team_label(e.champion),19,GOLD)
	var actions:=Sheet.flow(summary,8)
	_btn(actions,"Отчёт серии  ›" if m.status=="done" else "К матчам этапа  ›",_open_series.bind(e,m,"StudioSeries"),"StudioSeries",false,BLUE,42,16)
	var maps:=_v(row,6)
	_wide(maps)
	maps.alignment=BoxContainer.ALIGNMENT_CENTER
	if m.maps.is_empty():
		_para(maps,"Результаты карт появятся по ходу серии." if m.status in ["next","live"] else "Нет сохранённых карт.",17,MUTED)
	for i in m.maps.size():
		var map: Dictionary=m.maps[i]
		var key:="StudioMap_"+str(m.id)+"_"+str(i)
		var title:="Карта %d   %s   %s : %s"%[i+1,map.name,map.a,map.b]
		var b:=Kit.btn(maps,title,0,0,0,0,route.bind("map",e,{"series":m,"map":map},key),INSET,EDGE,7)
		b.name=key.validate_node_name()
		b.custom_minimum_size.y=60
		b.disabled=m.status!="done" or not bool(map.get("available",true))
		b.tooltip_text="Открыть протокол карты" if not b.disabled else "Подтверждённый протокол пока недоступен."
		var margin:=_m(b,10,6)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var line:=_h(margin,12)
		var pic:=_icon(line,Art.map_art(str(map.name)),44)
		pic.custom_minimum_size.x=84
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_wide(_lbl(line,"%d   %s"%[i+1,map.name],18,INK,true,true))
		_lbl(line,str(map.a),20,MINT if int(map.a)>int(map.b) else INK,true)
		_lbl(line,":",18,MUTED)
		_lbl(line,str(map.b),20,MINT if int(map.b)>int(map.a) else INK,true)
		if not b.disabled: _lbl(line,"›",20,SKY,true)
		pass_clicks(margin)
