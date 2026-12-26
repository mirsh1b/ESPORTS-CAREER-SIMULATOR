extends VBoxContainer
## Filter just the list and the selected event. Never rebuild a focused search field.
const A=preload("res://scripts/hltv_overview.gd")
const Kit=preload("res://scripts/hltv_teams/kit.gd")
const F=preload("res://scripts/hltv_tournament_studio_model.gd")
const Dates=preload("res://scripts/career_dates.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Mix=preload("res://scripts/link_mix_ui.gd")
const Filters:=["all","live","next","done"]
const Titles:=["Все","Сейчас","Скоро","Архив"]
const Tiers:=["all","AM","T3","T2","T1"]

var view
var rows: VBoxContainer
var detail: VBoxContainer
var search: LineEdit
var levels: OptionButton
var filters: HBoxContainer
var group: BoxContainer
const PAGE_SIZE:=8
var page:=0
var detail_id:=""

func build(host) -> void:
	view=host
	name="TournamentCatalog"
	add_theme_constant_override("separation",21)
	var bar:=Sheet.flow(self,14)
	var rail:PanelContainer=view._panel(bar,Kit.DARK,Kit.LINE,10)
	filters=Sheet.row(view._m(rail,4,4),3)
	filters.size_flags_horizontal=Control.SIZE_FILL
	_filter_buttons()
	levels=OptionButton.new()
	levels.name="TierFilter"
	levels.custom_minimum_size=Vector2(232,54)
	for item in ["Все уровни","Миксы","T3","T2","T1"]: levels.add_item(item)
	levels.select(maxi(0,Tiers.find(view.selected_tier)))
	levels.add_theme_font_override("font",Kit.BOLD)
	levels.add_theme_font_size_override("font_size",16)
	levels.add_theme_stylebox_override("normal",view._style(Kit.CARD,Kit.LINE,7,14))
	levels.add_theme_stylebox_override("hover",view._style(Kit.HIGH,Kit.SKY,7,14))
	levels.item_selected.connect(func(i: int):
		view.selected_tier=Tiers[i]
		_refresh())

	search=LineEdit.new()
	search.name="TournamentSearch"
	search.placeholder_text="Турнир, команда или выпуск"
	search.clear_button_enabled=true
	search.text=view.query
	search.custom_minimum_size=Vector2(380,54)
	view._fill(bar)
	search.add_theme_font_override("font",Kit.REG)
	search.add_theme_font_size_override("font_size",17)
	search.add_theme_color_override("font_color",Kit.WHITE)
	search.add_theme_color_override("font_placeholder_color",Kit.DIM)
	search.add_theme_stylebox_override("normal",view._style(Kit.DARK,Kit.LINE,7,16))
	search.add_theme_stylebox_override("focus",view._style(Kit.DARK,Kit.SKY,7,16))
	search.text_changed.connect(func(value: String):
		view.query=value
		_refresh())
	for state in ["normal","focus"]:
		var shape:StyleBoxFlat=view._style(Kit.CARD,Kit.LINE if state=="normal" else Kit.SKY,9,10)
		shape.content_margin_left=50
		search.add_theme_stylebox_override(state,shape)
	bar.add_child(search)
	Kit.icon(search,"a_search",15,15,23,Kit.MUTED)
	bar.add_child(levels)
	var reset:Button=view._btn(bar,"",_reset,"CatalogReset",false,Kit.SKY,54,18)
	reset.icon=Kit.symbol("a_reset")
	reset.tooltip_text="Сбросить фильтры"
	reset.accessibility_name=reset.tooltip_text
	reset.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	reset.custom_minimum_size.x=54
	reset.add_theme_constant_override("icon_max_width",21)
	group=view.split(self,1220,22)
	rows=view._v(group,0)
	rows.name="TournamentCatalogList"
	view._wide(rows,1.94)
	detail=view._v(group,0)
	detail.name="TournamentSelection"
	view._wide(detail)
	_fill()

func _filter_buttons() -> void:
	Kit.wipe(filters)
	for i in Filters.size():
		var key: String=Filters[i]
		var count:=0
		for e in view.events:
			var state: String="done" if e.origin=="archive" else ("live" if e.state in ["live","playing"] else "next")
			if key in ["all",state]:count+=1
		var b: Button=view._btn(filters,Titles[i]+"  "+str(count),_filter.bind(key),"Filter_"+key,view.status_filter==key,Kit.SKY,38,16)
		b.custom_minimum_size=Vector2(137,45)
		A.tab(b,view.status_filter==key)

func _filter(key: String) -> void:
	view.status_filter=key
	view.current_id=""
	_filter_buttons()
	_refresh()
	view._focus_control.call_deferred("Filter_"+key)

func _reset() -> void:
	view.query=""
	search.text=""
	levels.select(0)
	view.selected_tier="all"
	_filter("all")
	view._focus_control.call_deferred("TournamentSearch")

func _refresh() -> void:
	page=0
	view._remember()
	_fill()

func _select(id: String) -> void:
	view.choose(id)
	_fill()
	if group.vertical:
		# The detail follows the results on small screens.
		_reveal.call_deferred()
	else:
		view._focus_control.call_deferred(("Select_"+id).validate_node_name())

func _reveal() -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	if is_inside_tree() and detail.visible:
		view.ui.page_scroll.ensure_control_visible(detail.get_child(0))

func _page(index: int) -> void:
	page=index
	detail_id=""
	view.current_id=""
	_fill()

func _fill() -> void:
	Kit.wipe(rows)
	var sections:={"live":[],"next":[],"done":[]}
	var total:=0
	var selected: Dictionary={}
	for e in view.events:
		var state: String="done" if e.origin=="archive" else ("live" if e.state in ["live","playing"] else "next")
		if view.status_filter not in ["all",state] or view.selected_tier not in ["all",e.tier]: continue
		if not view._match_query(e): continue
		sections[state].append(e)
		total+=1
		if e.id==view.current_id: selected=e
	sections.next.sort_custom(func(a,b):return int(a.start)>0 and (int(b.start)<=0 or int(a.start)<int(b.start)))
	detail.visible=total>0
	if total==0:
		var empty: VBoxContainer=view._block(rows,Kit.CARD,Kit.LINE,24,24)
		view._lbl(empty,"Турниры не найдены",24,Kit.WHITE,true)
		view._para(empty,"Измени название или выбери другой уровень.",17,Kit.MUTED)
		view._btn(empty,"Сбросить фильтры",_reset,"ResetFilters")
		return
	var ordered: Array=sections.live+sections.next+sections.done
	var pages:=ceili(float(total)/PAGE_SIZE)
	if not selected.is_empty(): page=ordered.find(selected)/PAGE_SIZE
	page=clampi(page,0,pages-1)
	var visible_rows:=ordered.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE)
	if selected.is_empty(): selected=visible_rows.front()
	var header:=PanelContainer.new()
	header.add_theme_stylebox_override("panel",Kit.skin(Kit.DARK,Kit.LINE,8))
	rows.add_child(header)
	header.custom_minimum_size.y=57
	var labels:=Sheet.row(view._m(header,22,0),12)
	for i in 5:
		var col:Label=view._lbl(labels,["Турнир","Уровень","Даты","Статус","Призовые"][i],17,Kit.MUTED,false,true)
		col.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		if i==4:col.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		view._wide(col,[2.1,0.55,0.94,1.02,0.89][i])
	var space:=Control.new()
	space.custom_minimum_size.x=21
	labels.add_child(space)
	for e in visible_rows: _event_button(e,e.id==selected.id)
	var footer:=view._block(rows,Kit.CARD,Kit.LINE,20,10,0) as VBoxContainer
	var bar:=Sheet.row(footer,12)
	view._lbl(bar,"%d–%d из %d"%[page*PAGE_SIZE+1,page*PAGE_SIZE+visible_rows.size(),total],17,Kit.MUTED)
	view._fill(bar)
	if pages>1:
		view._btn(bar,"‹",_page.bind(page-1),"CatalogPrevious",false,Kit.SKY,39,18).disabled=page==0
		view._lbl(bar,"%d / %d"%[page+1,pages],15,Kit.MUTED,true)
		view._btn(bar,"›",_page.bind(page+1),"TournamentCatalogMore",false,Kit.SKY,39,18).disabled=page+1>=pages
	if selected.id!=view.current_id: view.choose(selected.id)
	if detail_id!=str(selected.id):
		detail_id=str(selected.id)
		Kit.wipe(detail)
		_details(selected)

