extends VBoxContainer
## Filter just the list and the selected event. Never rebuild a focused search field.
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
	add_theme_constant_override("separation",8)
	var bar:=Sheet.flow(self,12)
	filters=Sheet.row(bar,4)
	filters.size_flags_horizontal=Control.SIZE_FILL
	_filter_buttons()
	levels=OptionButton.new()
	levels.name="TierFilter"
	levels.custom_minimum_size=Vector2(165,38)
	for item in ["Все уровни","Миксы","T3","T2","T1"]: levels.add_item(item)
	levels.select(maxi(0,Tiers.find(view.selected_tier)))
	levels.add_theme_font_override("font",Kit.BOLD)
	levels.add_theme_font_size_override("font_size",16)
	levels.add_theme_stylebox_override("normal",view._style(Kit.CARD,Kit.LINE,7,14))
	levels.add_theme_stylebox_override("hover",view._style(Kit.HIGH,Kit.SKY,7,14))
	levels.item_selected.connect(func(i: int):
		view.selected_tier=Tiers[i]
		_refresh())
	bar.add_child(levels)
	search=LineEdit.new()
	search.name="TournamentSearch"
	search.placeholder_text="Турнир, команда или выпуск"
	search.clear_button_enabled=true
	search.text=view.query
	search.custom_minimum_size=Vector2(300,38)
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.add_theme_font_override("font",Kit.REG)
	search.add_theme_font_size_override("font_size",17)
	search.add_theme_color_override("font_color",Kit.WHITE)
	search.add_theme_color_override("font_placeholder_color",Kit.DIM)
	search.add_theme_stylebox_override("normal",view._style(Kit.DARK,Kit.LINE,7,16))
	search.add_theme_stylebox_override("focus",view._style(Kit.DARK,Kit.SKY,7,16))
	search.text_changed.connect(func(value: String):
		view.query=value
		_refresh())
	bar.add_child(search)
	group=view.split(self,1220,12)
	rows=view._v(group,6)
	rows.name="TournamentCatalogList"
	view._wide(rows,1.34)
	detail=view._v(group,10)
	detail.name="TournamentSelection"
	view._wide(detail)
	_fill()

func _filter_buttons() -> void:
	Kit.wipe(filters)
	for i in Filters.size():
		var key: String=Filters[i]
		var b: Button=view._btn(filters,Titles[i],_filter.bind(key),"Filter_"+key,view.status_filter==key,Kit.SKY,38,16)
		b.custom_minimum_size.x=96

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
	var bar:=Sheet.row(rows,8)
	view._lbl(bar,"Турниры   ·   %d"%total,16,Kit.INK,true)
	view._fill(bar)
	if pages>1:
		view._btn(bar,"‹",_page.bind(page-1),"CatalogPrevious",false,Kit.SKY,31,16).disabled=page==0
		view._lbl(bar,"%d / %d"%[page+1,pages],15,Kit.MUTED,true)
		view._btn(bar,"›",_page.bind(page+1),"TournamentCatalogMore",false,Kit.SKY,31,16).disabled=page+1>=pages
	for e in visible_rows: _event_button(e,e.id==selected.id)
	if selected.id!=view.current_id: view.choose(selected.id)
	if detail_id!=str(selected.id):
		detail_id=str(selected.id)
		Kit.wipe(detail)
		_details(selected)

