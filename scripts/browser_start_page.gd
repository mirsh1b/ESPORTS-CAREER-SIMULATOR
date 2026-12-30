extends RefCounted
## Live overview: a data projection, not a second career controller.
const Home = preload("res://scripts/career_home_view.gd")
const ClockStyle = preload("res://scripts/career_home_clock.gd")
const Summary = preload("res://scripts/start_page_summary.gd")
const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const UI = preload("res://scripts/interface_ui.gd")
const SITES := [
	"my-career", "messages", "faceit", "scene", "aim", "cybershoke", "scrims",
	"mail", "achievements", "cs-updates", "skins", "case-rush", "darknet", "housing", "pc-store", "delivery"
]

static func layout_spec(ui) -> Dictionary:
	return Home.spec_for_width(UI.workspace_size(ui,Vector2(40,150)).x)

static func layout_band(ui) -> int:
	# main.gd uses this code for coarse resize notifications. The view itself
	# also listens to resized, so actual margins/scrollbars are accounted for.
	var spec := layout_spec(ui)
	return int(spec.primary)*10 + int(spec.split)

static func build(ui, parent: Control, startup: SceneTree=null) -> void:
	parent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inset := parent.get_parent() as Control
	if is_instance_valid(inset):
		inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Keep only the static arena in the career, never live overview controls.
	var home := Home.new(startup!=null,ui)
	parent.add_child(home)
	if startup!=null:
		await home.build_sections(startup)
		if not _current(ui,home): return
		await startup.process_frame
		if not _current(ui,home): return
	var strip := ClockStyle.new()
	home.add_child(strip)
	await strip.attach(ui,startup)
	if startup!=null:
		await startup.process_frame
		if not _current(ui,home): return
	home.route_requested.connect(_open.bind(ui,home))
	var timer := Timer.new()
	timer.name = "OverviewRefresh"
	timer.wait_time = 1.0
	home.add_child(timer)
	timer.timeout.connect(_refresh.bind(ui,home))
	timer.start()
	_refresh(ui,home)

static func _current(ui, home: Home) -> bool:
	return is_instance_valid(ui) and is_instance_valid(home) and not home.is_queued_for_deletion() and home.is_inside_tree() and ui.active_page == "OVERVIEW" and is_instance_valid(ui.browser_shell)

static func _refresh(ui, home: Home) -> void:
	if not _current(ui,home): return
	var snapshot := Summary.snapshot(ui.career)
	var room=preload("res://scripts/team_scrims.gd")
	var tag: String=room.key(ui.career)
	if not tag.is_empty():
		var log: Dictionary=ui.career.get("team_life",{}).get("teams",{}).get(tag,{})
		var next: Array=room.upcoming(ui.career)
		if not next.is_empty():
			var slot: Dictionary=next[0]
			snapshot.tiles["scrims"]="%s   ·   %s"%[room.Calendar.date_text(slot.day).left(5),room.Calendar.clock_text(slot.start)]
		elif not room.invitations(ui.career).is_empty() and load("res://scripts/scrim_captain.gd").identity(ui.career)=="you":
			snapshot.tiles["scrims"]="Есть приглашение"
		else: snapshot.tiles["scrims"]="Сыграно карт · %d"%int(log.get("scrims",0))
	var elo := int(snapshot.get("elo",-1))
	var rank: Texture2D = LevelBadge.texture(elo) if elo >= 0 else null
	home.present(snapshot,rank,ui.browser_shell._busy())

static func _open(id: String, ui, home: Home) -> void:
	if not _current(ui,home) or ui.browser_shell._busy(): return
	if id in SITES:
		ui.browser_shell.open_site(id)
		return
	if id == "calendar":
		ui._open_career_page("CALENDAR")
		return
	if id != "letter": return
	# The offer can expire or be replaced between the last refresh and click.
	var letter_id := home.letter_id
	if letter_id <= 0 or int(Summary.snapshot(ui.career).get("letter",0)) != letter_id: return
	ui.browser_shell.open_inbox()
	if ui.active_page == "INBOX": ui._mail_open(letter_id)