func _event_button(e: Dictionary,selected: bool) -> void:
	var color: Color=view._tier(e)
	var tip:="%s · %s · %s · %s"%[e.name,e.dates,e.prize,F.STATUS[e.state][0]]
	var b:=Kit.btn(rows,tip,0,0,0,0,_select.bind(str(e.id)),Kit.SELECTED if selected else Kit.CARD,Kit.LINE,0,Kit.HIGH)
	b.name=("Select_"+str(e.id)).validate_node_name()
	b.custom_minimum_size.y=76
	var normal:=Kit.skin(Kit.SELECTED if selected else Kit.CARD,Kit.SKY if selected else Kit.LINE)
	normal.set_border_width_all(0)
	normal.border_width_left=5 if selected else 0
	if not selected:normal.border_width_bottom=1
	b.add_theme_stylebox_override("normal",normal)
	var pad:MarginContainer=view._m(b,22,4)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line:=Sheet.row(pad,12)
	var name_cell:=Sheet.row(line,18)
	view._wide(name_cell,2.1)
	view._icon(name_cell,A.mark(e.name),39)
	var title:VBoxContainer=view._v(name_cell,4)
	title.alignment=BoxContainer.ALIGNMENT_CENTER
	view._wide(title)
	view._lbl(title,str(e.name),20,Kit.WHITE,true,true)
	view._lbl(title,str(e.edition).replace("Выпуск ","Выпуск №"),16,Kit.MUTED,false,true)
	var badge:=Sheet.row(line,0)
	view._wide(badge,0.55)
	var chip:PanelContainer=view._chip(badge,F.TIER_INFO[e.tier][0],color,15)
	chip.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var state:=_state(e)
	var price:String=view.money(e)+(" / чел." if e.tier=="AM" else "")
	for col in [[A.span(e),0.94,Kit.INK],["●  "+state,1.02,_ink(e)],[price,0.89,Kit.WHITE]]:
		var label:Label=view._lbl(line,col[0],17,col[2],col[0]==price,true)
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		if col[0]==price:label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		view._wide(label,col[1])
	var arrow:=Kit.icon(line,"a_next",0,0,21,Kit.SKY if selected else Kit.DIM)
	arrow.custom_minimum_size=Vector2(21,21)
	view.pass_clicks(pad)

