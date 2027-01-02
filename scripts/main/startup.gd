extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State
var _world_worker: Thread
var _slice_start:=0
var _pending_images: Array[String] = []
# Retain the fixed shop previews for this career. Reopening the
# overview then hits ResourceLoader's cache instead of decoding them again.
var _overview_images: Array[Texture2D] = []
# Keep the daily scripts alive for the lifetime of this career. Dynamic
# load() in advance_world still works without a scene (generation, tools).
var _daily_scripts: Array[Script]=[]

func prepare_daily_modules() -> bool:
	if not _daily_scripts.is_empty() or OS.get_environment("NR_LEGACY_DAY_LOAD")=="1": return true
	# Join through the same low-priority restore path as the market. Only
	# the worker writes the private array. Never start a daily operation here.
	var started:=Time.get_ticks_usec()
	var retained: Array[Script]=[]
	var ok:=await _restore_step(WorldRestore.load_daily.bind(retained),{})
	if ok: _daily_scripts=retained
	if OS.get_environment("NR_PROFILE_MAX")=="1":
		print("DAY_LOAD prewarm_us=",Time.get_ticks_usec()-started," modules=",retained.size())
	return ok

func _request_images() -> void:
	if OS.has_feature("web"): return
	for item in preload("res://scripts/career_home_view.gd").SHOPPING:
		var path: String = item[3]
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			_pending_images.append(path)


# Only the worker owns the decoded dictionary until validation succeeds.
# In particular, never expose a half-restored roster to a frame callback.
class WorldRestore:
	static func load_daily(_unused: Dictionary,retained: Array[Script]) -> bool:
		for path in ["res://scripts/darknet_trade.gd","res://scripts/darknet_service.gd"]:
			var module:=load(path) as Script
			if module!=null: retained.append(module)
		# A missing optional preload leaves the original lazy path in place.
		return true

	static func prepare(career: Dictionary) -> bool:
		State.FaceitWorld.ensure_world(career)
		preload("res://scripts/faceit_world/staff.gd").ensure(career)
		# Returned pros can legitimately exceed the base catalog size.
		var people: Variant = career.get("faceit_players",[])
		return people is Array and State.FaceitWorld.roster_complete(people,career)

	# These migrations traverse the entire roster. Use the same
	# synchronous routines and ordering as normal load, with no scene
	# references. The clock, input and saving wait for startup_complete.
	static func restore_rooms(career: Dictionary, live_world: State.LiveFaceit) -> bool:
		live_world.reconcile_restored_rooms(career)
		State.SharedQueue.release_human(career)
		State.DM.recover(career)
		return true

	static func refresh_queue(career: Dictionary) -> bool:
		State.SharedQueue.refresh(career,int(career["day"]),int(State.Calendar.state(career)["minute"]),State.FaceitWorld.live_ids(career))
		return true

	static func restore_finances(career: Dictionary) -> bool:
		load("res://scripts/skin_market.gd").bootstrap(career)
		return true

# Count only work done in the current frame. Waiting for a worker already
# gave the overlay a chance to draw, even on a capped display.
func _yield_if_busy() -> void:
	if Time.get_ticks_usec()-_slice_start>=4000:
		await get_tree().process_frame
		_slice_start=Time.get_ticks_usec()

# Only one step can own the roster. Always rejoin before the next stage.
func _restore_step(step: Callable, career: Dictionary) -> bool:
	if not OS.has_feature("web"):
		_world_worker = Thread.new()
		if _world_worker.start(step.bind(career),Thread.PRIORITY_LOW)==OK:
			while _world_worker.is_alive():
				await get_tree().process_frame
				if _world_worker==null: return false
				_slice_start=Time.get_ticks_usec()
			var result: Variant = _world_worker.wait_to_finish()
			_world_worker = null
			return result is bool and result
		_world_worker = null
	# The synchronous fallback cannot repaint during a full roster pass.
	await get_tree().process_frame
	_slice_start=Time.get_ticks_usec()
	return step.call(career)

