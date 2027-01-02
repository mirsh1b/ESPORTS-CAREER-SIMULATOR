extends SceneTree

const Views=preload("res://scripts/career_ui/views.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Keep the scene alive while probing the resource cache. Loading the
	# scene must not pull the heavy, optional sites into its dependency tree.
	var career:=load("res://scenes/main.tscn") as PackedScene
	assert(career!=null)
	for path in ["aim_hub_ui","cybershoke_ui","faceit_ui","tournament_ui","pro_stats_ui","career_ui/settings",
			"grani/page","delivery/page","personal_news","player_mail_ui","cyber_career_ui","scrim_live","pro_live_match_ui"]:
		assert(not ResourceLoader.has_cached("res://scripts/"+path+".gd"),path)
	# Interrupt prefetch with navigation, then leave while a second
	# request may still be active. A later scene can open all tabs again.
	var loader:=Views.new()
	root.add_child(loader)
	Views.prioritize(root,"MY_CAREER")
	Views.prioritize(root,"FACEIT")
	assert(root.get_meta(Views.LOADER)==loader)
	assert(loader._queue.size()==Views.SITES.size() and loader._queue.front()==Views.QUEUE)
	assert(loader._queue.find(Views.LINK_SECTIONS)<loader._queue.find(Views.FACEIT))
	assert(loader._queue.find(Views.LIVE_CENTER)<loader._queue.find(Views.FACEIT))
	assert(loader._queue.find(Views.SEASON)<loader._queue.find(Views.FACEIT))
	Views.prioritize(root,"SCRIMS")
	assert(loader._queue.size()==Views.SITES.size() and loader._queue.front()==Views.TEAMS)
	Views.prioritize(root,"FACEIT")
	print("PASS: one preload queue, account and history before the profile")
	await process_frame
	var faceit: Variant=Views.FaceitUI
	await process_frame
	if is_instance_valid(loader): loader.free()
	assert(not root.has_meta(Views.LOADER) and Views._pending.is_empty() and is_same(faceit,Views.FaceitUI))
	# The exported HLTV preview inherits the career scene's API.
	var preview:=load("res://mockups/hltv/preview.gd") as Script
	assert(preview!=null and preview.can_instantiate())
	var sites: Array=[Views.AimUI,Views.DMUI,Views.FaceitUI,Views.TrainingView,
		Views.ProSceneView,Views.ProStatsUI,Views.HLTVTeams,Views.ProLiveUI,
		Views.StatsUI,Views.ClubMarketUI,Views.TournamentUI,Views.AwardsUI,
		Views.FaceitSeasonUI,Views.CareerSettings,Views.ContractsWorkspace,
		Views.AimDevelopmentUI,Views.AimTrainingBoard,Views.MatchRoomView,
		Views.MatchBoard,Views.QueueView,Views.LiveCenter,Views.IncidentDialog,Views.RoleDialog,
		Views.GraniPage,Views.DeliveryPage,Views.PersonalNews,Views.MailUI,Views.CyberCareer,Views.ScrimLive,
		Views.ReportsUI,Views.LinkSections,Views.MatchDetails,Views.CSUpdates,Views.MonthlyLadder,
		Views.PCStore,Views.Housing,Views.CaseRush,Views.SkinMarket,Views.Scrims]
	for site in sites:
		assert(site is Script and site.can_instantiate())
		assert(is_same(Views._scripts.get(site.resource_path),site),site.resource_path)
	assert(is_same(sites[0],Views.AimUI) and is_same(sites[1],Views.DMUI))
	print("PASS career scene and ",sites.size()," deferred views")
	quit()
