extends "res://scripts/hltv_tournament_studio/controls.gd"

const CompactCup=preload("res://scripts/tournament_ui/compact/skin.gd")
const CompactLanes=preload("res://scripts/tournament_ui/compact/bracket_lanes.gd")

func setup(owner_ui: Control, data: Array[Dictionary], day: int, mode: int, navigation: Callable, change_mode: Callable) -> void:
	ui = owner_ui
	events = data
	today = maxi(1,day)
	variant = clampi(mode,1,5)
	route = navigation
	mode_changed = change_mode
	selected_day = clampi(int(ui.get_meta("hltv_tours_calendar_day",today)),1,today+122)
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
	return _v(_m(stage,18,6),9)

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
	var nav:=_m(parent,18,4)
	var rail:=Sheet.flow(nav,6)
	var home:=_btn(rail,"Турниры",switch_page.bind(0),"TournamentPage0",false,BLUE,40,22)
	home.icon=Kit.symbol("cup")
	home.add_theme_constant_override("icon_max_width",26)
	home.add_theme_color_override("icon_normal_color",GOLD)
	home.custom_minimum_size.x=162
	home.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	for i in range(1,8):
		var mode:=i<=5
		var text: String=MODES[i-1] if mode else PAGES[i-5]
		var selected: bool=(index==0 and variant==i) if mode else index==i-5
		var action:=_set_mode.bind(i) if mode else switch_page.bind(i-5)
		var key:="TournamentMode%d"%i if mode else "TournamentPage%d"%(i-5)
		var b:=_btn(rail,text,action,key,selected,BLUE,40,16)
		var normal:=Kit.skin(Kit.SELECTED if selected else BG)
		normal.border_width_bottom=3 if selected else 0
		normal.border_color=Kit.SKY
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_stylebox_override("hover",Kit.skin(Kit.HIGH))
		b.add_theme_stylebox_override("pressed",Kit.skin(Kit.SELECTED))
	_line(parent)

func _page_title(p: Node, label: String) -> void:
	var r:=Sheet.flow(p,16)
	_lbl(r,label,23,INK,true)
	_lbl(r,Dates.display_date(today),18,MUTED)

func _datum(p: Node,key: String,value: String,accent: Color = INK) -> VBoxContainer:
	var col := _v(p,2)
	_lbl(col,key,16,MUTED,true)
	_lbl(col,value,21,accent,true)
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
		var b:=_btn(r,"%s · %s %s"%[F.TIER_INFO[entry.tier][0],entry.name,entry.dates.left(5) if entry.tier=="AM" else str(entry.edition).replace("Выпуск ","№")],_select_event.bind(key),"StudioBracketEdition_"+key,key==selected.id,_tier(entry),38,15)
		b.custom_minimum_size.x=221.0
		b.tooltip_text="%s · %s · %s"%[entry.name,entry.edition,entry.dates]
		_wide(b)
	if editable.size()==events.size(): return
	var menu:=OptionButton.new()
	menu.name="TournamentBracketArchivePicker"
	menu.fit_to_longest_item=false
	menu.clip_text=true
	menu.add_theme_font_override("font",BOLD)
	menu.add_theme_font_size_override("font_size",19)
	menu.custom_minimum_size=Vector2(205,38)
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
	var hero := split(body,1070,12)
	var big := _panel(hero,Color("#182a40"),Color("#536793"))
	_wide(big,2.4)
	var stack := Control.new()
	stack.custom_minimum_size.y = 302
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
	var margins := _m(big,22,14)
	var h := _v(margins,7)
	var tags := Sheet.flow(h,11)
	_chip(tags,"ГЛАВНЫЙ МАТЧ" if not m.is_empty() else "НА СЦЕНЕ",LILAC,18,true)
	_status(tags,str(m.get("status",lead.state)))
	if not m.is_empty(): _chip(tags,(str(m.stage)+"  •  "+str(m.format)).to_upper(),SECOND,16)
	_lbl(h,str(lead.name),40,INK,true,true)
	_lbl(h,str(m.get("stage",lead.phase))+" · "+str(lead.edition),19,SECOND,true,true)
	if not m.is_empty():
		_series_score(h,m,true)
	if has_map:
		var back: Dictionary=maps.back()
		_lbl(h,"%s  •  %s:%s"%[str(back.name).to_upper(),back.a,back.b],21,MINT,true)
	else:
		_lbl(h,str(lead.dates),21,MINT,true)
	_spacer(h,5)
	var action := Sheet.flow(h,12)
	_btn(action,"Открыть серию  ›" if not m.is_empty() else "Открыть выпуск  ›",_open_series.bind(lead,m,"FeatureLive"),"FeatureLive",true,MINT,40,17)
	_btn(action,"Вся сетка",_select_event.bind(str(lead.id),1),"FeatureBracket",false,LILAC,40,17)
	var side := _block(hero,Color("#1b2b3f"),Color("#3c5774"),24,20,11)
	_wide(side.get_parent().get_parent(),1.0)
	_archive_card(side,_latest_archive(),"FeatureArchive",false)
	_strip_title(body,"ЛЕНТА","Следующие события",F.month(today)+" · игровая карьера")
	var next := split(body,1080,14)
	for upcoming in _upcoming(str(lead.id),3):
		var card := _block(next,SURFACE,EDGE,14,10,5)
		_wide(card.get_parent().get_parent())
		var hp := _h(card,9)
		_tier_pill(hp,upcoming)
		_wide(_lbl(hp,str(upcoming.dates),17,MUTED,true,true))
		_lbl(card,str(upcoming.name),22,INK,true,true)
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
		_lbl(p,_team_label(str(e.champion)) if not str(e.champion).is_empty() else "Чемпион не сохранён",28,INK,true,true)
	_lbl(p,str(e.name)+" · "+str(e.edition),17,SECOND,true,true)
	var mvp:=str(e.get("mvp","")).strip_edges()
	if not mvp.is_empty():
		_line(p)
		_lbl(p,"MVP ТУРНИРА",16,MUTED,true)
		_lbl(p,mvp,20,GOLD,true,true)
	_btn(p,"Финал и карты  ›" if not compact else "Открыть архив  ›",_select_event.bind(str(e.id),2),key,false,GOLD,46,19)

