extends SceneTree
const News = preload("res://scripts/personal_news.gd")
const Journal = preload("res://scripts/personal_news_data.gd")
const MatchBoard = preload("res://scripts/news_match_scoreboard.gd")
const Snapshot = preload("res://scripts/news_event_snapshot.gd")

func _initialize() -> void:
	call_deferred("_run")

func _select_filter(body: Control,key: String) -> void:
	var direct := body.find_child("NewsFilter_"+key,true,false) as Button
	if direct!=null and direct.is_visible_in_tree():
		direct.pressed.emit()
		return
	for menu in body.find_children("NewsFilterMenu_*","MenuButton",true,false):
		var popup := (menu as MenuButton).get_popup()
		for i in range(popup.item_count):
			if popup.get_item_metadata(i)==key:
				popup.id_pressed.emit(popup.get_item_id(i))
				return
	assert(false,"Missing news filter "+key)

func _assert_link_rail(game: Control,active: String) -> VBoxContainer:
	var body := game.get("page_container") as Control
	var rail := body.find_child("LinkNavigation",true,false) as VBoxContainer
	assert(rail!=null and rail.is_visible_in_tree())
	assert(body.find_children("LinkNavigation","VBoxContainer",true,false).size()==1)
	for id in ["LinkPrivateNav","LinkPeopleNav","LinkGroupsNav","LinkIdentityNav","LinkGuideNav","LinkSection_CLASSIC","LinkSection_HQ","LinkOpenNEWS","LinkOpenAWARDS","FaceitSocialBack","LinkFaceitRequests"]:
		var button := rail.find_child(id,true,false) as Button
		assert(button!=null and button.is_visible_in_tree(),"Missing LINK item "+id)
		assert(button.focus_mode!=Control.FOCUS_NONE)
		assert(bool(button.get_meta("link_active",false))==(id==active),"Wrong LINK route selection "+id)
	var legacy := game.find_child("CareerNavNEWS",true,false) as Button
	assert(legacy==null or not legacy.is_visible_in_tree(),"Do not render the retired LINK sidebar")
	return rail

