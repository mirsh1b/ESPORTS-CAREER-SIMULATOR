extends RefCounted

const ArtLoader=preload("res://scripts/career_ui/site_art_warmup.gd")
const ViewportFit = preload("res://scripts/ui_viewport_fit.gd")
const Identity = preload("res://scripts/dm_visual_identity.gd")
const LoadoutArt = preload("res://scripts/dm_loadout_art.gd")
const ProfileHover = preload("res://scripts/profile_hover.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const World = preload("res://scripts/faceit_world.gd")
const UISizes = preload("res://scripts/interface_ui.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const DM = preload("res://scripts/cybershoke.gd")
const Views = preload("res://scripts/career_ui/views.gd")
const DMScores = preload("res://scripts/dm_view/scoreboard.gd")

enum ScorePatch { FULL, SORT, DONE }

const DuelStats = preload("res://scripts/dm_duel_stats.gd")
const ProgressUI = preload("res://scripts/dm_progress_ui.gd")
const SessionClock = preload("res://scripts/dm_session_clock.gd")
const SessionReport = preload("res://scripts/dm_session_report.gd")
const SessionReportUI = preload("res://scripts/dm_session_report_ui.gd")
const Period = preload("res://scripts/dm_period_view.gd")
const RhythmView = preload("res://scripts/dm_rhythm_view.gd")
const RecordView = preload("res://scripts/dm_record_view.gd")
const Compare = preload("res://scripts/dm_comparison.gd")
const RivalView = preload("res://scripts/dm_rival_view.gd")
const ProfileView = preload("res://scripts/dm_profile_view.gd")
const ContactView = preload("res://scripts/dm_contact_view.gd")
const StandingView = preload("res://scripts/dm_standing_view.gd")
const CareerDM = preload("res://scripts/dm_career.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Dates = preload("res://scripts/career_dates.gd")
const CareerChart = preload("res://scripts/dm_progress_chart.gd")
const SharedSkin = preload("res://scripts/interface_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Contracts = preload("res://scripts/career_contract_data.gd")
const Studio = preload("res://scripts/dm_studio.gd")
const BG := Studio.BG
const PANEL := Studio.SURFACE
const ALT := Studio.TILE
const EDGE := Studio.EDGE
const ICE := Studio.ICE
const WHITE := Studio.INK
const MUTED := Studio.MUTE
const GREEN := Studio.MINT

static var cached_theme: Theme

static func localize(_ui, ru: String, _en: String) -> String:
	return ru

static func style(fill: Color, edge: Color = EDGE, pad: int = 8) -> StyleBoxFlat:
	return Studio.slab(fill,edge,pad)

static func platform_theme() -> Theme:
	if cached_theme!=null:
		return cached_theme
	var t := Theme.new()
	t.default_font_size = UISizes.FONT_BODY
	t.default_font = UISizes.make_theme().default_font
	SharedSkin.apply_control_skin(t,BG,ALT,EDGE,GREEN,WHITE,MUTED)
	for kind in ["Button","OptionButton"]:
		t.set_stylebox("normal",kind,style(ALT))
		t.set_stylebox("hover",kind,style(Color("#20453f"),ICE))
		t.set_stylebox("pressed",kind,style(Color("#20453f"),ICE))
		t.set_stylebox("disabled",kind,style(PANEL))
		t.set_color("font_color",kind,WHITE)
		t.set_color("font_disabled_color",kind,MUTED)
	t.set_color("font_color","Label",WHITE)
	t.set_stylebox("panel","PanelContainer",style(PANEL))
	t.set_stylebox("panel","Tree",style(BG,EDGE,3))
	t.set_constant("v_separation","Tree",2)
	t.set_stylebox("background","ProgressBar",style(ALT,ALT,0))
	t.set_stylebox("fill","ProgressBar",style(GREEN,GREEN,0))
	cached_theme = t
	return t

static func label(value: String, size: int = 14, color: Color = WHITE, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",maxi(size,14))
	l.add_theme_color_override("font_color",color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.tooltip_text=value
	return l

static func server_strong(value: String, size: int, tint: Color=WHITE, wrap: bool=false) -> Label:
	var l := label(value,size,tint,wrap)
	l.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	return l

# Cached existing vector icons, no per-frame drawing or extra asset loads.
static func server_icon(parent: Control,key: String,tint: Color,dimension: int=20) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture=Art.nav_icon(key)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(dimension,dimension)
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	icon.modulate=tint
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

static func server_button_skin(b: Button,primary: bool) -> void:
	b.begin_bulk_theme_override()
	var fill := Color("#13dfc1") if primary else ALT
	var edge := Color("#39ffe2") if primary else EDGE
	var normal := style(fill,edge,7)
	normal.set_corner_radius_all(9)
	normal.shadow_color=Color(0.06,0.93,0.79,0.24) if primary else Color.TRANSPARENT
	normal.shadow_size=5 if primary else 0
	var hover := style(Color("#60ffe7") if primary else Color("#2a3a50"),edge.lightened(0.12),7)
	hover.set_corner_radius_all(9)
	var pressed := style(Color("#0ab89e") if primary else Color("#25354c"),edge,7)
	pressed.set_corner_radius_all(9)
	b.add_theme_stylebox_override("normal",normal)
	b.add_theme_stylebox_override("hover",hover)
	b.add_theme_stylebox_override("pressed",pressed)
	b.add_theme_stylebox_override("hover_pressed",pressed)
	b.add_theme_stylebox_override("disabled",style(BG,Color("#2b384d"),7))
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,Color("#06211f") if primary else WHITE)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	b.add_theme_font_size_override("font_size",19 if primary else 15)
	b.custom_minimum_size.y=44 if primary else 38
	b.icon=Art.nav_icon("AIM" if primary else "ROSTER")
	b.add_theme_constant_override("icon_max_width",20)
	for state in ["icon_normal_color","icon_hover_color","icon_pressed_color","icon_focus_color"]:
		b.add_theme_color_override(state,Color("#06211f") if primary else Color("#c4d2e7"))
	b.end_bulk_theme_override()

static func stack(parent: Control, gap: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation",gap)
	parent.add_child(v)
	return v

static func row(parent: Control, gap: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	parent.add_child(h)
	return h

static func panel(parent: Control, title: String = "", edge: Color = EDGE) -> VBoxContainer:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card := style(PANEL,edge.lerp(ICE,0.22) if not title.is_empty() else edge,10)
	if not title.is_empty(): card.border_width_left=3
	box.add_theme_stylebox_override("panel",card)
	parent.add_child(box)
	var v := stack(box)
	if not title.is_empty():
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation",7)
		v.add_child(header)
		var marker := ColorRect.new()
		marker.color=edge.lerp(ICE,0.6)
		marker.custom_minimum_size=Vector2(7,7)
		marker.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
		header.add_child(marker)
		var heading := server_strong(title,18,WHITE,true)
		heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		header.add_child(heading)
		v.add_child(HSeparator.new())
	return v

static func action(parent: Control, title: String, callback: Callable, key: String = "", primary: bool = false) -> Button:
	var b := Button.new()
	b.name = key if not key.is_empty() else "Action"
	b.text = title
	b.custom_minimum_size.y = UISizes.BUTTON_HEIGHT
	b.clip_text = true
	b.tooltip_text = title
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if primary: Studio.primary(b)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

static func style_name(ui, style_id: String) -> String:
	return str({"BALANCED":"Смешанный","TAP":"Тапы / HS","SPRAY":"Контроль спрея","FLICK":"Флики / реакция","MOVEMENT":"Стрейф / стоп"}.get(style_id,style_id))

static func skill_name(ui, key: String) -> String:
	return str({"aim":"Аим","reaction":"Реакция","spray":"Спрей","movement":"Движение","crosshair":"Прицел"}.get(key,key))

static func _why(ui, reason: String) -> String:
	return str({"AIM_CUP":"Забронирован кубок AIM. Заявку можно снять в AIM HUB до старта.","ENERGY":"Нет энергии. Нужен отдых.","FATIGUE":"Слишком высокая усталость.","CLUB":"Скоро матч клуба.","AMATEUR_CUP":"Скоро матч любительского кубка.","INJURED":"Травма. Нужен отдых."}.get(reason,""))

static func membership_color(plan: String) -> Color:
	match plan:
		"PREMIUM": return Color("#bda2ff")
		"ELITE": return Color("#ffcf83")
		"PRO": return Color("#72e4cf")
	return Color("#a4a8ba")

static func membership_fill(plan: String) -> Color:
	match plan:
		"PREMIUM": return Color("#312344")
		"ELITE": return Color("#3d2c19")
		"PRO": return Color("#123b37")
	return Color("#282a34")

static func membership_badge(parent: Control,plan: String) -> Label:
	var badge := server_strong("CYBERSHOKE  "+plan,16,membership_color(plan))
	badge.name="DMBadge_"+plan
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_stylebox_override("normal",style(membership_fill(plan),membership_color(plan),5))
	parent.add_child(badge)
	return badge

static func career_status_color(value: String) -> Color:
	if value=="T1 PRO": return Color("#e8b968")
	if value=="T2 PRO": return Color("#8bc8e8")
	if value=="T3 PRO": return Color("#b6a2e8")
	if value=="ACADEMY": return Color("#86cba4")
	return Color("#9aaabd")

static func career_status_fill(value: String) -> Color:
	var ink:=career_status_color(value)
	return Color(ink.r*0.19,ink.g*0.19,ink.b*0.19,1.0)

static func career_status_badge(parent: Control,value: String) -> Label:
	var ink:=career_status_color(value)
	var mark:="◆  " if value.ends_with("PRO") else ("✦  " if value=="ACADEMY" else "○  ")
	var badge:=label(mark+value,16,ink)
	badge.name="DMCareerStatus_"+value.replace(" ","_")
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var skin:=style(career_status_fill(value),ink,6)
	skin.border_width_bottom=2
	badge.add_theme_stylebox_override("normal",skin)
	parent.add_child(badge)
	return badge

static func display_status_color(value: String) -> Color:
	var career:=value.split(" · ")[0]
	return career_status_color(career) if career in ["T1 PRO","T2 PRO","T3 PRO","ACADEMY","FREE AGENT"] else membership_color(career)

static func display_status_fill(value: String) -> Color:
	var career:=value.split(" · ")[0]
	return career_status_fill(career) if career in ["T1 PRO","T2 PRO","T3 PRO","ACADEMY","FREE AGENT"] else membership_fill(career)

static func _map_picker_allowed(ui) -> bool:
	return bool(ui._dm_can_browse_servers()) if ui.has_method("_dm_can_browse_servers") else (not ui.activity_busy and not ui.match_busy)

static func _server_tile_style(frame: PanelContainer, button: Button, selected: bool, connected: bool, home_name: String, home: bool) -> void:
	var tile_skin := style(Color("#1b353b") if selected else PANEL,Color("#21e6d3") if selected else EDGE,7)
	tile_skin.set_corner_radius_all(9)
	tile_skin.border_width_left=2 if selected else 1
	frame.add_theme_stylebox_override("panel",tile_skin)
	var tile_button := style(Color("#12372d") if selected else ALT,Color("#21f47b") if selected else EDGE,3)
	tile_button.set_corner_radius_all(5)
	button.add_theme_stylebox_override("normal",tile_button)
	button.add_theme_stylebox_override("disabled",tile_button)
	button.add_theme_color_override("font_disabled_color",Color("#b2ffd0") if selected else MUTED)
	if not connected:
		button.text = "✓ Выбран" if selected else "Открыть ›"
		button.tooltip_text = ""
	elif home:
		button.text = "✓ Мой сервер" if selected else "Мой сервер ›"
		button.tooltip_text = "Состав твоей текущей игры на "+home_name+"."
	else:
		button.text = "✓ Просмотр" if selected else "Смотреть ›"
		button.tooltip_text = "Состав и счёт этой карты. Ты остаёшься на "+home_name+"." if not home_name.is_empty() else "Смотреть состав и счёт, оставаясь на текущем сервере."

static func _sync_map_picker(ui, root: Control, restyle := false) -> void:
	var allowed := _map_picker_allowed(ui)
	var key := Vector2i(int(ui.dm_server),1 if allowed else 0)
	if not restyle and root.get_meta(&"dm_picker_availability",Vector2i(-1,-1))==key: return
	root.set_meta(&"dm_picker_availability",key)
	var home := -1
	var home_name := ""
	if restyle:
		var active: Dictionary = ui.career.get("cybershoke",{}).get("session",{})
		home = int(active.get("server",-1))
		if home>=0 and home<DM.MAPS.size(): home_name = str(DM.Maps.TITLES[home])
	for index in DM.MAPS.size():
		var button := _server_control(root,"DMServer%d"%index) as Button
		if not is_instance_valid(button): continue
		var selected := index==int(ui.dm_server)
		button.disabled = not allowed or selected
		if restyle:
			var frame := _server_control(root,"DMServerCard%d"%index) as PanelContainer
			if is_instance_valid(frame): _server_tile_style(frame,button,selected,true,home_name,index==home)
			var art := _server_control(root,"DMMapPlate_"+str(DM.MAPS[index]).to_upper()) as TextureRect
			if is_instance_valid(art): art.modulate = Color.WHITE if selected else Color(0.82,0.87,0.93)

static func _map_status(ui,active: Dictionary,connected: bool) -> String:
	if not connected: return "● ОЖИДАНИЕ СЛОТА" if ui.dm_waiting else "Без ограничений ELO · FFA"
	var home := int(active.get("server",-1))
	if home>=0 and home<DM.MAPS.size() and home!=int(ui.dm_server):
		return "● В ИГРЕ · "+str(DM.Maps.TITLES[home])
	return "● В ИГРЕ"

static func _table(parent: Control,headers: Array,key: String,height: int) -> Tree:
	var tree := Tree.new()
	tree.name = key
	tree.columns = headers.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	tree.custom_minimum_size.y = height
	tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(headers.size()):
		tree.set_column_title(i,str(headers[i]))
		tree.set_column_title_alignment(i,HORIZONTAL_ALIGNMENT_LEFT if i==0 else HORIZONTAL_ALIGNMENT_CENTER)
	parent.add_child(tree)
	return tree

# No kills means no observed headshot percentage; do not imply zero accuracy.
static func _live_hs(stat: Dictionary) -> String:
	return DMScores.hs_percent(int(stat.get("k",-1)),int(stat.get("hs",-1)))

static func _cell(item: TreeItem,col: int,value: String,tint: Color = WHITE) -> void:
	item.set_text(col,value)
	item.set_custom_color(col,tint)
	if col>0:
		item.set_text_alignment(col,HORIZONTAL_ALIGNMENT_CENTER)
	item.set_selectable(col,false)

static func _record_picker(parent: Control,values: Array,key: String,selected: int) -> OptionButton:
	var picker := OptionButton.new()
	picker.name = key
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text = true
	for value in values:
		picker.add_item(str(value))
	picker.select(clampi(selected,0,values.size()-1))
	parent.add_child(picker)
	return picker

const DM_LEGEND_RULES := "DM LEGEND: топ-3 за всё время в Арене и топ-3 в Классике. В каждом зачёте нужны 20 разных игроков, от 1 фрага в рекорде и 5 отрезков по 15 минут при 6+ участниках у каждого претендента."
const DM_PACE_HINT := "Арена: сервер с твоим участием, в том числе в режиме таблицы. Классика: прежние сессии и фоновые серверы. Форматы не смешиваются."

static func _numbers(row: Dictionary) -> Array:
	var k := int(row.get("k",0))
	var d := int(row.get("d",0))
	return [str(k),str(d),DMScores.ratio(k,d),_live_hs(row)]

static func _session_numbers(stat: Label,values: Array[Label],summary: Dictionary,connected: bool) -> void:
	var metrics := _numbers(summary)
	var title := "Новая сессия"
	if connected:
		title = "Текущая сессия  ·  "+DMScores.session_time(summary,int(summary.get("target_minutes",0)))
	elif not summary.is_empty():
		title = "Последняя сессия  ·  "+DMScores.session_time(summary,0,true)
		if not summary.has_all(["k","d"]): metrics[2]="—"
	if stat.text!=title: stat.text=title
	var hint := ""
	if connected and summary.has("live_ticks"):
		hint = "На арене показаны все дуэли. В статистику и рейтинг они идут в темпе фоновых серверов."
	elif summary.has("arena_score"):
		hint = "Зачётный счёт. Полный счёт арены указан в отчёте."
	if stat.tooltip_text!=hint:
		stat.mouse_filter = Control.MOUSE_FILTER_PASS
		stat.tooltip_text = hint
	for i in values.size():
		var field := values[i]
		if not is_instance_valid(field): continue
		var text: String = "—" if summary.is_empty() else metrics[i]
		if field.text!=text: field.text=text
		if i==2:
			var ink := MUTED if text=="—" else (GREEN if int(summary.get("k",0))>=maxi(1,int(summary.get("d",0))) else Color("#ff8b9b"))
			if field.get_theme_color("font_color")!=ink: field.add_theme_color_override("font_color",ink)
		if i==3: field.tooltip_text="HS за всю сессию, включая смену оружия"

# The server view rebuilds as a unit. Cache only weak handles to this page's
# controls, never model state. A replaced child or detached tree is re-resolved.
static func _server_control(root: Control, key: String) -> Node:
	if not root.has_meta(&"dm_server_controls"):
		root.set_meta(&"dm_server_controls", {})
	var refs: Dictionary = root.get_meta(&"dm_server_controls")
	var ref := refs.get(key) as WeakRef
	if ref != null:
		var cached := ref.get_ref() as Node
		if cached != null and not cached.is_queued_for_deletion() and str(cached.name) == key and root.is_ancestor_of(cached):
			return cached
	var found := root.find_child(key, true, false)
	if found != null:
		refs[key] = weakref(found)
	return found

static func _stable_ink(label: Label, ink: Color) -> void:
	if not label.has_theme_color_override("font_color") or label.get_theme_color("font_color") != ink:
		label.add_theme_color_override("font_color",ink)

static func _habit_name(ui,key: String) -> String:
	var ru: String = {"REGULAR":"Обычная тренировка","HARDWORKER":"Хардворкер","SNIPER":"Снайпер","PERFECTIONIST":"Перфекционист","TILT":"Эмоциональный","RECORD_HUNTER":"Охотник за рекордами","PRO_WARMUP":"Короткая разминка PRO"}.get(key,key)
	var en: String = {"REGULAR":"Regular","HARDWORKER":"Hardworker","SNIPER":"Sniper","PERFECTIONIST":"Perfectionist","TILT":"Emotional","RECORD_HUNTER":"Record hunter","PRO_WARMUP":"Pro warm-up"}.get(key,key)
	return localize(ui,ru,en)

static func _rhythm_text(ui,rhythm: Dictionary) -> String:
	var phase := str(rhythm.get("phase","IDLE"))
	var ru: String = {"COLD":"Холодный старт","WARMING":"Разогрев","PEAK":"Пик","FADING":"Спад концентрации","IDLE":"Нет соперников"}.get(phase,"—")
	var en: String = {"COLD":"Cold start","WARMING":"Warming up","PEAK":"Peak","FADING":"Focus fading","IDLE":"No opponents"}.get(phase,"—")
	return localize(ui,ru,en)+" · "+"Фокус %.0f%%"%float(rhythm.get("focus",0.0))+" · %+.1f"%float(rhythm.get("modifier",0.0))

static func _opening_status(ui,info: Label,p: Dictionary,active: Dictionary) -> void:
	var target := int(active.get("target_minutes",ui.get_meta("dm_target_minutes",0)))
	var total := int(active.get("minutes",0))
	var counted := int(active.get("opening_drill_minutes",0))
	var left := maxi(0,DM.OPENING_REQUIRED-counted)
	var limit := mini(target,DM.OPENING_MAX) if target>0 else DM.OPENING_MAX
	var hint := ""
	var ink := Studio.ICE
	if int(p.get("last_session_day",-1))==int(ui.career.get("day",1)):
		hint = "Сегодня уже есть зачёт. Следующий возможен завтра."
	elif total>DM.OPENING_MAX:
		hint = "Лимит превышен. Для зачёта нужен новый заход."
		ink = Studio.GOLD
	elif left==0:
		hint = "Можно выходить. Для зачёта не превышай %d полных минут за заход."%DM.OPENING_MAX
		ink = GREEN
	elif limit-total<left:
		hint = "До конца лимита не набрать ещё %d мин. Нужен новый заход."%left
		ink = Studio.GOLD
	elif ui.dm_weapon!="AK-47" or ui.dm_style!="TAP":
		hint = "Для зачёта выбери AK-47 и режим «%s»."%style_name(ui,"TAP")
		ink = Studio.GOLD
	elif target>DM.OPENING_MAX or target<=0:
		hint = "Выйди вручную, пока полных минут не больше %d."%DM.OPENING_MAX
		ink = Studio.GOLD
	elif not active.is_empty():
		hint = "Нужно ещё %d мин. по программе."%left
	else:
		hint = "Лимит: %d мин. Меняется до входа на сервер."%target
	if not active.is_empty():
		hint = "По программе: %d мин. (нужно %d) · Всего: %d мин.\n"%[counted,DM.OPENING_REQUIRED,total]+hint
	if info.text!=hint: info.text=hint
	_stable_ink(info,ink)

static func _legend_note(s: Dictionary,id: String) -> String:
	var titles := PackedStringArray()
	for arena in [true,false]:
		var book: Dictionary = s.get("arena_records",{}) if arena else s
		var title: Dictionary = book.get("legends",{}).get(id,{})
		if title.is_empty(): continue
		titles.append("%s · №%d · %d / %d за 15 мин" % ["Арена" if arena else "Классика",int(title["rank"]),int(title["k"]),int(title["d"])])
	return "\n".join(titles)

# Platform profiles and seasonal rankings share exact recorded combat totals.
# Career workspace: handcrafted, native Godot controls, not raster mockups.
const STUDIO_SURFACE := PANEL
const STUDIO_EDGE := EDGE
const STUDIO_INK := WHITE
const STUDIO_MUTE := MUTED
const STUDIO_ICE := ICE
const STUDIO_MINT := GREEN

static func studio_panel(parent: Control, fill: Color = STUDIO_SURFACE, accent: Color = STUDIO_EDGE, pad: int = 13) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := style(fill,accent,pad)
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	return stack(frame,6)

static func studio_side(parent: Control, width: int = 335) -> VBoxContainer:
	var body := studio_panel(parent,ALT)
	var frame := body.get_parent() as PanelContainer
	frame.custom_minimum_size.x=width if parent is HBoxContainer else 0
	frame.size_flags_horizontal=Control.SIZE_FILL if parent is HBoxContainer else Control.SIZE_EXPAND_FILL
	return body

static func studio_layout(ui,parent: Control) -> BoxContainer:
	var layout: BoxContainer=HBoxContainer.new() if UISizes.workspace_size(ui).x>=1150 else VBoxContainer.new()
	layout.add_theme_constant_override("separation",9)
	parent.add_child(layout)
	return layout

static func studio_kicker(parent: Control, value: String, tint: Color = STUDIO_MINT) -> void:
	var heading := server_strong(value,14,tint,true)
	heading.add_theme_color_override("font_color",tint)
	parent.add_child(heading)

static func studio_field(field: LineEdit) -> LineEdit:
	field.custom_minimum_size.y=maxf(field.custom_minimum_size.y,40.0)
	field.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	field.add_theme_stylebox_override("focus",style(Color("#1b353b"),STUDIO_MINT,8))
	field.add_theme_stylebox_override("read_only",style(PANEL,STUDIO_EDGE,8))
	field.add_theme_color_override("font_color",STUDIO_INK)
	field.add_theme_color_override("font_placeholder_color",STUDIO_MUTE)
	return field

static func studio_picker(picker: OptionButton, min_width: int = 0) -> OptionButton:
	picker.custom_minimum_size.y=maxf(picker.custom_minimum_size.y,40.0)
	if min_width>0: picker.custom_minimum_size.x=min_width
	picker.clip_text=true
	picker.add_theme_font_size_override("font_size",14)
	picker.add_theme_stylebox_override("normal",style(BG,EDGE,8))
	picker.add_theme_stylebox_override("hover",style(Color("#1b353b"),STUDIO_ICE,8))
	picker.add_theme_stylebox_override("pressed",style(Color("#20453f"),STUDIO_MINT,8))
	picker.add_theme_color_override("font_color",STUDIO_INK)
	picker.add_theme_color_override("font_hover_color",WHITE)
	return picker

static func studio_rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color=STUDIO_EDGE
	line.custom_minimum_size.y=1
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func studio_button(parent: Control, value: String, cb: Callable, key: String, primary: bool = false) -> Button:
	var button := action(parent,value,cb,key)
	button.begin_bulk_theme_override()
	button.custom_minimum_size.y=40
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_stylebox_override("normal",style(ALT,EDGE,9))
	button.add_theme_stylebox_override("hover",style(Color("#1b353b"),STUDIO_ICE,9))
	button.add_theme_stylebox_override("pressed",style(ALT,STUDIO_MINT,9))
	button.add_theme_stylebox_override("disabled",style(ALT,EDGE,9))
	button.add_theme_color_override("font_color",STUDIO_INK)
	button.add_theme_color_override("font_hover_color",WHITE)
	button.add_theme_color_override("font_pressed_color",WHITE)
	button.add_theme_color_override("font_disabled_color",STUDIO_MUTE)
	button.end_bulk_theme_override()
	if primary: Studio.primary(button)
	return button

static func studio_portrait(parent: Control, c: Dictionary, id: String, dimension: int) -> TextureRect:
	var avatar := TextureRect.new()
	avatar.texture=Art.account_avatar(c,id)
	avatar.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar.custom_minimum_size=Vector2(dimension,dimension)
	parent.add_child(avatar)
	return avatar

static func studio_bar(parent: Control, fraction: float, tint: Color = STUDIO_MINT) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value=1.0
	bar.step=0.0
	bar.value=clampf(fraction,0.0,1.0)
	bar.show_percentage=false
	bar.custom_minimum_size.y=7
	bar.add_theme_stylebox_override("background",style(ALT,ALT,0))
	bar.add_theme_stylebox_override("fill",style(tint,tint,0))
	parent.add_child(bar)
	return bar

static func _studio_seal(parent: Control,tint: Color,height: int) -> void:
	var seal := Studio.new()
	seal.ink=tint
	seal.seal=true
	seal.custom_minimum_size=Vector2(height*1.6,height)
	seal.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	seal.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(seal)

static func studio_tree(tree: Tree) -> void:
	tree.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)
	tree.add_theme_font_size_override("title_button_font_size",UISizes.FONT_SECONDARY)
	tree.add_theme_constant_override("v_separation",4)
	tree.add_theme_constant_override("h_separation",8)
	tree.add_theme_stylebox_override("panel",style(BG,EDGE,6))
	tree.add_theme_stylebox_override("selected",style(Color("#20453f"),STUDIO_MINT,4))
	tree.add_theme_stylebox_override("selected_focus",style(Color("#20453f"),STUDIO_MINT,4))
	tree.add_theme_stylebox_override("cursor",style(Color("#1b353b"),STUDIO_ICE,4))
	tree.add_theme_stylebox_override("cursor_unfocused",style(Color("#1b2637"),STUDIO_EDGE,4))
	tree.add_theme_color_override("font_color",STUDIO_INK)
	tree.add_theme_color_override("font_selected_color",WHITE)
	tree.add_theme_color_override("title_button_color",STUDIO_MUTE)
	tree.add_theme_color_override("title_button_pressed_color",STUDIO_MINT)
	for key in ["title_button_normal","title_button_hover","title_button_pressed"]:
		var cap := style(ALT,EDGE,8)
		cap.set_border_width_all(0)
		cap.set_corner_radius_all(0)
		tree.add_theme_stylebox_override(key,cap)
	tree.add_theme_font_override("title_button_font",UISizes.strong_font(UISizes.make_theme().default_font))

static func _summary_values(parent: Control,ui,a: Array,session_total: Dictionary = {}) -> void:
	var metrics: Control
	if UISizes.workspace_size(ui).x<680.0:
		var grid := GridContainer.new()
		grid.columns=2
		grid.add_theme_constant_override("h_separation",6)
		grid.add_theme_constant_override("v_separation",6)
		parent.add_child(grid)
		metrics=grid
	else:
		metrics=row(parent,6)
	var k := int(a[1])
	var d := int(a[2])
	var ticks := int(a[0])*SessionClock.MINUTE
	var elapsed := "%d мин"%int(a[0]) if ticks>0 else "—"
	if not session_total.is_empty():
		ticks = int(session_total["exact_ticks"])
		elapsed = str(session_total["elapsed"])
	for entry in [["K/D",DMScores.ratio(k,d)],["HS%",DMScores.hs_percent(k,int(a[3]))],["K/min",SessionClock.per_minute(k,ticks)],["Время",elapsed]]:
		var amount := Studio.metric(metrics,str(entry[0]),str(entry[1]),GREEN if entry[0]=="K/D" else WHITE,25)
		amount.mouse_filter=Control.MOUSE_FILTER_STOP
		amount.tooltip_text="%s: %s"%[entry[0],entry[1]]
		if not session_total.is_empty() and session_total["partial_time"] and entry[0] in ["K/min","Время"]:
			amount.tooltip_text+="\n"+SessionClock.PARTIAL_HINT

const SeasonIdentity = preload("res://scripts/dm_season_identity.gd")
const SeasonReceipt = preload("res://scripts/dm_season_receipt.gd")

# Only redraw on an observable change: a new day, payment, licence or
# pro-rated price. The ordinary running clock can cross any of those.
static func coach_revision(c: Dictionary) -> Array:
	var wallet := Contracts.state(c)
	var now := DM.stamp(c)
	var expiry := CareerDM.expires_at(wallet)
	return [int(c.get("day",1)),CareerDM.tier(wallet,now),expiry,ceili(float(maxi(0,expiry-now))/1440.0),wallet.get("balance"),wallet.get("dm_coach_spent",0),CareerDM.quote(wallet,now,2),CareerDM.quote(wallet,now,3)]
