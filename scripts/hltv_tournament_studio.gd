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
	if variant==i and i!=4: return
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
	return _v(_m(stage,32 if variant==1 else 18,6),9)

func _render() -> void:
	for n in get_children():
		remove_child(n)
		n.queue_free()
	body = _surface()
	if variant in [1,3] and "career" in ui:
		var battle:Dictionary=ui.career.get("streamers_battle",{})
		var key:=str(ui.get_meta("battle_destination",""))
		if key!="" and battle.get("key")!=key:
			for old in ui.career.get("battle_archive",[]):
				if old.key==key: battle=old
		if not battle.is_empty(): _battle_panel(battle,key==battle.key)
		if key!="": ui.remove_meta("battle_destination")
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

func _battle_panel(e:Dictionary,expanded:bool=false)->void:
	var champion:=int(e.champion)
	var schedule=preload("res://scripts/battle_schedule.gd")
	var title:="BetBoom Streamers Battle CS  ·  "+Dates.date_text(schedule.date_of(e,0))
	if champion>=0: title+="  ·  Победитель — "+str(e.teams[champion].name)
	elif e.get("cancelled",false): title+="  ·  Отменён"
	else: title+="  ·  "+["Четвертьфинал","Полуфинал","Финал"][int(e.round)]
	var panel:=_block(body,SURFACE,EDGE,15,10,8)
	var line:=Sheet.flow(panel,12)
	_lbl(line,title,19,GOLD,true)
	var details:=_v(panel,6)
	details.visible=expanded
	_btn(line,"Составы и результаты",func(): details.visible=not details.visible,"ShowBattle",false,BLUE,40,16)
	_para(details,"Восемь команд · четвертьфиналы и полуфиналы BO1 · финал BO3 · победителям по $5 000",16,SECOND)
	_para(details,"Начало в 18:00 · 1/4 — %s · 1/2 — %s · Финал — %s"%[Dates.date_text(schedule.date_of(e,0)),Dates.date_text(schedule.date_of(e,1)),Dates.date_text(schedule.date_of(e,2))],16,SKY)
	if e.round<3:
		for k in range(0,e.alive.size(),2):
			_para(details,"%s — %s"%[e.teams[int(e.alive[k])].name,e.teams[int(e.alive[k+1])].name],17,GOLD)
	for team in e.teams:
		_para(details,"  ·  ".join(team.names),17,MINT if "you" in team.ids else INK)
	for game in e.matches:
		var score:String=", ".join(game.maps) if not game.maps.is_empty() else "технический результат"
		if not game.get("changes",[]).is_empty(): score+=" · Замены "+", ".join(game.changes)
		_para(details,"%s   %s — %s   %s   ·   Победа %s"%[Dates.date_text(game.day),e.teams[int(game.a)].name,e.teams[int(game.b)].name,score,e.teams[int(game.winner)].name],16,SKY)

func _focus_control(control_name: String) -> void:
	if not is_inside_tree(): return
	var node := find_child(control_name,true,false) as Control
	if is_instance_valid(node) and node.is_inside_tree() and node.is_visible_in_tree(): node.grab_focus()

func build_navigation(parent: Control, index: int, switch_page: Callable) -> void:
	var nav:=_m(parent,18,12)
	var rail:=Sheet.flow(nav,8)
	var home:=_btn(rail,"Турниры",switch_page.bind(0),"TournamentPage0",false,BLUE,56,41)
	home.alignment=HORIZONTAL_ALIGNMENT_LEFT
	home.custom_minimum_size.x=238
	home.add_theme_color_override("font_color",INK)
	home.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	for i in range(1,8):
		var mode:=i<=5
		var text: String=MODES[i-1] if mode else PAGES[i-5]
		var selected: bool=(index==0 and variant==i) if mode else index==i-5
		var action:=_set_mode.bind(i) if mode else switch_page.bind(i-5)
		var key:="TournamentMode%d"%i if mode else "TournamentPage%d"%(i-5)
		var b:=_btn(rail,text,action,key,selected,BLUE,53,18)
		A.tab(b,selected,["grid","star","cal","tree","rank","list","cup"][i-1])

func _page_title(p: Node, label: String) -> void:
	var r:=Sheet.flow(p,16)
	_lbl(r,label,23,INK,true)
	_lbl(r,Dates.display_date(today),18,MUTED)