const Civil=preload("res://scripts/career_dates.gd")
const DAY_ROWS:=6
var agenda_page:=0

func _set_day(day: int) -> void:
	selected_day=maxi(1,day)
	agenda_page=0
	_remember()
	restore_focus="TournamentDate_%d"%selected_day
	_render()

func _flip_day(page: int) -> void:
	agenda_page=page
	_render()

func _month_index(bounds: Vector2i) -> Dictionary:
	var index:={}
	for e in events:
		var matches:=_all_series(e)
		# The qualification date is known before the draw. Only one link
		# per competition until actual pairings are published.
		var qualifier:=int(e.source.get("qualifier_day",0))
		if e.origin=="preview" and e.qualifiers.is_empty() and qualifier>0:
			matches.append(F.match_row(str(e.id)+"-qualifier","Квалификация",qualifier,1,"","","next",{},"18:00",0))
		for m in matches:
			var day:=int(m.day)
			if day<bounds.x or day>bounds.y: continue
			if not index.has(day): index[day]=[]
			index[day].append({"event":e,"match":m})
	for rows in index.values():
		rows.sort_custom(func(a,b): return str(a.match.time)<str(b.match.time))
	return index

func _calendar() -> void:
	var bounds:=Civil.month_bounds(selected_day)
	var index:=_month_index(bounds)
	var lane:=split(body,1110,12)
	var month:=_block(lane,SURFACE,EDGE,14,12,8)
	_wide(month.get_parent().get_parent(),1.42)
	var cap:=Sheet.flow(month,8)
	var prev:=_btn(cap,"‹",_set_day.bind(bounds.x-1),"TournamentMonthPrevious",false,BLUE,36,19)
	prev.disabled=bounds.x<=1
	prev.tooltip_text="Предыдущий месяц"
	_lbl(cap,F.month(selected_day),22,INK,true)
	var next:=_btn(cap,"›",_set_day.bind(bounds.y+1),"TournamentMonthNext",false,BLUE,36,19)
	next.disabled=bounds.y>=today+91
	next.tooltip_text="Следующий месяц"
	_btn(cap,"Сегодня",_set_day.bind(today),"TournamentToday",false,MINT,36,16)
	for tier in ["AM","T3","T2","T1"]:
		_lbl(cap,"● "+str(F.TIER_INFO[tier][0]),14,_tier({"tier":tier}),true)
	var grid:=GridContainer.new()
	grid.name="TournamentMonth"
	grid.columns=7
	month.add_child(grid)
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	for name_day in ["ПН","ВТ","СР","ЧТ","ПТ","СБ","ВС"]:
		var title:=_lbl(grid,name_day,14,SKY if name_day in ["СБ","ВС"] else MUTED,true)
		_wide(title)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i in Civil.weekday(bounds.x): _fill(grid)
	for day in range(bounds.x,bounds.y+1):
		_date_tile(grid,day,index.get(day,[]))
	var agenda:=_block(lane,SURFACE,EDGE,14,12,8)
	_wide(agenda.get_parent().get_parent())
	var head:=Sheet.flow(agenda,8)
	_lbl(head,Dates.display_date(selected_day),20,INK,true)
	var rows: Array=index.get(selected_day,[])
	var pages:=maxi(1,ceili(float(rows.size())/DAY_ROWS))
	agenda_page=clampi(agenda_page,0,pages-1)
	if pages>1:
		_btn(head,"‹",_flip_day.bind(agenda_page-1),"DayPrevious",false,BLUE,34,17).disabled=agenda_page==0
		_lbl(head,"%d / %d"%[agenda_page+1,pages],15,SECOND,true)
		_btn(head,"›",_flip_day.bind(agenda_page+1),"DayNext",false,BLUE,34,17).disabled=agenda_page+1==pages
	_line(agenda)
	if rows.is_empty():
		_para(agenda,"На этот день матчей пока нет.",18,SECOND)
		for e in _upcoming("",4):
			if e.start<=selected_day: continue
			_btn(agenda,str(e.dates).left(5)+"   "+str(e.name),_set_day.bind(int(e.start)),"Jump_"+str(e.id),false,_tier(e),38,16)
	for i in range(agenda_page*DAY_ROWS,mini(rows.size(),(agenda_page+1)*DAY_ROWS)):
		var e: Dictionary=rows[i].event
		var m: Dictionary=rows[i].match
		var key:="DateMatch_"+str(m.id)
		var section:=_block(agenda,INSET,_tier(e).lerp(EDGE,0.68),10,6,3)
		var top:=_h(section,8)
		_lbl(top,str(m.time),16,_tier(e),true)
		_wide(_lbl(top,str(e.name),16,INK,true,true))
		_lbl(top,str(m.stage)+"  ·  "+str(m.format),14,MUTED)
		var line:=_h(section,6)
		var names:="Жеребьёвка впереди" if m.a=="" and m.b=="" else _team_label(m.a)+"  —  "+_team_label(m.b)
		_wide(_lbl(line,names,17,SECOND,true,true))
		var caption:="Сетка" if m.status=="next" else F.score(m)
		_btn(line,caption+"  ›",_open_series.bind(e,m,key),key,m.status=="live",_tier(e),32,15)

