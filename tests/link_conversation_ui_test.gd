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
	# Career initialization now yields across frames. Wait for the real terminal
	# state, not just Node._ready invocation; fail promptly on an aborted boot.
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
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
	# Seed one deterministic mutual FACEIT bond without relying on spare capacity in the generated world's bond ledger.
	var life_a: Dictionary = a.get("career_life",{})
	var life_b: Dictionary = b.get("career_life",{})
	var bonds_a: Dictionary = life_a.get("social_bonds",{})
	var bonds_b: Dictionary = life_b.get("social_bonds",{})
	var seed_bond := {"trust":40,"tension":0,"games":0,"wins":0,"conflicts":0,"last_day":0,"cooldown":0,"since":0,"status":"CONTACT"}
	bonds_a[str(b["id"])] = seed_bond.duplicate(true)
	bonds_b[str(a["id"])] = seed_bond.duplicate(true)
	life_a["social_bonds"] = bonds_a
	life_b["social_bonds"] = bonds_b
	a["career_life"] = life_a
	b["career_life"] = life_b
	for n in range(6): P.interact(a,b,11,1,true,true,false)
	assert(P.can_group(a,b,11) and int(P.bond(a,b)["games"])>=3, "Fixture must establish an eligible NPC friendship")
	var social := Rules.social(c)
	for id in ids:
		if not id in social["friends"]: social["friends"].append(id)
		D.bond(social,id)["trust"]=75
		# NPC group invitations intentionally require reciprocal LINK DMs,
		# not merely a FACEIT friendship or a LINK address-book entry.
		assert(Inbox.send(c,id,"Хорошая катка, давай держать связь."), "Player LINK message must be recorded")
		assert(Inbox.send(c,"you","Да, я на связи.",id), "NPC LINK reply must be recorded")
		# Reciprocal contact is based on authenticated read receipts, not merely
		# two outgoing messages. Have both sides read the mirrored incoming DM.
		Inbox.mark_read(c,id)
		Inbox.mark_read(c,"you",id)
		assert(Inbox.reciprocal(c,"you",id), "Both LINK messages must have valid reciprocal read receipts")
		var inbox_state: Dictionary = Inbox.state(c)
		var inbox_bonds: Dictionary = inbox_state.get("bonds",{})
		var inbox_bond: Dictionary = inbox_bonds.get(id,{})
		inbox_bond["trust"]=75
		inbox_bond["tension"]=0
		inbox_bonds[id]=inbox_bond
		inbox_state["bonds"]=inbox_bonds
		assert(Inbox.group_contact(c,id,55), "Group invitation requires a reciprocal LINK conversation")
	# A party needs mutual LINK contacts between its NPCs as well as each
	# player's own relationship with the inviter.
	for i in 2:
		var owner:=str(ids[i])
		var peer:=str(ids[1-i])
		assert(Inbox.send(c,peer,"Давай сыграем вместе",owner))
		Inbox.mark_read(c,owner,peer)
		Inbox.state(c,owner).bonds[peer]={"trust":70,"tension":0}
	for i in 2:
		assert(Inbox.set_contact(c,ids[1-i],true,ids[i]))
		assert(Inbox.reciprocal(c,ids[i],ids[1-i]))
	var by_id := {}
	for p in people: by_id[p["id"]]=p
	var job := Batch.job([World.player_profile(c)]+people.slice(0,4),people.slice(4,9),"MIRAGE",142)
	job["lobby"]["party_groups"]=[["you"]+ids]
	preload("res://scripts/identity_match_session.gd").freeze(c,job.lobby,[World.player_profile(c)]+people.slice(0,4),people.slice(4,9))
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
	c["day"]=14
	c["calendar"]["minute"]=480
	game.call("_set_social_tab","GROUPS")
	# Send through the real composer; retain the exact message in the group.
	var input := game.find_child("LinkGroupInput",true,false) as LineEdit
	input.text="Как улучшить аим?"
	input.text_changed.emit(input.text)
	(game.find_child("LinkGroupSend",true,false) as Button).pressed.emit()
	assert(G.state(c)["pending_replies"].has(key))
	var job_reply: Dictionary=G.state(c)["pending_replies"][key]
	var due := int(job_reply["due"])
	var expires := int(job_reply["expires"])
	# Drive the test clock to actual available intervals; never fake presence.
	var delivered := false
	for stamp in range(due,expires,30):
		c["day"]=floori(float(stamp)/1440.0)+1
		c["calendar"]["minute"]=posmod(stamp,1440)
		print("PRESENCE ",stamp," ",Rules.presence(c,ids[0])," / ",Rules.presence(c,ids[1]))
		G.tick(c,func(id): return Rules.presence(c,id))
		# tick() can also report read-receipt or visit changes. Wait for the
		# actual NPC discussion event instead of treating any mutation as delivery.
		for message in G.messages(c,key):
			if message.get("event","")=="DISCUSSION":
				delivered=true
				break
		if delivered: break
	assert(delivered,"An NPC discussion reply should arrive within the reply window")
	game.call("_set_social_tab","GROUPS")
	await _shot("link_quality_discussion.png")
	var search := game.find_child("LinkGroupHistorySearch",true,false) as LineEdit
	search.text="Как улучшить"
	search.text_changed.emit(search.text)
	game.call("_set_social_tab","GROUPS")
	search=game.find_child("LinkGroupHistorySearch",true,false) as LineEdit
	assert(search.text=="Как улучшить")
	search.text=""
	search.text_changed.emit("")
	root.size=Vector2i(1280,720)
	game.call("_set_social_tab","GROUPS")
	await _shot("link_quality_compact.png")
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	# Use the real DM field and its shortcuts at compact width. Inserting a
	# suggestion only fills a draft, it must never deliver a message.
	game.call("_open_link_dm",ids[0])
	await _shot("link_private_conversation.png")
	var history:=game.find_child("LinkPrivateHistorySearch",true,false) as LineEdit
	var composer:=game.find_child("LinkPrivateInput",true,false) as LineEdit
	var prompt:=game.find_child("LinkSuggestedMessage0",true,false) as Button
	assert(history!=null and composer!=null and prompt!=null and prompt.is_visible_in_tree())
	assert(prompt.size.x>prompt.get_theme_font("font").get_string_size(prompt.text,HORIZONTAL_ALIGNMENT_LEFT,-1,prompt.get_theme_font_size("font_size")).x)
	history.text="катка"
	history.text_changed.emit(history.text)
	assert((game.find_child("PrivateNextHit",true,false) as Button).is_visible_in_tree())
	history.text=""
	history.text_changed.emit("")
	var before:=D.thread_messages(Inbox.state(c),ids[0]).size()
	prompt.pressed.emit()
	assert(not composer.text.is_empty() and D.thread_messages(Inbox.state(c),ids[0]).size()==before)
	assert(not (game.get("page_scroll") as ScrollContainer).get_h_scroll_bar().visible)
	print("PASS LINK private search, visible quick replies and draft without sending")
	print("PASS LINK quality UI: real group composer, actual presence, search persistence and compact layout")
	game.queue_free()
	await process_frame
	var music := root.get_node_or_null("Soundtrack")
	if music!=null and music.has_method("shutdown"): music.call("shutdown")
	quit()