func _datum(p: Node,key: String,value: String,accent: Color = INK) -> VBoxContainer:
	var col := _v(p,2)
	_lbl(col,key,16,MUTED)
	_lbl(col,value,22,accent,true)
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
		var row:=_team_row(grid,str(key))
		_wide(row)
		if not str(key).begins_with("~"):
			var label:=row.get_child(1) as Label
			var club:=_btn(row,label.text,Callable(ui,"_open_club_page").bind(key),"StudioClub_"+str(key),false,SKY,36,17)
			label.hide()
			club.clip_text=true
			club.custom_minimum_size.x=0
			club.disabled=Sheet.locked(ui)
			club.alignment=HORIZONTAL_ALIGNMENT_LEFT
			club.add_theme_stylebox_override("normal",Kit.skin(Kit.CLEAR))
			_wide(club)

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
	var lead:=_lead_event()
	var m:=_preferred_match(lead)
	var hero:=poster(body,lead)
	hero.custom_minimum_size.y=246
	var layout:=split(hero,1070,30)
	var intro:=_v(layout,14)
	_wide(intro)
	var tags:=_h(intro,12)
	_icon(tags,A.mark(lead.name),37)
	_tier_pill(tags,lead)
	_status(tags,lead.state)
	_lbl(intro,str(lead.name),44,INK,true,true)
	_lbl(intro,"%s    ·    %s    ·    %s"%[A.span(lead),_n_team(lead),money(lead)],19,SECOND,true,true)
	var actions:=Sheet.flow(intro,9)
	var bracket:=_btn(actions,"Сетка",_select_bracket.bind(str(lead.id)),"FeatureTree",false,SKY,50,18)
	primary(bracket)
	A.decorate(bracket,"tree",true)
	var schedule:=_btn(actions,"Расписание",_select_event.bind(str(lead.id),1),"FeatureBracket",false,SKY,50,18)
	A.decorate(schedule,"cal")
	var report:=_btn(actions,"Итоги",_select_event.bind(str(lead.id),2),"FeatureResults",false,SKY,50,18)
	A.decorate(report,"chart")
	var game:=_block(layout,Color("#0b1527e8"),EDGE,21,17,14)
	_wide(game.get_parent().get_parent(),0.93)
	game.alignment=BoxContainer.ALIGNMENT_CENTER
	if not m.is_empty():
		_lbl(game,"%s    ·    %s    ·    %s"%[m.stage,m.format,m.date],18,MUTED,true,true).horizontal_alignment=Kit.MID
		_series_score(game,m,true)
	_btn(game,"К матчу  →" if not m.is_empty() else "Открыть выпуск  →",_open_series.bind(lead,m,"FeatureLive"),"FeatureLive",true,SKY,42,18)
	var room:=_fill(layout)
	room.size_flags_stretch_ratio=0.64
	room.visible=not layout.vertical
	layout.resized.connect(func():room.visible=not layout.vertical)
	_spacer(body,6)
	_lbl(body,"Ближайшие турниры",23,INK,true)
	var next:=split(body,1080,18)
	for upcoming in _upcoming(str(lead.id),3):
		var card:=poster(next,upcoming)
		_wide(card.get_parent().get_parent())
		var hp:=_h(card,9)
		_icon(hp,A.mark(upcoming.name),31)
		_tier_pill(hp,upcoming)
		_wide(_lbl(hp,A.span(upcoming),17,SECOND,true,true))
		_lbl(card,str(upcoming.name),23,INK,true,true)
		_lbl(card,money(upcoming)+(" / чел." if upcoming.tier=="AM" else "")+"   ·   "+_n_team(upcoming),18,GOLD,true,true)
		_btn(card,"Расписание  ›",_select_event.bind(str(upcoming.id),1),"FeatureNext_"+str(upcoming.id),false,SKY,42,18)
	if next.get_child_count()==0:_para(next,"Новые даты ещё не объявлены.",21,MUTED)
	var recent:=_latest_archive()
	if not recent.is_empty():
		var bar:=Sheet.flow(_block(body,SURFACE,EDGE,20,10),22)
		_icon(bar,A.mark(recent.name),38)
		_datum(bar,"Последний турнир",recent.name)
		if recent.champion!="":_datum(bar,"Чемпион",_team_label(recent.champion),GOLD)
		if not str(recent.get("mvp","")).is_empty():_datum(bar,"MVP турнира",recent.mvp,SKY)
		_btn(bar,"Финал и карты  ›",_select_event.bind(str(recent.id),2),"FeatureArchive",false,BLUE,45,17)

