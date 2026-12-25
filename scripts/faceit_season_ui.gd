extends RefCounted
const RoleDisplay = preload("res://scripts/role_choice.gd")
const RoleWorld = preload("res://scripts/faceit_world.gd")

const Awards = preload("res://scripts/faceit_season_awards.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Art = preload("res://scripts/visual_assets.gd")
const QuickProfile = preload("res://scripts/faceit_quick_profile.gd")
const RecentStats = preload("res://scripts/faceit_recent_stats.gd")
const Board = preload("res://mockups/faceit_season/season_board.gd")
const Design = preload("res://scripts/faceit_season_design.gd")
const GOLD := Design.GOLD
const SILVER := Color("#d5d5d5")
const BRONZE := Color("#e9a47e")
# Preserve the original reward tokens in loaded careers. Only their captions change.
const REWARDS := {
	"NO REWARD": "Без награды", "SEASON CHAMPION": "Чемпион сезона",
	"TOP 10": "Топ-10", "TOP 100": "Топ-100", "ELITE VETERAN": "Элитный ветеран",
	"SEASON PARTICIPANT": "Участник сезона"}

static func loc(_ui,_en: String,ru: String) -> String:
	return ru

static func tint(rank: int) -> Color:
	return GOLD if rank==1 else SILVER if rank==2 else BRONZE if rank==3 else Color("#a4a4a4")

static func skin(ui,content: Control,accent: Color) -> void:
	var frame := content.get_parent().get_parent() as PanelContainer
	var style: StyleBoxFlat=ui._make_style(Color("#1b1e25"),accent.darkened(0.55),8)
	style.border_width_top=2
	frame.add_theme_stylebox_override("panel",style)

static func value(ui,parent: Control,message: String,width: float,color: Color,px: int=13) -> Label:
	var l: Label=ui._label(message,px,color,true)
	l.custom_minimum_size.x=width
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


static func _line(ui, parent: Control, message: String, color: Color) -> void:
	var label: Label = ui._label(message, 13, color, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

static func top_page_size(height: float) -> int:
	return 6 if height<820.0 else (9 if height<1000.0 else 12)

static func _change_top_page(ui,index: int) -> void:
	ui.set_meta("season_top_page",index)
	ui._show_page("FACEIT_SEASON")
	var target: Control=ui.page_container.find_child("SeasonTopPagerHeader",true,false) as Control
	if is_instance_valid(target): ui.page_scroll.ensure_control_visible.call_deferred(target)

# Explicit minimum widths: the shared button factory trims long text, so
# a shrink-to-minimum HBox could previously leave navigation at zero width.
static func _top_pager(ui,parent: Control,page: int,pages: int,limit: int,page_size: int,header: bool) -> void:
	var nav := HBoxContainer.new()
	nav.name="SeasonTopPagerHeader" if header else "SeasonTopPagerFooter"
	nav.add_theme_constant_override("separation",6)
	parent.add_child(nav)
	var count: Label=ui._label("Места %d–%d из %d"%[page*page_size+1,mini(limit,(page+1)*page_size),limit],12,ui.MUTED,true)
	count.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	count.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	nav.add_child(count)
	if pages<=1: return
	var previous: Button=ui._button("‹ Назад",func(): _change_top_page(ui,page-1),false)
	previous.name="SeasonTopPrevious" if header else "SeasonTopPreviousFooter"
	previous.custom_minimum_size=Vector2(96,32)
	previous.text="‹ Назад"
	previous.disabled=page==0
	nav.add_child(previous)
	var current: Label=ui._label("%d / %d"%[page+1,pages],13,ui.TEXT,true)
	current.custom_minimum_size.x=54
	current.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	current.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	nav.add_child(current)
	var next: Button=ui._button("Далее ›",func(): _change_top_page(ui,page+1),true)
	next.name="SeasonTopNext" if header else "SeasonTopNextFooter"
	next.custom_minimum_size=Vector2(104,32)
	next.text="Далее ›"
	next.disabled=page>=pages-1
	nav.add_child(next)

static func build(ui) -> void:
	var c: Dictionary = ui.career
	Rules.sync_season(c)
	var s := Awards.state(c)
	var current := Rules.season_number(c)
	var choices: Array = [current]
	for key in s["archive"]:
		if int(key) != current:
			choices.append(int(key))
	choices.sort()
	choices.reverse()
	if not choices.has(ui.faceit_award_season):
		ui.faceit_award_season = current
	var number: int = ui.faceit_award_season
	var back: Button = ui._button("‹  Вернуться в FACEIT", Callable(ui, "_faceit_open_play"), false)
	back.name = "FaceitSeasonBack"
	back.disabled = ui.match_busy or ui.activity_busy
	if back.disabled: back.tooltip_text = "Возврат доступен после завершения матча или занятия"
	# The fixed section bar sits outside the page's scroll margin. Match the
	# same logical-pixel inset so heading, tabs and board align exactly.
	var header_margin:=MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left",44)
	header_margin.add_theme_constant_override("margin_right",31)
	header_margin.add_theme_constant_override("margin_top",10)
	ui.fixed_page_bar.add_child(header_margin)
	Design.heading(header_margin, back)
	var tabs: HFlowContainer=ui._section_bar("FACEIT_SEASON_VIEW",[["TOP","Топ-200","Топ-200"],["MINE","Мой результат","Мой результат"],["ARCHIVE","Архив","Архив"]],"TOP")
	var tab_margin:=MarginContainer.new()
	tab_margin.add_theme_constant_override("margin_left",44)
	tab_margin.add_theme_constant_override("margin_right",31)
	ui.fixed_page_bar.add_child(tab_margin)
	tabs.reparent(tab_margin)
	var top_page: VBoxContainer=ui._section_content("TOP")
	var own_page: VBoxContainer=ui._section_content("MINE")
	var archive_page: VBoxContainer=ui._section_content("ARCHIVE")
	var picker:=OptionButton.new()
	picker.name="FaceitSeasonPicker"
	for option in choices:
		picker.add_item("Сезон %d%s"%[int(option)," · текущий" if int(option)==current else " · итоги"])
	picker.select(choices.find(number))
	picker.item_selected.connect(func(index: int):
		ui.faceit_award_season=int(choices[index])
		ui.set_meta("season_top_page",0)
		ui._show_page("FACEIT_SEASON"))
	picker.custom_minimum_size = Vector2(198, 36)
	picker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Design.option(picker)
	var archive: Dictionary=s["archive"].get(str(number),{})
	var rows: Array=[]
	var personal: Dictionary={}
	var active_key: String="you:"+Accounts.active_id(c)
	if number==current:
		rows= Awards.standings(c)
		for p in rows:
			if str(p["id"])==active_key:
				personal=p
				break
	else:
		rows=archive.get("top200",archive.get("top",[]))
		personal=archive.get("own",{}).get(active_key,{})
	var display: Array=[]
	for source in rows.slice(0,200):
		var p: Dictionary=source.duplicate()
		p["active"]=str(p["id"])==active_key
		var role:=RoleDisplay.preferred(p)
		if role=="—" and number==current:
			if not bool(p["own"]): role=RoleDisplay.preferred(RoleWorld.profile(c,str(p["id"])))
			elif p["active"]: role=RoleDisplay.preferred(c)
		p["role"]=str({"AWP":"СНАЙПЕР","ENTRY":"ЭНТРИ","RIFLER":"РИФЛЕР","SUPPORT":"САППОРТ","IGL":"КАПИТАН"}.get(role,"—"))
		p["role_color"]=RoleDisplay.ink(role)
		display.append(p)
	var status: String="* Показатель по части матчей. Прочерк означает, что данных нет."
	if number!=current and not archive.has("top200"): status+=" Старый архив: сохранены только первые 20 мест."
	if (number!=current and bool(archive.get("partial",false))) or (number==current and int(s["tracked_from"])>(Rules.season_period(int(c["day"]))-1)*Rules.SEASON_DAYS+1): status+=" Сезон отслеживался не полностью."
	var board:=Board.new()
	board.name="FaceitSeasonBoard"
	board.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top_page.add_child(board)
	preload("res://scripts/ui_viewport_fit.gd").attach(ui,board)
	var avatar_factory:=func(p: Dictionary) -> Texture2D:
		var id:=str(p.get("id",""))
		if id.is_empty(): return null
		if id.begins_with("you:"):
			var slot:=id.trim_prefix("you:")
			# An archived account may have been deleted. Never substitute the active account.
			if not Accounts.state(c)["own"].has(slot): return Art.avatar(id)
			return Art.account_avatar(c,"you",slot)
		return Art.account_avatar(c,id)
	var profile_factory:=func(p: Dictionary) -> Button:
		var id:=str(p["id"])
		var title:=str(p["name"])
		if bool(p["own"]) and id!=active_key:
			var own_button:=Button.new()
			own_button.text=title+" · ваш аккаунт"
			own_button.icon=avatar_factory.call(p)
			own_button.expand_icon=true
			own_button.add_theme_constant_override("icon_max_width",26)
			own_button.custom_minimum_size.y=32
			var slot:=id.trim_prefix("you:")
			var account: Dictionary=Accounts.state(c)["own"].get(slot,{})
			own_button.disabled=account.is_empty()
			own_button.tooltip_text="Аккаунт удалён" if account.is_empty() else "Просмотреть текущий профиль без переключения аккаунта"
			own_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			own_button.pressed.connect(func(): open_owned_preview(ui,slot))
			return own_button
		return ui._profile_button("you" if bool(p["own"]) else id,title,30,145,"FACEIT")
	var badge_factory:=func(elo: int) -> TextureRect:
		return Badge.make(elo,true,31)
	var level_factory:=func(elo: int) -> int:
		return Badge.level(elo)
	var view_key: String="season_board_%d_%s"%[number,active_key.sha256_text().left(16)]
	var view_state: Dictionary=ui.get_meta(view_key,{})
	var save_view:=func(data: Dictionary): ui.set_meta(view_key,data)
	board.configure(display,{"embedded":true,"season_picker":picker,"number":number,"live":number==current,"days_left":Rules.season_days_left(c) if number==current else 0,"days_total":Rules.SEASON_DAYS,"eligible":rows.size() if number==current else int(archive.get("eligible",rows.size())),"personal":personal,"status":status,"viewport_height":ui.get_viewport_rect().size.y,"profile_factory":profile_factory,"badge_factory":badge_factory,"level_factory":level_factory,"avatar_factory":avatar_factory,"view_state":view_state,"save_view":save_view})
	_result(ui, own_page, personal, number, number == current)
	_archive(ui, archive_page, Rules.sync_season(c)["archive"])
	ui._finish_sections("TOP")
	Design.tabs(tabs)
	for tab in tabs.get_children():
		if tab is Button: tab.pressed.connect(func(): Design.tabs(tabs))

static func _result(ui, parent: Control, personal: Dictionary, number: int, live: bool) -> void:
	var mine := Design.column(Design.frame(parent, Design.PANEL, 18, 14), 12)
	Design.text(mine, "МОЙ РЕЗУЛЬТАТ   /   СЕЗОН %d   ·   %s" % [number, "ТЕКУЩИЙ" if live else "ИТОГИ"], 13, Design.ORANGE, true)
	var identity := Design.row(mine, 12)
	if not personal.is_empty():
		identity.add_child(Badge.make(int(personal["elo"]), ui.ui_language=="ru", 48, int(personal["rank"])))
	var nick := Design.text(identity, Accounts.nickname(ui.career), 25, Design.INK, true)
	nick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nick.clip_text = true
	nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.mouse_filter = Control.MOUSE_FILTER_PASS
	nick.tooltip_text = nick.text
	if personal.is_empty():
		Design.text(mine, "Нет позиции в этом сезоне", 18, Design.INK, true)
		var hint := "Для участия в рейтинге нужно сыграть не меньше 10 матчей за сезон." if live else "Условия не выполнены или в архиве нет данных за этот сезон."
		Design.text(mine, hint, 14, Design.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		Design.text(identity, "#%d" % int(personal["rank"]), 25, Design.ORANGE, true)
		Design.rule(mine)
		var primary := Design.row(mine, 16)
		Design.metric(primary, "Рейтинг", "%d ELO" % int(personal["elo"]), Design.ORANGE)
		var gain := int(personal["gain"])
		Design.metric(primary, "За сезон", "%+d ELO" % gain, Design.GREEN if gain >= 0 else Design.RED)
		Design.metric(primary, "Матчи", str(int(personal["played"])))
		Design.rule(mine)
		var stats := Design.row(mine, 16)
		var sample := int(personal.get("sample", 0))
		var metrics: Array = [
			["W/L", "%d/%d" % [int(personal["wins"]), int(personal["losses"])] if personal.has("wins") else "—"],
			["ADR", "%.1f" % float(personal["adr"]) if personal.get("adr") != null else "—"],
			["AVG KILLS", "%.1f" % float(personal["avg_kills"]) if personal.get("avg_kills") != null else "—"],
			["KDR", "%.2f" % float(personal["kdr"]) if personal.get("kdr") != null else "—"]]
		for metric in metrics:
			var metric_text := str(metric[1])
			var coverage := int(personal.get("adr_sample", sample)) if str(metric[0])=="ADR" else int(personal["played"]) if str(metric[0])=="W/L" and bool(personal.get("wl_full", false)) else sample
			if metric_text != "—" and coverage < int(personal["played"]): metric_text += "*"
			Design.metric(stats, str(metric[0]), metric_text)
		var coverage_text := "Подробная статистика: %d из %d матчей.  * Неполные данные.  Прочерк: нет данных." % [sample, int(personal["played"])]
		Design.text(mine, coverage_text, 13, Design.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	profile(ui, mine, "you")

static func _archive(ui, parent: Control, history: Array) -> void:
	var archive := Design.column(Design.frame(parent, Design.PANEL, 16, 14), 10)
	Design.text(archive, "Личный архив сезонов", 22, Design.INK, true)
	if history.is_empty():
		Design.text(archive, "Здесь появятся итоги первого завершённого сезона.", 15, Design.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	# Account history ranks the ELO change. It is not the final-ELO leaderboard.
	var guide := Design.text(archive, "В личном архиве место зависит от прироста ELO. В топ-200 учитывается итоговый ELO.", 14, Design.MUTED)
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for index in range(history.size()-1, -1, -1):
		var entry: Dictionary = history[index]
		Design.rule(archive)
		var item := Design.flow(archive, 24)
		var result := Design.row(item, 12)
		var rank := int(entry.get("rank", 0))
		var delta := int(entry.get("delta", 0))
		Design.text(result, "Сезон %d" % int(entry["number"]) if entry.has("number") else "Сезон", 17, Design.INK, true).custom_minimum_size.x = 112
		Design.text(result, "#%d" % rank if rank > 0 else "—", 16, tint(rank), true).custom_minimum_size.x = 76
		Design.text(result, "%+d ELO" % delta if entry.has("delta") else "—", 15, Design.MUTED if not entry.has("delta") else Design.GREEN if delta >= 0 else Design.RED, true).custom_minimum_size.x = 108
		Design.text(result, "Матчи: %d" % int(entry["matches"]) if entry.has("matches") else "Матчи: —", 14, Design.MUTED)
		var reward := Design.column(item, 2)
		var prize := str(entry.get("reward", ""))
		if not prize.is_empty():
			Design.text(reward, str(REWARDS.get(prize, ui._t(prize))), 15, Design.MUTED if prize == "NO REWARD" else Design.GOLD, true).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if entry.has("reset_elo") and entry.has("elo"):
			Design.text(reward, "Сброс: %d → %d ELO" % [int(entry["elo"]), int(entry["reset_elo"])], 13, Design.MUTED)
		elif entry.has("elo"):
			Design.text(reward, "Итог: %d ELO" % int(entry["elo"]), 13, Design.MUTED)

# A preview is deliberately read-only and account-specific. Do not impersonate
# another slot via _open_profile("you") or switch the active account.
static func open_owned_preview(ui,slot: String) -> void:
	if is_instance_valid(ui.get_node_or_null("QuickPlayerProfile")): return
	var c: Dictionary=ui.career
	var account: Dictionary=Accounts.state(c)["own"].get(slot,{})
	if account.is_empty(): return
	var data: Dictionary=c if slot==Accounts.active_id(c) else account.get("data",{})
	var person: Dictionary={"name":str(account.get("name",slot)),"elo":int(data.get("elo",Accounts.START_ELO)),"matches":int(data.get("matches",0)),"history":data.get("faceit_history",[])}
	QuickProfile.open(ui,"you:"+slot,person,RecentStats.stats(person),Art.account_avatar(c,"you",slot),"Ваш аккаунт · текущие данные · без переключения",false)

static func profile(ui, parent: Control, id: String) -> void:
	var h := Awards.honors(ui.career, id)
	if h.is_empty():
		return
	_line(ui, parent, "FACEIT · %d %s · %d TOP 20 · %d TOP 10 · %s #%d" % [h["champion"], ui._t("SEASON WINS"), h["top20"], h["top10"], ui._t("BEST RANK"), h["best_rank"]], ui.ACCENT)
