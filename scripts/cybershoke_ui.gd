extends "res://scripts/cybershoke_ui/kit.gd"

const Analytics = preload("res://scripts/cybershoke_ui/analytics.gd")
const Arena = preload("res://scripts/cybershoke_ui/arena.gd")
const Coaching = preload("res://scripts/cybershoke_ui/coaching.gd")
const Personal = preload("res://scripts/cybershoke_ui/personal.gd")
const Profile = preload("res://scripts/cybershoke_ui/profile.gd")
const Records = preload("res://scripts/cybershoke_ui/records.gd")
const Season = preload("res://scripts/cybershoke_ui/season.gd")
const Servers = preload("res://scripts/cybershoke_ui/servers.gd")

const SeasonStatus = Season.SeasonStatus

static func build(ui,sync_roster: bool = true) -> void:
	var c: Dictionary = ui.career
	var s := DM.state(c)
	# The calendar owns roster mutations while it settles a world step.
	# The ordinary post-step refresh reads the committed rows in place.
	if sync_roster and not c.has(Calendar.Checkpoint.CALENDAR_KEY):
		DM.sync(c,DM.stamp(c),ui.party_ids)
	var root: VBoxContainer = ui.page_container
	root.set_meta(&"dm_server_controls", {})
	root.theme = platform_theme()
	# One wrapping platform header, like the reference. All existing routes remain.
	var top := HFlowContainer.new()
	top.name="DMPlatformHeader"
	top.add_theme_constant_override("h_separation",6)
	top.add_theme_constant_override("v_separation",3)
	root.add_child(top)
	var brand := row(top,0)
	brand.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var mark := Studio.new()
	mark.custom_minimum_size=Vector2(38,34)
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	brand.add_child(mark)
	Studio.copy(brand,"CYBER",20,WHITE,true)
	Studio.copy(brand,"SHOKE",20,GREEN,true)
	brand.custom_minimum_size.x=178
	var items := [
		["SERVERS","Серверы"],
		["RECORDS","Рекорды"],["SEASON","Рейтинг"],["PROFILES","Профили DM"],
		["PERSONAL","Моя статистика"],["ANALYTICS","Аналитика"],["COACH","COACH"],
		["SUBSCRIPTIONS","Подписки"],
	]
	for info in items:
		var b := _nav_button(ui,top,info)
		b.disabled=ui.activity_busy or ui.match_busy
		if b.disabled: b.tooltip_text="Сначала заверши текущее действие."
	var spacer := Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var development := action(top,"Навыки и форма ↗",Callable(ui,"_open_career_page").bind("TRAINING"),"DMDevelopment")
	development.size_flags_horizontal=Control.SIZE_FILL
	development.custom_minimum_size=Vector2(166,38)
	development.add_theme_font_size_override("font_size",15)
	development.disabled=ui.activity_busy or ui.match_busy
	if development.disabled: development.tooltip_text="Сначала заверши текущее действие."
	var current_plan:=DM.status(c)
	var plan := server_strong("",15,membership_color(current_plan))
	plan.name = "DMPlan"
	plan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plan.custom_minimum_size.x = 234
	plan.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	plan.add_theme_stylebox_override("normal",style(membership_fill(current_plan),membership_color(current_plan),5))
	top.add_child(plan)
	studio_rule(root)
	if ui.dm_tab=="PROFILES":
		Profile._build_platform_profile(ui,root,s)
	elif ui.dm_tab=="SEASON":
		Season._build_season(ui,root,s)
	elif ui.dm_tab=="COACH":
		Coaching._build_coach(ui,root,s)
	elif ui.dm_tab=="RECORDS":
		Records._build_records(ui,root)
	elif ui.dm_tab=="PERSONAL":
		Personal._build_personal(ui,root,s)
	elif ui.dm_tab=="ANALYTICS":
		Analytics._build_duel_analytics(ui,root)
	elif ui.dm_tab=="SUBSCRIPTIONS":
		Records._build_subscriptions(ui,root)
	else:
		Servers._build_servers(ui,root,s)
	Arena.refresh(ui)

static func _nav_button(ui,parent: Control,info: Array) -> Button:
	var selected: bool=ui.dm_tab==info[0]
	var b := action(parent,str(info[1]),Callable(ui,"_dm_tab").bind(str(info[0])),"DMTab_"+str(info[0]))
	b.size_flags_horizontal=Control.SIZE_FILL
	b.custom_minimum_size.y=38
	b.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)
	b.add_theme_font_override("font",UISizes.strong_font(UISizes.make_theme().default_font))
	var key: String={"SERVERS":"AIM","RECORDS":"LADDER","PERSONAL":"STATS","ANALYTICS":"STATS","PROFILES":"ROSTER","SEASON":"LADDER","COACH":"TRAINING","SUBSCRIPTIONS":"CAREER"}.get(str(info[0]),"AIM")
	b.icon=Art.nav_icon(key)
	b.add_theme_constant_override("icon_max_width",18)
	b.add_theme_constant_override("h_separation",6)
	var font := b.get_theme_font("font")
	b.custom_minimum_size.x=ceili(font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x+43)
	var skin := style(Color("#12332f") if selected else BG,GREEN,6)
	skin.set_border_width_all(0)
	skin.border_width_bottom=2 if selected else 0
	skin.set_corner_radius_all(4)
	b.add_theme_stylebox_override("normal",skin)
	b.add_theme_stylebox_override("hover",style(ALT,GREEN,6))
	b.add_theme_color_override("font_color",GREEN if selected else MUTED)
	b.add_theme_color_override("icon_normal_color",GREEN if selected else MUTED)
	return b

static func preview_server(ui, index: int) -> void:
	Servers.preview_server(ui, index)

static func _build_servers(ui,root: Control,s: Dictionary) -> void:
	Servers._build_servers(ui, root, s)

static func _build_records(ui,root: Control) -> void:
	Records._build_records(ui, root)

static func refresh_records(ui) -> bool:
	return Records.refresh_records(ui)

static func box_record_note(ui,summary: Label) -> void:
	Records.box_record_note(ui, summary)

static func _build_subscriptions(ui,root: Control) -> void:
	Records._build_subscriptions(ui, root)

static func sync_arena(ui, update_training: bool=true, ending_visit: bool=false) -> void:
	Arena.sync_arena(ui, update_training, ending_visit)

static func refresh(ui) -> void:
	Arena.refresh(ui)

static func _build_duel_analytics(ui,root: Control) -> void:
	Analytics._build_duel_analytics(ui, root)

static func _build_personal(ui,root: Control,s: Dictionary) -> void:
	Personal._build_personal(ui, root, s)

static func profile_weapon_share(minutes: int,total_minutes: int) -> float:
	return Profile.profile_weapon_share(minutes, total_minutes)

static func weapon_share_color(weapon: String) -> Color:
	return Profile.weapon_share_color(weapon)

static func _build_platform_profile(ui,root: Control,s: Dictionary) -> void:
	Profile._build_platform_profile(ui, root, s)

static func _build_season(ui,root: Control,s: Dictionary) -> void:
	Season._build_season(ui, root, s)

static func _build_coach(ui,root: Control,s: Dictionary) -> void:
	Coaching._build_coach(ui, root, s)