func _select_bracket(id:String)->void:
	choose(id)
	_set_mode(4)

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
		if e.origin=="preview" and e.qualifiers.is_empty() and qualifier>0 and not (e.source.get("format")=="GSL_16" and e.tier=="T3"):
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
	var lane:=split(body,1110,22)
	var month:=_block(lane,SURFACE,EDGE,23,20,13)
	_wide(month.get_parent().get_parent(),1.75)
	var cap:=Sheet.row(month,14)
	var prev:=_btn(cap,"‹",_set_day.bind(bounds.x-1),"TournamentMonthPrevious",false,BLUE,36,19)
	prev.disabled=bounds.x<=1
	prev.tooltip_text="Предыдущий месяц"
	_lbl(cap,F.month(selected_day),22,INK,true)
	var next:=_btn(cap,"›",_set_day.bind(bounds.y+1),"TournamentMonthNext",false,BLUE,36,19)
	next.disabled=bounds.y>=today+91
	next.tooltip_text="Следующий месяц"
	_fill(cap)
	_btn(cap,"Сегодня",_set_day.bind(today),"TournamentToday",false,SKY,48,18)
	var grid:=GridContainer.new()
	grid.name="TournamentMonth"
	grid.columns=7
	month.add_child(grid)
	grid.add_theme_constant_override("h_separation",9)
	grid.add_theme_constant_override("v_separation",9)
	for name_day in ["ПН","ВТ","СР","ЧТ","ПТ","СБ","ВС"]:
		var title:=_lbl(grid,name_day,16,SKY if name_day in ["СБ","ВС"] else MUTED,true)
		_wide(title)
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i in Civil.weekday(bounds.x): _fill(grid)
	for day in range(bounds.x,bounds.y+1):
		_date_tile(grid,day,index.get(day,[]))
	var agenda:=_block(lane,SURFACE,EDGE,23,20,13)
	_wide(agenda.get_parent().get_parent())
	var head:=Sheet.flow(agenda,8)
	_lbl(head,Dates.display_date(selected_day),20,INK,true)
	var rows: Array=index.get(selected_day,[])
	_lbl(head,"Матчей  "+str(rows.size()),16,MUTED)
	var pages:=maxi(1,ceili(float(rows.size())/DAY_ROWS))
	agenda_page=clampi(agenda_page,0,pages-1)
	if pages>1:
		_btn(head,"‹",_flip_day.bind(agenda_page-1),"DayPrevious",false,BLUE,34,17).disabled=agenda_page==0
		_lbl(head,"%d / %d"%[agenda_page+1,pages],15,SECOND,true)
		_btn(head,"›",_flip_day.bind(agenda_page+1),"DayNext",false,BLUE,34,17).disabled=agenda_page+1==pages
	_line(agenda)
	if rows.size()==1:
		var photo:=Control.new()
		photo.custom_minimum_size.y=165
		photo.clip_contents=true
		agenda.add_child(photo)
		A.picture(photo,A.photo(rows.front().event))
	if rows.is_empty():
		_para(agenda,"На этот день матчей пока нет.",18,SECOND)
		for e in _upcoming("",4):
			if e.start<=selected_day: continue
			_btn(agenda,str(e.dates).left(5)+"   "+str(e.name),_set_day.bind(int(e.start)),"Jump_"+str(e.id),false,_tier(e),38,16)
	for i in range(agenda_page*DAY_ROWS,mini(rows.size(),(agenda_page+1)*DAY_ROWS)):
		var e: Dictionary=rows[i].event
		var m: Dictionary=rows[i].match
		var key:="DateMatch_"+str(m.id)
		var section:=_block(agenda,INSET,EDGE,14,10,7)
		var top:=_h(section,10)
		_icon(top,A.mark(e.name),25)
		var link:=_btn(top,str(e.name),_select_event.bind(str(e.id),1),"Agenda_"+key,false,BLUE,35,17)
		link.clip_text=true
		link.custom_minimum_size.x=0
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		link.add_theme_stylebox_override("normal",Kit.skin(Kit.CLEAR))
		link.add_theme_color_override("font_color",BLUE)
		_wide(link)
		_lbl(top,str(m.stage)+"  ·  "+str(m.format)+"  ·  "+str(m.time),15,MUTED)
		var jump:=Kit.btn(section,"Открыть матч",0,0,0,0,_open_series.bind(e,m,key),Kit.HIGH,Kit.LINE)
		jump.name=key.validate_node_name()
		jump.custom_minimum_size.y=49
		var wrap:=_m(jump,10,4)
		wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_series_score(wrap,m)
		pass_clicks(wrap)
	if rows.size()<=1:
		var upcoming:=_month_index(Vector2i(selected_day+1,selected_day+31))
		var days:=upcoming.keys()
		days.sort()
		if not days.is_empty():_lbl(agenda,"Далее в календаре",19,INK,true)
		for day in days.slice(0,3):
			var entries:Array=upcoming[day]
			var jump:=_btn(agenda,"%s    ·    %s    ·    Матчей %d   ›"%[A.date(day),entries[0].event.name,entries.size()],_set_day.bind(day),"AgendaDay_"+str(day),false,SKY,46,16)
			jump.custom_minimum_size.x=0
			jump.clip_text=true
			jump.icon=A.mark(entries[0].event.name)
			jump.add_theme_constant_override("icon_max_width",21)

