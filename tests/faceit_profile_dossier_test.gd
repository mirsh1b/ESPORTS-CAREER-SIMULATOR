extends SceneTree

const Consent=preload("res://scripts/link_faceit_connections.gd")
var game: Control
func _initialize() -> void: call_deferred("_run")
func frames() -> void:
	var deadline:=Time.get_ticks_msec()+20000
	while game.page_container.get_node_or_null("SiteLoading")!=null and Time.get_ticks_msec()<deadline:
		await process_frame
	for i in 6: await process_frame

func check_navigation() -> bool:
	if not ok(game.faceit_workspace and game.active_page=="PROFILE","profile stays on FACEIT"):return false
	for key in ["FaceitSearch","FaceitNavPROFILE","FaceitNavPLAY","FaceitTopAccount"]:
		var control:=game.find_child(key,true,false) as Control
		if not ok(is_instance_valid(control) and control.is_visible_in_tree() and control.size.x>0,"visible "+key):return false
	return ok(game.find_child("FaceitDossierSiteMenu",true,false)==null,"no secondary site menu")

func ok(value: bool,step: String) -> bool:
	if not value:
		push_error("DOSSIER: "+step)
		quit(1)
	return value
func shot(stem: String) -> void:
	var dest:=OS.get_environment("DOSSIER_SHOTS")
	if dest.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dest.path_join(stem+".png"))
var os_pointer:=OS.get_environment("DOSSIER_POINTER")=="1"

func request(data: Dictionary) -> bool:
	var path:=OS.get_environment("DOSSIER_SHOTS").path_join("pointer.json")
	var req:=FileAccess.open(path,FileAccess.WRITE)
	if not ok(req!=null,"write local QA request"): return false
	req.store_string(JSON.stringify(data))
	req.close()
	var deadline:=Time.get_ticks_msec()+6000
	while FileAccess.file_exists(path) and Time.get_ticks_msec()<deadline: await process_frame
	return ok(not FileAccess.file_exists(path),"X11 driver acknowledged "+str(data.op))

func tap(node: Control, local: Vector2=Vector2(-1,-1)) -> bool:
	if not ok(is_instance_valid(node) and node.is_visible_in_tree(),"visible pointer target"):return false
	if node is BaseButton and not ok(not node.disabled,"enabled "+str(node.name)):return false
	if not os_pointer:
		if node is BaseButton: node.pressed.emit()
		return true
	var parent:=node.get_parent()
	while parent!=null:
		if parent is ScrollContainer:
			(parent as ScrollContainer).ensure_control_visible(node)
			await frames()
		parent=parent.get_parent()
	var point:=node.get_global_transform()*(node.size*.5 if local.x<0 else local)
	var physical:=root.get_stretch_transform()*point+Vector2(root.position)
	if not await request({"op":"hover","where":[roundi(physical.x),roundi(physical.y)]}):return false
	var deadline:=Time.get_ticks_msec()+3500
	var hovered:=root.gui_get_hovered_control()
	while (hovered==null or (hovered!=node and not node.is_ancestor_of(hovered))) and Time.get_ticks_msec()<deadline:
		await process_frame
		hovered=root.gui_get_hovered_control()
	if not ok(hovered==node or (hovered!=null and node.is_ancestor_of(hovered)),"hover "+str(node.name)+" saw "+str(hovered)+" at "+str(physical)):return false
	var ident:=str(node.name)
	var evidence:={"down":false,"up":false,"pressed":false}
	if node is BaseButton:
		node.button_down.connect(func():evidence.down=true,CONNECT_ONE_SHOT)
		node.button_up.connect(func():evidence.up=true,CONNECT_ONE_SHOT)
		node.pressed.connect(func():evidence.pressed=true,CONNECT_ONE_SHOT)
	if not await request({"op":"click"}):return false
	await frames()
	if evidence.down and not ok(evidence.up and evidence.pressed,"complete X11 click "+ident):return false
	print("DOSSIER_POINTER_OK ",ident)
	return true

func tab_at(views: TabContainer,i: int) -> bool:
	if not os_pointer:
		views.current_tab=i
		await frames()
		return true
	var bar:=views.get_tab_bar()
	bar.ensure_tab_visible(i)
	await frames()
	if not await tap(bar,bar.get_tab_rect(i).get_center()):return false
	return ok(views.current_tab==i,"physical tab "+str(i))