func _run() -> void:
	var c := {"day":12,"elo":1010,"matches":1,"faceit_players":[{"id":"friend","name":"Friend"},{"id":"stranger","name":"Stranger"}],"faceit_social":{"friends":["friend"]},"match_archive":[{"number":1,"day":12,"elo":1010,"delta":25,"kills":30,"deaths":10,"assists":3,"map":"MIRAGE","score":"13:6","won":true}],"player_mail":{"messages":[{"id":1,"kind":"INFO","subject":"WELCOME_MAIL"},{"id":2,"kind":"OFFER","subject":"CONTRACT_OFFER","day":12,"expires":15,"sender":"Club"}]},"club_market":{"news":[{"day":11,"id":"friend","kind":"SIGN","from":"FREE","to":"Club"},{"day":11,"id":"stranger","kind":"TRANSFER","from":"A","to":"B"}]},"living_world":{"events":[{"day":11,"id":"friend","text":"Friend: FREE → Club"},{"day":10,"id":"friend","text":"Friend switched role to AWP."}]}}
	var before := c.duplicate(true)
	var rows := News.collect(c)
	assert(c==before,"Feed must not change career data")
	assert(rows.size()==5 and rows[0]["source"]=="MAIL")
	assert(News.collect(c,"PERSONAL").size()==2)
	assert(News.collect(c,"CONTACTS").size()==2)
	assert(News.collect(c,"SCENE").size()==1)
	assert(News.collect(c,"PERSONAL")[1]["milestone"]==1000)
	assert(News.collect({}).is_empty())
	var more := c.duplicate(true)
	more["faceit_players"][0]["history"]=[{"day":-3,"kills":44},{"day":12,"kills":40,"map":"NUKE"}]
	more["faceit_social"]["dm_encounters"]={"friend":{"days":1,"last_day":12,"wins":2,"losses":8}}
	var actual := News.collect(more,"CONTACTS")
	assert(actual.size()==4 and actual[0]["source"]=="NPC_MATCH" and actual[0]["data"]["kills"]==40)
	assert(actual[1]["source"]=="DM" and actual[1]["data"]["wins"]==2)
	var smurf := c.duplicate(true)
	smurf["faceit_accounts"]={"active":"alt","own":{"main":{"data":{"match_archive":[],"faceit_social":{}}}}}
	assert(News.collect(smurf,"PERSONAL").size()==1 and News.collect(smurf,"CONTACTS").is_empty())
	var old := c.duplicate(true)
	old["match_archive"][0].erase("day")
	assert(News.collect(old,"PERSONAL")[1]["day"]==0)
	var saves := root.get_node("SaveManager")
	var path := "user://qa_news_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"NewsQA","elo":1550,"day":12,"role_choice_confirmed":true,"preferred_role":"ENTRY"}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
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
	var career: Dictionary = game.get("career")
	var day := int(career["day"])
	var elo := int(career["elo"])
	var energy := float(career["calendar"]["energy"])
	var mail := preload("res://scripts/player_mail.gd")
	mail.send(career,"qa-news","CAREER","Career office","CAREER_UPDATE","QA test")
	var message: Dictionary = career["player_mail"]["messages"][0]
	# Deep links, in-site clicks and browser history all mount the same full rail.
	var browser := game.get("browser_shell") as Control
	browser.call("_address_entered","from-faceit-to-legend.local/link/awards")
	await process_frame
	await process_frame
	assert(game.get("active_page")=="AWARDS")
	var rail := _assert_link_rail(game,"LinkOpenAWARDS")
	(rail.find_child("LinkOpenNEWS",true,false) as Button).pressed.emit()
	await process_frame
	await process_frame
	var body: Control=game.get("page_container")
	assert(game.get("active_page")=="NEWS" and body.find_child("PersonalNews",true,false)!=null)
	rail=_assert_link_rail(game,"LinkOpenNEWS")
	var remembered := str(game.get_meta("news_selected",""))
	(rail.find_child("LinkIdentityNav",true,false) as Button).pressed.emit()
	await process_frame
	assert(game.get("active_page")=="SOCIAL" and game.get("social_tab")=="LINK_PROFILE")
	_assert_link_rail(game,"LinkIdentityNav")
	browser.call("go",-1)
	await process_frame
	assert(game.get("active_page")=="NEWS" and game.get_meta("news_selected","")==remembered)
	_assert_link_rail(game,"LinkOpenNEWS")
	# Older bookmarks must open the unified setup rather than a standalone page.
	browser.call("_address_entered","from-faceit-to-legend.local/home/news")
	await process_frame
	assert(game.get("active_page")=="NEWS")
	_assert_link_rail(game,"LinkOpenNEWS")
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	var toolbar := body.find_child("NewsFilterToolbar",true,false) as HFlowContainer
	assert(toolbar!=null and toolbar.size.y<=68.0,"Compact news toolbar at 1280x720")
	var keys: Array[String] = []
	# Wide layouts use direct topic buttons; narrow layouts use a popup.
	for item in body.find_children("NewsFilter_*","Button",true,false):
		if not item.is_visible_in_tree(): continue
		var key := str(item.name).trim_prefix("NewsFilter_")
		assert(not keys.has(key),"Duplicate visible filter "+key)
		keys.append(key)
	for menu in body.find_children("NewsFilterMenu_*","MenuButton",true,false):
		var popup := (menu as MenuButton).get_popup()
		for i in range(popup.item_count):
			var id := str(popup.get_item_metadata(i))
			assert(not keys.has(id),"Duplicate filter")
			keys.append(id)
	var expected := ["FRONT"]+News.TOPIC_FILTERS+News.SCOPE_FILTERS+News.JOURNAL_FILTERS
	assert(keys.size()==expected.size(),"All news filters must remain reachable")
	for key in expected:
		assert(keys.has(key),"Missing filter "+key)
		_select_filter(body,key)
		await process_frame
		assert(game.get_meta("news_filter")==key)
	var search := body.find_child("NewsSearch",true,false) as LineEdit
	assert(search!=null)
	search.text="zzzzQA-no-event"
	search.text_submitted.emit(search.text)
	await process_frame
	assert(body.find_child("NewsHero",true,false)==null and game.get_meta("news_query")=="zzzzQA-no-event")
	var clear := body.find_child("NewsSearchClear",true,false) as Button
	clear.pressed.emit()
	await process_frame
	assert(body.find_child("NewsHero",true,false)!=null and game.get_meta("news_query")=="")
	_select_filter(body,"ARCHIVE")
	await process_frame
	assert(game.get_meta("news_filter")=="ARCHIVE")
	_select_filter(body,"ALL")
	await process_frame
	var layout := body.find_child("NewsroomLayout",true,false)
	assert(layout is BoxContainer,"Newsroom must use a horizontal or vertical responsive layout")
	var selection_buttons := body.find_children("NewsSelect*","Button",true,false)
	assert(not selection_buttons.is_empty())
	for item in selection_buttons:
		assert((item as Button).custom_minimum_size.y==News.FEED_ROW_HEIGHT)
		assert((item as Button).clip_contents)
	assert(body.find_child("NewsFeedNavigation",true,false)!=null)
	assert(body.find_child("NewsProvenance",true,false)!=null)
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	if selection_buttons.size()>1:
		var first_button := selection_buttons[0] as Button
		var second_button := selection_buttons[1] as Button
		second_button.pressed.emit()
		await process_frame
		assert(body.find_child("NewsroomLayout",true,false)==layout,"Selection must retain the feed controls")
		assert(second_button.button_pressed and not first_button.button_pressed)
		assert(game.get_node_or_null("NewsEventDialog")==null)
		assert(body.find_child("NewsHero",true,false).get_meta("news_key")==second_button.get_meta("news_key"))
	var key := str(game.get_meta("news_selected",""))
	var first: Dictionary = {}
	for story in News.collect(career):
		if str(story["key"])==key: first=story; break
	assert(not first.is_empty())
	var bookmark := body.find_child("NewsBookmark",true,false) as Button
	assert(bookmark!=null and bookmark.is_visible_in_tree())
	bookmark.pressed.emit()
	await process_frame
	assert(Journal.saved(career,key))
	_select_filter(body,"SAVED")
	await process_frame
	assert(News.collect(career,"SAVED").size()==1)
	var details := body.find_child("NewsDetails",true,false) as Button
	details.pressed.emit()
	await process_frame
	assert(Journal.read(career,key))
	var first_dialog := game.get_node_or_null("NewsEventDialog") as AcceptDialog
	assert(is_instance_valid(first_dialog) and first_dialog.visible)
	News._read_story(game,first)
	assert(game.find_children("NewsEventDialog","AcceptDialog",false,false).size()==1)
	for dialog in game.find_children("*","AcceptDialog",false,false):
		dialog.hide()
		dialog.queue_free()
	_select_filter(body,"UNREAD")
	await process_frame
	assert(News.collect(career,"UNREAD").all(func(row): return row["key"]!=key))
	_select_filter(body,"ALL")
	await process_frame
	var next := body.find_child("NewsNext",true,false) as Button
	if next!=null:
		next.pressed.emit()
		await process_frame
		assert(int(game.get_meta("news_page"))==1)
		var previous := body.find_child("NewsPrevious",true,false) as Button
		previous.pressed.emit()
		await process_frame
		assert(int(game.get_meta("news_page"))==0)
	# News actions are in memory until the common periodic checkpoint.
	game.set("next_autosave_ms",Time.get_ticks_msec()-1)
	game.call("_periodic_checkpoint")
	assert(saves.call("_finish_autosave",true))
	var restored: Dictionary = saves.load_career()
	assert(Journal.saved(restored,key) and Journal.read(restored,key))
	game.set_meta("news_filter","PERSONAL")
	game.set_meta("news_query","QA test")
	game.set_meta("news_page",0)
	game.set_meta("news_selected","")
	game.call("_show_page","NEWS")
	await process_frame
	var action := body.find_child("NewsMail_%d"%int(message["id"]),true,false) as Button
	assert(action!=null and action.is_visible_in_tree())
	action.pressed.emit()
	await process_frame
	assert(game.get("active_page")=="INBOX" and game.get("mail_selected")==int(message["id"]))
	assert(int(career["day"])==day and int(career["elo"])==elo and float(career["calendar"]["energy"])==energy)
	# Search before truncation, not just the first 60 cards in the current filter.
	for i in range(1,101):
		career["player_mail"]["messages"].push_front({"id":1000+i,"day":day,"kind":"CAREER","subject":"CAREER_UPDATE","detail":"QA Ancient Unique Story" if i==1 else "QA Other news"})
	game.set_meta("news_filter","PERSONAL")
	game.call("_open_career_page","NEWS")
	await process_frame
	search=body.find_child("NewsSearch",true,false) as LineEdit
	search.text="aNcient Qa"
	search.text_submitted.emit(search.text)
	await process_frame
	assert(body.find_child("NewsMail_1001",true,false)!=null)
	assert(body.find_child("NewsMail_1100",true,false)==null)
	assert(int(career["day"])==day and int(career["elo"])==elo and float(career["calendar"]["energy"])==energy)
	# Open the specific archived NPC event via its own news action.
	var board := []
	for i in range(10):
		var profile: Dictionary=career["faceit_players"][i]
		var entry := {"id":str(profile["id"]),"name":"Match participant %d"%i,"team":0 if i<5 else 1,"kills":44 if i==0 else 10,"deaths":14,"assists":4}
		if i<8: entry["elo_before"]=1250+i*300
		if i==9: entry["id"]="qa_archived_missing"
		board.append(entry)
	var snapshot := Snapshot.match_card({"map":"MIRAGE","our_score":16,"enemy_score":12,"scoreboard":board})
	assert(snapshot["scoreboard"][0]["elo_before"]==1250)
	# Exercise the small-screen layout directly, independent of OS window
	# scaling or desktop minimum size. Both teams still have five rows.
	var narrow := VBoxContainer.new()
	var probe_dialog := Window.new()
	probe_dialog.add_child(narrow)
	MatchBoard.build(game,probe_dialog,narrow,snapshot,str(board[0]["id"]),680.0)
	assert(narrow.find_child("NewsMatchTeams",true,false) is VBoxContainer)
	assert(narrow.find_children("NewsMatchPlayer*","Button",true,false).size()==10)
	probe_dialog.free()
	var story := {"key":"qa-specific-match","source":"NPC_MATCH","category":"SCENE","day":day,"id":board[0]["id"],"person":"UniqueQAPlayer","priority":5,"data":{"kills":44,"map":"MIRAGE","score":"16:12","news_match":snapshot}}
	assert(Journal.toggle_saved(career,story))
	game.set_meta("news_filter","SAVED")
	game.set_meta("news_query","UniqueQAPlayer")
	game.set_meta("news_page",0)
	game.call("_open_career_page","NEWS")
	await process_frame
	var match_action := body.find_child("NewsDetails",true,false) as Button
	assert(match_action!=null and match_action.text.contains("матч"))
	match_action.pressed.emit()
	await process_frame
	var event := game.find_child("NewsEventDialog",true,false) as AcceptDialog
	assert(event!=null and event.visible)
	for frame in range(6): await process_frame
	assert(event.find_children("MatchroomProfile*","Button",true,false).size()==10)
	assert(not event.find_child("NewsMatchTeams",true,false).is_visible_in_tree())
	(event.find_child("NewsMatchStatsTab",true,false) as Button).pressed.emit()
	for frame in range(6): await process_frame
	var teams := event.find_child("NewsMatchTeams",true,false)
	assert(teams is HBoxContainer)
	var buttons := event.find_children("NewsMatchPlayer*","Button",true,false)
	assert(buttons.size()==10)
	assert(event.find_children("NewsEventTable","Tree",true,false).is_empty())
	var scroll := event.find_child("NewsEventScroll",true,false) as ScrollContainer
	assert(not scroll.get_v_scroll_bar().visible and not scroll.get_h_scroll_bar().visible,"1280x720 scoreboard must fit")
	for i in range(buttons.size()):
		var b := buttons[i] as Button
		assert(b.is_visible_in_tree() and not b.disabled)
		assert(b.get_meta("profile_id")==board[i]["id"])
		assert(b.get_global_rect().end.y<=scroll.get_global_rect().end.y+1)
		var badge := b.find_child("FaceitLevelBadge",true,false)
		var elo_label := b.find_child("NewsMatchElo",true,false) as Label
		if i<8:
			assert(b.get_meta("elo")==1250+i*300 and not b.get_meta("elo_current"))
			assert(badge!=null and int(badge.get_meta("elo"))==1250+i*300)
			assert(elo_label.text==str(1250+i*300))
		elif i==8:
			assert(badge!=null and b.get_meta("elo_current") and elo_label.text.ends_with("*"))
		else:
			assert(badge==null and elo_label.text=="—")
	assert((buttons[0].find_child("NewsMatchKills",true,false) as Label).text=="44")
	assert(Journal.read(career,"qa-specific-match"))
	buttons[9].pressed.emit()
	await process_frame
	var archived := game.get_node_or_null("NewsArchivedPlayer") as AcceptDialog
	assert(is_instance_valid(archived) and archived.visible)
	archived.hide()
	archived.queue_free()
	await process_frame
	News._read_story(game,story)
	await process_frame
	event=game.get_node_or_null("NewsEventDialog") as AcceptDialog
	(event.find_child("NewsMatchStatsTab",true,false) as Button).pressed.emit()
	await process_frame
	buttons=event.find_children("NewsMatchPlayer*","Button",true,false)
	buttons[5].pressed.emit()
	await process_frame
	assert(game.get("active_page")=="PROFILE" and game.get("profile_id")==board[5]["id"])
	assert(game.get_node_or_null("NewsEventDialog")==null)
	game.call("_back_from_profile")
	await process_frame
	assert(game.get("active_page")=="NEWS")
	print("PASS: all ten rows visible, historical/current Elo, level icons, archived fallback and exact profile navigation")
	assert(int(career["day"])==day and int(career["elo"])==elo and float(career["calendar"]["energy"])==energy)
	print("PASS: direct news match navigation with exact ten-player scoreboard")
	# The news action opens the exact simulated release, not today's latest.
	game.set("clock_running",false)
	career["day"]=180
	game.set_meta("news_filter","UPDATES")
	game.set_meta("news_query","")
	game.set_meta("news_page",0)
	game.set_meta("news_selected","")
	game.call("_open_career_page","NEWS")
	await process_frame
	var patch_rows := body.find_children("NewsSelect*","Button",true,false)
	assert(patch_rows.size()>1)
	(patch_rows[1] as Button).pressed.emit()
	await process_frame
	var patch_key := str(game.get_meta("news_selected",""))
	var serial := int(patch_key.trim_prefix("cs-update:"))
	assert(serial>0)
	var patch_action := body.find_child("NewsDetails",true,false) as Button
	assert(patch_action!=null and patch_action.text.contains("Патчноуты"))
	patch_action.pressed.emit()
	await process_frame
	assert(game.get("active_page")=="CS_UPDATES" and int(game.get("cs_update_serial"))==serial)
	assert(Journal.read(career,patch_key))
	assert(body.find_child("CSRelease_%d"%serial,true,false)!=null)
	print("PASS: news opens the exact historical CS2 release")
	game.queue_free()
	await process_frame
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"):
		music.call("shutdown")
		await create_timer(0.2).timeout
	print("PASS: grounded personal news, deduplication, primary account isolation, old saves, navigation and filters")
	quit()