func _date_tile(grid: GridContainer,day: int,rows: Array) -> void:
	var active:=day==selected_day
	var accent:=MINT if day==today else SKY
	var fill:=Kit.SELECTED if active else (INSET if rows.is_empty() else Kit.HIGH)
	var tip:=Dates.display_date(day)
	var entries:={}
	for item in rows:
		var e: Dictionary=item.event
		if entries.has(e.id): continue
		entries[e.id]=item
		tip+="\n%s  %s  ·  %s"%[item.match.time,e.name,item.match.stage]
	var tile:=Kit.btn(grid,tip,0,0,0,0,_set_day.bind(day),fill,accent if active or day==today else EDGE,6)
	tile.name="TournamentDate_%d"%day
	tile.custom_minimum_size=Vector2(0,77)
	_wide(tile)
	var margin:=_m(tile,7,5)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content:=_v(margin,2)
	var head:=_h(content,3)
	_lbl(head,Dates.date_text(day).left(2),17,accent if day==today or active else (MUTED if day<today else INK),true)
	_fill(head)
	if day==today: _lbl(head,"●",14,MINT)
	if entries.size()>2: _lbl(head,"+%d"%(entries.size()-2),13,MUTED,true)
	for item in entries.values().slice(0,2):
		var e: Dictionary=item.event
		var label:=str(e.name)
		if item.match.stage=="Финал": label="★ "+label
		_lbl(content,label,14,_tier(e),true,true)
	pass_clicks(margin)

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
	_para(info,str(e.name),26,INK).add_theme_font_override("font",BOLD)
	var facts:=Sheet.flow(top,24)
	facts.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_datum(facts,"НА ИГРОКА" if e.tier=="AM" else "ПРИЗОВОЙ ФОНД",money(e),GOLD)
	_datum(facts,"УЧАСТНИКИ",_n_team(e))
	var final:=_filtered_stage(e,"Финал")
	if not final.is_empty():
		var jump:=_btn(top,"К финалу  ↗",_open_series.bind(e,final[0],"BracketFinal"),"BracketFinal",true,BLUE,48,18)
		jump.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		primary(jump)
	banner.custom_minimum_size.y=54
	_bracket(body,e)
	var actions:=Sheet.flow(body,10) if Interface.workspace_size(ui).x<1480 else summary
	_btn(actions,"Расписание" if e.tier=="AM" else "Матчи и квалификация",_set_page.bind(1),"BracketSchedule",false,BLUE,44,17)
	if e.origin=="archive" or (e.origin=="active" and e.tier!="AM"):
		_btn(actions,"Итоги выпуска",_set_page.bind(2),"BracketResults",false,GOLD,44,17)
	if e.tier=="AM" and e.origin=="preview":
		_btn(actions,"Участие в турнире",route.bind("registration",e,{},""),"BracketRegistration",false,MINT,44,17)

