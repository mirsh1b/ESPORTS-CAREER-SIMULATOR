extends "res://scripts/cybershoke_ui/kit.gd"

const Arena = preload("res://scripts/cybershoke_ui/arena.gd")
const Personal = preload("res://scripts/cybershoke_ui/personal.gd")

static func _preview_header(ui, root: Control, active: Dictionary, selected: Dictionary) -> void:
	var home := int(active.get("server",-1))
	var browsing := int(ui.dm_server)!=home
	var selected_name := str(DM.MAPS[ui.dm_server])
	var title := _server_control(root,"DMRosterTitle") as Label
	if is_instance_valid(title): title.text = selected_name.to_upper()+"  /  LIVE"
	var chip := _server_control(root,"DMViewedClock") as Label
	if is_instance_valid(chip):
		chip.text = Arena._viewed_clock(int(selected.get("last",-1))) if browsing else "● В ИГРЕ"
		chip.custom_minimum_size.x = 152 if browsing else 98
		chip.tooltip_text = ("Срез счёта выбранной карты. Твоя сессия остаётся на "+str(DM.Maps.TITLES[home])+".") if browsing else ""
	var status := _server_control(root,"DMStatus") as Label
	if is_instance_valid(status): status.text = _map_status(ui,active,true)
	var leave := _server_control(root,"DMLeave") as Button
	if is_instance_valid(leave): leave.text = ("Покинуть "+str(DM.Maps.TITLES[home])) if browsing else "Покинуть сервер"
	var standby := _server_control(root,"DMRosterStandby") as PanelContainer
	if is_instance_valid(standby):
		var background := standby.get_node_or_null("Background") as TextureRect
		if is_instance_valid(background): background.texture = ArtLoader.map_texture(ui,selected_name)

static func preview_server(ui, index: int) -> void:
	if not ui.activity_busy or not _map_picker_allowed(ui) or ui.active_page!="CYBERSHOKE" or ui.dm_tab!="SERVERS": return
	var root: Control = ui.page_container
	if not is_instance_valid(root) or root.is_queued_for_deletion(): return
	var tree := _server_control(root,"DMScoreboard") as Tree
	if not is_instance_valid(tree) or tree.is_queued_for_deletion(): return
	var panel_root := tree.get_parent() as Control
	if not is_instance_valid(panel_root) or not panel_root.is_visible_in_tree(): return
	var state: Dictionary = ui.career.get("cybershoke",{})
	var active: Dictionary = state.get("session",{})
	var servers: Array = state.get("servers",[])
	var home := int(active.get("server",-1))
	if home<0 or home>=DM.MAPS.size() or home>=servers.size(): return
	if index<0 or index>=DM.MAPS.size() or index>=servers.size(): return
	if not servers[index] is Dictionary or not servers[index].get("rows") is Array: return
	# Keep the existing arena/ledger attached to active.server. Only the
	# toolbar and classic table use this separate browse selection.
	ui.dm_server = index
	_sync_map_picker(ui,root,true)
	_preview_header(ui,root,active,servers[index])
	Arena._render_roster(ui,tree,state)

