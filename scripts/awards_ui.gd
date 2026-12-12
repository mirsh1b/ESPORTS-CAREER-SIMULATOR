extends RefCounted

const ClubArt = preload("res://scripts/visual_assets.gd")

const ClubNames = preload("res://scripts/game_data.gd")

const Awards = preload("res://scripts/annual_awards.gd")
const Design = preload("res://scripts/cyber_design.gd")
const Layout = preload("res://scripts/interface_ui.gd")
const Studio = preload("res://scripts/studio_art.gd")

static func _line(ui, parent: Control, message: String, color: Color) -> void:
	var label: Label = ui._label(message, 13, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

static func _row(ui, parent: Control, id: String, nickname: String, value: String, highlight: bool = false) -> void:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",Studio.surface(Design.GOLD if highlight else Design.LINE,Color("#1b2430") if highlight else Color("#121c28"),highlight))
	parent.add_child(frame)
	var line := HBoxContainer.new()
	frame.add_child(line)
	var player: Button = ui._profile_button(id, nickname, 27, 125)
	player.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(player)
	var detail: Label = ui._label(value, 12, ui.ACCENT if highlight else ui.TEXT, true)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(detail)

static func ranking_cell(ui, parent: Control, value: String, extent: float, tint: Color, strong: bool=false) -> void:
	var cell: Label = ui._label(value,13,tint,strong)
	cell.custom_minimum_size.x=extent
	cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	parent.add_child(cell)

static func ranking_row(ui, parent: Control, index: int, p: Dictionary) -> void:
	var header := index<0
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var own := not header and str(p.get("id",""))=="you"
	var skin := Layout.surface(Design.ALT if header or index%2==0 else Design.PANEL,Design.LINE,0)
	skin.set_border_width_all(0)
	skin.border_width_bottom=1
	if own:
		skin.border_width_left=3
		skin.border_color=Design.CYAN
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",8)
	frame.add_child(line)
	ranking_cell(ui,line,"#" if header else str(index+1),28,Design.MUTED,true)
	if header:
		var name_label: Label=ui._label("ИГРОК",12,Design.MUTED,true)
		name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
	else:
		var player: Button=ui._profile_button(str(p["id"]),str(p["name"]),27,100)
		player.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		player.clip_text=true
		player.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(player)
	var cells := [["RTG", "%.2f"%float(p.get("rating",0)),55],[ "КАРТЫ",str(p.get("maps",0)),56],["MVP",str(p.get("mvps",0)),45],["ТИТУЛЫ",str(p.get("titles",0)),65],["ОЧКИ","%.1f"%float(p.get("score",0)),58]]
	for i in range(cells.size()):
		var spec: Array=cells[i]
		ranking_cell(ui,line,str(spec[0] if header else spec[1]),float(spec[2]),Design.MUTED if header else (Design.CYAN if i==0 else Design.WHITE),header or i==0)

static func build(ui) -> void:
	var c: Dictionary = ui.career
	var s := Awards.state(c)
	var current := Awards.year_at(int(c["day"]))
	if ui.awards_year <= 0:
		ui.awards_year = current
	var year: int = ui.awards_year
	var key := str(year)
	ui._add_page_header("PRO SCENE / AWARDS", "Твоя история достижений", "Годовой рейтинг формируется по завершённым официальным турнирам. Результаты T1 наиболее значимы.")
	var selector := Design.accent_card(ui,ui.page_container,"","",Design.CYAN)
	selector.name = "CyberAwardYear"
	var choices: Array = [current]
	for archive_year in s["years"]:
		if not choices.has(int(archive_year)):
			choices.append(int(archive_year))
	choices.sort()
	choices.reverse()
	if not choices.has(year):
		year = current
		ui.awards_year = current
		key = str(year)
	var selector_row := HBoxContainer.new()
	selector.add_child(selector_row)
	selector_row.add_child(ui._label("ГОД НАГРАД",15,Design.WHITE,true))
	var picker := OptionButton.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for option in choices:
		picker.add_item("%d%s" % [option, " · " + ui._t("LIVE RACE") if int(option) == current else ""])
	picker.select(choices.find(year))
	picker.item_selected.connect(func(index: int):
		ui.awards_year = int(choices[index])
		ui._show_page("AWARDS"))
	selector_row.add_child(picker)
	_line(ui, selector_row, ui._t("LIVE RACE") if year == current else ui._t("FINAL RESULTS"), ui.ACCENT)
	var rows := Awards.standings(c, year)
	var pages := Layout.workspace_tabs(ui,ui.page_container,"AnnualAwards",["Рейтинг","Награды","Зал славы","Моя карьера"] if ui.ui_language=="ru" else ["Rankings","Honors","Hall of fame","My career"])
	var leaderboard := pages[0]
	var rail := pages[1]
	# Show real archive coverage, without promoting players before eligibility.
	var highlights:=Design.row(leaderboard,Design.width(ui)>=760.0,10)
	var race_summary:=Design.accent_card(ui,highlights,"ГОНКА ГОДА","",Design.GOLD)
	var race_name: Label=ui._label(str(rows[0]["name"]) if not rows.is_empty() else "Пока нет участников",27,Design.GOLD,true)
	race_name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	race_summary.add_child(race_name)
	_line(ui,race_summary,"Текущий рейтинг" if year==current else "Итоги года",Design.MUTED)
	var hall_summary:=Design.accent_card(ui,highlights,"ЗАЛ СЛАВЫ","",Design.VIOLET)
	var count: Label=ui._label(str(s["hall"].size()),30,Design.VIOLET,true)
	hall_summary.add_child(count)
	_line(ui,hall_summary,"Игроков в зале славы",Design.MUTED)
	var top := Design.accent_card(ui,leaderboard,"TOP 20 PLAYERS OF THE YEAR","%d · %s" % [year,ui._t("12 MAPS / 3 CUPS REQUIRED")],Design.GOLD)
	top.name = "CyberAnnualTop"
	if rows.is_empty():
		Studio.feature(ui,top,"CUP","ГОНКА ЗА ЗВАНИЕ ИГРОКА ГОДА","Результаты официальных турниров",true)
		_line(ui, top, ui._t("Not enough completed tournament maps yet."), ui.MUTED)
		_line(ui,top,"Рейтинг появится, когда игроки выполнят условия отбора.",Design.MUTED)
	else:
		var leader: Dictionary = rows[0]
		Studio.feature(ui,top,"CUP","#1  "+str(leader["name"]),ui._t("PLAYER OF THE YEAR") if year!=current else ui._t("CURRENT LEADER"),ui.get_viewport_rect().size.y<820.0)
		var hero := Design.row(top,true,5)
		Design.metric(ui,hero,"RATING","%.2f" % float(leader["rating"]),Design.CYAN)
		Design.metric(ui,hero,"КАРТЫ",str(leader["maps"]),Design.WHITE)
		Design.metric(ui,hero,"MVP",str(leader["mvps"]),Design.GOLD)
		Design.separator(top)
		ranking_row(ui,top,-1,{})
		var ranking_rows := Layout.bounded_list(top,340 if ui.get_viewport_rect().size.y>=820.0 else 200,"AnnualTopRows")
		ranking_rows.add_theme_constant_override("separation",0)
		for index in range(mini(20, rows.size())):
			var p: Dictionary = rows[index]
			ranking_row(ui,ranking_rows,index,p)
	var annual := Design.accent_card(ui,rail,"ANNUAL HONORS","",Design.PINK)
	Studio.feature(ui,annual,"MEDAL","НАГРАДЫ СЕЗОНА",str(year),true)
	var archive: Dictionary = s["years"].get(key, {})
	if archive.is_empty():
		_line(ui, annual, ui._t("Annual awards are finalized on January 1."), ui.MUTED)
	else:
		var youth: Dictionary = archive["young"]
		if not youth.is_empty():
			_row(ui, annual, str(youth["id"]), str(youth["name"]), "%s  ·  %d %s" % [ui._t("BEST YOUNG PLAYER"), youth["age"], ui._t("AGE")], true)
		var tag := str(archive["team"])
		var honor := HBoxContainer.new()
		honor.add_theme_constant_override("separation",8)
		annual.add_child(honor)
		if not ClubArt.ClubMarks.resolve(tag).is_empty():
			honor.add_child(ClubArt.view(ClubArt.logo(tag),Vector2(28,28)))
		var caption: Label = ui._label("%s  ·  %s" % [ui._t("TEAM OF THE YEAR"),ClubNames.club_display_name(tag)],13,ui.ACCENT,false)
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		honor.add_child(caption)
	var medals := Design.accent_card(ui,rail,"TOURNAMENT MVP","MOST RECENT 20",Design.CYAN)
	var events := Awards.events(c, year)
	if events.is_empty():
		_line(ui, medals, ui._t("No tracked tournament awards yet."), ui.MUTED)
	var mvp_rows := Layout.bounded_list(medals,185,"AnnualMvpRows")
	for index in range(mini(20, events.size())):
		var e: Dictionary = events[index]
		var p: Dictionary = e["mvp"]
		_row(ui, mvp_rows, str(p["id"]), str(p["name"]), "%s #%d  ·  %s  ·  %.2f RTG" % [e["name"], e["edition"], e["tier"], p["rating"]], str(p["id"]) == "you")
	var hall := Design.accent_card(ui,pages[2],"HALL OF FAME","",Design.VIOLET)
	Studio.feature(ui,hall,"HALL","ЛЕГЕНДЫ ИГРЫ","Достижения за всю карьеру",ui.get_viewport_rect().size.y<820.0)
	_line(ui, hall, ui._t("Legends: two #1 awards; or five Top 20 years with two Top 5s; or three Top 20 years, six T1 MVPs and three T1 titles."), ui.MUTED)
	var legends: Array = s["hall"].values()
	legends.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["year"]) < int(b["year"]) if int(a["year"]) != int(b["year"]) else str(a["id"]) < str(b["id"]))
	if legends.is_empty():
		_line(ui, hall, ui._t("No legends inducted yet."), ui.MUTED)
	var hall_rows := Layout.bounded_list(hall,230,"AnnualHallRows")
	for entry in legends:
		var h := Awards.honors(c, str(entry["id"]))
		_row(ui, hall_rows, str(entry["id"]), str(entry["name"]), "%d  ·  %d #1  ·  %d TOP 20  ·  %d MVP" % [entry["year"], h["number_one"], h["top20"], h["mvps"]], true)
	var mine := Design.accent_card(ui,pages[3],"YOUR CAREER HONORS","",Design.GOLD)
	var personal := Awards.honors(c,"you")
	Studio.feature(ui,mine,"CUP","КОЛЛЕКЦИЯ ТРОФЕЕВ","Твои официальные достижения",true)
	var personal_metrics := GridContainer.new()
	personal_metrics.columns=3 if Design.width(ui)>=680.0 else 2
	personal_metrics.add_theme_constant_override("h_separation",6)
	personal_metrics.add_theme_constant_override("v_separation",6)
	mine.add_child(personal_metrics)
	Design.metric(ui,personal_metrics,"MVP",str(personal.get("mvps",0)),Design.CYAN)
	Design.metric(ui,personal_metrics,"TOP 20",str(personal.get("top20",0)),Design.GOLD)
	Design.metric(ui,personal_metrics,"#1",str(personal.get("number_one",0)),Design.GOLD)
	Design.metric(ui,personal_metrics,"ТИТУЛЫ",str(personal.get("titles",0)),Design.GOLD)
	Design.metric(ui,personal_metrics,"U21",str(personal.get("young_awards",0)),Design.VIOLET)
	profile(ui, mine, "you")

static func profile(ui, parent: Control, id: String) -> void:
	var h := Awards.honors(ui.career, id)
	if h.is_empty():
		_line(ui, parent, ui._t("No tracked tournament awards yet."), ui.MUTED)
		return
	_line(ui, parent, "%d MVP  ·  %d %s  ·  %d TOP 20  ·  %d #1  ·  %d U21" % [h["mvps"], h["titles"], ui._t("TITLES"), h["top20"], h["number_one"], h["young_awards"]], ui.ACCENT)
	if Awards.state(ui.career)["hall"].has(id):
		_line(ui, parent, "%s  ·  %d" % [ui._t("HALL OF FAME"), Awards.state(ui.career)["hall"][id]["year"]], ui.ACCENT)

static func _loc(_ui,_en: String,ru: String) -> String:
	return ru
