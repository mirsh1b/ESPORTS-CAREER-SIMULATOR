extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _initialize_startup() -> void:
	await scene.get_tree().process_frame
	print("Career startup: ", State.BuildInfo.diagnostic())
	scene.startup_stage = "Reading career save"
	scene.startup_progress = 0
	scene.career = await SaveManager.load_career_cooperative()
	if scene.career.is_empty():
		scene.startup_stage = "Save could not be read; original files retained"
		return
	State.Calendar.state(scene.career)
	scene.startup_stage = "Restoring role data"
	scene.startup_progress = 1
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	State.Roles.player_data(scene.career)
	scene.startup_stage = "Loading FACEIT world"
	scene.startup_progress = 2
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	State.FaceitWorld.ensure_world(scene.career)
	preload("res://scripts/faceit_world/staff.gd").ensure(scene.career)
	# The catalog is the base population, not a cap: restored former pros
	# and other returned identities occupy valid extra slots. Validate the
	# complete ordered roster instead of rejecting a legitimate larger world.
	var loaded_people: Variant = scene.career.get("faceit_players",[])
	if not loaded_people is Array or not State.FaceitWorld.roster_complete(loaded_people,scene.career):
		var actual_count: int = int(loaded_people.size()) if loaded_people is Array else 0
		push_error("Career population validation failed: %d active rows, base catalog %d; invalid or missing slots/identities." % [actual_count,State.FaceitWorld.POPULATION])
		scene.startup_stage = "World population incomplete; original save retained"
		return
	scene.startup_stage = "Restoring live rooms"
	scene.startup_progress = 3
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	scene.live_world.reconcile_restored_rooms(scene.career)
	State.SharedQueue.release_human(scene.career)
	State.DM.recover(scene.career)
	scene.dm_lobby.restore_dm_setup()
	scene.startup_stage = "Restoring social and season data"
	scene.startup_progress = 4
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	var social_state: Dictionary = State.FaceitRules.social(scene.career)
	if social_state.is_empty():
		scene.startup_stage = "Social state initialization failed; original save retained"
		return
	State.Moderation.state(scene.career)
	State.SharedQueue.refresh(scene.career,int(scene.career["day"]),int(State.Calendar.state(scene.career)["minute"]),State.FaceitWorld.live_ids(scene.career))
	scene.startup_stage = "Restoring FACEIT season"
	scene.startup_progress = 5
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	var season_state: Dictionary = State.FaceitRules.sync_season(scene.career)
	if season_state.is_empty():
		scene.startup_stage = "Season initialization failed; original save retained"
		return
	scene.startup_stage = "Restoring professional contract data"
	scene.startup_progress = 6
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	State.ContractData.state(scene.career)
	scene.startup_stage = "Restoring NPC finances"
	scene.startup_progress = 7
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	load("res://scripts/skin_market.gd").bootstrap(scene.career)
	# Repair a legacy completed trial once at restoration. Reading mail
	# must never issue an offer, decide a match or post a payment.
	var restored_trial: Dictionary=scene.career.get("pro_career",{}).get("trial",{})
	if bool(restored_trial.get("offer",false)) and int(restored_trial.get("expires",0))>int(scene.career.get("day",1)):
		State.ProCareer.offers(scene.career)
	State.PlayerMail.sync(scene.career)
	scene.startup_stage = "Restoring tournament calendar"
	scene.startup_progress = 8
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	State.Tournaments.state(scene.career)
	State.Memories.legacy(scene.career,{"match_archive":State.FaceitAccounts.primary(scene.career,"match_archive",[]),"stats_totals":State.FaceitAccounts.primary(scene.career,"stats_totals",{})})
	State.Awards.close_before(scene.career, int(scene.career["day"]))
	scene.career["peak_elo"] = maxi(int(scene.career.get("peak_elo", 650)), int(scene.career.get("elo", 650)))
	scene.startup_stage = "Preparing interface"
	scene.startup_progress = 9
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	var prefs := State.InterfaceUI.load_preferences(scene.preferences_path)
	scene.ui_language = "ru"
	scene.set_meta("nr_ui_language",scene.ui_language)
	scene.ui_scale = float(prefs["scale"])
	scene.animate_pages = bool(prefs["animations"])
	scene.theme = State.InterfaceUI.make_theme()
	var text_pass := State.InterfaceUI.TextReadability.new()
	text_pass.name="CareerTextReadability"
	scene.add_child(text_pass)
	scene._build_shell()
	if not is_instance_valid(scene.page_container) or not is_instance_valid(scene.page_scroll):
		return
	scene.startup_stage = "Building career overview"
	scene.startup_progress = 10
	await scene.get_tree().process_frame
	await scene.get_tree().process_frame
	scene._show_page("OVERVIEW")
	if not scene.overview_complete or scene.page_container.get_child_count() == 0:
		return
	scene.startup_stage = "Ready"
	scene.startup_complete = true
	scene.memory_watch=State.MemoryWatch.new()
	scene.memory_watch.name="RuntimeMemoryWatch"
	scene.add_child(scene.memory_watch)
	# Headless runs can still open any site on demand.
	if DisplayServer.get_name()!="headless":
		scene.add_child(State.Views.new(),false,Node.INTERNAL_MODE_BACK)
	scene.autosave_interval_minutes=State.GameSettings.load_settings(scene.settings_path)[State.GameSettings.AUTOSAVE_INTERVAL_KEY]
	scene.next_autosave_ms=State.GameSettings.autosave_next_after(Time.get_ticks_msec(),scene.autosave_interval_minutes)
	SaveManager.save_finished.connect(scene._on_save_finished)
	scene._refresh_clock()
	print("Career ready: ", scene.career.get("player_name", ""), " day ", scene.career.get("day", 1))
	# The expensive market is initialized lazily when opening a relevant page.
	# Do not run any optional simulation or save writes during scene handover.
	if State.RoleChoice.needs_choice(scene.career):
		scene._open_role_choice.call_deferred(true)

func _initialize_career_market() -> void:
	if scene.market_initialized or not scene.startup_complete or scene.career.is_empty():
		return
	print("Restoring club market")
	var clubs := State.ClubMarket.state(scene.career)
	for tag in State.GameData.club_tags():
		if not clubs.get("clubs",{}).has(tag):
			push_warning("Club market is incomplete: "+tag+". Career remains open.")
			return
	print("Restoring scouting offers")
	var pro_script: Script = ResourceLoader.load("res://scripts/pro_career.gd", "Script") as Script
	if pro_script == null or not pro_script.can_instantiate():
		push_error("pro_career.gd failed to compile; contract data retained. Inspect the first parse error.")
		return
	State.ProCareer.scout(scene.career)
	scene.market_initialized = true
	print("Club market and scouting ready")