func _date_tile(grid: GridContainer,day: int,rows: Array) -> void:
	var active:=day==selected_day
	var accent:=SKY
	var fill:=Kit.SELECTED if active else INSET
	var tip:=Dates.display_date(day)
	var entries:={}
	for item in rows:
		var e: Dictionary=item.event
		if entries.has(e.id): continue
		entries[e.id]=item
		tip+="\n%s  %s  ·  %s"%[item.match.time,e.name,item.match.stage]
	var tile:=Kit.btn(grid,tip,0,0,0,0,_set_day.bind(day),fill,accent if active or day==today else EDGE,6)
	tile.name="TournamentDate_%d"%day
	tile.custom_minimum_size=Vector2(0,99)
	_wide(tile)
	var margin:=_m(tile,10,9)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content:=_v(margin,2)
	var head:=_h(content,3)
	_lbl(head,str(int(Dates.date_text(day).left(2))),21,accent if day==today or active else INK,true)
	_fill(head)
	if not rows.is_empty():_lbl(head,str(rows.size()),16,MUTED)
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	var badges:=_h(content,4)
	for item in entries.values().slice(0,1 if entries.size()>2 else 2):
		var e:Dictionary=item.event
		_chip(badges,"Микс" if e.tier=="AM" else e.tier,_tier(e),13)
	if entries.size()>2:_lbl(badges,"+%d"%(entries.size()-1),14,MUTED)
	pass_clicks(margin)

func _open_series(e: Dictionary, m: Dictionary, focus: String) -> void:
	current_id=str(e.id)
	current_match=str(m.get("id",""))
	_remember()
	route.call("series",e,m,focus)

func _bracket_home() -> void:
	_event_strip(body)
	var e:=_event(current_id)
	var panel:=_v(_m(body,14,7),20)
	var overview:=event_banner(panel,e,132)
	var summary:=split(overview,960,16)
	var text:=_v(summary,3)
	_wide(text)
	_lbl(text,(str(F.TIER_INFO[e.tier][0])+"    ·    "+event_dates(e)).to_upper(),19,SKY,true)
	var heading:=_para(text,str(e.name),46,INK)
	heading.add_theme_font_override("font",BOLD)
	heading.mouse_filter=Control.MOUSE_FILTER_PASS
	heading.tooltip_text=str(e.edition)+" · "+money(e)+" · "+str(F.STATUS[e.state][0])
	var actions:=Sheet.flow(summary,16)
	actions.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	actions.alignment=FlowContainer.ALIGNMENT_END
	_btn(actions,"Расписание",_set_page.bind(1),"BracketSchedule",false,BLUE,61,22)
	if e.origin=="archive" or (e.origin=="active" and e.tier!="AM"):
		primary(_btn(actions,"Итоги",_set_page.bind(2),"BracketResults",true,GOLD,61,22))
	if e.tier=="AM" and e.origin=="preview":
		primary(_btn(actions,"Участие в турнире",route.bind("registration",e,{},""),"BracketRegistration",true,BLUE,61,22))
	var final:=_filtered_stage(e,"Финал")
	if e.tier=="AM" and e.series.size()==3 and not final.is_empty():
		_mix_rounds(panel,e,final.front())
		return
	if not final.is_empty():
		primary(_btn(actions,"К финалу  →",_open_series.bind(e,final[0],"BracketFinal"),"BracketFinal",true,BLUE,61,22))
	_bracket(panel,e)