func _exit_tree() -> void:
	for path in _pending_images: ResourceLoader.load_threaded_get(path)
	_pending_images.clear()
	if _world_worker!=null:
		_world_worker.wait_to_finish()
		_world_worker = null


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _initialize_startup() -> void:
	await scene.get_tree().process_frame
	print("Career startup: ", State.BuildInfo.diagnostic())
	scene.startup_stage = "Reading career save"
	scene.startup_progress = 0
	var restored: Dictionary = await SaveManager.load_career_cooperative()
	if restored.is_empty():
		scene.startup_stage = "Save could not be read; original files retained"
		return
	# The restore worker can load migration scripts. Only start optional
	# script requests once it has released the resource loader.
	_slice_start=Time.get_ticks_usec()
	_request_images()
	if DisplayServer.get_name()!="headless" and State.Views.can_prefetch():
		# Optional website scripts share the GDScript loader with the 3D
		# apartment. A resumed career needs the apartment first.
		if not scene.resuming_apartment:
			scene.add_child(State.Views.new(),false,Node.INTERNAL_MODE_BACK)
		scene.add_child(preload("res://scripts/career_ui/site_art_warmup.gd").new(),false,Node.INTERNAL_MODE_BACK)
	State.Calendar.state(restored)
	# Cheap adjacent stages share a frame on capped displays.
	scene.startup_stage = "Restoring role data"
	scene.startup_progress = 1
	await _yield_if_busy()
	State.Roles.player_data(restored)
	scene.startup_stage = "Loading FACEIT world"
	scene.startup_progress = 2
	await _yield_if_busy()
	if not await _restore_step(WorldRestore.prepare,restored):
		var loaded_people: Variant = restored.get("faceit_players",[])
		var actual_count: int = int(loaded_people.size()) if loaded_people is Array else 0
		push_error("Career population validation failed: %d active rows, base catalog %d; invalid or missing slots/identities." % [actual_count,State.FaceitWorld.POPULATION])
		scene.startup_stage = "World population incomplete; original save retained"
		return
	# Only read the validated roster between workers. The art queue owns
	# asset identifiers, never rows from the live career.
	if DisplayServer.get_name()!="headless" and State.Views.can_prefetch():
		scene.add_child(preload("res://scripts/career_ui/ladder_art_warmup.gd").new(restored),false,Node.INTERNAL_MODE_BACK)
	scene.startup_stage = "Restoring live rooms"
	scene.startup_progress = 3
	await _yield_if_busy()
	# live_world is the idle RefCounted simulation, not a scene node.
	# Publish the roster and restore UI choices only after the worker joins.
	if not await _restore_step(WorldRestore.restore_rooms.bind(scene.live_world),restored): return
	scene.career = restored
	scene.dm_lobby.restore_dm_setup()
	scene.startup_stage = "Restoring social and season data"
	scene.startup_progress = 4
	await _yield_if_busy()
	var social_state: Dictionary = State.FaceitRules.social(scene.career)
	if social_state.is_empty():
		scene.startup_stage = "Social state initialization failed; original save retained"
		return
	State.Moderation.state(scene.career)
	if not await _restore_step(WorldRestore.refresh_queue,restored): return
	scene.startup_stage = "Restoring FACEIT season"
	scene.startup_progress = 5
	await _yield_if_busy()
	var season_state: Dictionary = State.FaceitRules.sync_season(scene.career)
	if season_state.is_empty():
		scene.startup_stage = "Season initialization failed; original save retained"
		return
	scene.startup_stage = "Restoring professional contract data"
	scene.startup_progress = 6
	await _yield_if_busy()
	State.ContractData.state(scene.career)
	scene.startup_stage = "Restoring NPC finances"
	scene.startup_progress = 7
	await _yield_if_busy()
	if not await _restore_step(WorldRestore.restore_finances,restored): return
	# Repair a legacy completed trial once at restoration. Reading mail
	# must never issue an offer, decide a match or post a payment.
	var restored_trial: Dictionary=scene.career.get("pro_career",{}).get("trial",{})
	if bool(restored_trial.get("offer",false)) and int(restored_trial.get("expires",0))>int(scene.career.get("day",1)):
		State.ProCareer.offers(scene.career)
	State.PlayerMail.sync(scene.career)
	scene.startup_stage = "Restoring tournament calendar"
	scene.startup_progress = 8
	await _yield_if_busy()
	State.Tournaments.refresh_tiers(scene.career,int(scene.career["day"]))
	State.Memories.legacy(scene.career,{"match_archive":State.FaceitAccounts.primary(scene.career,"match_archive",[]),"stats_totals":State.FaceitAccounts.primary(scene.career,"stats_totals",{})})
	State.Awards.close_before(scene.career, int(scene.career["day"]))
	scene.career["peak_elo"] = maxi(int(scene.career.get("peak_elo", 650)), int(scene.career.get("elo", 650)))
	if not await prepare_daily_modules(): return
	scene.startup_stage = "Preparing interface"
	scene.startup_progress = 9
	await _yield_if_busy()
	var prefs := State.InterfaceUI.load_preferences(scene.preferences_path)
	scene.ui_language = "ru"
	scene.set_meta("nr_ui_language",scene.ui_language)
	scene.ui_scale = float(prefs["scale"])
	scene.animate_pages = bool(prefs["animations"])
	scene.theme = State.InterfaceUI.make_theme()
	var text_pass := State.InterfaceUI.TextReadability.new()
	text_pass.name="CareerTextReadability"
	scene.add_child(text_pass)
	await State.CareerShell.build(scene,get_tree())
	if not is_instance_valid(scene.page_container) or not is_instance_valid(scene.page_scroll):
		return
	scene.startup_stage = "Building career overview"
	scene.startup_progress = 10
	await scene.get_tree().process_frame
	while not _pending_images.is_empty():
		var path:=_pending_images[0]
		while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree(): return
		_overview_images.append(ResourceLoader.load_threaded_get(path) as Texture2D)
		_pending_images.pop_front()
	await scene.navigation_controller._show_page("OVERVIEW",get_tree())
	if not scene.overview_complete or scene.page_container.get_child_count() == 0:
		return
	scene.startup_stage = "Ready"
	scene.startup_complete = true
	if scene.resuming_apartment and DisplayServer.get_name()!="headless" and State.Views.can_prefetch():
		# The desktop is suspended in the apartment. Resume speculative
		# page loads when it becomes active, leaving direct page loads intact.
		scene.add_child(State.Views.new(),false,Node.INTERNAL_MODE_BACK)
	scene.memory_watch=State.MemoryWatch.new()
	scene.memory_watch.name="RuntimeMemoryWatch"
	scene.add_child(scene.memory_watch)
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
