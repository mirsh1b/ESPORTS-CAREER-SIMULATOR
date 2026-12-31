extends VBoxContainer
## Filter just the list and the selected event. Never rebuild a focused search field.
const A=preload("res://scripts/hltv_overview.gd")
const Kit=preload("res://scripts/hltv_teams/kit.gd")
const F=preload("res://scripts/hltv_tournament_studio_model.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const Mix=preload("res://scripts/link_mix_ui.gd")
const Filters:=["all","live","next","done"]
const Titles:=["Все","Сейчас","Скоро","Архив"]
const Tiers:=["all","AM","T3","T2","T1"]

var view
var table: VBoxContainer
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
	levels.custom_minimum_size=Vector2(211,60)
	for item in ["Все уровни","Миксы","T3","T2","T1"]: levels.add_item(item)
	levels.select(maxi(0,Tiers.find(view.selected_tier)))
	levels.add_theme_font_override("font",Kit.BOLD)
	levels.add_theme_font_size_override("font_size",22)
	levels.add_theme_stylebox_override("normal",view._style(Kit.CARD,Kit.LINE,7,14))
	levels.add_theme_stylebox_override("hover",view._style(Kit.HIGH,Kit.SKY,7,14))
	levels.item_selected.connect(func(i: int):
		view.selected_tier=Tiers[i]
		_refresh())

	search=LineEdit.new()
	search.name="TournamentSearch"
	search.placeholder_text="Поиск по турнирам"
	search.tooltip_text="Турнир, команда или выпуск"
	search.clear_button_enabled=true
	search.text=view.query
	search.custom_minimum_size=Vector2(462,60)
	view._fill(bar)
	search.add_theme_font_override("font",Kit.REG)
	search.add_theme_font_size_override("font_size",22)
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
	var reset:Button=view._btn(bar,"",_reset,"CatalogReset",false,Kit.SKY,60,18)
	reset.icon=Kit.symbol("a_reset")
	reset.tooltip_text="Сбросить фильтры"
	reset.accessibility_name=reset.tooltip_text
	reset.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	reset.custom_minimum_size.x=68
	reset.add_theme_constant_override("icon_max_width",21)
	group=view.split(self,1410,20)
	rows=view._v(group,0)
	rows.name="TournamentCatalogList"
	view._wide(rows,1.55)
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
		b.custom_minimum_size=Vector2(maxf(115,Kit.BOLD.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+38),46)
		A.tab(b,view.status_filter==key)
		b.add_theme_font_size_override("font_size",22)
		if view.status_filter==key: view.primary(b)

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
	table=view._block(rows,Kit.CARD,Kit.LINE,14,14,0)
	var labels:=Sheet.row(view._m(table,22,0),12)
	labels.custom_minimum_size.y=44
	_columns(labels,["Турнир","Уровень","Даты","Статус","Призовые"])
	view._line(table)
	for e in visible_rows: _event_button(e,e.id==selected.id)
	var bar:=Sheet.row(view._m(table,20,0),23)
	bar.custom_minimum_size.y=79
	var ending:="турниров"
	if total%10==1 and total%100!=11: ending="турнира"
	view._lbl(bar,"%d–%d из %d %s"%[page*PAGE_SIZE+1,page*PAGE_SIZE+visible_rows.size(),total,ending],19,Kit.MUTED).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	view._fill(bar)
	if pages>1:
		var prev: Button=view._btn(bar,"‹",_page.bind(page-1),"CatalogPrevious",false,Kit.SKY,44,26)
		prev.disabled=page==0
		prev.tooltip_text="Предыдущая страница"
		view._lbl(bar,"%d / %d"%[page+1,pages],22,Kit.WHITE,true).vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var next: Button=view._btn(bar,"›",_page.bind(page+1),"TournamentCatalogMore",false,Kit.SKY,44,26)
		next.disabled=page+1>=pages
		next.tooltip_text="Следующая страница"
		for button in [prev,next]:
			button.accessibility_name=button.tooltip_text
			button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			button.add_theme_stylebox_override("normal",Kit.skin(Kit.CLEAR))
			button.add_theme_stylebox_override("disabled",Kit.skin(Kit.CLEAR))
	if selected.id!=view.current_id: view.choose(selected.id)
	if detail_id!=str(selected.id):
		detail_id=str(selected.id)
		Kit.wipe(detail)
		_details(selected)

func _columns(line: HBoxContainer,values: Array,e: Dictionary={}) -> void:
	for i in values.size():
		var ink:=Kit.MUTED if e.is_empty() else Kit.WHITE
		if not e.is_empty() and i==1 and e.tier=="AM": ink=Kit.GREEN
		if not e.is_empty() and i==3 and e.state in ["live","playing"]: ink=Kit.GREEN
		var col: Label=view._lbl(line,values[i],19 if e.is_empty() else 22,ink,i in [0,4],true)
		col.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		if i==4: col.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		view._wide(col,[2.32,0.72,1.14,1.25,1.01][i])

func _event_button(e: Dictionary,selected: bool) -> void:
	var tip:="%s · %s · %s · %s · %s"%[e.name,e.edition,e.dates,e.prize,_state(e)]
	var fill:=Color("#20436a") if selected else Kit.CARD
	var b:=Kit.btn(table,tip,0,0,0,0,_select.bind(str(e.id)),fill,Kit.LINE,0,Kit.HIGH)
	b.name=("Select_"+str(e.id)).validate_node_name()
	b.custom_minimum_size.y=66
	var normal:=Kit.skin(fill,Kit.LINE)
	normal.set_border_width_all(0)
	normal.border_width_bottom=1
	b.add_theme_stylebox_override("normal",normal)
	var pad:MarginContainer=view._m(b,22,4)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var price:String=view.money(e)+(" / чел." if e.tier=="AM" else "")
	_columns(Sheet.row(pad,12),[e.name,F.TIER_INFO[e.tier][0],A.span(e),_state(e),price],e)
	view.pass_clicks(pad)

func _state(e:Dictionary)->String:
	if e.origin=="preview" and e.tier=="AM":return "Приём заявок"
	if e.state=="next":return "Скоро"
	return str(F.STATUS[e.state][0])

func _fact(line: HBoxContainer,caption: String,value: String,tint:=Kit.WHITE) -> void:
	if line.get_child_count()>0: view._fill(line)
	var pair: VBoxContainer=view._v(line,6)
	view._lbl(pair,caption,19,Kit.MUTED)
	view._lbl(pair,value,34,tint,true)

func _deadline(facts: VBoxContainer,caption: String,value: String,important: bool) -> void:
	var line:=Sheet.row(facts,12)
	view._lbl(line,caption,26,Kit.WHITE,important)
	view._fill(line)
	view._lbl(line,value,26,Kit.SKY if important else Kit.WHITE)

func _details(e: Dictionary) -> void:
	var shell:PanelContainer=view._panel(detail,Kit.CARD,Kit.LINE,13)
	shell.clip_contents=true
	var content:VBoxContainer=view._v(shell,0)
	var cover:VBoxContainer=view.event_banner(content,e,252)
	var title:=str(e.edition).replace("Выпуск ","Выпуск №")+"     /     "+str(F.TIER_INFO[e.tier][0])
	view._lbl(cover,title.to_upper(),19,view._tier(e),true)
	var headline:=view._para(cover,str(e.name),64 if str(e.name).length()<16 else 43,Kit.WHITE) as Label
	headline.add_theme_font_override("font",Kit.BOLD)
	var team_count:=int(e.slots) if e.teams.is_empty() else int(e.teams.size())
	var count:="%d команд%s"%[team_count,"ы" if team_count in [2,3,4] else ("а" if team_count==1 else "")]
	view._para(cover,view.event_dates(e)+"     /     "+count,26,Kit.WHITE).add_theme_font_override("font",Kit.BOLD)
	var facts:VBoxContainer=view._v(view._m(content,35,32),21)
	var meta:=Sheet.row(facts,12)
	_fact(meta,"На игрока" if e.tier=="AM" else "Призовой фонд",view.money(e),Kit.GOLD)
	if e.tier=="AM":
		var semifinals:Array=view._filtered_stage(e,"Полуфинал")
		var finals:Array=view._filtered_stage(e,"Финал")
		_fact(meta,"Полуфинал",str(semifinals.front().format) if not semifinals.is_empty() else "—")
		_fact(meta,"Финал",str(finals.front().format) if not finals.is_empty() else "—")
	else:
		_fact(meta,"Уровень",str(e.tier))
		if e.source.has("invite_ranks"):
			var direct:Array=e.source.get("direct",[])
			_fact(meta,"Инвайты / отбор","%d / %d"%[direct.size(),8-direct.size()])
		else: _fact(meta,"Команды",str(team_count))
	view._line(facts)
	if e.tier=="AM" and e.origin!="archive":
		if e.origin=="preview":
			_deadline(facts,"Заявки до",view.event_date(int(e.start)-1)+", 22:00",true)
			var final_games:Array=view._filtered_stage(e,"Финал")
			if not final_games.is_empty():
				var final_game:Dictionary=final_games.front()
				_deadline(facts,"Финал",view.event_date(final_game.day)+", "+str(final_game.time),false)
		var choice:=Mix.Ballot.decision(view.ui.career,int(e.start))
		var state:=str(choice.get("status",""))
		var labels:={"VOTE":"Идёт голосование","PASS":"Микс пропускает турнир","ENTER":"Заявка подана"}
		if e.origin=="preview" and labels.has(state):
			view._chip(facts,labels[state],Kit.MUTED if state=="PASS" else Kit.GREEN,16)
		var join:Button=view._btn(facts,"Участие в турнире    →",view.route.bind("registration",e,{},""),"CatalogRegistration",true,Kit.SKY,62,22)
		view.primary(join)
		if Mix.Groups.team_key(view.ui.career).begins_with("team:amateur:"):
			var link:Button=view._btn(facts,"Мой микс в LINK",view.route.bind("link",e,{},""),"CatalogLink",true,Kit.GREEN,46,19)
			link.disabled=Sheet.locked(view.ui)
	var action:=Sheet.row(facts,13)
	var open:Button=view._btn(action,"Сетка",view._set_mode.bind(4),"OpenBracket",false,Kit.SKY,62,22)
	if e.tier!="AM" or e.origin=="archive": view.primary(open)
	view._wide(open)
	open.add_theme_color_override("font_color",Kit.WHITE if e.tier=="AM" and e.origin!="archive" else Kit.BG)
	if e.origin!="archive":
		var schedule:Button=view._btn(action,"Расписание",view._set_page.bind(1),"OpenSchedule",false,Kit.SKY,62,22)
		view._wide(schedule)
		schedule.add_theme_color_override("font_color",Kit.WHITE)
	if e.origin=="archive" or (e.tier!="AM" and e.state in ["live","playing"]):
		var results:Button=view._btn(action,"Итоги" if e.origin=="archive" else "Отчёт",view._set_page.bind(2),"OpenResults",false,Kit.SKY,62,22)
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
	if not e.teams.is_empty():
		var roster: VBoxContainer=view._v(facts,12)
		var line:=Sheet.row(roster,10)
		view._icon(line,Kit.symbol("a_team"),22).modulate=Kit.SKY
		view._lbl(line,"Участники",20,Kit.WHITE,true)
		view._fill(line)
		view._lbl(line,view._n_team(e),16,Kit.MUTED)
		view._participants(roster,e,2)