func _event_button(e: Dictionary,selected: bool) -> void:
	var color: Color=view._tier(e)
	var tip:="%s · %s · %s · %s"%[e.name,e.dates,e.prize,F.STATUS[e.state][0]]
	var b:=Kit.btn(rows,tip,0,0,0,0,_select.bind(str(e.id)),Kit.SELECTED if selected else Kit.CARD,Kit.BLUE if selected else Kit.LINE,8,Kit.HIGH)
	b.name=("Select_"+str(e.id)).validate_node_name()
	b.custom_minimum_size.y=66
	var pad: MarginContainer=view._m(b,12,5)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line:=Sheet.row(pad,14)
	var tile: PanelContainer=view._panel(line,Kit.DARK.lerp(color,0.10),color.lerp(Kit.LINE,0.66),7)
	tile.custom_minimum_size=Vector2(48,45)
	tile.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var mark: VBoxContainer=view._v(tile,0)
	mark.alignment=BoxContainer.ALIGNMENT_CENTER
	var icon:=Kit.icon(mark,"cup",0,0,21,color)
	icon.custom_minimum_size=Vector2(21,21)
	icon.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	view._lbl(mark,"Микс" if e.tier=="AM" else e.tier,13,color,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var title: VBoxContainer=view._v(line,4)
	view._wide(title,1.45)
	title.alignment=BoxContainer.ALIGNMENT_CENTER
	view._lbl(title,str(e.name),18,Kit.WHITE,true,true)
	var sub:=str(e.dates)
	var first: Dictionary=view._preferred_match(e)
	if not first.is_empty() and e.origin!="archive": sub+="   ·   "+str(first.date)+"  "+str(first.time)
	elif int(e.number)>0: sub+="   ·   №%d"%int(e.number)
	view._lbl(title,sub,15,Kit.MUTED,false,true)
	var middle: VBoxContainer=view._v(line,4)
	middle.alignment=BoxContainer.ALIGNMENT_CENTER
	view._wide(middle,0.85)
	var champion:=str(e.champion)
	if not champion.is_empty():
		view._lbl(middle,"ЧЕМПИОН",12,Kit.GOLD,true)
		view._lbl(middle,F.team_name(champion),17,Kit.WHITE,true,true)
	else:
		var state:=str(F.STATUS[e.state][0])
		if e.tier=="AM" and e.origin=="preview": state="Заявки открыты"
		view._lbl(middle,state,16,Kit.GREEN if e.state=="live" or e.origin=="preview" and e.tier=="AM" else Kit.INK,true,true)
		view._lbl(middle,view._n_team(e),14,Kit.DIM,false,true)
	var prize: VBoxContainer=view._v(line,3)
	prize.custom_minimum_size.x=112
	prize.alignment=BoxContainer.ALIGNMENT_CENTER
	view._lbl(prize,view.money(e),18,Kit.WHITE,true).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	if e.tier=="AM": view._lbl(prize,"на игрока",13,Kit.MUTED).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var arrow:=Kit.icon(line,"chev",0,0,19,Kit.SKY if selected else Kit.DIM)
	arrow.custom_minimum_size=Vector2(19,19)
	view.pass_clicks(pad)
	var fit:=func(): middle.visible=b.size.x>=620
	b.resized.connect(fit)
	fit.call()

func _details(e: Dictionary) -> void:
	var cover: VBoxContainer=view.poster(detail,e)
	var header:=Sheet.flow(cover,7)
	view._tier_pill(header,e)
	view._status(header,e.state)
	view._para(cover,str(e.name),27,Kit.WHITE).add_theme_font_override("font",Kit.BOLD)
	view._lbl(cover,e.dates,18,Kit.WHITE,true,true)
	view._para(cover,str(e.format),16,Kit.INK)
	var action:=Sheet.flow(cover,8)
	var open: Button=view._btn(action,"Открыть сетку",view._set_mode.bind(4),"OpenBracket",true,Kit.SKY,44,17)
	view.primary(open)
	if e.origin!="archive": view._btn(action,"Расписание",view._set_page.bind(1),"OpenSchedule",false,Kit.SKY,38,16)
	if e.origin=="archive" or (e.tier!="AM" and e.state in ["live","playing"]):
		view._btn(action,"Итоги" if e.origin=="archive" else "Отчёт",view._set_page.bind(2),"OpenResults",false,Kit.SKY,38,16)
	var facts: VBoxContainer=view._block(detail,Kit.CARD,Kit.LINE,13,10,7)
	var meta:=Sheet.flow(facts,30)
	view._datum(meta,"ПОБЕДИТЕЛЮ" if e.tier=="AM" else "ПРИЗОВОЙ ФОНД",view.money(e)+(" на игрока" if e.tier=="AM" else ""),Kit.GOLD)
	view._datum(meta,"СОСТАВЫ",view._n_team(e))
	if e.source.has("invite_ranks"):
		var direct: Array=e.source.direct
		view._datum(meta,"ИНВАЙТЫ / ОТБОР","%d / %d"%[direct.size(),8-direct.size()])
		var names := []
		for tag in direct: names.append("#%d %s"%[e.source.invite_ranks[tag],F.team_name(tag)])
		if not names.is_empty(): view._para(facts,"Напрямую  ·  "+"   /   ".join(names),15,Kit.SKY)
	var m: Dictionary=view._preferred_match(e)
	if not m.is_empty():
		view._line(facts)
		var bar:=Sheet.flow(facts,10)
		view._lbl(bar,str(m.stage)+"  ·  "+str(m.format),17,Kit.WHITE,true)
		view._lbl(bar,str(m.date)+("  "+str(m.time) if m.status!="next" else ""),16,Kit.SKY,true)
		view._series_score(facts,m)
		if not str(m.a).is_empty() and not str(m.b).is_empty():
			view._btn(facts,"К матчу  ›" if m.status!="done" else "Итоги матча  ›",view._open_series.bind(e,m,"CatalogSeries"),"CatalogSeries",false,Kit.SKY,38,16)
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
		var roster: VBoxContainer=view._block(detail,Kit.CARD,Kit.LINE,13,10,6)
		view._lbl(roster,"Участники",19,Kit.WHITE,true)
		view._participants(roster,e,2)