func assert_caption(control: Control) -> bool:
	if not is_instance_valid(control): return ok(false,"missing caption")
	if not control.is_visible_in_tree():return true
	var font:=control.get_theme_font("font")
	var layout_width:=control.size.x
	if control is Button: layout_width-=control.get_theme_stylebox("normal").get_minimum_size().x
	var caption:=str(control.get("text"))
	var need:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size")).x
	print("DOSSIER_CAPTION ",control.name," usable=",layout_width," need=",need," text=",caption)
	return ok(layout_width+2>=need,"visible "+str(control.name))

func _run() -> void:
	var sandbox: String="user://dossier-synthetic-%s.json"%Time.get_ticks_usec()
	var save:=root.get_node("SaveManager")
	save.set("save_path",sandbox)
	var fixture:=FileAccess.open(sandbox,FileAccess.WRITE)
	if not ok(fixture!=null,"synthetic career"): return
	fixture.store_string(JSON.stringify({"player_name":"DossierQA","day":12,"elo":2146,"role_choice_confirmed":true,"preferred_role":"AWP"}))
	fixture.close()
	root.mode=Window.MODE_WINDOWED
	var width:=int(OS.get_environment("DOSSIER_WIDTH"))
	if width<=0: width=1920
	# Keep production logical canvas and scaling policy.
	root.size=Vector2i(width,1440 if width==2560 else 1080 if width>=1800 else 720 if width>=1000 else 900)
	game=(load("res://scenes/main.tscn") as PackedScene).instantiate()
	game.set("preferences_path",sandbox+".cfg")
	root.add_child(game)
	while not game.get("startup_complete"):
		if not ok(not bool(game.get("startup_finished")),"native startup"): return
		await process_frame
	game.call("_set_ui_preferences","ru",1.0,false,false)
	game.set("clock_running",false)
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(width,1440 if width==2560 else 1080 if width>=1800 else 720 if width>=1000 else 900)
	await frames()
	if os_pointer:
		if not await request({"op":"focus","window":DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,0)}):return
	var c: Dictionary=game.get("career")
	var browser: Control=game.get("browser_shell")
	browser.call("open_site","faceit")
	await frames()
	var sign:=game.find_child("FaceitLogin_main",true,false) as Button
	if sign!=null and not sign.disabled:
		if not await tap(sign):return
	await frames()
	if not ok(not bool(game.get("faceit_login_required")),"faceit login"): return
	if not await tap(game.find_child("FaceitNavPROFILE",true,false)):return
	await frames()
	if not check_navigation():return
	var play:=game.find_child("FaceitFirstPlay",true,false) as Button
	if not ok(play!=null and game.find_child("ProfileHudRatingChart",true,false)==null,"empty profile without fictitious results"):return
	await shot("first-"+str(width))
	if not await tap(play):return
	await frames()
	if not ok(game.active_page=="FACEIT" and game.faceit_tab=="PLAY","return to matchmaking"):return
	if not await tap(game.find_child("FaceitNavPROFILE",true,false)):return
	await frames()
	if not check_navigation():return
	if not await tap(game.find_child("FaceitNavPLAY",true,false)):return
	await frames()
	if not ok(game.active_page=="FACEIT" and game.faceit_tab=="PLAY","sidebar opens matchmaking from profile"):return
	print("PROFILE_EMPTY_OK ",width)
	# The synthetic history lives only inside this fresh isolated save.
	var history: Array=c.get("faceit_history",[])
	for i in 20:
		history.append({"map":["MIRAGE","ANUBIS","INFERNO"][i%3],"kills":12+i%9,"deaths":8+i%6,"rounds":20,"assists":4,"headshots":3,"won":i%3!=0,"rating":0.65+i%7*.17,"score":"13:7" if i%3!=0 else "7:13","day":1})
	c["faceit_history"]=history
	c["matches"]=history.size()
	var source:=history.duplicate(true)
	var day:=int(c.day)
	var nav:=game.find_child("FaceitNavPROFILE",true,false) as Button
	if not await tap(nav):return
	await frames()
	if not check_navigation():return
	var page: Control=game.get("page_container")
	var title:=page.find_child("FaceitDossierPageTitle",true,false) as Label
	var work:=page.find_child("FaceitDossierWorkspace",true,false) as Control
	var rail:=page.find_child("FaceitDossierPassport",true,false) as Control
	var views:=page.find_child("ProfileFACEITViewTabs",true,false) as TabContainer
	if not ok(work!=null and rail!=null and title!=null and views!=null,"all dossier regions"): return
	var chart:=page.find_child("ProfileHudRatingChart",true,false) as Control
	var map_card:=page.find_child("ProfileMapCard_MIRAGE",true,false) as Control
	if not ok(chart!=null and map_card!=null and page.find_child("ProfileHudMatches",true,false)!=null,"chart, matches, maps"):return
	var toggle:=rail.find_child("FaceitDossierPassportToggle",true,false) as Button
	if toggle.visible:
		if os_pointer:
			if not await tap(toggle):return
		else:toggle.button_pressed=true
		await frames()
	var portrait:=rail.find_child("ProfileHudPortraitFrame",true,false) as Control
	if not ok(is_instance_valid(portrait) and portrait.is_visible_in_tree(),"account portrait reachable"):return
	for named in ["ProfileHudElo","ProfileBack","ProfileNickname","FaceitDossierWordmark","CharacterChangeRole","ProfileDossierAllMatches"]:
		if not assert_caption(game.find_child(named,true,false)):return
	if toggle.visible:
		await shot("passport-"+str(width))
		if os_pointer:
			if not await tap(toggle):return
		else:toggle.button_pressed=false
		await frames()
	if not ok(views.get_tab_count()==6 and title.text=="Обзор результатов","own six tabs and overview"):return
	print("DOSSIER_BOUNDS width=",width," physical=",root.size," canvas=",root.content_scale_size," viewport=",root.get_visible_rect()," rail=",rail.get_global_rect()," workspace=",work.get_global_rect()," chart=",chart.get_global_rect()," maps=",map_card.get_global_rect())
	if width<1000:
		var metric:=page.find_child("ProfileHudMetricValue",true,false) as Label
		var m:=page.find_child("ProfileHudMatches",true,false) as Control
		if not ok(m.global_position.y>chart.global_position.y and metric.get_theme_font_size("font_size")>=42,"narrow single-column reading layout"):return
	game.page_scroll.scroll_vertical=0
	await frames()
	await shot("overview-"+str(width))
	if os_pointer:
		var point:=chart.position_for(6,chart.rating_of(chart.samples[6])) as Vector2
		if not await tap(chart,point):return
		var preview:=page.find_child("ProfileHudTrendPreview",true,false)
		if not ok(int(preview.get_meta("match_index",-1))==6 and chart.has_focus(),"clicked graph point"):return
		if not await request({"op":"key","key":"Right"}):return
		await frames()
		if not ok(int(preview.get_meta("match_index",-1))==7,"keyboard selected next real match"):return
		if not await request({"op":"key","key":"Return"}):return
		await frames()
		var modal:=game.get_node_or_null("ProfileMatchDetails") as Window
		if not ok(modal!=null and modal.visible,"details for selected source row"):return
		await shot("selected-match-"+str(width))
		# Use the actual modal's close handler; Escape was delivered to its Window.
		if not await request({"op":"key","key":"Escape"}):return
		await frames()
		if not ok(game.get_node_or_null("ProfileMatchDetails")==null and game.active_page=="PROFILE","return from details"):return
		print("DOSSIER_POINTER_OK graph-keyboard")
	var archive:=page.find_child("ProfileDossierAllMatches",true,false) as Button
	if not await tap(archive):return
	await frames()
	if not ok(views.current_tab==2 and title.text=="История матчей","exact account match archive"):return
	for i in 6:
		if not await tab_at(views,i):return
		game.page_scroll.scroll_vertical=0
		await frames()
		if not ok(views.get_current_tab_control().is_visible_in_tree(),"reachable tab "+str(i)):return
		if i==2:
			var first_row: Button
			for hit in views.get_current_tab_control().find_children("ProfileMatchRow*","Button",true,false):
				if hit.is_visible_in_tree():
					first_row=hit
					break
			if not ok(first_row!=null and first_row.is_visible_in_tree(),"visible latest archived match"):return
			var prev_end: float=-1
			for key in ["Score","KD","Rating"]:
				var value:=first_row.find_child("DossierHistory"+key,true,false) as Label
				if not assert_caption(value):return
				if not ok(value.global_position.x>=prev_end+5,"separate archive statistic "+key):return
				prev_end=value.get_global_rect().end.x
		if i==5:
			var actions:=page.find_children("Dossier*Role_*","Button",true,false)
			if not ok(not actions.is_empty(),"training role actions available"):return
			for action in actions:
				if not assert_caption(action):return
		if not check_navigation():return
		var defects:=preload("res://scripts/interface_ui.gd").layout_defects(page)
		if not ok(defects.is_empty(),"profile layout %d: %s"%[i,defects]):return
		if not ok(page.size.x<=game.page_scroll.size.x+1,"profile within workspace"):return
		if i==4:
			for group in ["FRIENDS","FOLLOWERS"]:
				var action:=page.find_child("DossierRelation"+group,true,false) as Button
				if not ok(action!=null and action.is_visible_in_tree(),"connection directory "+group):return
		print("PROFILE_TAB_OK ",i," ",width)
		await shot("tab-"+str(i)+"-"+str(width))
	var buttons:=game.find_child("ProfileTabs",true,false)
	for key in ["MODES","CHEMISTRY","FACEIT"]:
		var next_button: Button
		for candidate in buttons.get_children():
			if candidate is Button and candidate.get_meta("profile_tab","")==key:next_button=candidate
		if not await tap(next_button):return
		await frames()
		if not ok(game.get("profile_tab")==key and page.find_child("FaceitDossierPassport",true,false)!=null,key+" retained passport"):return
		if not check_navigation():return
		await shot("route-"+key+"-"+str(width))
		buttons=game.find_child("ProfileTabs",true,false)
	var npc: Dictionary=c["faceit_players"][0]
	var id:=str(npc["id"])
	var original_name:=str(npc.name)
	npc.name="ОченьДлинныйНикИгрокаДляПроверкиИнтерфейса"
	var uid:=Consent.primary_uid(npc)
	Consent.change_npc(c,id,uid,"DISCONNECT")
	game.call("_open_profile",id,"FACEIT")
	await frames()
	if not ok(page.find_child("PlayerAgeChip",true,false)==null and page.find_child("ProfileTalentBadge",true,false)==null and game.find_child("ProfileChemistry",true,false)==null,"no hidden personal identity"):return
	if not check_navigation():return
	var nick:=page.find_child("ProfileNickname",true,false) as Label
	if not ok(nick!=null and nick.tooltip_text==npc.name and page.size.x<=game.page_scroll.size.x+1,"full long nickname available"):return
	await shot("private-"+str(width))
	npc.name=original_name
	if width==900:
		var peer: Dictionary={}
		for row in c.faceit_players:
			if row is Dictionary and not row.is_read_only() and Consent.change_npc(c,row.id,Consent.primary_uid(row),"CONNECT") and Consent.change_npc(c,row.id,Consent.primary_uid(row),"PUBLISH"):
				peer=row
				break
		if not ok(not peer.is_empty(),"disclosed synthetic LINK profile"):return
		peer["history"]=source.duplicate(true)
		peer["matches"]=source.size()
		root.size=Vector2i(900,600)
		game.call("_open_profile",str(peer.id),"FACEIT",0)
		await frames()
		var pass_button:=game.find_child("FaceitDossierPassportToggle",true,false) as Button
		if not ok(pass_button!=null and pass_button.visible,"collapsed dossier ready"):return
		pass_button.button_pressed=true
		await frames()
		var source_link:=game.find_child("FaceitProfileLink",true,false) as Button
		if not ok(source_link!=null and source_link.is_visible_in_tree() and not source_link.disabled,"valid public LINK button"):return
		source_link.grab_focus()
		await frames()
		game.page_scroll.scroll_vertical=69
		await frames()
		var saved_scroll:=int(game.page_scroll.scroll_vertical)
		if not ok(saved_scroll>0,"source genuinely scrolled"):return
		source_link.pressed.emit()
		await frames()
		if not ok(game.active_page=="SOCIAL" and str(game.get_meta("link_public_identity",""))==str(peer.id),"source opens correct LINK identity"):return
		if not ok(game.call("_return_from_character_platform","LINK",str(peer.id)),"return command allowed"):return
		await frames()
		var reopened:=game.find_child("FaceitDossierPassportToggle",true,false) as Button
		var focused:=game.find_child("FaceitProfileLink",true,false) as Button
		if not ok(game.active_page=="PROFILE" and game.profile_id==str(peer.id) and reopened!=null and reopened.button_pressed and focused!=null and focused.has_focus() and absi(game.page_scroll.scroll_vertical-saved_scroll)<=1,"return exact expanded passport, LINK focus and nonzero scroll"):return
		print("DOSSIER_LINK_RETURN_OK ",saved_scroll)
	if not ok(int(c.day)==day and history==source,"no day or archive mutation"):return
	if not os_pointer and width==1920 and not await check_match_routes(c,source):return
	print("PASS: integrated FACEIT profile, six tabs, current player's archive, modes, chemistry and hidden identity. ",width)
	quit()

