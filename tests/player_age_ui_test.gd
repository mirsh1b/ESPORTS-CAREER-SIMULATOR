extends SceneTree
const Age = preload("res://scripts/player_age_ui.gd")
const Data = preload("res://scripts/game_data.gd")
const Choice = preload("res://scripts/role_choice.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const World = preload("res://scripts/faceit_world.gd")
const Consent = preload("res://scripts/link_faceit_connections.gd")
var game: Control

func _initialize() -> void:
	call_deferred("_run")

func settle() -> void:
	for i in range(5): await process_frame

func check_chip(parent: Control, profile: Dictionary, day: int, language: String) -> void:
	assert(is_instance_valid(parent),"Age badge parent is missing")
	if not is_instance_valid(parent): return
	var chip := parent.find_child("PlayerAgeChip",true,false) as Label
	assert(is_instance_valid(chip) and chip.is_visible_in_tree(),"Age badge is missing or hidden")
	if not is_instance_valid(chip): return
	assert(chip.text==Age.caption(profile,day,language) and chip.tooltip_text==Age.hint(profile,day,language))
	assert(parent.get_global_rect().encloses(chip.get_global_rect()))

func check_status_age(game: Control, profile: Dictionary, day: int, language: String) -> void:
	var status := game.find_child("BrowserCareerStatus",true,false) as Label
	assert(is_instance_valid(status),"Career status age label is missing")
	if not is_instance_valid(status): return
	assert(status.text.contains(Age.caption(profile,day,language)),"Career status age caption is stale: "+status.text)

func _run() -> void:
	var fresh := Data.fresh_career()
	assert(Choice.choose(fresh,"RIFLER"))
	fresh["player_name"]="AgeQA"
	Attributes.ensure(fresh)
	var before := fresh.duplicate(true)
	assert(Age.caption(fresh,365,"ru")=="18 лет")
	assert(Age.caption(fresh,366,"ru")=="19 лет")
	assert(Age.caption(fresh,366,"en")=="19 лет","Legacy locale must not restore English age captions")
	assert(Age.hint(fresh,366,"en")==Age.hint(fresh,366,"ru"))
	assert(Age.caption(fresh,1+int((Time.get_unix_time_from_datetime_string("2029-12-01T00:00:00")-Attributes.EPOCH)/86400),"ru")=="21 год")
	var birthday_22 := 1+int((Time.get_unix_time_from_datetime_string("2030-12-01T00:00:00")-Attributes.EPOCH)/86400)
	assert(Age.caption(fresh,birthday_22-1,"ru")=="21 год")
	assert(Age.caption(fresh,birthday_22,"ru")=="22 года")
	assert(Age.birth_text(fresh,366)=="01.12.2008")
	assert(fresh==before,"Rendering future ages must not mutate skills, data or age")
	var alias := fresh.duplicate(true)
	alias["id"]="npc_alt_qa"
	assert(Age.caption(alias,366,"ru").is_empty() and Age.hint(alias,366,"ru").is_empty())
	assert(Age.caption({"development":{"birth_day":"bad"}},366,"ru").is_empty())
	var estimated := fresh.duplicate(true)
	estimated["development"]["birth_reference_quality"]="ESTIMATED AGE"
	assert(Age.caption(estimated,366,"ru")=="≈19 лет" and Age.birth_text(estimated,366).is_empty())
	var saves := root.get_node("SaveManager")
	var path := "user://age_ui_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	# Load an existing roster with an old player birthday, so all profile
	# views have to use the migrated date before the first calendar tick.
	World.ensure_world(fresh,Callable(),false)
	fresh["development"].erase("player_start_day")
	fresh["development"]["birth_day"]=Attributes.Dates.day_from_date(Vector3i(2010,12,1))
	fresh["development"]["age"]=16
	fresh["development"]["age_exact"]=16.0
	assert(saves.call("save_career",fresh))
	root.mode=Window.MODE_WINDOWED
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1280,720)
	game=(load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	game.set("clock_running",false)
	await settle()
	var c: Dictionary=game.get("career")
	assert(Age.caption(c,1,"ru")=="18 лет" and c["development"]["age"]==18)
	var npc: Dictionary=c["faceit_players"][0]
	var person:=World.profile(c,str(npc["id"]))
	check_status_age(game,c,1,"ru")
	game.call("_open_profile",str(npc["id"]))
	await settle()
	var link_age := game.find_child("LinkPublicAge",true,false) as Label
	assert(link_age!=null and link_age.is_visible_in_tree())
	assert(link_age.text==Age.caption(person,1,"ru") and link_age.tooltip_text==Age.hint(person,1,"ru"))
	assert((link_age.get_parent() as Control).get_global_rect().encloses(link_age.get_global_rect()))
	var browser: Control=game.get("browser_shell")
	browser.call("open_site","faceit")
	await settle()
	var login:=game.find_child("FaceitLogin_main",true,false) as Button
	if login!=null and not login.disabled: login.pressed.emit()
	await settle()
	assert(not game.get("faceit_login_required"))
	# FACEIT is account-scoped: an undisclosed person must not have an age
	# badge. Exercise the actual consent action before testing visible age.
	var npc_id := str(npc["id"])
	var uid := Consent.primary_uid(npc)
	assert(Consent.change_npc(c,npc_id,uid,"DISCONNECT"))
	game.call("_open_profile",npc_id,"FACEIT")
	await settle()
	var hidden_banner := game.find_child("FaceitProfileBanner",true,false) as Control
	assert(is_instance_valid(hidden_banner) and hidden_banner.find_child("PlayerAgeChip",true,false)==null,"Undisclosed FACEIT account leaks age")
	assert(Consent.change_npc(c,npc_id,uid,"CONNECT"))
	assert(Consent.change_npc(c,npc_id,uid,"PUBLISH"))
	for resolution in [Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=resolution
		game.call("_open_profile",str(npc["id"]),"FACEIT")
		await settle()
		check_chip(game.find_child("FaceitProfileBanner",true,false),person,1,"ru")
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
		game.call("_show_page","LADDER")
		await settle()
		assert(not game.find_children("LadderPlayerAge*","Label",true,false).is_empty())
		assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	browser.call("open_site","home")
	game.call("_show_page","OVERVIEW")
	c["day"]=366
	game.call("_refresh_clock")
	assert((game.find_child("BrowserCareerStatus",true,false) as Label).text.contains("19 лет"))
	game.call("_show_page","OVERVIEW")
	await settle()
	check_status_age(game,c,366,"ru")
	game.call("_set_ui_preferences","en",1.0,false,false)
	await settle()
	assert(game.get("ui_language")=="ru","Legacy English preference must be ignored")
	assert((game.find_child("BrowserCareerStatus",true,false) as Label).text.contains("19 лет"))
	check_status_age(game,c,366,"en")
	print("PASS: age captions, birthday, no mutation, hidden alias, estimates, career and FACEIT profile, ladder, responsive sizes, Russian-only locale")
	game.queue_free()
	await process_frame
	root.get_node("Soundtrack").call("shutdown")
	quit()
