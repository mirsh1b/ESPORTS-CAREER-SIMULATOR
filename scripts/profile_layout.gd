extends "res://scripts/profile_layout/kit.gd"

const Matches = preload("res://scripts/profile_layout/matches.gd")

# The biography is a separate, compact, responsive card. Keep live stats and
# the lifetime chronicle independent of this static background information.
static func biography_content(ui, panel: VBoxContainer, p: Dictionary) -> void:
	var biography := Bio.describe(p,str(ui.ui_language))
	var kind := str(biography.get("kind","PRIVATE"))
	panel.name = "PlayerBiographyCard"
	panel.set_meta("biography_id",str(p.get("id","")))
	panel.set_meta("biography_kind",kind)
	var heading := HFlowContainer.new()
	heading.add_theme_constant_override("h_separation",8)
	panel.add_child(heading)
	label(ui,heading,localized_text(ui,"ABOUT PLAYER","ОБ ИГРОКЕ"),15,WHITE,true)
	var category := ""
	match kind:
		"VERIFIED": category = localized_text(ui,"Real biography","Реальная биография")
		"REFERENCE": category = localized_text(ui,"Reference / game profile","Справка / игровой образ")
		"FICTION": category = localized_text(ui,"Game lore","Игровая история")
		"PLAYER": category = localized_text(ui,"Your career","Твоя карьера")
		_: category = localized_text(ui,"Private","Не раскрыта")
	var tag := label(ui,heading,category,11,MUTED)
	tag.name = "BiographyKind"
	var body := label(ui,panel,str(biography.get("text","")),14,WHITE)
	body.name = "PlayerBiography"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 0
	# Biography is read continuously; the enclosing profile page scrolls naturally.
	var source := str(biography.get("source",""))
	if not source.is_empty() and kind in ["VERIFIED","REFERENCE"]:
		var link := LinkButton.new()
		link.name = "BiographySource"
		link.text = localized_text(ui,"Source ↗","Источник ↗")
		link.tooltip_text = source
		link.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		link.add_theme_font_size_override("font_size",12)
		link.add_theme_color_override("font_color",CYAN)
		# Only open explicit HTTPS URLs from the curated local catalogue.
		if source.begins_with("https://"):
			link.pressed.connect(func(): OS.shell_open(source))
			panel.add_child(link)

static func biography(ui, parent: Control, p: Dictionary) -> void:
	if p.is_empty() or bool(p.get("is_alias",false)) or str(p.get("id","")).begins_with("npc_alt_"):
		return
	var panel: VBoxContainer = ui._card(parent,"","",0)
	biography_content(ui,panel,p)

static func attributes(ui, parent: Control, development: Dictionary, p: Dictionary) -> void:
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"ATTRIBUTES","ХАРАКТЕРИСТИКИ"),localized_text(ui,"REAL SKILL / 0–100","РЕАЛЬНЫЕ НАВЫКИ / 0–100"),0)
	panel.name = "ProfileAttributes"
	ProfileHUD.shell(ui,panel,Color("#405d68"),Color("#15191f"),10)
	var table := GridContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.columns = 2 if ui.page_scroll.size.x>=800.0 else 1
	table.add_theme_constant_override("h_separation",16)
	panel.add_child(table)
	for group in [Attributes.MECHANICS,Attributes.MENTAL]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation",5)
		table.add_child(col)
		label(ui,col,localized_text(ui,"MECHANICS","МЕХАНИКА") if group==Attributes.MECHANICS else localized_text(ui,"GAME IQ","ИГРОВОЙ ИНТЕЛЛЕКТ"),12,CYAN,true)
		for key in group:
			var cell:=ProfileHUD.panel(ui,col)
			ProfileHUD.shell(ui,cell,Color("#39434e"),Color("#1b222a"),6)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation",6)
			cell.add_child(row)
			var value := float(development["attributes"][key])
			var skill_names_ru := {"aim":"Аим","reaction":"Реакция","spray":"Контроль спрея","movement":"Передвижение","crosshair":"Положение прицела","game_sense":"Чувство игры","positioning":"Позиционирование","utility":"Гранаты","communication":"Коммуникация","clutch":"Клатчи"}
			var skill_label := label(ui,row,localized_text(ui,str(Attributes.LABELS.get(key,key)),str(skill_names_ru.get(key,key))),12,MUTED)
			skill_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Layout.readable_label(skill_label)
			var meter: ProgressBar = ui._progress(value,color(value))
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meter.custom_minimum_size.x = 50
			meter.custom_minimum_size.y = 7
			row.add_child(meter)
			var number := label(ui,row,"%.1f" % value,14,color(value),true)
			number.autowrap_mode = TextServer.AUTOWRAP_OFF
			number.custom_minimum_size.x = 52
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var potential := Attributes.peak_capacity(development)
	label(ui,panel,"%s %.1f  ·  %s %.1f" % [localized_text(ui,"POTENTIAL","ПОТЕНЦИАЛ"),potential,localized_text(ui,"CONSISTENCY","СТАБИЛЬНОСТЬ"),float(development["consistency"])],13,WHITE,true)
	var bar: ProgressBar = ui._progress(potential,GOLD)
	bar.custom_minimum_size.y = 5
	panel.add_child(bar)
	label(ui,panel,"%s %d  ·  %s %.1f" % [localized_text(ui,"PEAK AGE","ВОЗРАСТ ПИКА"),int(development["peak_age"]),localized_text(ui,"PEAK OVR","ПИК OVR"),float(development["peak_ovr"])],12,MUTED)
	var stars := ""
	for i in range(5):
		stars += "★" if i < clampi(roundi(potential/20.0),0,5) else "☆"
	label(ui,panel,stars+"  "+localized_text(ui,"POTENTIAL","ПОТЕНЦИАЛ"),16,GOLD,true)