func click_at(node: Control,local: Vector2) -> void:
	var point:=node.get_global_transform_with_canvas()*local
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	root.push_input(motion,true)
	await process_frame
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=point
		event.pressed=down
		root.push_input(event,true)
		await process_frame
	await frames()

func check_match_routes(c: Dictionary,source: Array) -> bool:
	var npc: Dictionary=c.faceit_players[0]
	var history:=source.duplicate(true)
	var board: Array=[]
	for i in 10:
		var player: Dictionary=c.faceit_players[i]
		board.append({"id":player.id,"name":player.name,"team":int(i/5),"kills":13,"deaths":9,"assists":4,"rating":1.5,"elo":2000,"adr":80,"headshots":3})
	history[-1]["news_match"]={"map":"ANUBIS","scoreboard":board,"our_score":13,"enemy_score":7,"rounds":20,"day":1}
	npc.history=history
	npc.matches=history.size()
	game.call("_open_profile",str(npc.id),"FACEIT")
	game.page_scroll.scroll_vertical=0
	await frames()
	var page: Control=game.page_container
	var views:=page.find_child("ProfileFACEITViewTabs",true,false) as TabContainer
	var bar:=views.get_tab_bar()
	await click_at(bar,bar.get_tab_rect(2).get_center())
	if not ok(views.current_tab==2,"pointer opens NPC match history"):return false
	var row:=views.get_current_tab_control().find_child("ProfileMatchRow19",true,false) as Button
	if not ok(row!=null,"latest match row"):return false
	await click_at(row,row.size*.5)
	var back:=page.find_child("ArchiveBack",true,false) as Button
	if not ok(back!=null and game.active_page=="FACEIT","full archive opens"):return false
	await click_at(back,back.size*.5)
	views=page.find_child("ProfileFACEITViewTabs",true,false) as TabContainer
	if not ok(views!=null and views.current_tab==2 and game.profile_id==npc.id,"return to same NPC and tab"):return false
	print("DOSSIER_ARCHIVE_RETURN_OK")
	views.current_tab=0
	game.room_open=true
	await frames()
	var preview:=page.find_child("ProfileHudTrendPreview",true,false) as Control
	await click_at(preview,preview.size*.5)
	var detail:=game.get_node_or_null("ProfileMatchDetails") as Window
	if not ok(detail!=null and detail.visible and detail.find_child("ProfileMatchTeam1",true,false)!=null,"card opens scoreboard over room profile"):return false
	detail.close_requested.emit()
	await frames()
	var recent:=page.find_child("ProfileHudMatches",true,false).find_child("ProfileMatchRow19",true,false) as Button
	if not ok(recent!=null and recent.is_visible_in_tree(),"latest match on overview"):return false
	await click_at(recent,Vector2(120,recent.size.y*.5))
	detail=game.get_node_or_null("ProfileMatchDetails") as Window
	if not ok(detail!=null and detail.visible and detail.find_child("ProfileMatchTeam0",true,false)!=null,"recent match opens from map text"):return false
	detail.close_requested.emit()
	await frames()
	return ok(game.room_open and game.active_page=="PROFILE" and not game.has_meta("faceit_archive_view"),"room retained without stale archive")
