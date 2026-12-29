extends SceneTree

const Warmup=preload("res://scripts/career_ui/ladder_art_warmup.gd")
const Art=preload("res://scripts/visual_assets.gd")
const World=preload("res://scripts/faceit_world.gd")
const Ladder=preload("res://scripts/stats_ui/ladder.gd")
const Leaders=preload("res://scripts/stats_ui/ladder_leaders.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var saves:=root.get_node("SaveManager")
	var path:="user://ladder_ui_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"RankingProbe","elo":1550,"day":12,"role_choice_confirmed":true,"preferred_role":"ENTRY"}))
	file.close()
	var game: Control=load("res://scenes/main.tscn").instantiate()
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+120000
	while not game.startup_complete:
		if game.startup_finished or Time.get_ticks_msec()>deadline:
			push_error("Ranking test failed to restore the isolated slot")
			quit(1)
			return
		await process_frame
	game.clock_running=false
	var career: Dictionary=game.career
	var order:=World.account_ladder(career)
	var tied: Array=[{"id":"you","elo":2000},{"id":"npc_alt_1","elo":2000},{"id":"npc_3","elo":2100}]
	var page:=Ladder.first_page(tied,2000)
	assert(page.own_rank==3 and page.top[1].id=="npc_alt_1")
	assert(Ladder.first_page(tied.slice(1),2000).own_rank==0)
	assert(Ladder.first_page([],2000).top.is_empty())
	var original: Array=career.faceit_players.duplicate()
	var expected:=order.filter(func(p):return p.id!="you" and not str(p.id).begins_with("npc_alt_"))
	var top:=Warmup.candidates(career.faceit_players)
	assert(top.size()==Warmup.LIMIT)
	for i in top.size(): assert(top[i].id==expected[i].id)
	assert(Warmup.candidates([{"id":"a","elo":2,"faceit_no_account":true},{"id":"z","elo":1},{"id":"b","elo":1}])[0].id=="b")
	var job:=Warmup.new(career)
	game.add_child(job)
	while is_instance_valid(job) and Time.get_ticks_msec()<deadline: await process_frame
	assert(not is_instance_valid(job))
	for i in original.size(): assert(is_same(original[i],career.faceit_players[i]))
	assert(Art.cache_metrics().estimated_bytes<=Art.cache_metrics().limit_bytes)
	for player in top:
		var seed:=str(player.get("avatar_seed",player.get("faceit_avatar_seed",player.id)))
		var choice:=int(player.get("avatar_choice",player.get("faceit_avatar_choice",-1)))
		var portrait:=int(player.get("avatar_portrait",player.get("faceit_avatar_portrait",-1)))
		if choice<0 and portrait<0:
			var candidate:=Art.bundled_face_path(seed)
			assert(candidate.is_empty() or not ResourceLoader.exists(candidate,"Texture2D"))
	game.browser_shell.open_site("faceit")
	for i in 3: await process_frame
	var body: Control=game.page_container
	body.find_child("FaceitLogin_main",true,false).pressed.emit()
	for i in 4: await process_frame
	assert(not game.faceit_login_required)
	var live:=World.account_ladder(career)
	var first:=Ladder.first_page(World.account_entries(career),int(career.elo))
	assert(first.own_rank==live.find_custom(func(p):return p.id=="you")+1)
	for i in 10: assert(first.top[i].id==live[i].id)
	# Neither the login screen nor the live dashboard needs the social UI.
	if DisplayServer.get_name()=="headless": assert(not ResourceLoader.has_cached("res://scripts/faceit_ui.gd"))
	game._show_page("LADDER")
	for i in 5: await process_frame
	for i in 10:
		var row:=body.find_child("LadderRow%d"%i,true,false)
		assert(row.get_meta("profile_id")==order[i].id and row.get_meta("global_rank")==i+1)
	var cards:=body.find_child("LadderLeaderCards",true,false) as Control
	var menu:=game.faceit_sidebar.find_child("FaceitNavLADDER",true,false) as Button
	var stats:=game.faceit_sidebar.find_child("FaceitNavSTATS",true,false) as Button
	var original_color:=menu.get_theme_color("font_color")
	for i in 3:
		stats.pressed.emit()
		assert(game.active_page=="STATS" and not cards.is_inside_tree())
		assert(menu.get_theme_color("font_color")!=original_color)
		menu.pressed.emit()
		assert(game.active_page=="LADDER" and cards.is_inside_tree())
		assert(menu.get_theme_color("font_color")==original_color)
		assert(body.find_child("LadderLeaderCards",true,false)==cards)
		await process_frame
	var draft:=body.find_child("FaceitLadderSearch",true,false) as LineEdit
	draft.text="not submitted"
	draft.text_changed.emit(draft.text)
	stats.pressed.emit()
	menu.pressed.emit()
	assert(body.find_child("FaceitLadderSearch",true,false).text.is_empty())
	cards=body.find_child("LadderLeaderCards",true,false) as Control
	var other: Dictionary=top[1]
	var old_name: String=other.get("faceit_name",other.name)
	var field: String="faceit_name" if other.has("faceit_name") else "name"
	stats.pressed.emit()
	other[field]="RenamedProbe"
	menu.pressed.emit()
	assert(body.find_child("LadderLeaderCards",true,false)!=cards)
	assert(body.find_children("*","Button",true,false).any(func(b):return b.text=="RenamedProbe"))
	other[field]=old_name
	game._show_page("LADDER")
	for i in 3: await process_frame
	cards=body.find_child("LadderLeaderCards",true,false) as Control
	var leader:=cards.get_node("LadderLeader1") as Panel
	var action:=cards.find_child("LadderOwnCardAction",true,false) as Button
	var profile: Button
	for child in leader.get_children():
		if child is Button and child.has_meta("profile_id"): profile=child
	assert(is_instance_valid(profile) and profile.get_meta("profile_id")==order[0].id)
	for width in [1900.0,1320.0,680.0,1910.0]:
		cards.size.x=width
		assert(is_instance_valid(profile) and is_instance_valid(action))
		assert(is_equal_approx(profile.size.x,leader.size.x-Leaders.u(105)-Leaders.u(50)))
		assert(is_equal_approx(action.size.x,action.get_parent().size.x-Leaders.u(32)))
		assert(is_equal_approx(leader.get_node("LeaderTint").size.x,leader.size.x-2.0))
	body.find_child("LadderNextTop",true,false).pressed.emit()
	assert(body.find_child("LadderRow0",true,false).get_meta("profile_id")==order[10].id)
	body.find_child("LadderOwnCardAction",true,false).pressed.emit()
	assert(body.find_children("LadderRow*","Panel",true,false).any(func(row):return row.get_meta("profile_id")=="you"))
	var search:=body.find_child("FaceitLadderSearch",true,false) as LineEdit
	search.text="__missing_ladder_id__"
	search.text_submitted.emit(search.text)
	assert(body.find_child("LadderRow0",true,false)==null)
	var changed: Dictionary=top[1]
	var previous:=int(changed.elo)
	changed.elo=int(order[0].elo)+1
	body.find_child("FaceitLadderReset",true,false).pressed.emit()
	assert(body.find_child("LadderRow0",true,false).get_meta("profile_id")==changed.id)
	changed.elo=previous
	var parked:=body.find_child("LadderLeaderCards",true,false)
	game._show_page("FACEIT")
	assert(is_instance_valid(parked) and not parked.is_inside_tree())
	game.browser_shell.open_site("home")
	await process_frame
	await process_frame
	assert(not is_instance_valid(parked))
	game.browser_shell.open_site("aim")
	for i in 3: await process_frame
	assert(game.active_page=="AIM")
	if DisplayServer.get_name()=="headless": assert(not ResourceLoader.has_cached("res://scripts/faceit_ui.gd"))
	game.browser_shell.open_site("cybershoke")
	for i in 3: await process_frame
	assert(game.active_page=="CYBERSHOKE" and body.find_child("DMScoreboard",true,false)!=null)
	if DisplayServer.get_name()=="headless":
		assert(not ResourceLoader.has_cached("res://scripts/dm_view/arena.gd"))
		assert(not ResourceLoader.has_cached("res://scripts/dm_view/impact_layer.gd"))
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS: live ladder, tab reuse and invalidation, sidebar, paging, search, ELO and cleanup")
	quit()