static func role_radar(ui, parent: Control, p: Dictionary) -> void:
	var role_panel: VBoxContainer = ui._card(parent,localized_text(ui,"ROLE PROFILE","ПРОФИЛЬ РОЛЕЙ"),localized_text(ui,"ROLE MASTERY / 0–100","ВЛАДЕНИЕ РОЛЯМИ / 0–100"),0)
	var radar := Graph.new()
	var values: Array = []
	for role in Roles.ROLES:
		values.append(Roles.skill(p,role))
	radar.configure("RADAR",values,PackedStringArray(Roles.ROLES))
	role_panel.add_child(radar)
	var row := HFlowContainer.new()
	role_panel.add_child(row)
	for role in Roles.ROLES:
		label(ui,row,"%s %.0f" % [role,Roles.skill(p,role)],12,color(Roles.skill(p,role)),true)

static func history(ui, parent: Control, p: Dictionary, recorded_maps: Variant=null) -> void:
	var history_rows: Array = p.get("history",[]) if ui.faceit_workspace else official_history(recorded_maps if recorded_maps is Array else official_maps(ui,p))
	if not ui.faceit_workspace and history_rows.is_empty():
		if not bool(p.get("is_alias",false)) and not str(p.get("id","")).begins_with("npc_alt_"):
			CharacterLinks.empty_pro(ui,parent,club_tag(ui.career,p),p.has("retired_day"))
		return
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"MATCH RATING TREND","ДИНАМИКА РЕЙТИНГА"),localized_text(ui,"LAST 20 MATCHES WITH RATING","ПОСЛЕДНИЕ 20 МАТЧЕЙ С РЕЙТИНГОМ"),0)
	panel.name = "ProfileHistory"
	var values: Array = []
	for entry in history_rows.slice(maxi(0,history_rows.size()-20)):
		if entry is Dictionary and (entry.get("rating") is float or entry.get("rating") is int) and float(entry["rating"])>=0:
			values.append(float(entry["rating"]))
	var chart := Graph.new()
	chart.name = "RatingTrend"
	chart.configure("TREND",values,PackedStringArray([localized_text(ui,"NO RATED MATCHES YET","ПОКА НЕТ МАТЧЕЙ С РЕЙТИНГОМ"),localized_text(ui,"OLDER → NEWER","РАНЬШЕ → ПОЗЖЕ")]))
	panel.add_child(chart)

static func _comparison_elo(p: Dictionary) -> int:
	if bool(p.get("faceit_no_account",false)): return -1
	var value: Variant=p.get("elo")
	if value is int or (value is float and is_finite(value)):
		return int(value) if int(value)>=100 else -1
	return -1

static func _comparison_order(a: Dictionary,b: Dictionary) -> bool:
	var a_elo:=_comparison_elo(a)
	var b_elo:=_comparison_elo(b)
	if a_elo!=b_elo: return a_elo>b_elo
	return str(a.get("id",""))<str(b.get("id",""))

static func compare(ui, parent: Control, p: Dictionary, ladder: Array, rank: int, row_context: Dictionary = {}) -> void:
	var tag := club_tag(ui.career,p)
	var teammates: Array = []
	var same_team := false
	if not tag.is_empty():
		for candidate in ladder:
			if not bool(candidate.get("is_alias",false)) and club_tag(ui.career,candidate)==tag:
				teammates.append(candidate)
		same_team = teammates.size() > 1
	var candidates: Array = []
	if same_team:
		teammates.sort_custom(_comparison_order)
		for candidate in teammates:
			if candidate["id"]!=p["id"] and candidates.size()<4:
				candidates.append(candidate)
	else:
		var center := maxi(0,rank-1)
		for offset in range(1,8):
			for i in [center-offset,center+offset]:
				if i>=0 and i<ladder.size() and ladder[i]["id"]!=p["id"] and candidates.size()<4:
					candidates.append(ladder[i])
	candidates.append(p)
	candidates.sort_custom(_comparison_order)
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"PLAYER COMPARISON","СРАВНЕНИЕ ИГРОКОВ"),localized_text(ui,"CLUB / FACEIT ELO","КЛУБ / FACEIT ELO") if same_team else localized_text(ui,"NEARBY FACEIT RANKS / ELO","СОСЕДИ ПО РЕЙТИНГУ FACEIT / ELO"),0)
	panel.name = "ProfileComparison"
	for candidate in candidates:
		var selected: bool = candidate["id"]==p["id"]
		var elo:=_comparison_elo(candidate)
		var row := HBoxContainer.new()
		panel.add_child(row)
		var button: Button = ui._profile_button(str(candidate["id"]),str(candidate["name"]),22,0,"",false,row_context)
		ClubBadge.attach_current(ui,button,str(candidate["id"]),true,ClubBadge.INLINE_SIZE,row_context)
		button.custom_minimum_size.x = 90
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = selected
		row.add_child(button)
		var summary: String="%d ELO"%elo if elo>=0 else "—"
		var ink: Color=(GREEN if selected else WHITE) if elo>=0 else MUTED
		var number:=label(ui,row,summary,13,ink,true)
		number.name="ProfileComparisonElo"
		number.tooltip_text=localized_text(ui,"Public FACEIT account rating","Публичный рейтинг аккаунта FACEIT") if elo>=0 else localized_text(ui,"Rating unavailable","Рейтинг недоступен")
		number.mouse_filter=Control.MOUSE_FILTER_PASS
		number.custom_minimum_size.x=65
		number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

