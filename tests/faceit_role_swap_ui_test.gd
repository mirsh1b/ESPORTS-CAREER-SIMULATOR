extends SceneTree

const Roles = preload("res://scripts/role_system.gd")
const World = preload("res://scripts/faceit_world.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Swap = preload("res://scripts/faceit/role_swap.gd")

func _initialize() -> void:
	_run.call_deferred()

func _frames() -> void:
	for i in 8: await process_frame

func _capture(tag: String) -> void:
	if not "--capture-swap" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var path := "user://swap-"+tag+".png"
	assert(frame.save_png(path)==OK)
	print("FRAME ",ProjectSettings.globalize_path(path)," ",frame.get_size())

func _run() -> void:
	var path := "user://role_swap_probe_%d.json" % Time.get_ticks_usec()
	root.get_node("SaveManager").set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"player_name":"RoleProbe","elo":1550,"day":12}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	var deadline := Time.get_ticks_msec()+120000
	while not game.startup_complete:
		if game.startup_finished or Time.get_ticks_msec()>deadline:
			printerr("Startup failed ",game.startup_stage)
			quit(1)
			return
		await process_frame
	game._set_ui_preferences("ru",1.0,false,false)
	await _frames()
	var choice := game.find_child("PlayerRoleChoice",true,false)
	if is_instance_valid(choice):
		choice.find_child("PlayerRoleConfirm",true,false).pressed.emit()
		await _frames()
	game.browser_shell.open_site("faceit")
	await _frames()
	var lobby := World.make_lobby(game.career,[],"NUKE",42).duplicate(true)
	assert(lobby.ours.size()==5)
	var team: Array=lobby.ours
	var speaker_id := "npc_900370"
	var account := World.Accounts.owner(game.career,speaker_id)
	var nick: String=World.profile(game.career,speaker_id).name
	# Only the isolated test profile receives a controlled match history.
	var history: Array=account.history
	account.matches=412
	account.elo=2262
	history.clear()
	history.append({"kills":87,"deaths":1,"won":true})
	for i in 20:
		history.append({"kills":18,"deaths":15,"won":i%5 in [0,2,4],"rounds":20,"damage":1650,"rating":1.14})
	for i in 5:
		var p: Dictionary=team[i]
		p.id=["you",speaker_id,"qa_entry","qa_support","qa_igl"][i]
		p.preferred_role=["AWP","AWP","ENTRY","SUPPORT","IGL"][i]
		p.requested_role=p.preferred_role
		p.name=["RoleProbe",nick,"Kest2","FreeZe","kyxsan"][i]
		p.development={}
		p.role_skills={"AWP":60.0,"RIFLER":58.0,"ENTRY":62.0,"SUPPORT":60.0,"IGL":58.0}
	team[0].role_skills.merge({"AWP":90.078,"RIFLER":77.696},true)
	team[1].role_skills.merge({"AWP":84.848,"RIFLER":55.137},true)
	team[1].role_matches={"AWP":340}
	team[1].elo=2262
	team[1].erase("history")
	game.career.preferred_role="AWP"
	game.career.role_skills=team[0].role_skills.duplicate()
	game.pending_lobby=lobby
	game.room_open=true
	game.match_busy=true
	game.role_selecting=true
	game.requested_role="AWP"
	game.negotiation_context={"seed":16,"style":"BALANCED"}
	game._refresh_role_preview()
	var social := Rules.social(game.career)
	social.muted.append(speaker_id)
	assert(Swap.offer(game).is_empty())
	social.muted.erase(speaker_id)
	social.blocked.append(speaker_id)
	assert(Swap.offer(game).is_empty())
	social.blocked.erase(speaker_id)
	assert(not Swap.offer(game).is_empty())
	assert(not Rules.visible_chat(game.career,[team[1]],nick+": ..."))
	assert(Swap.offer(game).nick=="Frame Tamer")
	print("ROLE PROGRESS: isolated lobby and chat permissions checked")
	for size in [Vector2i(1920,1080),Vector2i(1280,720),Vector2i(2560,1440)]:
		root.size=size
		await _frames()
		if size.x==1280:
			history.clear()
			account.matches=0
			team[1].role_matches.AWP=1
			history.append({"kills":12,"deaths":0,"won":true})
		if size.x==2560: history.clear()
		if size.x==1280: team[1].name="ОченьДлинныйНикНапарникаДляПроверкиГраниц"
		else: team[1].name=nick
		game.negotiation_context={"seed":16,"style":"BALANCED"}
		game._refresh_role_preview()
		var expected := Swap.offer(game)
		game._show_page("FACEIT")
		await _frames()
		var dialog := game.find_child("RoleSwapDialog",true,false) as Window
		assert(dialog!=null and dialog.visible)
		var title: Label=dialog.find_child("RoleSwapQuestion",true,false)
		var reason: Label=dialog.find_child("RoleSwapReason",true,false)
		assert(title.text==expected.title and reason.text==expected.reason)
		assert(" ".join(game.role_preview.chat).contains(title.text+" "+reason.text))
		assert(dialog.find_child("RoleSwapElo",true,false).text=="2262 ELO")
		assert(dialog.find_child("FaceitLevelBadge",true,false).texture==Swap.Levels.texture(2262))
		var stats := dialog.find_child("RoleSwapStats",true,false)
		var total := dialog.find_child("RoleSwapTotal",true,false)
		var form := dialog.find_child("RoleSwapForm",true,false)
		var sample: String=dialog.find_child("RoleSwapSample",true,false).text
		if size.x==2560:
			assert(stats==null and form==null and sample.contains("Нет статистики"))
		else:
			var values: Array=stats.get_children().map(func(cell): return cell.get_node("Value").text)
			if size.x==1920:
				assert(total.text=="Матчей · 412")
				assert(values==["1.20","18.0","82.5","0.90","1.14","60.0%"])
				assert(form.get_child_count()==5 and sample.contains("20 МАТЧЕЙ"))
			else:
				assert(total==null)
				assert(values==["—","12.0","—","—","—","100.0%"])
				assert(form.get_child_count()==1 and sample.contains("1 ИЗ 20"))
		if DisplayServer.get_name()=="headless":
			# popup_centered clamps to the dummy backend's 1x1 screen.
			dialog.size=Swap.DIALOG_SIZE
			await _frames()
		var overlay := dialog.get_parent().find_child("RoleSwapShade",true,false)
		assert(overlay!=null)
		var keep := dialog.find_child("RoleSwapKeep",true,false) as Button
		var accept := dialog.find_child("RoleSwapAccept",true,false) as Button
		assert(keep.has_focus() and not keep.get_global_rect().intersects(accept.get_global_rect()))
		var bounds := dialog.get_visible_rect()
		if DisplayServer.get_name()=="headless":
			# The dummy rendering backend does not provide a drawable viewport.
			bounds=Rect2(Vector2.ZERO,Vector2(dialog.size))
		assert(bounds.encloses(accept.get_global_rect()) and bounds.encloses(keep.get_global_rect()),
			"Window %s, actions %s / %s" % [bounds,keep.get_global_rect(),accept.get_global_rect()])
		await _capture(str(size.x))
		if size.x==1920:
			accept.pressed.emit()
		elif size.x==1280:
			keep.pressed.emit()
		else:
			var escape := InputEventKey.new()
			escape.keycode=KEY_ESCAPE
			escape.pressed=true
			dialog.window_input.emit(escape)
		await _frames()
		assert(not is_instance_valid(dialog) and not is_instance_valid(overlay))
		assert(game.find_child("RoleSwapReceipt",true,false)!=null)
		assert(not " ".join(game.role_preview.chat).contains("Уступишь"))
		assert(not " ".join(game.role_preview.chat).contains(expected.title))
		assert(game.role_preview.swap_dialogue.id==speaker_id)
		assert(game.role_preview.roles.you==("RIFLER" if size.x==1920 else "AWP"))
		if size.x==1920:
			assert(game.role_preview.roles==expected.roles and game.role_preview.ct.you==expected.ct_to)
			await _capture("accepted")
		if size.x==2560: await _capture("kept")
		var warmup := lobby.duplicate(true)
		Roles.prepare(warmup,game.requested_role,game.insist_role,game.requested_ct,lobby.map,game.negotiation_context)
		assert(warmup.role_plan_ours.roles==game.role_preview.roles and warmup.role_plan_ours.ct==game.role_preview.ct)
		assert(game.career.preferred_role=="AWP")
		game._choose_match_role("AWP")
		await _frames()
		assert(game.find_child("RoleSwapDialog",true,false)==null)
		print("ROLE PROGRESS: ",size," decision, warmup and no repeat verified")
	print("PASS: role swap UI")
	await create_timer(1.0).timeout
	game.queue_free()
	await _frames()
	quit()
