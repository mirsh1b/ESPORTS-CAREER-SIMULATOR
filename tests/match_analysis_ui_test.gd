extends SceneTree
const Analysis = preload("res://scripts/match_analysis.gd")
const Sim = preload("res://scripts/match_simulator.gd")
const ChemistryUI = preload("res://scripts/team_chemistry_ui.gd")
const World = preload("res://scripts/faceit_world.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://qa_analysis_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"AnalysisQA","elo":1550,"day":12,"calendar":{"minute":19*60,"energy":100}}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var startup_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_finished")) and Time.get_ticks_msec()<startup_deadline:
		await process_frame
	if not bool(game.get("startup_complete")):
		push_error("Match analysis startup failed: "+str(game.get("startup_stage")))
		quit(1)
		return
	game.call("_set_ui_preferences","ru",1.0,false,false)
	game.set("match_pacing_scale",0.02)
	var c: Dictionary=game.get("career")
	var old_matches:=int(c["matches"])
	var before_match_save := FileAccess.get_sha256(path)
	var before_match_due := int(game.get("next_autosave_ms"))
	game.call("_open_career_page","FACEIT")
	assert(game.get("faceit_login_required"))
	game.call("_faceit_transition","switch","main")
	assert(not game.get("faceit_login_required"))
	game.call("_run_match")
	var deadline:=Time.get_ticks_msec()+20000
	while game.get("pending_lobby").is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not game.get("pending_lobby").is_empty())
	game.call("_accept_match")
	assert(game.get("role_selecting"))
	var roles_body: Control=game.get("page_container")
	assert(roles_body.find_child("RoleTeamChemistry",true,false)!=null)
	var seed_before: int=game.get("negotiation_context")["seed"]
	var role_choice:=roles_body.find_child("RoleChoice_AWP",true,false) as Button
	assert(role_choice!=null and role_choice.is_visible_in_tree())
	role_choice.pressed.emit()
	await process_frame
	assert(game.get("requested_role")=="AWP")
	var ct:=roles_body.find_child("RoleCTPosition",true,false) as OptionButton
	assert(ct!=null and ct.item_count>1)
	ct.select(1)
	ct.item_selected.emit(1)
	await process_frame
	assert(not str(game.get("requested_ct")).is_empty())
	var approach:=roles_body.find_child("RoleApproach",true,false) as OptionButton
	approach.select(2)
	approach.item_selected.emit(2)
	await process_frame
	assert(game.get("negotiation_context")["style"]=="TEAM FIRST")
	var support:=roles_body.find_child("RoleSupport",true,false) as OptionButton
	support.select(1)
	support.item_selected.emit(1)
	await process_frame
	assert(not str(game.get("negotiation_context")["backed_id"]).is_empty())
	var insist:=roles_body.find_child("RoleInsist",true,false) as CheckButton
	insist.button_pressed=true
	await process_frame
	assert(game.get("role_preview")["roles"]["you"]=="AWP")
	assert(game.get("negotiation_context")["seed"]==seed_before)
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	var confirm:= (game.get("fixed_page_bar") as Control).find_child("ConfirmMatchRoles",true,false) as Button
	assert(confirm!=null and confirm.is_visible_in_tree())
	confirm.pressed.emit()
	await process_frame
	var fixed: Control=game.get("fixed_page_bar")
	assert(fixed.find_child("PageSection_ANALYSIS",true,false)==null,"Do not analyze an unfinished match")
	deadline=Time.get_ticks_msec()+60000
	while game.get("match_busy") and Time.get_ticks_msec()<deadline:
		await process_frame
	assert(not game.get("match_busy") and int(c["matches"])==old_matches+1)
	var actual: Dictionary=c["last_match"]
	assert(c.get("team_chemistry",{}).size()>=10)
	assert(bool(actual.get("chemistry_recorded",false)))
	var report:=Analysis.analyze(actual)
	assert(report["valid"]==actual["rounds"].size())
	assert(await saves.call("flush_queued_saves"))
	assert(FileAccess.get_sha256(path)==before_match_save and int(game.get("next_autosave_ms"))==before_match_due,
		"Result view must not write or move the autosave deadline.")
	var tab:=fixed.find_child("PageSection_ANALYSIS",true,false) as Button
	assert(tab!=null and not tab.disabled)
	tab.pressed.emit()
	await process_frame
	await process_frame
	var body: Control=game.get("page_container")
	var card:=body.find_child("MatchAnalysis",true,false) as Control
	assert(card!=null and card.is_visible_in_tree())
	var details:=body.find_child("AnalysisDetails",true,false) as Control
	var toggle:=body.find_child("AnalysisDetailsToggle",true,false) as Button
	assert(details!=null and toggle!=null and not details.visible)
	toggle.pressed.emit()
	await process_frame
	assert(details.visible)
	for rec in report["recommendations"]:
		var action:=body.find_child("AnalysisTraining_"+str(rec["focus"]).replace(" ","_"),true,false) as Button
		assert(action!=null and action.is_visible_in_tree())
	toggle.pressed.emit()
	await process_frame
	assert(not details.visible)
	if DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/match-analysis-720.png")==OK)
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	# Exercise a real recommendation even if the first match has no repeated
	# weakness. Replay a simulated result with the same lobby, never settle it.
	if report["recommendations"].is_empty():
		for seed in range(50):
			var candidate:=Sim.new().simulate_match(c,str(actual["map"]),seed,actual["lobby"])
			report=Analysis.analyze(candidate)
			if not report["recommendations"].is_empty():
				game.set("room_result",candidate)
				game.call("_show_page","FACEIT")
				await process_frame
				break
	assert(not report["recommendations"].is_empty())
	var focus:=str(report["recommendations"][0]["focus"])
	var button:=body.find_child("AnalysisTraining_"+focus.replace(" ","_"),true,false) as Button
	assert(button!=null and button.is_visible_in_tree() and not button.disabled)
	var day:=int(c["day"])
	var minute:=int(c["calendar"]["minute"])
	var elo:=int(c["elo"])
	var energy:=float(c["calendar"]["energy"])
	button.pressed.emit()
	await process_frame
	await process_frame
	assert(game.get("active_page")=="TRAINING" and not game.get("faceit_workspace"))
	var target:=body.find_child("TrainingStart_"+focus.replace(" ","_"),true,false) as Button
	assert(target!=null and target.is_visible_in_tree())
	assert(int(c["day"])==day and int(c["calendar"]["minute"])==minute and float(c["calendar"]["energy"])==energy)
	assert(int(c["matches"])==old_matches+1 and int(c["elo"])==elo)
	game.call("_open_profile","you","FACEIT")
	await process_frame
	await process_frame
	# Chemistry is now a dedicated profile tab, not a popup dialog.
	var chemistry_button: Button=(game.get("fixed_page_bar") as Control).find_child("ProfileChemistry",true,false) as Button
	assert(chemistry_button!=null and chemistry_button.is_visible_in_tree())
	chemistry_button.pressed.emit()
	await process_frame
	await process_frame
	assert(game.get("profile_tab")=="CHEMISTRY")
	var partners:=ChemistryUI.entries(game,World.profile(c,"you"))
	assert(partners.size()>=2)
	var score:=body.find_child("ChemistryScore",true,false) as Label
	assert(score!=null and score.is_visible_in_tree() and score.text=="%.1f / 100"%float(partners[0]["score"]))
	for effect in ["ChemistryTradeEffect","ChemistryUtilityEffect","ChemistryTeamEffect","ChemistryAssistEffect"]:
		var label:=body.find_child(effect,true,false) as Label
		assert(label!=null and label.is_visible_in_tree())
	var partner:=body.find_child("ChemistryPartner_1",true,false) as Button
	assert(partner!=null and partner.is_visible_in_tree() and not partner.disabled)
	partner.pressed.emit()
	await process_frame
	await process_frame
	assert(game.get_meta("chemistry_selection")["partner"]==partners[1]["id"])
	score=body.find_child("ChemistryScore",true,false) as Label
	assert(score!=null and score.text=="%.1f / 100"%float(partners[1]["score"]))
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/match-analysis-chemistry.png")==OK)
	var back: Button=(game.get("fixed_page_bar") as Control).find_child("ProfileBack",true,false) as Button
	assert(back!=null and back.is_visible_in_tree() and not back.disabled)
	back.pressed.emit()
	await process_frame
	assert(game.get("active_page")=="TRAINING")
	assert(await game.call("prepare_close"))
	var restored: Dictionary=saves.call("_read",path)
	assert(Analysis.analyze(restored["last_match"])==Analysis.analyze(actual))
	game.queue_free()
	await process_frame
	var music:=root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	print("PASS: live match, post-match tab, saved ledger, grounded recommendation, correct training route, no duplicate settlement")
	quit()