static func career(ui, parent: Control, p: Dictionary) -> void:
	var id := str(p["id"])
	var tag := club_tag(ui.career,p)
	var deal: Dictionary = {}
	if id=="you":
		deal = ui.career.get("pro_career",{}).get("contract",{})
	elif not tag.is_empty() and not bool(p.get("is_alias",false)):
		for entry in ui.career.get("club_market",{}).get("clubs",{}).get(tag,{}).get("roster",[]):
			if entry is Dictionary and str(entry.get("id",""))==id:
				deal = entry
				break
	var panel:=ProfileHUD.panel(ui,parent,localized_text(ui,"CONTRACT STATUS","КОНТРАКТ"),Color("#a34c25"))
	panel.name="ProfileContractHud"
	var staff_tag:=preload("res://scripts/club_staff.gd").staff_tag(p)
	if not staff_tag.is_empty():
		label(ui,panel,preload("res://scripts/club_staff.gd").job(p)+" · "+club_name(staff_tag),17,CYAN,true)
	elif tag.is_empty():
		label(ui,panel,localized_text(ui,"No public club contract.","Нет публичного клубного контракта."),14,MUTED)
	else:
		var identity:=HBoxContainer.new()
		panel.add_child(identity)
		identity.add_child(Art.view(Art.logo(tag),Vector2(48,48)))
		var club_label:=label(ui,identity,club_name(tag),19,ProfileHUD.WHITE,true)
		club_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		club_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if deal.is_empty():
			label(ui,panel,localized_text(ui,"Contract details not available.","Детали контракта недоступны."),13,MUTED)
		else:
			if deal.has("daily"):
				label(ui,panel,"%s $%d" % [localized_text(ui,"WEEKLY SALARY","ЗАРПЛАТА В НЕДЕЛЮ"),int(deal["daily"])*7],16,GREEN,true)
			if deal.has("end"):
				label(ui,panel,"%s %d" % [localized_text(ui,"CONTRACT END DAY","КОНТРАКТ ДО ДНЯ"),int(deal["end"])],13,WHITE)
			if deal.has("buyout"):
				label(ui,panel,"%s $%d" % [localized_text(ui,"BUYOUT","ВЫКУП"),int(deal["buyout"])],13,WHITE)
			if id=="you":
				label(ui,panel,localized_text(ui,"RESERVE","ЗАПАСНОЙ") if int(ui.career.get("pro_career",{}).get("bench_since",0))>0 else localized_text(ui,"STARTER","ОСНОВНОЙ СОСТАВ"),13,GREEN,true)
				panel.add_child(ui._button(localized_text(ui,"OPEN TRANSFERS","ОТКРЫТЬ ТРАНСФЕРЫ"),Callable(ui,"_show_page").bind("CAREER"),true))

static func map_knowledge(ui, parent: Control, development: Dictionary) -> void:
	var panel: VBoxContainer = ui._card(parent,localized_text(ui,"MAP KNOWLEDGE","ЗНАНИЕ КАРТ"),"",0)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",12)
	panel.add_child(row)
	for map_name in Attributes.MAPS:
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 95
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var value := float(development["maps"][map_name])
		label(ui,col,"%s · %.1f" % [map_name,value],12,color(value),true).autowrap_mode = TextServer.AUTOWRAP_OFF
		col.add_child(ui._progress(value,color(value)))

static func match_desk(ui, parent: Control, p: Dictionary, played: Array=[], full_history: bool=false) -> void:
	Matches.match_desk(ui, parent, p, played, full_history)

static func hero(ui, parent: Control, p: Dictionary, recent: Dictionary, development: Dictionary, rank: int, recorded_maps: Variant=null) -> void:
	Matches.hero(ui, parent, p, recent, development, rank, recorded_maps)

static func _own_ovr(ui,parent: Control,p: Dictionary,development: Dictionary) -> void:
	Matches._own_ovr(ui, parent, p, development)
