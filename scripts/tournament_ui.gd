extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")

const ContractData = preload("res://scripts/career_contract_data.gd")
const Cups = preload("res://scripts/tournaments.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Hub = preload("res://scripts/club_hub_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const Design = preload("res://scripts/cyber_design.gd")
const UIStrings = preload("res://scripts/interface_ui.gd")
const ResultUI = preload("res://scripts/tournament_result_ui.gd")
const Circuit = preload("res://scripts/amateur_circuit.gd")
const Dates = preload("res://scripts/career_calendar.gd")
const Portal = preload("res://scripts/hltv_design.gd")
const TIERS := ["OPEN","T3","T2","T1"]
const NAMES := ["Любители","T3","T2","T1"]
const MAPS := ["INFERNO","ANCIENT","NUKE","MIRAGE"]
const Snapshot = preload("res://scripts/news_event_snapshot.gd")

static func _results(ui,event: Dictionary) -> void:
	var mvp: Dictionary=event.get("mvp",{})
	var summary := {"name":event.get("name",""),"tier":event.get("tier",""),"edition":event.get("edition",0),"champion":event.get("champion",""),"runner_up":event.get("runner_up",""),"mvp":mvp.get("name",""),"mvp_id":mvp.get("id","")}
	if mvp.has("rating"): summary["rating"]=mvp["rating"]
	ResultUI.open_event(ui,summary,Snapshot.cup_card(event),int(event.get("start",0))+3)

static func _line(ui, parent: Control, value: String, color: Color) -> void:
	var label: Label = ui._label(value, 13, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

static func build(ui) -> void:
	var c: Dictionary = ui.career
	var s := Cups.state(c)
	var amateur:=Circuit.state(c)
	hub(ui,s,amateur)

static func hub(ui,s: Dictionary,amateur: Dictionary) -> void:
	var c: Dictionary=ui.career
	ui._add_page_header("HLTV","Турниры","Календарь сезона   /   %s   ·   Начало матчей в 18:00"%Dates.date_text(int(c["day"])))
	var pages:=UIStrings.workspace_tabs(ui,ui.page_container,"TournamentWorkspace",["Обзор","Расписание и сетки","Результаты"])
	var tabs:=pages[0].get_parent() as TabContainer
	Portal.Motion.watch_tabs(tabs,ui)
	var load_page:=func(index: int):
		var body:=pages[index]
		if body.get_child_count()>0: return
		if index==0: _overview(ui,body,tabs,s,amateur)
		else: _filtered(ui,body,s,amateur,index)
	tabs.tab_changed.connect(load_page)
	load_page.call(tabs.current_tab)

static func _overview(ui,body: Control,tabs: TabContainer,s: Dictionary,amateur: Dictionary) -> void:
	var grid:=GridContainer.new()
	grid.columns=4 if Design.width(ui)>=1140 else (2 if Design.width(ui)>=560 else 1)
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	body.add_child(grid)
	for i in range(4):
		_cover(ui,grid,tabs,s,amateur,i)
	_summary(ui,body,s)

static func open_tier(ui,tier: String) -> void:
	ui.set_meta("TournamentWorkspace",1)
	ui.set_meta("cup_filter_1",TIERS.find(tier)+1)
	ui._open_career_page("TOURNAMENTS")

static func _summary(ui,parent: Control,s: Dictionary) -> void:
	var c: Dictionary=ui.career
	var overview := Design.accent_card(ui, parent, "Моя карьера  /  Профессиональные кубки", UIStrings.career_status(ContractData.status(c),ui.ui_language), Design.CYAN)
	overview.name = "CyberTournamentSummary"
	var metrics := Design.row(overview, Design.width(ui)>=620.0, 5)
	Design.metric(ui,metrics,"ТРОФЕИ",str(s["player_titles"]),Design.GOLD)
	Design.metric(ui,metrics,"ЛИЧНЫЕ ПРИЗОВЫЕ","$%d" % int(s["player_prize"]),Design.GREEN)
	Design.metric(ui,metrics,"СЛЕДУЮЩАЯ СЕРИЯ КУБКОВ",Dates.date_text(int(s["next_start"])),Design.CYAN)
	_line(ui, overview, "Регулярные матчи проходят по средам, субботам и воскресеньям вне кубковых дней.", Design.MUTED)
	var day := int(c["day"])
	for offset in range(15):
		var fixture := Cups.Activity.regular_fixture(c,day+offset)
		if not fixture.is_empty() and day+offset>int(s["last_day"]):
			var next_match:=HFlowContainer.new()
			next_match.add_theme_constant_override("h_separation",7)
			next_match.add_theme_constant_override("v_separation",4)
			overview.add_child(next_match)
			next_match.add_child(ui._label("Ближайший матч · день %d ·"%[day+offset],12,Design.MUTED,true))
			var home_tag:=str(fixture["tag"])
			var home_link: Button=ui._button(ClubNames.club_display_name(home_tag)+"  ↗",Callable(ui,"_open_club_page").bind(home_tag),false)
			home_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
			home_link.tooltip_text="Открыть страницу "+ClubNames.club_display_name(home_tag)
			TeamBackdrops.button(home_link,home_tag)
			Art.club_button(home_link,home_tag)
			next_match.add_child(home_link)
			next_match.add_child(ui._label("VS",11,Design.MUTED,true))
			var opponent_tag:=str(fixture["opponent"])
			var opponent_link: Button=ui._button(ClubNames.club_display_name(opponent_tag)+"  ↗",Callable(ui,"_open_club_page").bind(opponent_tag),false)
			opponent_link.disabled=home_link.disabled
			opponent_link.tooltip_text="Открыть страницу "+ClubNames.club_display_name(opponent_tag)
			TeamBackdrops.button(opponent_link,opponent_tag)
			Art.club_button(opponent_link,opponent_tag)
			next_match.add_child(opponent_link)
			break
	_line(ui, overview, "В кубках T3–T1 играет основной состав клуба. Для участия в Open Circuit Cup собери любительскую команду.", ui.MUTED)
	var advance: Button = ui._button("END DAY / SLEEP", Callable(ui, "_tournament_day"), true)
	advance.disabled = ui.match_busy or ui.activity_busy
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",8)
	overview.add_child(actions)
	actions.add_child(advance)
	actions.add_child(ui._button("AWARDS", Callable(ui, "_show_page").bind("AWARDS"), false))
	actions.add_child(ui._button("CLUB RANKINGS", Callable(ui, "_show_page").bind("CLUBS"), false))
	actions.add_child(ui._button("Любительская сцена",registration.bind(ui),false))
	for action in actions.get_children():
		action.custom_minimum_size=Vector2(205,42)

static func registration(ui) -> void:
	ui.set_meta("cyber_career_tab","AMATEUR")
	ui._open_career_page("CAREER")

static func _event(s: Dictionary,amateur: Dictionary,i: int) -> Dictionary:
	if i==0: return amateur.get("event",{})
	for e in s.get("events",[]):
		if e.get("tier","")==TIERS[i] and not e.get("finished",false): return e
	return {}

static func _cover(ui,grid: GridContainer,tabs: TabContainer,s: Dictionary,amateur: Dictionary,i: int) -> void:
	var e:=_event(s,amateur,i)
	var color: Color=[Design.GREEN,Portal.SKY,Color("#c1abff"),Design.GOLD][i]
	var heading:=str(e.get("name","Open Circuit Cup" if i==0 else Cups.TITLES[i-1]))
	var start:=int(e.get("start",s["next_start"]))
	var stamp:=Dates.date_text(start)+"  —  "+Dates.date_text(start+3)
	if i==0:
		stamp="Ожидает составы" if e.is_empty() else ("Финал  ·  " if int(e.get("round",0))==1 else "Старт  ·  ")+Dates.date_text(int(e["day"]))
	var prize: String="$%d игроку за победу"%Circuit.PRIZE if i==0 else "$%d  ·  призовой фонд"%int(e.get("prize",Cups.PURSES[i-1]))
	var frame:=PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",Portal.surface(Portal.PANEL,color.darkened(0.35)))
	grid.add_child(frame)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",0)
	frame.add_child(stack)
	var cover:=PanelContainer.new()
	cover.custom_minimum_size.y=172
	cover.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	stack.add_child(cover)
	Portal.photo(cover,MAPS[i])
	var margin:=MarginContainer.new()
	for side in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_"+side,16)
	cover.add_child(margin)
	var copy:=VBoxContainer.new()
	margin.add_child(copy)
	var status: String="АНОНС" if e.is_empty() else ("ИДЁТ" if start<=int(ui.career.day) else "СКОРО")
	copy.add_child(ui._label(NAMES[i].to_upper()+"     /     "+status,13,color,true))
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	copy.add_child(spacer)
	copy.add_child(ui._label(heading,25,Portal.INK,true))
	copy.add_child(ui._label(stamp,15,Portal.MUTED,false))
	var info:=PanelContainer.new()
	info.add_theme_stylebox_override("panel",Portal.surface(Portal.PANEL,Portal.PANEL,14))
	stack.add_child(info)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",9)
	info.add_child(col)
	col.add_child(ui._label(prize,17,color,true))
	col.add_child(ui._label("4 команды  ·  Две субботы" if i==0 else "3 клуба  ·  Группа BO1  /  Финал BO3",13,Portal.MUTED,false))
	var go:=func():
		ui.set_meta("cup_filter_1",i+1)
		_clear(tabs.get_tab_control(1))
		tabs.current_tab=1
	var b: Button=ui._button("Смотреть турнир   →",go,false)
	b.name="CupOpen_"+TIERS[i]
	b.custom_minimum_size.y=38
	col.add_child(b)

static func _clear(body: Control) -> void:
	for node in body.get_children():
		body.remove_child(node)
		node.queue_free()

static func _filtered(ui,body: Control,s: Dictionary,amateur: Dictionary,index: int,page: int=0) -> void:
	_clear(body)
	var key:="cup_filter_%d"%index
	var choice:=clampi(int(ui.get_meta(key,0)),0,4)
	var bar:=HFlowContainer.new()
	body.add_child(bar)
	for i in range(5):
		var pick:=func():
			ui.set_meta(key,i)
			_filtered(ui,body,s,amateur,index)
			if Portal.Motion.enabled(ui): Portal.Motion.reveal(body)
		var b: Button=ui._button("Все уровни" if i==0 else NAMES[i-1],pick,false)
		b.custom_minimum_size.x=125
		Portal.tab(b,choice==i)
		bar.add_child(b)
	var tier:=str(TIERS[choice-1]) if choice>0 else ""
	if index==2:
		_archive(ui,body,s,amateur,tier,page)
		return
	var gallery:=GridContainer.new()
	gallery.columns=2 if tier=="" and Design.width(ui)>=1280 else 1
	gallery.add_theme_constant_override("h_separation",12)
	gallery.add_theme_constant_override("v_separation",12)
	body.add_child(gallery)
	if tier in ["","OPEN"]: _open_cup(ui,gallery,amateur.get("event",{}),false)
	for i in range(1,4):
		if tier!="" and tier!=TIERS[i]: continue
		var event:=_event(s,amateur,i)
		if event.is_empty():
			var first:=int(s["next_start"])
			var card:=Design.accent_card(ui,gallery,"%s   /   %s"%[TIERS[i],Cups.TITLES[i-1]],"%s — %s   ·   $%d"%[Dates.date_text(first),Dates.date_text(first+3),Cups.PURSES[i-1]],_tier_color(TIERS[i]))
			_line(ui,card,"Три клуба своего уровня играют друг с другом по одной карте. Два лучших выходят в финал BO3. Сетка появится в день старта.",Portal.MUTED)
			var phases:=Design.row(card,Design.width(ui)>=620,6)
			for offset in range(4):
				var tile:=ResultUI.surface(phases,Portal.EDGE,Color("#132231"),9)
				tile.add_child(ui._label(Dates.date_text(first+offset),14,Portal.INK,true))
				tile.add_child(ui._label("Финал BO3" if offset==3 else "BO1  ·  18:00",13,Design.GOLD if offset==3 else Portal.MUTED,false))
			var view: Button=ui._button("Команды "+TIERS[i]+"   →",_teams.bind(ui,TIERS[i]),false)
			view.custom_minimum_size.x=200
			view.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
			card.add_child(view)
		else: _professional(ui,gallery,event)

static func _teams(ui,tier: String) -> void:
	ui.section_preferences["PRO_SCENE"]=tier
	ui._open_career_page("SCENE")

static func _team(e: Dictionary,i: int) -> String:
	var teams: Array=e.get("teams",[])
	return str(teams[i].get("name","—")) if i>=0 and i<teams.size() else "—"

static func _open_cup(ui,body: Control,e: Dictionary,archived: bool) -> void:
	var caption:="Четыре команды  ·  Полуфиналы BO1  /  Финал BO%d  ·  $%d игроку за победу"%[int(e.get("final_bo",3 if e.is_empty() else 1)),Circuit.PRIZE]
	var card:=Design.accent_card(ui,body,"ЛЮБИТЕЛИ   /   Open Circuit Cup",caption,Design.GREEN)
	if e.is_empty():
		_line(ui,card,"Заявки принимаются в разделе любительской сцены. Для старта нужны твоя пятёрка и три соперника. Финал проходит через неделю после полуфиналов.",Portal.MUTED)
	else:
		var start:=int(e["start"])
		_line(ui,card,"Полуфиналы   %s    /    Финал   %s    ·    18:00"%[Dates.date_text(start),Dates.date_text(start+7)],Portal.SKY)
		var finalists: Array=e.get("finalists",[])
		var pairs: Array=[[0,1],[2,3],finalists]
		var scores: Array=e.get("results",[])
		var rounds:=Design.row(card,Design.width(ui)>=740,7)
		for i in range(3):
			var tile:=ResultUI.surface(rounds,Portal.EDGE,Color("#132231"),10)
			var row: Dictionary=scores[i] if scores.size()>i else {}
			var score:=str(row.get("score",""))
			var summary: String="Финал" if i==2 else "Полуфинал %d"%(i+1)
			if not str(row.get("map","")).is_empty(): summary+="   /   "+str(row["map"])
			tile.add_child(ui._label(summary,14,Design.GOLD if i==2 else Portal.SKY,true))
			var points:=score.split(":")
			for side in range(2):
				var id:=int(pairs[i][side]) if pairs[i].size()>side else -1
				var won:=id>=0 and id==int(row.get("winner",-1))
				var line:=Design.row(tile,true)
				var team: Label=ui._label(_team(e,id) if id>=0 else "Победитель %d"%(side+1),16,Design.GREEN if won else Portal.INK,true)
				team.clip_text=true
				team.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
				team.tooltip_text=team.text
				team.size_flags_horizontal=Control.SIZE_EXPAND_FILL
				line.add_child(team)
				var mark: String=points[side] if points.size()==2 else ("Победа" if won else "—")
				line.add_child(ui._label(mark,16,Design.GREEN if won else Portal.MUTED,true))
			if i==2:
				for m in row.get("maps",[]): _line(ui,tile,"%s   %s"%[m.get("map",""),m.get("score","")],Portal.MUTED)
		if archived: _line(ui,card,"Победитель   ·   "+_team(e,int(e.get("champion",-1))),Design.GOLD)
	if not archived:
		var b: Button=ui._button("Состав и регистрация   →" if e.is_empty() else "Любительская сцена   →",registration.bind(ui),true)
		b.custom_minimum_size.x=280
		b.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		card.add_child(b)

static func _professional(ui,events_col: Control,e: Dictionary) -> void:
	var card := Design.accent_card(ui,events_col,"%s  #%d" % [str(e["name"]).to_upper(),e["edition"]],"%s   /   %s — %s   /   $%d" % [e["tier"],Dates.date_text(int(e["start"])),Dates.date_text(int(e["start"])+3),e["prize"]],_tier_color(str(e["tier"])))
	card.add_child(ui._badge("ИДЁТ ТУРНИР",Design.ALT,Design.GREEN))
	var event_details: Button=ui._button("ОТКРЫТЬ ТУРНИР И РЕЗУЛЬТАТЫ  ↗",_results.bind(ui,e),false)
	event_details.name="TournamentEventDetails_"+str(e.get("tier",""))+"_"+str(e.get("edition",0))
	event_details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	event_details.alignment=HORIZONTAL_ALIGNMENT_LEFT
	event_details.custom_minimum_size.y=36
	event_details.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
	event_details.tooltip_text="Открыть сохранённую сетку, матчи и составы"
	var event_brand:=str(e.get("champion",""))
	var event_teams: Array=e.get("teams",[])
	if event_brand.is_empty() and not event_teams.is_empty(): event_brand=str(event_teams[0])
	if not event_brand.is_empty(): TeamBackdrops.button(event_details,event_brand)
	card.add_child(event_details)
	for tag in Cups.standings(e):
		var club_name:=ClubNames.club_display_name(str(tag))
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.view(Art.logo(tag), Vector2(32,32)))
		var team_link: Button=ui._button(club_name+"  ↗",Callable(ui,"_open_club_page").bind(tag),false)
		team_link.name="TournamentTeam_"+tag
		team_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
		team_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		team_link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		team_link.tooltip_text=club_name+" · Открыть страницу команды"
		TeamBackdrops.button(team_link,tag)
		row.add_child(team_link)
		var stats: Dictionary = e["table"][tag]
		var record: Label=ui._label("%d В   /   %d П    ·    %+d RD"%[int(stats["wins"]),int(stats["losses"]),int(stats["round_diff"])],14,Portal.MUTED,true)
		record.autowrap_mode=TextServer.AUTOWRAP_OFF
		record.custom_minimum_size.x=152
		record.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		record.tooltip_text="Победы, поражения и разница раундов"
		row.add_child(record)
	Design.separator(card)
	for match_index in range(e["matches"].size()):
		var m: Dictionary=e["matches"][match_index]
		var details:=PackedStringArray()
		for map in m.get("maps",[]):
			details.append("%s %d:%d"%[map.get("map","—"),int(map.get("a",0)),int(map.get("b",0))])
		var match_text: String="%s  ·  %s %d:%d %s  |  %s%s  ↗"%["ФИНАЛ BO3" if bool(m.get("final",false)) else "ГРУППА BO1",ClubNames.club_display_name(str(m.get("a","—"))),int(m.get("a_maps",0)),int(m.get("b_maps",0)),ClubNames.club_display_name(str(m.get("b","—"))),", ".join(details)," · ТЫ ИГРАЛ" if not str(m.get("player_tag","")).is_empty() else ""]
		var match_link: Button=ui._button(match_text,_results.bind(ui,e),false)
		match_link.name="TournamentMatch_%s_%d_%d"%[str(e.get("tier","")),int(e.get("edition",0)),match_index]
		match_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		match_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
		match_link.custom_minimum_size.y=46
		match_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		match_link.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		match_link.tooltip_text="Открыть сетку, соперников и сохранённые результаты турнира"
		match_link.add_theme_stylebox_override("normal",ui._make_style(Color("#202b37"),Color("#3a4b5c"),5))
		match_link.add_theme_stylebox_override("hover",ui._make_style(Color("#2b4052"),Design.CYAN,5))
		match_link.add_theme_stylebox_override("pressed",ui._make_style(Color("#1a2a38"),Design.CYAN,5))
		card.add_child(match_link)
	for i in range(Cups.PAIRS.size()):
		if i >= e["matches"].size():
			var pair: Array=Cups.PAIRS[i]
			var fixture_row:=HFlowContainer.new()
			fixture_row.add_theme_constant_override("h_separation",6)
			card.add_child(fixture_row)
			fixture_row.add_child(ui._label(Dates.date_text(int(e["start"])+i)+"   /   18:00",12,ui.MUTED,true))
			for side in pair:
				var opponent_tag:=str(e["teams"][side])
				var team_link: Button=ui._button(ClubNames.club_display_name(opponent_tag),Callable(ui,"_open_club_page").bind(opponent_tag),false)
				team_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
				team_link.tooltip_text="Открыть страницу "+ClubNames.club_display_name(opponent_tag)
				TeamBackdrops.button(team_link,opponent_tag)
				Art.club_button(team_link,opponent_tag)
				fixture_row.add_child(team_link)
			fixture_row.add_child(ui._label("· BO1",12,ui.MUTED,true))
	_line(ui, card, "Финал   /   %s   ·   BO3" % Dates.date_text(int(e["start"])+3), ui.MUTED)

static func _archive(ui,rail: Control,s: Dictionary,amateur: Dictionary,tier: String,page: int) -> void:
	var events: Array=[]
	for e in s["archive"]:
		if tier=="" or e.get("tier","")==tier: events.append(e)
	if tier in ["","OPEN"]: events.append_array(amateur.get("archive",[]))
	events.sort_custom(func(a,b): return int(a.get("start",0))+(3 if a.has("tier") else 7)>int(b.get("start",0))+(3 if b.has("tier") else 7))
	var history:=Design.accent_card(ui,rail,"Архив турниров","Завершено  ·  %d"%events.size(),Portal.SKY)
	history.name="CyberCupArchive"
	var archive_rows:=GridContainer.new()
	archive_rows.columns=2 if Design.width(ui)>=1300 and events.size()>1 else 1
	archive_rows.add_theme_constant_override("h_separation",15)
	archive_rows.add_theme_constant_override("v_separation",15)
	archive_rows.name="TournamentArchiveRows"
	history.add_child(archive_rows)
	if events.size()>6:
		var pager:=Design.row(history,true)
		var back: Button=ui._button("‹ Назад",_filtered.bind(ui,rail,s,amateur,2,page-1),false)
		back.disabled=page==0
		pager.add_child(back)
		pager.add_child(ui._label("%d / %d"%[page+1,ceili(events.size()/6.0)],14,Portal.INK,true))
		var next: Button=ui._button("Далее ›",_filtered.bind(ui,rail,s,amateur,2,page+1),false)
		next.disabled=(page+1)*6>=events.size()
		pager.add_child(next)
	for e in events.slice(page*6,page*6+6):
		if not e.has("tier"):
			_open_cup(ui,archive_rows,e,true)
			continue
		var archive_card := ResultUI.surface(archive_rows,Design.GOLD.darkened(0.45),Color("#1c2733"),8)
		Portal.banner(ui,archive_card,str(e.get("name","Турнир")),"Сезонный кубок   /   "+str(e.get("tier","")),{"T1":"SCENE","T2":"CLUBS","T3":"ROSTER"}.get(e.get("tier",""),"TOURNAMENTS"))
		var archive_head := ResultUI.horizontal(archive_card)
		var champion := str(e.get("champion",""))
		if not champion.is_empty(): archive_head.add_child(Art.view(Art.logo(champion),Vector2(64,64)))
		var archive_title: Button=ui._button("Финал #%d   ·   %s  ↗"%[e.get("edition",0),Dates.date_text(int(e.get("start",1))+3)],_results.bind(ui,e),false)
		archive_title.name="TournamentArchiveTitle_"+str(e.get("tier",""))+"_"+str(e.get("edition",0))
		archive_title.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
		archive_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		archive_title.alignment=HORIZONTAL_ALIGNMENT_LEFT
		archive_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		archive_title.add_theme_font_size_override("font_size",15)
		archive_title.tooltip_text="Открыть архивный турнир"
		archive_title.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		archive_title.add_theme_color_override("font_color",Design.WHITE)
		archive_head.add_child(archive_title)
		if not champion.is_empty():
			var champion_link: Button=ui._button(ClubNames.club_display_name(champion)+"  ↗",Callable(ui,"_open_club_page").bind(champion),false)
			champion_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
			champion_link.tooltip_text="Открыть страницу чемпиона"
			TeamBackdrops.button(champion_link,champion)
			archive_head.add_child(champion_link)
		Portal.pair(ui,archive_card,"Призовой фонд","$%d"%int(e.get("prize",0)),Design.GREEN)
		if not champion.is_empty(): Portal.pair(ui,archive_card,"Победителю","$%d"%roundi(float(e.get("prize",0))*0.6),Design.GOLD)
		var mvp: Dictionary=e.get("mvp",{})
		if not str(mvp.get("id","")).is_empty():
			archive_card.add_child(ui._profile_button(str(mvp["id"]),"MVP   /   %s   ·   %.2f RTG"%[mvp.get("name",""),mvp.get("rating",0.0)],30,0))
		var archive_button: Button=ui._button("СЕТКА ТУРНИРА →",_results.bind(ui,e),false)
		archive_button.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
		archive_card.add_child(archive_button)
	if events.is_empty():
		_line(ui, history, "Здесь появятся результаты после первого финала.", ui.MUTED)

static func clubs(ui) -> void:
	Hub.build(ui)

static func legacy_rankings(ui) -> void:
	ui._add_page_header("PRO SCENE / EU CLUBS", "Club rankings", "One combined club table. Cup placements award points; higher-tier events are worth more.")
	var grid := GridContainer.new()
	grid.columns = 2 if Design.width(ui)>=1000.0 else 1
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.page_container.add_child(grid)
	var rankings := Cups.rankings(ui.career)
	var page_size := grid.columns*2
	var pages := maxi(1,ceili(float(rankings.size())/float(page_size)))
	var current := clampi(int(ui.get_meta("club_ranking_page",0)),0,pages-1)
	for team in rankings.slice(current*page_size,(current+1)*page_size):
		var card := TeamBackdrops.banner(grid,str(team["tag"]),8)
		var row := HBoxContainer.new()
		card.add_child(row)
		row.add_child(Art.view(Art.logo(team["tag"]), Vector2(50,50)))
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(column)
		var team_link: Button=ui._button("#%d  %s  /  %s  ↗"%[team["rank"],team["name"],team["tier"]],Callable(ui,"_open_club_page").bind(str(team["tag"])),false)
		team_link.name="LegacyClubRank_"+str(team["tag"])
		team_link.disabled=ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
		team_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		team_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		team_link.tooltip_text=str(team["name"])+" · Открыть страницу команды"
		team_link.add_theme_font_size_override("font_size",17)
		TeamBackdrops.button(team_link,str(team["tag"]))
		column.add_child(team_link)
		column.add_child(ui._label(ui._t("%d POINTS  ·  %d TITLES  ·  %d/%d SERIES WON  ·  $%d PRIZE") % [team["points"], team["titles"], team["wins"], team["series"], team["prize"]], 12, ui.MUTED, false))
		var roster := HFlowContainer.new()
		card.add_child(roster)
		var active: Dictionary = ContractData.state(ui.career)["contract"]
		for p in Pro.lineup(ui.career, Pro.team(team["tag"]), str(active.get("tag", "")) == str(team["tag"]) and int(ContractData.state(ui.career)["bench_since"]) == 0):
			roster.add_child(ui._profile_button(str(p["id"]), str(p["name"]), 26, 0))
	var pager := HFlowContainer.new()
	ui.page_container.add_child(pager)
	var previous: Button=ui._button("PREVIOUS",func(): ui.set_meta("club_ranking_page",current-1); ui._show_page("CLUBS"),false)
	previous.name="ClubRankPrevious"
	previous.disabled=current==0
	pager.add_child(previous)
	pager.add_child(ui._label("%d / %d"%[current+1,pages],12,ui.MUTED,true))
	var next: Button=ui._button("NEXT",func(): ui.set_meta("club_ranking_page",current+1); ui._show_page("CLUBS"),false)
	next.name="ClubRankNext"
	next.disabled=current>=pages-1
	pager.add_child(next)
	pager.add_child(ui._button("VIEW TOURNAMENTS", Callable(ui, "_show_page").bind("TOURNAMENTS"), true))

static func _loc(_ui,_en: String,ru: String) -> String:
	return ru

static func _tier_color(tier: String) -> Color:
	return Design.GOLD if tier=="T1" else (Design.PINK if tier=="T2" else Design.CYAN)
