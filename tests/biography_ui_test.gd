extends SceneTree
const Bio = preload("res://scripts/player_bio.gd")
const Stats = preload("res://scripts/pro_stats.gd")
var game: Control

func _initialize() -> void:
	call_deferred("_run")

func frames() -> void:
	for i in range(5):
		await process_frame

func verify(id: String, kind: String, language: String, shot: String) -> void:
	await frames()
	var page: Control = game.get("page_container")
	# Profile biographies now live on the local About tab; HLTV keeps its own layout.
	if game.get("active_page")=="PROFILE":
		var tabs := page.find_child("Profile"+str(game.get("profile_tab"))+"ViewTabs",true,false) as TabContainer
		assert(tabs!=null and tabs.is_visible_in_tree() and tabs.get_tab_count()>1,"Missing profile tabs: "+id)
		tabs.current_tab=1
		await frames()
		page=game.get("page_container")
	var card := page.find_child("PlayerBiographyCard",true,false) as Control
	assert(card != null and card.is_visible_in_tree(),"Biography card missing: "+id)
	assert(card.get_meta("biography_id")==id and card.get_meta("biography_kind")==kind)
	var body := card.find_child("PlayerBiography",true,false) as Label
	assert(body != null)
	var expected: String = Bio.describe({"id":id},language)["text"]
	var assembled := body.text
	var next := card.find_child("TextNext",true,false) as Button
	if next!=null:
		while not next.disabled:
			next.pressed.emit()
			await frames()
			assembled+=body.text
		var prev := card.find_child("TextPrevious",true,false) as Button
		while not prev.disabled: prev.pressed.emit()
		await frames()
	assert(assembled==expected,"Biography pagination lost text")
	assert(body.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART)
	assert(body.size.x>100 and body.size.y>=body.get_line_height())
	assert((card.find_child("BiographySource",true,false)!=null)==(kind in ["VERIFIED","REFERENCE"] and not str(Bio.describe({"id":id},language).get("source","")).is_empty()))
	var scroll: ScrollContainer = game.get("page_scroll")
	scroll.ensure_control_visible(card)
	await frames()
	assert(not scroll.get_h_scroll_bar().visible,"Horizontal scroll at "+shot)
	assert(card.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0,"Biography card exceeds viewport at "+shot)
	if DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png("res://test-output/"+shot+".png")==OK)
	print("PROFILE OK: ",id," ",kind," ",language," ",root.size," card=",card.size," text=",body.size)

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var folder := "user://lore_ui_%d" % Time.get_ticks_usec()
	saves.set("slot_directory",folder)
	saves.set("legacy_path",folder.path_join("no_legacy.json"))
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))==OK)
	var file := FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"LoreQA","elo":1550,"day":12}))
	file.close()
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	menu.set("settings_path",folder.path_join("settings.cfg"))
	menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu)
	current_scene=menu
	var deadline := Time.get_ticks_msec()+30000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline: await process_frame
	assert(bool(menu.get("menu_boot_complete")))
	menu.call("_open_slot",1)
	deadline=Time.get_ticks_msec()+120000
	while current_scene==menu and Time.get_ticks_msec()<deadline: await process_frame
	assert(current_scene!=menu and current_scene!=null)
	game=current_scene as Control
	assert(bool(game.get("startup_complete")))
	await preload("res://tests/career_computer.gd").enter(self)
	game.set("clock_running",false)
	game.call("_set_ui_preferences","ru",1.0,false,false)
	root.mode=Window.MODE_WINDOWED
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1280,720)
	await frames()
	var verified_id := ""
	var fiction_id := ""
	var career: Dictionary = game.get("career")
	for player in career.get("faceit_players",[]):
		if not player is Dictionary: continue
		var candidate := str(player.get("id",""))
		if candidate.is_empty() or candidate.begins_with("npc_alt_") or bool(player.get("is_alias",false)): continue
		var kind := str(Bio.describe({"id":candidate},"ru").get("kind",""))
		if kind=="VERIFIED" and verified_id.is_empty(): verified_id=candidate
		elif kind=="FICTION" and fiction_id.is_empty(): fiction_id=candidate
		if not verified_id.is_empty() and not fiction_id.is_empty(): break
	assert(not verified_id.is_empty() and not fiction_id.is_empty(),"World must provide verified and fictional primary biographies")
	var browser := game.get("browser_shell") as Control
	browser.call("open_site","home")
	game.call("_open_profile",verified_id)
	await verify(verified_id,"VERIFIED","ru","lore-career-real-1280")
	game.call("_open_profile",fiction_id)
	await verify(fiction_id,"FICTION","ru","lore-career-fiction-1280")
	browser.call("open_site","faceit")
	var login := game.find_child("FaceitLogin_main",true,false) as Button
	assert(is_instance_valid(login) and not login.disabled and login.is_visible_in_tree())
	login.pressed.emit()
	assert(not game.get("faceit_login_required"))
	game.call("_open_profile","npc_900000")
	assert(game.get("active_page")=="PROFILE" and game.get("profile_id")=="npc_900000")
	await verify("npc_900000","VERIFIED","ru","lore-faceit-real-1280")
	# The Social profile tab is intentionally visible for the controlled player;
	# unrelated NPC profiles may hide it until a FACEIT connection exists.
	game.call("_open_profile","you")
	var tab: Button = null
	for node in game.find_children("*","Button",true,false):
		if node.has_meta("profile_tab") and node.get_meta("profile_tab")=="SOCIAL":
			tab=node
			break
	assert(tab!=null,"Controlled-player profile must expose the Social tab")
	tab.pressed.emit()
	await frames()
	assert(str(game.get("profile_tab"))=="SOCIAL","Social profile navigation did not open")
	game.call("_set_ui_preferences","en",1.0,false,false)
	root.size=Vector2i(1920,1080)
	await frames()
	# The preference change rebuilds the shell, so the former browser is freed.
	browser=game.get("browser_shell") as Control
	assert(is_instance_valid(browser))
	browser.call("open_site","home")
	game.call("_open_profile","npc_0030")
	await verify("npc_0030","VERIFIED","en","lore-career-real-1920")
	game.call("_show_page","PRO_STATS")
	await frames()
	var portal: Control = game.get("page_container").find_child("ProStatisticsPortal",true,false)
	assert(portal!=null)
	var roster_tab := portal.find_child("ProStatsTab_roster",true,false) as Button
	assert(roster_tab!=null)
	roster_tab.pressed.emit()
	await frames()
	var c: Dictionary=game.get("career")
	var roster := Stats.roster(c)
	assert(not roster.is_empty())
	var target: Dictionary = {}
	for member in roster:
		var b := portal.find_child("HLTVPlayer_"+str(member["id"]),true,false) as Button
		if b!=null and b.is_visible_in_tree():
			target=member
			b.pressed.emit()
			break
	assert(not target.is_empty())
	var target_id := str(target["id"])
	await verify(target_id,str(Bio.describe({"id":target_id},"en")["kind"]),"en","lore-hltv-1920")
	portal=game.get("page_container").find_child("ProStatisticsPortal",true,false) as Control
	assert(is_instance_valid(portal))
	var back := portal.find_child("HLTVBack",true,false) as Button
	assert(back!=null)
	back.pressed.emit()
	await frames()
	assert(game.get("page_container").find_child("PlayerBiographyCard",true,false)==null)
	var restored := game.get("page_container").find_child("HLTVPlayer_"+target_id,true,false) as Button
	assert(restored!=null and restored.is_visible_in_tree(),"HLTV Back did not restore roster")
	game.queue_free()
	await process_frame
	saves.call("leave_slot")
	assert(saves.call("delete_slot",1))
	print("PASS: actual game menu, career and FACEIT profiles, social tabs, HLTV roster navigation, bilingual biography and responsive layout")
	quit()
