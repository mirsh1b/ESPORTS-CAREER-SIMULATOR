extends SceneTree

const Routes=preload("res://scripts/browser_shell/routes.gd")
var game: Control
var phase: String
var count:=0
var worst:=0.0
var slowest: String

func _initialize()->void:
	_run.call_deferred()

func _measure(key: String,cb: Callable)->void:
	var t:=Time.get_ticks_usec()
	cb.call()
	var built:=Time.get_ticks_usec()
	await process_frame
	var first:=Time.get_ticks_usec()
	await process_frame
	var last:=Time.get_ticks_usec()
	var second:=last
	# Count the entire wait through the first settled content frame.
	# Also report the longest frame, so waiting and freezing are distinct.
	if game.page_container.has_node("SiteLoading"):
		var frames:=0
		var peak:=maxi(first-t,last-first)
		while game.page_container.has_node("SiteLoading") or frames<2:
			await process_frame
			var current:=Time.get_ticks_usec()
			peak=maxi(peak,current-last)
			last=current
			frames+=1
			assert(last-t<30000000,key)
		await process_frame
		var settled:=Time.get_ticks_usec()
		peak=maxi(peak,settled-last)
		last=settled
		print("LOAD ",key," frames=",frames+3," peak_frame_ms=",peak/1000.0," total_ms=",(last-t)/1000.0)
	count+=1
	var total:=(last-t)/1000.0
	if total>worst:
		worst=total
		slowest=key
	assert(is_instance_valid(game.page_container) and not game.active_page.is_empty(),key)
	print("NAV ",phase," ",key," ",game.active_page," %.2f %.2f %.2f %.2f"%[(built-t)/1000.0,(first-built)/1000.0,(second-first)/1000.0,(last-t)/1000.0])
	await process_frame

func _sections() -> void:
	var prefix: String=game.active_page
	for key in game.page_sections.keys():
		await _measure(prefix+"/"+key,game._select_page_section.bind(key))
		assert(game.page_sections[key].visible,key)
		if prefix=="MARKET" and key=="FINANCE":
			var pager=game.page_sections[key].find_child("MarketLedgerList",true,false)
			assert(is_instance_valid(pager) and pager.body.get_child_count()<=14)
			if pager.page_count>1:
				await _measure("ledger/last",pager.select_page.bind(pager.page_count-1))
				assert(pager.next.disabled and not pager.previous.disabled and pager.body.get_child_count()>0)
				await _measure("ledger/first",pager.select_page.bind(0))
				assert(pager.previous.disabled and not pager.next.disabled)

func _start_game()->void:
	var path:="user://nav_%d.json"%Time.get_ticks_usec()
	var saves:=root.get_node("SaveManager")
	saves.set("save_path",path)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"player_name":"MenuQA","elo":1550,"day":12,"role_choice_confirmed":true,"preferred_role":"ENTRY"}))
	file.close()
	root.size=Vector2i(1920,1080)
	game=load("res://scenes/main.tscn").instantiate()
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+90000
	while not game.startup_complete:
		if game.startup_finished or Time.get_ticks_msec()>deadline:
			quit(1)
			return
		await process_frame
	game.clock_running=false
	game.call("_set_ui_preferences","ru",1.0,false,false)
	Engine.max_fps=0
	for i in 4: await process_frame

