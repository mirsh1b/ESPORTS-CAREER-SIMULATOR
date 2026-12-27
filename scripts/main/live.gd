extends RefCounted

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _open_live_list() -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running:
		return
	if scene.active_page=="LIVE" and scene.faceit_workspace:
		return
	scene._show_page("LIVE")

func _set_live_filter(value: String) -> void:
	if not value in ["ALL","FRIENDS","PROFESSIONALS","TOP ELO","FOLLOWING","RECENT"]:
		return
	if scene.active_page!="LIVE" or (scene.live_filter==value and State.ProfileLiveMatch.pinned(scene).is_empty()):
		return
	State.ProfileLiveMatch.clear_pin(scene)
	scene.live_filter = value
	scene.live_watch = ""
	scene.set_meta("live_list_page",0)
	State.Views.LiveCenter.refresh(scene,true)
	scene.browser_shell.observe()

func _toggle_live_follow(id: String,lobby: Dictionary={}) -> void:
	if scene.match_busy or scene.activity_busy:
		return
	scene.live_world.toggle_follow(scene.career,id,lobby)
	if not SaveManager.stage_career(scene.career):
		scene.social_notice = "Не удалось сохранить прогресс. Он пока только в памяти."
	if scene.active_page=="LIVE":
		if scene.live_filter=="FOLLOWING" and not scene.live_world.find_game(scene.career,scene.live_watch) in State.Views.LiveCenter.filter_games(scene):
			scene.live_watch=""
		State.Views.LiveCenter.refresh(scene,true)
	else:
		scene._show_page(scene.active_page)

func _watch_live(id: String) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running or scene.live_world.find_game(scene.career,id).is_empty():
		return
	var pin := State.ProfileLiveMatch.pinned(scene)
	if not pin.is_empty() and (pin.get("id")!=id or State.ProfileLiveMatch.pinned_game(scene).is_empty()):
		State.ProfileLiveMatch.clear_pin(scene)
		scene.live_watch=""
	if scene.live_watch==id and scene.active_page=="LIVE" and scene.faceit_workspace:
		return
	if scene.live_watch != id:
		scene.match_friend_notice = ""
	scene.live_watch = id
	if scene.active_page=="LIVE" and scene.faceit_workspace:
		State.Views.LiveCenter.refresh(scene,true)
		scene.browser_shell.observe()
	else:
		scene._show_page("LIVE")

func _toggle_live_clock() -> void:
	scene._toggle_clock()

func _build_live_matches() -> void:
	State.Views.LiveCenter.build(scene)

func _choose_negotiation_style(index: int) -> void:
	if not scene.role_selecting or index < 0 or index >= State.Negotiation.STYLES.size():
		return
	scene.negotiation_context["style"] = State.Negotiation.STYLES[index]
	scene._refresh_role_preview()
	scene._show_page("FACEIT")

func _back_teammate(id: String) -> void:
	if not scene.role_selecting:
		return
	scene.negotiation_context["backed_id"] = id
	scene._refresh_role_preview()
	scene._show_page("FACEIT")

func _rate_teammate(id: String, positive: bool) -> void:
	if not scene.match_busy and not scene.activity_busy and State.FaceitRules.rate_teammate(scene.career, id, positive):
		scene._save_faceit_social()