func _mix_title(m: Dictionary) -> String:
	return "Финал" if m.stage=="Финал" else "Полуфинал %02d"%(int(m.index)+1)

func _mix_tile(parent: Control,m: Dictionary) -> Button:
	var id:=str(m.id)
	var is_final:bool=m.stage=="Финал"
	var tip:="%s · %s — %s · %s · %s · %s  %s"%[_mix_title(m),_team_label(m.a),_team_label(m.b),m.format,F.STATUS[m.status][0],m.date,m.time]
	var border:=SKY if id==current_match else (Color("#ae9054") if is_final else Color("#354c69"))
	var tile:=Kit.btn(parent,tip,0,0,0,0,_select_match.bind(id),SURFACE,border,9)
	tile.name=("Game_"+id).validate_node_name()
	tile.custom_minimum_size.y=200
	var margin:=_m(tile,25,11)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box:=_v(margin,12)
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	var top:=_h(box,8)
	_wide(_lbl(top,_mix_title(m).to_upper()+"    /    "+str(m.format),26,GOLD if is_final else SKY,true,true))
	_lbl(top,event_date(int(m.day))+"    "+str(m.time),19,MUTED).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_line(box)
	for key in ["a","b"]:
		var points:=F.points(m,key)
		var other:=F.points(m,"b" if key=="a" else "a")
		var won:bool=points=="В" or (m.status=="done" and points.is_valid_int() and other.is_valid_int() and int(points)>int(other))
		var row:=_h(box,15)
		var marker:=_panel(row,Color("#21334a"),Kit.CLEAR,8)
		marker.custom_minimum_size=Vector2(37,37)
		var team:=_team_label(m[key])
		var initial:=team.left(2).to_upper()
		if str(m[key]).is_empty():
			initial="?"
			team="Победитель полуфинала %d"%(1 if key=="a" else 2) if is_final and m.status=="next" else "Участник уточняется"
		var badge:=_lbl(marker,initial,17,SKY,true)
		badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var title:=_lbl(row,team,26,MINT if won else INK,won,true)
		title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		_wide(title)
		_lbl(row,points,26,MINT if won else MUTED,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	pass_clicks(margin)
	return tile

func _mix_rounds(parent: Control,e: Dictionary,final_game: Dictionary) -> void:
	var layout:=split(parent,1640,80)
	var rounds:=CompactLanes.new()
	rounds.name="TournamentRounds"
	rounds.column_gap=156.0
	rounds.row_gap=18.0
	rounds.max_column=900.0
	rounds.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_wide(rounds,2.45)
	layout.add_child(rounds)
	for stage in ["Полуфинал","Финал"]:
		var spacer:=Control.new()
		parent.add_child(spacer)
		var lane:=rounds.stage(spacer)
		for m in _filtered_stage(e,stage):
			var feeds: Array=[str(e.id)+"-open-0",str(e.id)+"-open-1"] if stage=="Финал" else []
			rounds.game(lane,_mix_tile(parent,m),str(m.id),feeds)
	var m:=_match(e)
	var detail:=_block(layout,SURFACE,EDGE,29,30,21)
	detail.name="BracketDetail"
	var shell:=detail.get_parent().get_parent() as PanelContainer
	_wide(shell)
	shell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_lbl(detail,"ВЫБРАННЫЙ МАТЧ",19,SKY,true)
	_lbl(detail,_mix_title(m),34,INK,true)
	var stamp:=Sheet.flow(detail,27)
	_lbl(stamp,event_date(int(m.day)),56,INK,true)
	_lbl(stamp,str(m.time),56,SKY,true)
	if m.status=="next":
		var format:="Одна карта." if m.format=="BO1" else "Серия до двух побед." if m.format=="BO3" else str(m.format)+"."
		_para(detail,format+" Счёт появится после начала серии.",22,MUTED)
	else:
		_para(detail,str(F.STATUS[m.status][0])+"  ·  "+str(m.format)+"  ·  "+F.score(m),22,SECOND)
		if not str(m.get("note","")).is_empty():
			_para(detail,str(m.note),19,GOLD if m.status=="technical" else SECOND).name="OpenCupNote"
		if m.stage=="Финал" and not str(e.champion).is_empty():
			_para(detail,"Победитель  ·  "+_team_label(e.champion),21,GOLD)
		_series_maps(detail,e,m)
	_line(detail)
	var actions:=Sheet.flow(detail,14)
	_btn(actions,"Отчёт серии" if m.status=="done" else "К матчам этапа",_open_series.bind(e,m,"StudioSeries"),"StudioSeries",false,BLUE,61,22)
	primary(_btn(actions,"К финалу  →",_open_series.bind(e,final_game,"BracketFinal"),"BracketFinal",true,BLUE,61,22))

func _tiers() -> void:
	var current:=_event(current_id)
	var directory:=split(body,1100,15)
	for tier in ["T1","T2","T3","AM"]:
		var choices:=events.filter(func(e: Dictionary) -> bool: return e.tier==tier and e.origin!="archive" and e.start>0)
		if choices.is_empty():choices=events.filter(func(e: Dictionary) -> bool: return e.tier==tier)
		if choices.is_empty():continue
		var e:Dictionary=current if current.tier==tier else choices.front()
		var active:bool=current.tier==tier
		var row:=Kit.btn(directory,"%s  ·  %s  ·  %s"%[e.name,e.dates,e.prize],0,0,0,0,_select_event.bind(str(e.id)),Kit.SELECTED if active else SURFACE,BLUE if active else EDGE,9)
		row.name="TournamentDivision_"+tier
		row.custom_minimum_size.y=138 if not directory.vertical else 116
		_wide(row)
		var margin:=_m(row,18,14)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var card:=_v(margin,5)
		var top:=_h(card,10)
		_tier_pill(top,e)
		_wide(_lbl(top,F.TIER_INFO[tier][1],17,SECOND,true,true))
		_lbl(card,e.name,21,INK,true,true)
		_lbl(card,A.span(e)+"   ·   "+money(e)+(" / чел." if tier=="AM" else ""),17,MUTED,false,true)
		pass_clicks(margin)
	var detail:=_block(body,SURFACE,EDGE,20,15,12)
	var title:=Sheet.flow(detail,18)
	_icon(title,A.mark(current.name),38)
	var editions:=OptionButton.new()
	editions.name="DivisionEditions"
	editions.fit_to_longest_item=false
	editions.clip_text=true
	editions.custom_minimum_size=Vector2(475,46)
	editions.add_theme_font_override("font",BOLD)
	editions.add_theme_font_size_override("font_size",18)
	editions.add_theme_stylebox_override("normal",_style(INSET,EDGE,8,13))
	title.add_child(editions)
	var pool:=events.filter(func(e: Dictionary) -> bool: return e.tier==current.tier)
	for i in pool.size():
		editions.add_item("%s   ·   %s"%[pool[i].name,pool[i].dates])
		if pool[i].id==current.id:editions.select(i)
	editions.item_selected.connect(func(i:int):_select_event(str(pool[i].id)))
	_lbl(title,current.format,17,MUTED)
	_lbl(title,_n_team(current),17,INK,true)
	_line(detail)
	var stages:={}
	for m in _all_series(current):
		if int(m.day)>0 and not stages.has(m.day): stages[m.day]=m
	var qualifier:=int(current.source.get("qualifier_day",0))
	if current.origin=="preview" and qualifier>0 and not (current.source.get("format")=="GSL_16" and current.tier=="T3"): stages[qualifier]=F.match_row("","Квалификация",qualifier,1,"","","next",{},"18:00",0)
	var days:=stages.keys()
	days.sort()
	for day in days:
		var m: Dictionary=stages[day]
		var line:=_h(detail,7)
		var cc:=GOLD if m.stage=="Финал" else SKY
		_lbl(line,str(m.date)+"     "+str(m.time),18,cc,true).custom_minimum_size.x=227
		var caption:=str(m.stage)
		var series_format:=str(m.format)
		if m.has("group"):
			var phase:int=current.source.days.find(day)
			if phase>=0: caption=preload("res://scripts/pro_circuit.gd").LABELS[phase]
			if phase==1 and current.tier=="T1": series_format="BO1 / BO3"
		_wide(_lbl(line,caption,16,INK,true,true))
		_lbl(line,series_format,16,MUTED,true)
		var stage_link:=_btn(line,"К матчам  ›",_open_series.bind(current,m,""),"DivisionStage_"+str(day),false,cc,40,17)
		stage_link.custom_minimum_size.x=152
		stage_link.tooltip_text="К матчам этапа"
	if stages.is_empty(): _para(detail,"Расписание ещё не опубликовано.",16,MUTED)
	var m:=_preferred_match(current)
	if not m.is_empty() and (m.a!="" or m.b!=""): _series_score(detail,m)
	var actions:=Sheet.flow(detail,10)
	primary(_btn(actions,"Расписание",_set_page.bind(1),"TierSchedule",true,SKY,45,17))
	_btn(actions,"Сетка",_set_mode.bind(4),"TierBracket",false,SKY,38,16)
	if current.origin=="archive" or current.tier!="AM": _btn(actions,"Итоги",_set_page.bind(2),"TierResults",false,GOLD,38,16)
	elif current.origin=="preview": _btn(actions,"Участие",route.bind("registration",current,{},""),"TierRegistration",false,MINT,38,16)

	var recent:=events.filter(func(e:Dictionary)->bool:return e.tier==current.tier and e.origin=="archive")
	if not recent.is_empty():
		var last:Dictionary=recent.front()
		var bar:=_h(_block(body,SURFACE,EDGE,19,10),15)
		_icon(bar,A.mark(last.name),34)
		_wide(_lbl(bar,str(last.name)+"   ·   "+A.span(last),18,INK,true,true))
		if last.champion!="":_lbl(bar,"Чемпион   "+_team_label(last.champion),18,GOLD,true)
		_btn(bar,"Архив  ›",_select_event.bind(str(last.id),2),"TierArchive",false,SKY,41,17)

func _series_score(p: Node,m: Dictionary,large: bool = false) -> HBoxContainer:
	var r := _h(p,11)
	var left:=_team_row(r,str(m.a),large)
	left.move_child(left.get_child(0),1)
	(left.get_child(0) as Label).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_wide(left,1.0)
	var score := _lbl(r,F.score(m),32 if large else 25,MINT if m.status=="live" else (SKY if m.status=="next" else INK),true)
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	score.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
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
	if not str(m.get("note","")).is_empty(): tip+="\n"+str(m.note)
	var tile:=Kit.btn(p,tip,0,0,0,0,_select_match.bind(id),Kit.SELECTED if active else INSET,BLUE if active else (GOLD if m.stage=="Финал" else EDGE),8)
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
		if m.status=="technical" and points=="В": won=true
		var row:=_team_row(box,str(m[key]))
		_lbl(row,points,18,MINT if won else INK,true)
	pass_clicks(margin)
	return tile

func _bracket(p: Control,e: Dictionary) -> void:
	if e.source.get("format")=="GSL_16":
		_para(p,"Две победы выводят в четвертьфинал. После двух поражений команда покидает турнир.",16,SKY)
		var groups:=Sheet.grid(p,320,4,10)
		groups.name="TournamentGroups"
		for group in 4:
			var column:=_v(groups,6)
			_wide(column)
			_lbl(column,"Группа "+"ABCD"[group],18,SKY,true)
			for m in e.series:
				if m.get("group",-1)!=group: continue
				_lbl(column,str(m.stage).get_slice(" · ",1),14,SECOND,true)
				_match_tile(column,m)
	elif e.source.has("invite_ranks"):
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
	if not str(m.get("note","")).is_empty():
		var detail:=_para(summary,str(m.note),17,GOLD if m.status=="technical" else SECOND)
		detail.name="OpenCupNote"
	if str(m.stage)=="Финал" and not str(e.champion).is_empty():
		_para(summary,"Победитель   ·   "+_team_label(e.champion),19,GOLD)
	var actions:=header
	_btn(actions,"Отчёт серии  ›" if m.status=="done" else "К матчам этапа  ›",_open_series.bind(e,m,"StudioSeries"),"StudioSeries",false,BLUE,33,15)
	var maps:=_v(row,6)
	_wide(maps)
	maps.alignment=BoxContainer.ALIGNMENT_CENTER
	_series_maps(maps,e,m)

func _series_maps(maps: Control,e: Dictionary,m: Dictionary) -> void:
	if m.status=="technical" and not str(m.get("note","")).is_empty():
		_para(maps,"Матч не состоялся.",17,MUTED)
	elif m.maps.is_empty():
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