static func _build_servers(ui,root: Control,s: Dictionary) -> void:
	var active: Dictionary = s["session"]
	var connected := not active.is_empty()
	var home := int(active.get("server",-1))
	var browsing := connected and home>=0 and home<DM.MAPS.size() and home!=int(ui.dm_server)
	var home_name := str(DM.Maps.TITLES[home]) if connected and home>=0 and home<DM.MAPS.size() else ""
	var can_select := _map_picker_allowed(ui)
	var available_width := UISizes.workspace_size(ui).x
	var server_row: BoxContainer=HBoxContainer.new() if available_width>=880.0 else VBoxContainer.new()
	server_row.add_theme_constant_override("separation",8)
	root.add_child(server_row)
	for i in range(DM.MAPS.size()):
		var selected: bool = ui.dm_server==i
		var card := studio_panel(server_row,ALT if selected else PANEL,GREEN if selected else EDGE,6)
		card.add_theme_constant_override("separation",3)
		var frame := card.get_parent() as PanelContainer
		frame.name = "DMServerCard%d"%i
		var tile := row(card,8)
		if available_width>=1220.0 or server_row is VBoxContainer:
			# Resolve the same 2D art first. Do not rasterize a second
			# fallback thumbnail that would be replaced before drawing.
			var thumbnail_key := str(DM.MAPS[i])
			var thumbnail := Identity.plate(tile,thumbnail_key,selected,ArtLoader.map_texture(ui,thumbnail_key))
			thumbnail.custom_minimum_size=Vector2(165 if available_width>1700.0 else 109,96)
		var body := stack(tile,3)
		var headline := row(body,4)
		var map_title := server_strong(DM.Maps.TITLES[i],22,WHITE)
		frame.set_meta("map_id",DM.Maps.IDS[i])
		map_title.tooltip_text = DM.Maps.IDS[i]
		map_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		map_title.custom_minimum_size.x=ceili(map_title.get_theme_font("font").get_string_size(map_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+4.0)
		headline.add_child(map_title)
		var count := server_strong("",16,GREEN)
		count.name = "DMCount%d"%i
		count.custom_minimum_size.x = 156
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		headline.add_child(count)
		var seats := row(body,2)
		seats.name = "DMSeats%d"%i
		seats.tooltip_text = "18 обычных + 2 резервных места"
		for slot in range(DM.CAPACITY):
			var cell := ColorRect.new()
			cell.custom_minimum_size = Vector2(0,5)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			seats.add_child(cell)
		var access := label("",14,MUTED,false)
		access.mouse_filter=Control.MOUSE_FILTER_STOP
		access.name = "DMAccess%d"%i
		var metrics := label("",14,MUTED,false)
		metrics.name = "DMMetrics%d"%i
		metrics.mouse_filter=Control.MOUSE_FILTER_STOP
		body.add_child(metrics)
		var footer := row(body,4)
		access.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		footer.add_child(access)
		var b := action(footer,"✓ Выбран" if selected else "Открыть ›",Callable(ui,"_dm_select").bind(i),"DMServer%d"%i,selected)
		b.size_flags_horizontal=Control.SIZE_FILL
		b.custom_minimum_size.x=110
		b.custom_minimum_size.y = 31
		b.add_theme_font_size_override("font_size",14)
		_server_tile_style(frame,b,selected,connected,home_name,i==home)
		b.disabled = not can_select or selected
	root.set_meta(&"dm_picker_availability",Vector2i(int(ui.dm_server),1 if can_select else 0))
	var columns: BoxContainer = HBoxContainer.new() if available_width>=1250.0 else VBoxContainer.new()
	columns.add_theme_constant_override("separation",10)
	columns.name = "DMMainColumns"
	root.add_child(columns)
	if not connected and columns is HBoxContainer:
		ViewportFit.attach(ui,columns)
	var roster := panel(columns)
	(roster.get_parent() as Control).size_flags_stretch_ratio = 1.73
	var roster_skin := style(PANEL,EDGE,10)
	roster_skin.set_corner_radius_all(12)
	(roster.get_parent() as PanelContainer).add_theme_stylebox_override("panel",roster_skin)
	roster.add_theme_constant_override("separation",3)
	var roster_header := row(roster,6)
	var roster_title := server_strong(str(DM.MAPS[ui.dm_server]).to_upper()+"  /  "+("LIVE" if connected else "СОСТАВ"),17,WHITE)
	roster_title.name = "DMRosterTitle"
	roster_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	roster_header.add_child(roster_title)
	if connected:
		var stamp := int(s["servers"][ui.dm_server].get("last",-1))
		var live_chip := label(Arena._viewed_clock(stamp) if browsing else "● В ИГРЕ",11,Color("#4deba6"))
		live_chip.add_theme_stylebox_override("normal",style(Color("#102f2d"),Color("#1c6b59"),3))
		live_chip.custom_minimum_size.x=152 if browsing else 98
		live_chip.name = "DMViewedClock"
		live_chip.mouse_filter = Control.MOUSE_FILTER_PASS
		if browsing:
			live_chip.tooltip_text = "Срез счёта выбранной карты. Твоя сессия остаётся на "+str(DM.Maps.TITLES[home])+"."
		roster_header.add_child(live_chip)
	var roster_spacer := Control.new()
	roster_spacer.custom_minimum_size.x=4
	roster_header.add_child(roster_spacer)
	var sorting := OptionButton.new()
	sorting.name = "DMRosterSort"
	sorting.add_item("Убийства / K")
	sorting.add_item("ELO ↓")
	sorting.add_item("ELO ↑")
	sorting.add_item("K/D ↓")
	sorting.add_item("K/D ↑")
	sorting.set_item_disabled(3,not connected)
	sorting.set_item_disabled(4,not connected)
	sorting.select(clampi(int(ui.get_meta("dm_roster_sort",1)),0,4))
	sorting.add_theme_font_size_override("font_size",15)
	for kind in ["normal","hover","pressed"]:
		sorting.add_theme_stylebox_override(kind,style(ALT,EDGE,3))
	roster_header.add_child(sorting)
	sorting.item_selected.connect(func(index: int):
		ui.set_meta("dm_roster_sort",index)
		Arena.refresh(ui))
	# Stable column IDs: rank, player, weapon, ELO, level, live metrics, membership.
	var tree := _table(roster,["#","Игрок","Оружие","ELO","Ур."]+(["K","D","K/D","HS%"] if connected else [])+["Статус"],"DMScoreboard",0)
	tree.add_theme_font_size_override("font_size",UISizes.TextReadability.CONTROL_TEXT)
	tree.add_theme_font_size_override("title_button_font_size",UISizes.FONT_SECONDARY)
	tree.add_theme_font_override("title_button_font",UISizes.strong_font(UISizes.make_theme().default_font))
	tree.add_theme_constant_override("v_separation",5)
	tree.add_theme_constant_override("h_separation",5)
	tree.add_theme_color_override("title_button_color",Color("#cfdef0"))
	var table_skin := style(PANEL,EDGE,2)
	table_skin.set_border_width_all(0)
	tree.add_theme_stylebox_override("panel",table_skin)
	var header_skin := style(Color("#202e36"),Color("#354848"),5)
	header_skin.set_border_width_all(0)
	header_skin.set_corner_radius_all(2)
	for kind in ["title_button_normal","title_button_hover","title_button_pressed"]:
		tree.add_theme_stylebox_override(kind,header_skin)
	tree.add_theme_constant_override("draw_guides",0)
	# Keep all 20 slots in sight at the standard viewport. In a short
	# workspace let the roster scroll internally rather than moving actions.
	var row_height := maxi(24,ceili(tree.get_theme_font("font").get_height(tree.get_theme_font_size("font_size"))))+2*tree.get_theme_constant("v_separation")
	var full_height := DM.CAPACITY*row_height+44
	tree.custom_minimum_size.y = minf(full_height,maxf(230,UISizes.workspace_size(ui).y-322))
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.set_column_title_alignment(1,HORIZONTAL_ALIGNMENT_LEFT)
	tree.set_column_title_alignment(2,HORIZONTAL_ALIGNMENT_LEFT)
	tree.select_mode=Tree.SELECT_ROW
	ProfileHover.attach_tree(tree,1,GREEN,true)
	tree.item_mouse_selected.connect(func(_position: Vector2, mouse_button: int):
		if mouse_button!=MOUSE_BUTTON_LEFT: return
		var selected := tree.get_selected()
		if selected!=null:
			ui.call_deferred("_dm_open_platform_profile",str(selected.get_metadata(0))))
	tree.item_activated.connect(func():
		var selected := tree.get_selected()
		if selected!=null: ui.call_deferred("_dm_open_platform_profile",str(selected.get_metadata(0))))
	tree.column_title_clicked.connect(func(column: int, mouse_button: int):
		if mouse_button!=MOUSE_BUTTON_LEFT: return
		if column==3:
			var mode := 2 if int(ui.get_meta("dm_roster_sort",1))==1 else 1
			ui.set_meta("dm_roster_sort",mode)
			sorting.select(mode)
			Arena.refresh(ui)
		elif connected and column==5:
			ui.set_meta("dm_roster_sort",0)
			sorting.select(0)
			Arena.refresh(ui)
		elif connected and column==7:
			var mode := 4 if int(ui.get_meta("dm_roster_sort",1))==3 else 3
			ui.set_meta("dm_roster_sort",mode)
			sorting.select(mode)
			Arena.refresh(ui))
	for i in tree.columns:
		tree.set_column_expand(i,i==1)
	# The readability pass may enlarge the font after the page is built.
	var fit_columns := _fit_roster_columns.bind(tree)
	tree.resized.connect(fit_columns)
	tree.theme_changed.connect(fit_columns)
	_fit_roster_columns(tree)
	var map_name := str(DM.MAPS[ui.dm_server])
	var standby := Studio.banner(roster,"DMRosterStandby",ArtLoader.map_texture(ui,map_name),"CYBERSHOKE    /    DM","На сервере пока никого","Состав обновится, когда подключатся игроки. Можно выбрать другую карту.")
	standby.custom_minimum_size.y=tree.custom_minimum_size.y
	standby.visible=false
	var info := label("",14,MUTED,true)
	info.name = "DMRosterInfo"
	roster.add_child(info)
	var control := panel(columns)
	(control.get_parent() as Control).size_flags_stretch_ratio = 1.0
	var training_skin := style(PANEL,Color("#354848"),10)
	training_skin.set_corner_radius_all(12)
	training_skin.border_width_top=2
	(control.get_parent() as PanelContainer).add_theme_stylebox_override("panel",training_skin)
	control.add_theme_constant_override("separation",9)
	var training_header := row(control,8)
	server_icon(training_header,"AIM",GREEN,23)
	var heading := server_strong("Настройка тренировки",21,WHITE,true)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	training_header.add_child(heading)
	control.add_child(HSeparator.new())
	var status := server_strong("",17,GREEN,true)
	status.name = "DMStatus"
	control.add_child(status)
	var loadout := stack(control,4)
	var showcase := PanelContainer.new()
	showcase.name="DMWeaponShowcase"
	showcase.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var showcase_skin := style(Color("#0a2530"),Color("#1cb7a9"),8)
	showcase_skin.set_corner_radius_all(8)
	showcase.add_theme_stylebox_override("panel",showcase_skin)
	loadout.add_child(showcase)
	var lighting := TextureRect.new()
	lighting.name="DMWeaponGlow"
	lighting.texture=LoadoutArt.glow(ui.dm_weapon)
	lighting.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	lighting.stretch_mode=TextureRect.STRETCH_SCALE
	lighting.mouse_filter=Control.MOUSE_FILTER_IGNORE
	showcase.add_child(lighting)
	var exhibit := row(showcase,6)
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x=172 if available_width>=1450.0 else 136
	identity.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	identity.add_theme_constant_override("separation",2)
	exhibit.add_child(identity)
	identity.add_child(label("СНАРЯЖЕНИЕ",13,MUTED))
	var category := label("",14,GREEN)
	category.name="DMWeaponCategory"
	identity.add_child(category)
	var display_name := server_strong(ui.dm_weapon,27,WHITE,true)
	display_name.name="DMWeaponName"
	identity.add_child(display_name)
	var preview := TextureRect.new()
	preview.name="DMWeaponPreview"
	preview.texture=LoadoutArt.texture(ui.dm_weapon)
	preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size=Vector2(0,118)
	preview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	exhibit.add_child(preview)
	var selectors := row(loadout,5)
	var weapon := OptionButton.new()
	weapon.clip_text = true
	weapon.name = "DMWeapon"
	weapon.custom_minimum_size.y=34
	weapon.add_theme_font_size_override("font_size",15)
	weapon.add_theme_constant_override("icon_max_width",38)
	weapon.get_popup().add_theme_constant_override("icon_max_width",56)
	weapon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in DM.WEAPONS:
		weapon.add_icon_item(LoadoutArt.icon(str(w)),str(w))
	weapon.select(DM.WEAPONS.find(ui.dm_weapon))
	weapon.item_selected.connect(Callable(ui,"_dm_weapon_changed"))
	selectors.add_child(weapon)
	var style_picker := OptionButton.new()
	style_picker.clip_text = true
	style_picker.name = "DMStyle"
	style_picker.custom_minimum_size.y=43
	style_picker.add_theme_font_size_override("font_size",15)
	style_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var choices := DM.styles(ui.dm_weapon)
	for x in choices:
		style_picker.add_item(style_name(ui,str(x)))
	style_picker.select(maxi(0,choices.find(ui.dm_style)))
	style_picker.item_selected.connect(Callable(ui,"_dm_style_changed"))
	selectors.add_child(style_picker)
	weapon.disabled = ui.dm_waiting
	style_picker.disabled = ui.dm_waiting
	ProgressUI.duration(ui,control,connected)
	var condition_row := row(control,10)
	var energy_column := stack(condition_row,3)
	var fatigue_column := stack(condition_row,3)
	var energy_header := row(energy_column,5)
	server_icon(energy_header,"TRAINING",GREEN,16)
	var energy := server_strong("",15,GREEN)
	energy.name = "DMEnergy"
	energy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	energy_header.add_child(energy)
	var fatigue_header := row(fatigue_column,5)
	server_icon(fatigue_header,"STATS",Color("#ffb06c"),16)
	var fatigue := server_strong("",15,Color("#ffb06c"))
	fatigue.name="DMFatigue"
	fatigue.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fatigue_header.add_child(fatigue)
	var bar := ProgressBar.new()
	bar.name = "DMEnergyBar"
	bar.max_value = 100
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.add_theme_stylebox_override("fill",style(GREEN,GREEN,0))
	energy_column.add_child(bar)
	var fatigue_bar := ProgressBar.new()
	fatigue_bar.name="DMFatigueBar"
	fatigue_bar.max_value=100
	fatigue_bar.step=0.0
	fatigue_bar.show_percentage=false
	fatigue_bar.custom_minimum_size.y=8
	fatigue_bar.add_theme_stylebox_override("fill",style(Color("#e9ad83"),Color("#e9ad83"),0))
	fatigue_column.add_child(fatigue_bar)
	var session_box := studio_panel(control,Color("#101a2d"),Color("#354848"),9)
	var session_skin := (session_box.get_parent() as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	if session_skin!=null: session_skin.set_corner_radius_all(10)
	var stats := label("",15,Color("#c5d5e8"),true)
	stats.name = "DMSessionStats"
	if not connected and not ui.dm_waiting and not s["last_session"].is_empty():
		var session_line := row(session_box,6)
		stats.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		stats.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		session_line.add_child(stats)
		var last_visit: Dictionary=s["last_session"]
		var open_summary := func(): SessionReportUI.open_visit(ui,last_visit)
		var visit_link := studio_button(session_line,"Отчёт  ›",open_summary,"DMLastVisitReport")
		visit_link.size_flags_horizontal=Control.SIZE_FILL
		visit_link.custom_minimum_size=Vector2(88,31)
		visit_link.tooltip_text="Открыть отчёт о последней завершённой тренировке"
	else:
		session_box.add_child(stats)
	var numbers := row(session_box,6)
	var live_fields: Array[Label] = []
	for key in ["K","D","K/D","HS%"]:
		var cell := stack(numbers,1)
		cell.add_child(label(key,14,MUTED))
		var value := server_strong("—",28,GREEN if key=="K/D" else WHITE)
		value.name="DMLiveValue"+key.replace("/","").replace("%","")
		live_fields.append(value)
		cell.add_child(value)
	if not connected and ui.has_meta("dm_last_observed_contact"):
		var last_event: String = Views.DMArena.take_summary(ui,s["last_session"])
		if not last_event.is_empty():
			var final_contact := label(last_event,15,ICE,true)
			final_contact.name = "DMLastObservedContact"
			session_box.add_child(final_contact)
	var rhythm_line := row(control,6)
	rhythm_line.name="DMRhythmLine"
	server_icon(rhythm_line,"FACEIT",Color("#ff8b9b"),16)
	var rhythm := server_strong("",14,ICE,true)
	rhythm.name = "DMRhythm"
	rhythm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rhythm_line.add_child(rhythm)
	var warmup_line := row(control,6)
	server_icon(warmup_line,"TRAINING",GREEN,16)
	var readiness := server_strong("",14,GREEN,true)
	readiness.name = "DMWarmup"
	readiness.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	warmup_line.add_child(readiness)
	var skill_row := row(control,5)
	for i in range(3):
		var cell := PanelContainer.new()
		cell.name="DMSkillCell%d"%i
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var skin := style(Color("#0b252a"),Color("#206e68"),7)
		skin.set_corner_radius_all(9)
		cell.add_theme_stylebox_override("panel",skin)
		skill_row.add_child(cell)
		var skill_line := row(cell,6)
		server_icon(skill_line,["AIM","STATS","FACEIT"][i],GREEN,20)
		var inner := stack(skill_line,1)
		var skill := label("",14,MUTED)
		skill.name="DMSkillTitle%d"%i
		inner.add_child(skill)
		var value := server_strong("",21,GREEN)
		value.name="DMSkillValue%d"%i
		inner.add_child(value)
	var gains_line := row(control,6)
	server_icon(gains_line,"STATS",MUTED,16)
	var gains := label("",14,MUTED,true)
	gains.name = "DMGains"
	gains.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	gains_line.add_child(gains)
	var notice := label(str(ui.dm_notice),14,MUTED,true)
	notice.name = "DMNotice"
	control.add_child(notice)
	var space := Control.new()
	space.size_flags_vertical=Control.SIZE_EXPAND_FILL
	space.mouse_filter=Control.MOUSE_FILTER_IGNORE
	control.add_child(space)
	if connected or ui.dm_waiting:
		var leave_title := "Покинуть сервер" if connected else "Отменить очередь"
		if browsing: leave_title = "Покинуть "+str(DM.Maps.TITLES[home])
		var leave_handler := "_dm_leave_pressed" if connected and ui.has_method("_dm_leave_pressed") else "_dm_leave"
		var leave := studio_button(control,leave_title,Callable(ui,leave_handler),"DMLeave",true)
		server_button_skin(leave,true)
	else:
		var play := studio_button(control,"Подключиться",Callable(ui,"_dm_enter").bind(false),"DMJoin",true)
		server_button_skin(play,true)
		var pro := action(control,"К про-игроку · ELITE",Callable(ui,"_dm_enter").bind(true),"DMJoinPro")
		server_button_skin(pro,false)
	# Optional drill details belong below the full roster, never above it.
	Personal._program_card(ui,root,s)
	if connected:
		var pulse: Callable = Arena._training_pulse.bind(ui,tree,stats,live_fields)
		if DisplayServer.get_name()=="headless" or ui.get_viewport().disable_3d:
			# No 3D toggle here, but use the very same confirmed live table.
			tree.set_meta("dm_training_pulse",pulse)
			return
		var normal := root.get_children().slice(server_row.get_index())
		var arena: Variant = Views.DMArena.new()
		arena.name = "DMObservation"
		arena.streak_audio_enabled = true
		root.add_child(arena)
		root.move_child(arena,server_row.get_index())
		var index := int(active["server"])
		arena.qualify = _arena_badges.bind(ui.career)
		arena.training_live = pulse
		arena.stage_created.connect(_attach_impacts)
		arena.setup(ui,active,s["servers"][index]["rows"],str(DM.MAPS[index]),normal,UISizes.workspace_size(ui),ui.page_scroll)

# The career overlay needs a real camera, and has no work on the roster.
static func _attach_impacts(arena: Node) -> void:
	Views.DMImpacts.new().attach(arena)

# Presentation snapshots only. Missing accounts have no badge, not a
# placeholder rank. A human's actual contract is not in player_profile().
static func _arena_badges(display: Array, career: Dictionary) -> void:
	# Presentation snapshots only: no mutation of the settled roster or PBs.
	var platform: Dictionary = career.get("cybershoke",{})
	var classic: Dictionary = platform.get("legends",{})
	var arena: Dictionary = platform.get("arena_records",{}).get("legends",{})
	for row in display:
		row["dm_legend"] = classic.has(str(row.id)) or arena.has(str(row.id))
		var profile: Dictionary = DM._row_profile(career,row)
		if row.id=="you":
			row.pro = DM.career_status(career,{"id":"you"},0).ends_with(" PRO")
			# Never call a migration/ensure routine from a presentation path.
			var accounts: Variant = career.get("faceit_accounts")
			if not accounts is Dictionary or not accounts.get("own") is Dictionary or not accounts.own.has(str(accounts.get("active",""))):
				row.elo = -1
		if not profile.has("elo") or bool(profile.get("faceit_no_account",false)):
			row.elo = -1

static func _fit_roster_columns(tree: Tree) -> void:
	if not tree.is_inside_tree(): return
	var live := tree.columns==10
	var font := tree.get_theme_font("font")
	var px := tree.get_theme_font_size("font_size")
	var padding := 2*tree.get_theme_constant("h_separation")+6
	var digit := 0.0
	for n in 10:
		digit=maxf(digit,font.get_string_size(str(n),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
	# Keep the counters stable through 9999 kills, including a one-death K/D.
	var score := ceili(4*digit)+padding
	var ratio := ceili(6*digit+font.get_string_size(".",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+padding
	var heads := ceili(font.get_string_size("100%",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+padding
	var stats := 2*score+ratio+heads if live else 0
	# Allow for the scrollbar and panel margins before widening optional text.
	var space := tree.size.x-stats-32
	var wide := space>=739
	var widths := [78,152,184,64,38] if wide else [78,106,130,56,34]
	if live: widths.append_array([score,score,ratio,heads])
	widths.append(223 if wide else 118)
	for col in tree.columns:
		tree.set_column_custom_minimum_width(col,widths[col])