func _run()->void:
	await _start_game()
	if not is_instance_valid(game) or not game.startup_complete: return
	var browser: Control=game.browser_shell
	var args:=OS.get_cmdline_user_args()
	var tag:=args[0] if not args.is_empty() else "cold"
	var cycles:=1 if tag.ends_with("-once") else 3
	if tag.begins_with("warm"):
		# Normal graphical startup schedules both jobs. Headless defaults to cold.
		var loader=load("res://scripts/career_ui/views.gd").new()
		var art=load("res://scripts/career_ui/ladder_art_warmup.gd").new(game.career)
		game.add_child(loader)
		game.add_child(art)
		while is_instance_valid(loader) or is_instance_valid(art): await process_frame
		print("PREFETCH scripts=",preload("res://scripts/career_ui/views.gd")._scripts.size())
	print("MENU roster=",game.career.faceit_players.size()," window=",root.size," ms: build frame1 frame2 total")
	for cycle in cycles:
		phase=tag+str(cycle)
		worst=0.0
		for site in Routes.SITES:
			await _measure("site/"+site,browser.open_site.bind(site))
			# A remembered browser tab may open a subpage such as the calendar.
			if game.active_page!=Routes.SITES[site][0]:
				await _measure("landing/"+site,game._show_page.bind(Routes.SITES[site][0]))
			assert(game.active_page==Routes.SITES[site][0],site)
			if site=="my-career":
				var mc=game.page_container.find_child("MyCareer",true,false)
				for k in [1,2,3,4,5,6,0]:
					await _measure("mine/"+str(k),mc._switch.bind(k))
					assert(mc.tab==k and mc.page.get_child_count()>0)
			if site=="cs-updates":
				for tab in Routes.VIEW_ENUMS.cs_update_tab:
					await _measure("updates/"+tab,game._select_cs_update.bind(tab,-1))
			if site=="faceit":
				var login:=game.page_container.find_child("FaceitLogin_main",true,false) as Button
				if is_instance_valid(login):
					await _measure("login",func(): login.pressed.emit())
				assert(not game.faceit_login_required)
				for tab in Routes.VIEW_ENUMS.faceit_tab:
					await _measure("faceit/"+tab,game._set_faceit_tab.bind(tab))
				for tab in ["LADDER","STATS","LIVE","FACEIT_SEASON","FACEIT_MONTHLY"]:
					await _measure(tab,game._show_page.bind(tab))
					if tab=="STATS": await _sections()
				for tab in Routes.VIEW_ENUMS.profile_tab:
					await _measure("profile/"+tab,game._open_profile.bind("you",tab))
				for tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","FILTERS","RIVALS","PARTNERS"]:
					await _measure("friends/"+tab,game._open_faceit_social.bind(tab))
			if site=="messages":
				for tab in ["COMMUNITY","LINK_PROFILE","GROUPS","LINK_GUIDE","LINK_DM","LINK_HQ","LINK_PEOPLE","LINK_FRIENDS","LINK_REQUESTS"]:
					await _measure("link/"+tab,game._set_social_tab.bind(tab))
			if site=="aim":
				for tab in Routes.VIEW_ENUMS.aim_tab:
					await _measure("aim/"+tab,game._aim_switch_tab.bind(tab))
			if site=="cybershoke":
				for tab in Routes.VIEW_ENUMS.dm_tab:
					await _measure("dm/"+tab,game._dm_tab.bind(tab))
			if site=="darknet":
				var page: Control=game.find_child("DarknetPage",true,false)
				for key in page.desktop.SECTIONS:
					if key!="report":
						await _measure("darknet/"+key,page.desktop.go.bind(key))
			if site=="scene":
				if cycle==0:
					# Exercise the last page even on a newly generated, empty ledger.
					var clubs: Dictionary=game.career.club_market.clubs
					var selected: String=clubs.keys()[0]
					game.set_meta("market_selected_club",selected)
					var records: Array=clubs[selected].ledger
					while records.size()<90:
						records.append({"day":1,"amount":-records.size(),"category":"operations"})
				for tab in ["CAREER","ROSTER","MARKET","CLUBS","PRO_STATS","TOURNAMENTS","NEWS","AWARDS","CALENDAR","TRAINING"]:
					await _measure(tab,game._show_page.bind(tab))
					await _sections()
		print("CYCLE ",cycle," worst=",slowest," ms=",worst," nodes=",get_node_count()," memory_mb=",OS.get_static_memory_usage()/1048576.0)
	game.queue_free()
	for i in 4: await process_frame
	print("PASS: ",count," menu actions")
	quit()