func _state(e:Dictionary)->String:
	if e.origin=="preview" and e.tier=="AM":return "Приём заявок"
	if e.state=="next":return "Скоро"
	return str(F.STATUS[e.state][0])

func _ink(e:Dictionary)->Color:
	if e.state in ["live","playing"]:return Kit.GREEN
	return Kit.SKY if e.state=="next" else Kit.MUTED

func _details(e: Dictionary) -> void:
	var shell:PanelContainer=view._panel(detail,Kit.CARD,Kit.LINE,12)
	shell.clip_contents=true
	var content:VBoxContainer=view._v(shell,0)
	var cover:VBoxContainer=view.poster(content,e)
	cover.custom_minimum_size.y=159
	var header:=Sheet.row(cover,12)
	view._tier_pill(header,e)
	view._lbl(header,str(e.edition).replace("Выпуск ","Выпуск №"),17,Kit.INK)
	view._para(cover,str(e.name),36,Kit.WHITE).add_theme_font_override("font",Kit.BOLD)
	var dates:=Sheet.row(cover,13)
	view._icon(dates,Kit.symbol("a_cal"),20)
	view._lbl(dates,A.span(e),18,Kit.INK)
	view._lbl(dates,"●  "+_state(e),17,_ink(e))
	var facts:VBoxContainer=view._v(view._m(content,23,19),16)
	var meta:=Sheet.row(facts,12)
	view._datum(meta,"На игрока" if e.tier=="AM" else "Призовой фонд",view.money(e),Kit.GOLD)
	view._fill(meta)
	view._datum(meta,"Команды",str(e.slots) if e.teams.is_empty() else str(e.teams.size()))
	view._fill(meta)
	if e.source.has("invite_ranks"):
		var direct:Array=e.source.get("direct",[])
		view._datum(meta,"Инвайты / отбор","%d / %d"%[direct.size(),8-direct.size()])
	else:view._datum(meta,"Формат",str(e.format).get_slice(" · ",1) if str(e.format).contains(" · ") else "BO1")
	var action:=Sheet.flow(facts,9)
	var open:Button=view._btn(action,"Сетка",view._set_mode.bind(4),"OpenBracket",true,Kit.SKY,51,18)
	view.primary(open)
	A.decorate(open,"tree",true)
	view._wide(open)
	if e.origin!="archive":
		var schedule:Button=view._btn(action,"Расписание",view._set_page.bind(1),"OpenSchedule",false,Kit.SKY,51,18)
		A.decorate(schedule,"cal")
		view._wide(schedule)
	if e.origin=="archive" or (e.tier!="AM" and e.state in ["live","playing"]):
		var results:Button=view._btn(action,"Итоги" if e.origin=="archive" else "Отчёт",view._set_page.bind(2),"OpenResults",false,Kit.SKY,51,18)
		A.decorate(results,"chart")
		view._wide(results)
	if e.champion!="":
		view._lbl(facts,"Чемпион  ·  "+F.team_name(e.champion),19,Kit.GOLD,true,true)
	var m: Dictionary=view._preferred_match(e)
	if not m.is_empty() and (m.a!="" or m.b!=""):
		var bar:=Sheet.row(facts,10)
		view._icon(bar,Kit.symbol("a_cup"),21).modulate=Kit.SKY
		view._lbl(bar,"Ближайший матч" if m.status=="next" else str(m.stage),20,Kit.WHITE,true)
		view._fill(bar)
		view._lbl(bar,str(m.format),16,Kit.MUTED)
		var game:VBoxContainer=view._block(facts,Kit.DARK,Kit.LINE,13,13,6)
		view._series_score(game,m)
		var caption:="%s · %s  ›"%["Сегодня" if m.day==view.today else m.date,m.stage]
		var link:Button=view._btn(game,caption if m.status=="next" else "Итоги матча  ›",view._open_series.bind(e,m,"CatalogSeries"),"CatalogSeries",false,Kit.SKY,32,16)
		link.add_theme_stylebox_override("normal",Kit.skin(Kit.CLEAR))
		link.add_theme_color_override("font_color",Kit.SKY)
	elif e.tier!="AM":
		view._para(facts,str(e.format)+" · "+str(e.notes),17,Kit.MUTED)
	if e.tier=="AM" and e.origin!="archive":
		view._line(facts)
		if e.origin=="preview":
			view._para(facts,"Заявки до %s, 22:00. Финал %s в 18:00."%[Dates.date_text(int(e.start)-1),Dates.date_text(int(e.end))],16,Kit.MUTED)
		var choice:=Mix.Ballot.decision(view.ui.career,int(e.start))
		var state:=str(choice.get("status",""))
		var labels:={"VOTE":"Идёт голосование","PASS":"Микс пропускает турнир","ENTER":"Заявка подана"}
		if e.origin=="preview" and labels.has(state):
			view._chip(facts,labels[state],Kit.MUTED if state=="PASS" else Kit.GREEN,16)
		var actions:=Sheet.flow(facts,9)
		view._btn(actions,"Участие в турнире",view.route.bind("registration",e,{},""),"CatalogRegistration",false,Kit.GREEN,42,16)
		if Mix.Groups.team_key(view.ui.career).begins_with("team:amateur:"):
			var link: Button=view._btn(actions,"Мой микс в LINK",view.route.bind("link",e,{},""),"CatalogLink",true,Kit.GREEN,42,16)
			link.disabled=Sheet.locked(view.ui)
	if not e.teams.is_empty():
		var roster: VBoxContainer=view._v(facts,12)
		var line:=Sheet.row(roster,10)
		view._icon(line,Kit.symbol("a_team"),22).modulate=Kit.SKY
		view._lbl(line,"Участники",20,Kit.WHITE,true)
		view._fill(line)
		view._lbl(line,view._n_team(e),16,Kit.MUTED)
		view._participants(roster,e,2)