func _tiers() -> void:
	var current:=_event(current_id)
	var layout:=split(body,1130,12)
	var directory:=_block(layout,SURFACE,EDGE,14,12,9)
	_wide(directory.get_parent().get_parent(),1.5)
	var head:=_h(directory)
	_lbl(head,"Дивизионы",23,INK,true)
	_fill(head)
	_lbl(head,Dates.display_date(today),16,MUTED)
	for tier in ["AM","T3","T2","T1"]:
		var choices:=events.filter(func(e: Dictionary) -> bool: return e.tier==tier and e.origin!="archive" and e.start>0)
		if choices.is_empty(): choices=events.filter(func(e: Dictionary) -> bool: return e.tier==tier)
		if choices.is_empty(): continue
		var e: Dictionary=current if current in choices else choices.front()
		var cc:=_tier(e)
		var active: bool=e.id==current.id
		var row:=Kit.btn(directory,"%s  ·  %s  ·  %s"%[e.name,e.dates,e.prize],0,0,0,0,_select_event.bind(str(e.id)),cc.lerp(INSET,0.86) if active else INSET,cc if active else EDGE,8)
		row.name="TournamentDivision_"+tier
		row.custom_minimum_size.y=86
		var margin:=_m(row,12,8)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var line:=_h(margin,12)
		line.alignment=BoxContainer.ALIGNMENT_CENTER
		var badge:=_panel(line,cc.lerp(BAR,0.85),cc.lerp(EDGE,0.56),6)
		badge.custom_minimum_size=Vector2(78,48)
		badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var tag:=_lbl(badge,str(F.TIER_INFO[tier][0]),17,cc,true)
		tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var title:=_v(line,3)
		title.alignment=BoxContainer.ALIGNMENT_CENTER
		_wide(title,1.45)
		_lbl(title,str(e.name),21,INK,true,true)
		_lbl(title,str(e.dates)+"   ·   "+_n_team(e),15,SECOND,false,true)
		var at:=_v(line,3)
		at.alignment=BoxContainer.ALIGNMENT_CENTER
		_wide(at)
		var series:=_preferred_match(e)
		_lbl(at,str(e.phase),15,cc,true,true)
		if not series.is_empty(): _lbl(at,"%s   %s   ·   %s"%[series.date,series.time,series.format],15,SECOND,true,true)
		var amount:=_v(line,3)
		amount.alignment=BoxContainer.ALIGNMENT_CENTER
		_lbl(amount,money(e),20,cc,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_lbl(amount,"на игрока" if tier=="AM" else "призовой фонд",14,MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_lbl(line,"›",22,cc,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		row.resized.connect(func(): at.visible=row.size.x>620)
		pass_clicks(margin)
	var recent:=_latest_archive()
	if not recent.is_empty():
		_line(directory)
		var last:=_h(directory,9)
		_lbl(last,"ЧЕМПИОН",14,GOLD,true)
		_wide(_lbl(last,_team_label(recent.champion)+"  ·  "+str(recent.name),17,INK,true,true))
		_btn(last,"Архив  ›",_select_event.bind(str(recent.id),2),"TierArchive",false,GOLD,36,15)
	var side:=_v(layout,8)
	_wide(side)
	var cover:=poster(side,current)
	cover.custom_minimum_size.y=100
	var top:=Sheet.flow(cover,8)
	_tier_pill(top,current)
	_lbl(top,str(F.TIER_INFO[current.tier][1]),16,SECOND,true)
	_para(cover,str(current.name),26,INK).add_theme_font_override("font",BOLD)
	_lbl(cover,str(current.format),16,SECOND,true,true)
	var detail:=_block(side,SURFACE,EDGE,14,10,7)
	var editions:=OptionButton.new()
	editions.name="DivisionEditions"
	editions.fit_to_longest_item=false
	editions.clip_text=true
	editions.custom_minimum_size.y=36
	editions.add_theme_font_size_override("font_size",16)
	editions.add_theme_stylebox_override("normal",_style(INSET,EDGE,6,9))
	detail.add_child(editions)
	var pool:=events.filter(func(e: Dictionary) -> bool: return e.tier==current.tier)
	for i in pool.size():
		editions.add_item("%s   ·   %s"%[pool[i].dates,pool[i].name])
		if pool[i].id==current.id: editions.select(i)
	editions.item_selected.connect(func(i: int): _select_event(str(pool[i].id)))
	var stages:={}
	for m in _all_series(current):
		if int(m.day)>0 and not stages.has(m.day): stages[m.day]=m
	var qualifier:=int(current.source.get("qualifier_day",0))
	if current.origin=="preview" and qualifier>0: stages[qualifier]=F.match_row("","Квалификация",qualifier,1,"","","next",{},"18:00",0)
	var days:=stages.keys()
	days.sort()
	for day in days:
		var m: Dictionary=stages[day]
		var line:=_h(detail,7)
		var cc:=GOLD if m.stage=="Финал" else _tier(current)
		_lbl(line,str(m.date)+"   "+str(m.time),16,cc,true)
		_wide(_lbl(line,str(m.stage),16,INK,true,true))
		_lbl(line,str(m.format),14,MUTED,true)
		_btn(line,"›",_open_series.bind(current,m,""),"DivisionStage_"+str(day),false,cc,31,15).tooltip_text="К матчам этапа"
	if stages.is_empty(): _para(detail,"Расписание ещё не опубликовано.",16,MUTED)
	var m:=_preferred_match(current)
	if not m.is_empty() and (m.a!="" or m.b!=""): _series_score(detail,m)
	var actions:=Sheet.flow(detail,7)
	_btn(actions,"Расписание  ›",_set_page.bind(1),"TierSchedule",true,_tier(current),38,16)
	_btn(actions,"Сетка",_set_mode.bind(4),"TierBracket",false,SKY,38,16)
	if current.origin=="archive" or current.tier!="AM": _btn(actions,"Итоги",_set_page.bind(2),"TierResults",false,GOLD,38,16)
	elif current.origin=="preview": _btn(actions,"Участие",route.bind("registration",current,{},""),"TierRegistration",false,MINT,38,16)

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

func _match_tile(p: Control,m: Dictionary) -> Button:
	var id:=str(m.id)
	var active:=id==current_match
	var tip:="%s — %s  ·  %s  ·  %s %s  ·  %s"%[_team_label(m.a),_team_label(m.b),m.format,m.date,m.time,F.STATUS[m.status][0]]
	var tile:=Kit.btn(p,tip,0,0,0,0,_select_match.bind(id),Kit.SELECTED if active else SURFACE,BLUE if active else EDGE,8)
	tile.name=("Game_"+id).validate_node_name()
	tile.custom_minimum_size.y=103
	var margin:=_m(tile,11,5)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box:=_v(margin,2)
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
		_lbl(row,points,18,MINT if won else INK,true)
	pass_clicks(margin)
	return tile

func _bracket(p: Control,e: Dictionary) -> void:
	if e.source.has("invite_ranks"):
		var direct: Array=e.source.get("direct",[])
		var names := []
		for tag in direct:
			if e.source.invite_ranks.has(tag): names.append("#%d %s"%[e.source.invite_ranks[tag],F.team_name(tag)])
			else: names.append(F.team_name(tag))
		if names.is_empty():
			_para(p,"Открытый отбор  ·  Все восемь победителей BO1 выходят в сетку.",15,SKY)
		else:
			_para(p,"Инвайты  ·  "+"   /   ".join(names)+"     •     Ещё %d мест — лучшим по рейтингу на %s среди победителей BO1 без инвайта."%[8-direct.size(),Dates.date_text(int(e.source.get("qualifier_day",0))-1)],15,SKY)
	var stages: Array=[]
	for stage in ["1/4 финала","Полуфинал","Финал"]:
		var matches:=_filtered_stage(e,stage)
		if not matches.is_empty(): stages.append(matches)
	if stages.size()<2 and not e.qualifiers.is_empty(): stages.push_front(e.qualifiers)
	# Draw only the actual advancing sides. Groups/qualifiers never imply a winner feed.
	var rounds:=CompactLanes.new()
	p.add_child(rounds)
	rounds.name="TournamentRounds"
	for i in stages.size():
		var matches:Array=stages[i]
		var first:Dictionary=matches.front()
		var title:String={"1/4 финала":"Четвертьфиналы","Полуфинал":"Полуфиналы"}.get(str(first.stage),str(first.stage))
		var lane:=rounds.stage(CompactCup.round_title(p,title,str(first.format),GOLD if first.stage=="Финал" else BLUE))
		for j in matches.size():
			var m:Dictionary=matches[j]
			var sources:Array=m.get("feeds",[])
			if e.tier=="AM" and m.stage=="Финал":
				sources=[str(e.id)+"-open-0",str(e.id)+"-open-1"]
			rounds.game(lane,_match_tile(p,m),str(m.id),sources)
	_selected_series(p,e,_match(e))

func _selected_series(p: Control,e: Dictionary,m: Dictionary) -> void:
	var panel:=_block(p,SURFACE,EDGE,14,9,7)
	panel.name="BracketDetail"
	if m.is_empty():
		_para(panel,"Серии ещё не опубликованы.",18,MUTED)
		return
	var row:=split(panel,1000,24)
	var summary:=_v(row,6)
	_wide(summary,1.35)
	summary.alignment=BoxContainer.ALIGNMENT_CENTER
	var header:=Sheet.flow(summary,12)
	_status(header,m.status)
	_lbl(header,str(m.stage)+"  ·  "+str(m.format),18,INK,true)
	_lbl(header,str(m.date)+("   "+str(m.time) if m.status!="next" else ""),17,SKY,true)
	_series_score(summary,m,true)
	if str(m.stage)=="Финал" and not str(e.champion).is_empty():
		_para(summary,"Победитель   ·   "+_team_label(e.champion),19,GOLD)
	var actions:=header
	_btn(actions,"Отчёт серии  ›" if m.status=="done" else "К матчам этапа  ›",_open_series.bind(e,m,"StudioSeries"),"StudioSeries",false,BLUE,33,15)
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
		b.custom_minimum_size.y=51
		b.disabled=m.status!="done" or not bool(map.get("available",true))
		b.tooltip_text="Открыть протокол карты" if not b.disabled else "Подтверждённый протокол пока недоступен."
		var margin:=_m(b,10,6)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var line:=_h(margin,12)
		var pic:=_icon(line,Art.map_art(str(map.name)),37)
		pic.custom_minimum_size.x=84
		pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_wide(_lbl(line,"%d   %s"%[i+1,map.name],18,INK,true,true))
		_lbl(line,str(map.a),20,MINT if int(map.a)>int(map.b) else INK,true)
		_lbl(line,":",18,MUTED)
		_lbl(line,str(map.b),20,MINT if int(map.b)>int(map.a) else INK,true)
		if not b.disabled: _lbl(line,"›",20,SKY,true)
		pass_clicks(margin)
