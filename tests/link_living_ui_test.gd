extends SceneTree

const G=preload("res://scripts/link_group_store.gd")
const L=preload("res://scripts/link_living_groups.gd")
const C=preload("res://scripts/link_channel_store.gd")
const Inbox=preload("res://scripts/link_private_inbox.gd")
const P=preload("res://scripts/npc_parties.gd")
const D=preload("res://scripts/social_dialogue.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const A=preload("res://scripts/faceit_accounts.gd")
const World=preload("res://scripts/faceit_world.gd")
const Batch=preload("res://scripts/npc_match_batch.gd")
const Sim=preload("res://scripts/match_simulator.gd")

func _initialize() -> void: call_deferred("_run")

func _shot(name: String) -> void:
	for n in range(4): await process_frame
	await create_timer(0.25).timeout
	if DisplayServer.get_name()!="headless" and OS.has_environment("LINK_SHOT_DIR"):
		root.get_texture().get_image().save_png(OS.get_environment("LINK_SHOT_DIR").path_join(name))

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://link_living_ui_%d.json"%Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	file.store_string(JSON.stringify({"player_name":"r0okie","elo":1550,"day":12,"role_choice_confirmed":true,"preferred_role":"ENTRY"}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1600,900)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var startup_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=startup_deadline:
			push_error("LINK UI career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	game.set("clock_running",false)
	await process_frame
	var c: Dictionary=game.get("career")
	var browser := game.get("browser_shell") as Control
	assert(C.register(c,"r0okie"))
	browser.call("_address_entered","next-round.local/link")
	if not A.signed_in(c):
		browser.call("open_site","faceit")
		game.call("_faceit_transition","switch","main")
		browser.call("_address_entered","next-round.local/link")
	var people: Array=[]
	for p in c["faceit_players"]:
		if L.eligible(p) and int(p["elo"])>=500 and int(p["elo"])<2300: people.append(p)
		if people.size()==9: break
	assert(people.size()==9)
	var a: Dictionary=people[0]
	var b: Dictionary=people[1]
	var ids: Array=[str(a["id"]),str(b["id"])]
	ids.sort()
	# Fixture establishes a prior friendship; the next result uses the actual
	# round simulator, not a prewritten fake scoreboard.
	for n in range(6): P.interact(a,b,11,1,true,true)
	var social := Rules.social(c)
	for id in ids:
		assert(Inbox.send(c,"you","Привет из LINK",id))
		Inbox.mark_read(c,id)
		assert(Inbox.send(c,id,"Привет из профиля LINK"))
		Inbox.mark_read(c,"you",id)
		assert(Inbox.reciprocal(c,"you",id))
		Inbox.state(c)["bonds"][id]={"trust":75,"tension":0}
		if not id in social["friends"]: social["friends"].append(id)
		D.bond(social,id)["trust"]=75
	# A private group also requires mutual LINK contacts between both NPCs.
	for i in 2:
		var owner: String=ids[i]
		var peer: String=ids[1-i]
		assert(Inbox.send(c,peer,"Привет из LINK",owner))
		Inbox.mark_read(c,owner,peer)
		Inbox.state(c,owner).bonds[peer]={"trust":70,"tension":0}
	for i in 2:
		assert(Inbox._save_known_npc_contact(c,Inbox.state(c,ids[i]),ids[i],ids[1-i],14060))
	var by_id := {}
	for p in people: by_id[p["id"]]=p
	var job := Batch.job([World.player_profile(c)]+people.slice(0,4),people.slice(4,9),"MIRAGE",142)
	job["lobby"]["party_groups"]=[["you"]+ids]
	# Freeze the same account identities for both matches of the planned session.
	job.lobby._identity_at_start={}
	for id in ids:
		job.lobby._identity_at_start[id]={"slot":id,"operator_id":id,"owner_id":id,"account_uid":"faceit_primary_"+id}
	var result := Sim.new().simulate_match(c,"MIRAGE",142,job["lobby"])
	var key := "group:npc:"+str(ids).sha256_text().left(24)
	var first := ""
	for n in range(2000):
		var probe := "ui-living-%d"%n
		if posmod((probe+key+"/found").hash(),100)<L.FOUND_CHANCE and posmod((probe+key+"/plan").hash(),100)<35: first=probe; break
	assert(not first.is_empty())
	G.observe(c,first,result,by_id,12,1080)
	assert(G.pending(c,key))
	(game.find_child("LinkGroupsNav",true,false) as Button).pressed.emit()
	(game.find_child("LinkRoom_"+key.replace(":","_"),true,false) as Button).pressed.emit()
	assert(game.find_child("LinkGroupInput",true,false)==null and game.find_child("LinkGroupAccept",true,false)!=null)
	await _shot("link_living_invite.png")
	(game.find_child("LinkGroupAccept",true,false) as Button).pressed.emit()
	assert(G.allowed(c,key) and G.messages(c,key).is_empty())
	c["day"]=13
	c["calendar"]["minute"]=1140
	var second := ""
	for n in range(2000):
		var probe := "ui-living-next-%d"%n
		if posmod((probe+"/link-groups").hash(),100)<8: second=probe; break
	assert(not second.is_empty())
	var next := Sim.new().simulate_match(c,"MIRAGE",143,job["lobby"])
	assert(G.observe(c,second,next,by_id,13,1140))
	assert(G.state(c)["groups"][key]["plan"]["status"]=="PLAYED")
	game.call("_set_social_tab","GROUPS")
	assert(game.find_child("LinkGroupLeave",true,false)!=null and game.find_child("LinkGroupInvite",true,false)==null)
	var seq := int(G.messages(c,key).back()["seq"])
	var action := game.find_child("LinkGroupMessageActions_%d"%seq,true,false) as MenuButton
	assert(action!=null)
	action.get_popup().id_pressed.emit(1)
	assert(G.message_by_seq(c,key,seq)["reaction"]=="+1")
	action=game.find_child("LinkGroupMessageActions_%d"%seq,true,false) as MenuButton
	assert(action.get_popup().is_item_checked(action.get_popup().get_item_index(1)))
	assert(not action.get_popup().is_item_checked(action.get_popup().get_item_index(2)))
	action.get_popup().id_pressed.emit(0)
	var input := game.find_child("LinkGroupInput",true,false) as LineEdit
	input.text="GG, хорошая карта!"
	input.text_changed.emit(input.text)
	(game.find_child("LinkGroupSend",true,false) as Button).pressed.emit()
	assert(G.messages(c,key).back()["reply_to"]["seq"]==seq)
	await _shot("link_living_group.png")
	var search := game.find_child("LinkGroupHistorySearch",true,false) as LineEdit
	search.text_changed.emit("no_match_9888")
	var history := game.find_child("LinkGroupHistory",true,false) as ScrollContainer
	for child in history.get_child(0).get_children():
		var control := child as Control
		if control != null: assert(not control.visible)
	search.text_changed.emit("")
	root.size=Vector2i(1280,720)
	game.call("_set_social_tab","GROUPS")
	await _shot("link_living_compact.png")
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	(game.find_child("LinkGroupLeave",true,false) as Button).pressed.emit()
	assert(not G.allowed(c,key))
	# Display only actionable career mail, not a fictional offer generator.
	var mail := preload("res://scripts/player_mail.gd")
	var contract := preload("res://scripts/career_contract_data.gd").state(c)
	var expires := int(c["day"])+5
	var offer := {"tag":"NAVI","expires":expires}
	contract["invitations"].append(offer)
	mail.send(c,"living-ui-trial","TRIAL","NAVI","TRIAL_INVITE","","NAVI",expires,-1,offer)
	game.call("_set_social_tab","LINK_HQ")
	var opportunities := game.find_child("LinkHQCareerMail",true,false) as Button
	assert(opportunities!=null and opportunities.text.contains("(1)"))
	await _shot("link_living_hq.png")
	contract["invitations"].erase(offer)
	game.call("_set_social_tab","LINK_HQ")
	opportunities=game.find_child("LinkHQCareerMail",true,false) as Button
	assert(opportunities!=null and opportunities.text.contains("(0)"))
	opportunities.pressed.emit()
	assert(game.get("active_page")=="INBOX")
	print("PASS LINK living UI: actual simulated result, invite, join, plan result, reactions, quote, search, compact layout, leave")
	game.queue_free()
	await process_frame
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"): music.call("shutdown")
	quit()
