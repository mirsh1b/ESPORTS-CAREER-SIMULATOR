extends SceneTree
# Standalone native QA only. No production files or real saves.
const C=preload("res://scripts/link_channel_store.gd")
const G=preload("res://scripts/link_group_store.gd")
const Inbox=preload("res://scripts/link_private_inbox.gd")
const Acc=preload("res://scripts/faceit_accounts.gd")
var game:Control
var size_w:=1920
var size_h:=1080
var fails:=0
var count:=0
var out:=""
var os_pointer:=false
var relay:=false
func _initialize()->void:_run.call_deferred()
func verify(ok:bool,msg:String)->bool:
	count+=1
	if not ok:
		fails+=1
		printerr("QA_FAIL "+msg)
	else: print("QA_OK "+msg)
	return ok
func frames(n:=4)->void:
	for i in n:await process_frame
func snap(label:String)->void:
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(out.path_join(label+".png"))==OK,"кадр "+label)
func control(key:String)->Control:
	return game.page_container.find_child(key,true,false) as Control
func click_control(b:Control)->bool:
	if not verify(is_instance_valid(b) and b.is_visible_in_tree(),"доступна кнопка "+str(b)):return false
	if b is BaseButton and not verify(not (b as BaseButton).disabled,"активна "+str(b.name)):return false
	var p:Node=b.get_parent()
	while p!=null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(b)
			await frames(2)
		p=p.get_parent()
	var where:=b.get_global_transform() * (b.size * 0.5)
	var rect:=Rect2(Vector2.ZERO,root.get_visible_rect().size)
	if not verify(rect.has_point(where),"координата в окне "+str(b.name)+" "+str(where)+" "+str(rect)):return false
	var key:=str(b.name)
	if os_pointer:
		var physical:=root.get_stretch_transform()*where+Vector2(root.position)
		var hit:={"down":false,"up":false,"pressed":false}
		if b is BaseButton:
			(b as BaseButton).button_down.connect(func(): hit.down=true,CONNECT_ONE_SHOT)
			(b as BaseButton).button_up.connect(func(): hit.up=true,CONNECT_ONE_SHOT)
			(b as BaseButton).pressed.connect(func(): hit.pressed=true,CONNECT_ONE_SHOT)
		var ack:=FileAccess.open(out.path_join("pointer_request.json"),FileAccess.WRITE)
		if ack==null:return false
		ack.store_string(JSON.stringify({"op":"hover","where":[roundi(physical.x),roundi(physical.y)],"key":key}));ack.close()
		var until:=Time.get_ticks_msec()+4000
		while FileAccess.file_exists(out.path_join("pointer_request.json")) and Time.get_ticks_msec()<until:await process_frame
		var hover_until:=Time.get_ticks_msec()+3000
		while root.gui_get_hovered_control()!=b and not (root.gui_get_hovered_control()!=null and b.is_ancestor_of(root.gui_get_hovered_control())) and Time.get_ticks_msec()<hover_until:await process_frame
		var hover:=root.gui_get_hovered_control()
		if not verify(hover==b or (hover!=null and b.is_ancestor_of(hover)),"указатель над "+key+", факт "+str(hover)):return false
		await frames(2)
		ack=FileAccess.open(out.path_join("pointer_request.json"),FileAccess.WRITE)
		ack.store_string(JSON.stringify({"op":"click","key":key}));ack.close()
		until=Time.get_ticks_msec()+5000
		while FileAccess.file_exists(out.path_join("pointer_request.json")) and Time.get_ticks_msec()<until:await process_frame
		await frames(3)
		if not verify(not FileAccess.file_exists(out.path_join("pointer_request.json")) and bool(hit.pressed),"XTest down/up/pressed "+key+" "+str(hit)):return false
	else:
		var mm:=InputEventMouseMotion.new();mm.position=where;mm.global_position=where;root.push_input(mm,true)
		var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.button_mask=MOUSE_BUTTON_MASK_LEFT;press.position=where;press.global_position=where;press.pressed=true
		root.push_input(press,true);await frames(1)
		var release:=press.duplicate() as InputEventMouseButton;release.button_mask=0;release.pressed=false;root.push_input(release,true)
	await frames(6)
	return true
func caption_button(parent:Node,title:String)->Button:
	if not is_instance_valid(parent):return null
	for node:Node in parent.find_children("*","Button",true,false):
		var b:=node as Button
		if b.text==title and b.is_visible_in_tree():return b
	return null
func check_caption(b:Button,label:String)->void:
	if not verify(is_instance_valid(b) and b.is_visible_in_tree(),"есть подпись "+label):return
	var font:=b.get_theme_font("font")
	var width:=font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
	var available:=b.size.x-b.get_theme_stylebox("normal").get_minimum_size().x
	if is_instance_valid(b.icon):available-=minf(b.icon.get_width(),b.get_theme_constant("icon_max_width") if b.get_theme_constant("icon_max_width")>0 else b.icon.get_width())+b.get_theme_constant("h_separation")
	verify(not b.text.strip_edges().is_empty() and available>=width-2.0,"читается "+label+" (%.1f / %.1f)"%[available,width])
func check_containment(b:Button,label:String)->void:
	if not verify(is_instance_valid(b) and b.is_visible_in_tree(),"составная кнопка "+label):return
	var outer:=b.get_global_rect()
	var hits:=0;var bad:=[]
	for node:Node in b.find_children("*","Control",true,false):
		if not (node is Label or node is TextureRect):continue
		var leaf:=node as Control
		if not leaf.is_visible_in_tree() or leaf.size.y<1:continue
		if leaf is Label and (leaf as Label).text.strip_edges().is_empty():continue
		var box:=leaf.get_global_rect();hits+=1
		if box.position.y<outer.position.y-1 or box.end.y>outer.end.y+1:
			bad.append([node.name,box.position.y-outer.position.y,box.end.y-outer.position.y,outer.size.y])
	verify(hits>0 and bad.is_empty(),"надписи и аватар не выходят за кнопку "+label+" "+str(bad))
func go(key:String,expected:String,page:="SOCIAL")->bool:
	var button:=control(key)
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		var nav:=control("LinkRelayNavigationToggle")
		if is_instance_valid(nav):await click_control(nav)
		button=control(key)
	if not await click_control(button):return false
	var good:bool=game.active_page==page and (page!="SOCIAL" or game.social_tab==expected) and not game.faceit_workspace
	if not verify(good,"%s открыл %s/%s (факт %s/%s)"%[key,page,expected,game.active_page,game.social_tab]):return false
	return true
func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var parts:=arg.trim_prefix("--size=").split("x");size_w=int(parts[0]);size_h=int(parts[1])
		if arg.begins_with("--shots="):out=arg.trim_prefix("--shots=")
		if arg=="--os-pointer":os_pointer=true
		if arg=="--require-relay":relay=true
	if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
	var saves:=root.get_node("SaveManager")
	var folder:="user://relay_qa_%d"%Time.get_ticks_usec()
	saves.set("slot_directory",folder);saves.set("legacy_path",folder.path_join("none.json"));DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var f:=FileAccess.open(str(saves.call("slot_path",1)),FileAccess.WRITE)
	if not verify(f!=null,"уникальный тестовый слот"):quit(1);return
	f.store_string(JSON.stringify({"player_name":"RelayPilot","elo":1550,"day":224,"role_choice_confirmed":true,"preferred_role":"ENTRY"}));f.close()
	var menu:Control=load("res://scenes/menu.tscn").instantiate();menu.set("settings_path",folder.path_join("options.cfg"));menu.set("preferences_path",folder.path_join("ui.cfg"))
	root.add_child(menu);current_scene=menu
	var deadline:=Time.get_ticks_msec()+90000
	while not bool(menu.get("menu_boot_complete")) and Time.get_ticks_msec()<deadline:await process_frame
	if not verify(bool(menu.get("menu_boot_complete")),"настоящее меню"):quit(1);return
	menu.call("_open_slot",1);deadline=Time.get_ticks_msec()+95000
	while current_scene==menu and Time.get_ticks_msec()<deadline:await process_frame
	game=current_scene as Control
	if not verify(is_instance_valid(game) and game!=menu and bool(game.get("startup_complete")),"синтетическая карьера"):quit(1);return
	game.call("_set_ui_preferences","ru",1.0,false,false);game.set("clock_running",false)
	root.mode=Window.MODE_WINDOWED;root.size=Vector2i(size_w,size_h);await frames(7)
	var r:Window=game.get("role_choice_window")
	if is_instance_valid(r):
		var confirm:=r.find_child("PlayerRoleConfirm",true,false) as Button
		if confirm:confirm.pressed.emit();await frames()
	var c:Dictionary=game.career
	if os_pointer:
		# Give the newly opened *game* window X input focus before the very first click.
		var f_req:=FileAccess.open(out.path_join("pointer_request.json"),FileAccess.WRITE)
		f_req.store_string(JSON.stringify({"op":"focus","window":DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)}));f_req.close()
		var t:=Time.get_ticks_msec()+4000
		while FileAccess.file_exists(out.path_join("pointer_request.json")) and Time.get_ticks_msec()<t:await process_frame
		root.grab_focus()
		await frames(6)
		if not verify(root.has_focus(),"Игровое окно получило фокус до первого системного клика"):quit(1);return
	var before_day:=int(c.day);var before_elo:=int(c.elo);var prev_minute:int=c.calendar.minute
	var before_mix:=hash(c.pro_career.get("amateur_circuit",{}))
	game.browser_shell.call("_address_entered","esports-career-simulator.local/link");await frames(7)
	if not verify(game.active_page=="SOCIAL" and not game.faceit_workspace,"адрес LINK открыл LINK"):quit(1);return
	# Guest really cannot compose or join locked chats before LINK account registration.
	var guest_input:=control("LinkPrivateInput")
	verify(guest_input==null or not guest_input.is_visible_in_tree(),"гость не пишет в чужой DM")
	# Register through the actual editor; do not mutate a profile underneath an already-rendered guest screen.
	var sign:=control("LinkIdentitySettings")
	if not is_instance_valid(sign):
		if not await go("LinkIdentityNav","LINK_PROFILE"):quit(1);return
	if not await click_control(control("LinkIdentitySettings")):quit(1);return
	var editor:=control("LinkIdentityName") as LineEdit
	if not verify(is_instance_valid(editor) and editor.is_visible_in_tree(),"редактор открыт первым физическим нажатием"):quit(1);return
	editor.grab_focus();editor.text="RelayPilot";editor.text_changed.emit(editor.text)
	if not await click_control(control("LinkIdentitySave")):quit(1);return
	if not verify(C.state(c).get("registered",false) and C.state(c).get("nickname","")=="RelayPilot","реальная регистрация LINK через редактор"):quit(1);return
	var id:=""
	for person:Dictionary in c.faceit_players:
		var test_id:=str(person.get("id",""))
		if not Inbox.author(c,test_id).is_empty():id=test_id;break
	if not verify(not id.is_empty(),"реальный участник LINK"):quit(1);return
	if not verify(Inbox.send(c,"you","Реальная отметка входящего сообщения",id),"входящее от конкретного человека"):quit(1);return
	game.set("link_dm_peer",id);await go("LinkPrivateNav","LINK_DM")
	var input:=control("LinkPrivateInput") as LineEdit
	if verify(input!=null and input.editable,"разрешённый личный диалог"):
		if relay:check_caption(control("LinkPrivateSend") as Button,"Отправить в личке")
		input.grab_focus();input.text="Проверка отправки Релей";input.text_changed.emit(input.text);await frames(2)
		await click_control(control("LinkPrivateSend"))
		var thread:Array=Inbox.existing_state(c)["dm_threads"].get(id,[])
		verify(not thread.is_empty() and thread[0].source=="PLAYER" and Inbox.Dialogue.message_text(thread[0],"ru")=="Проверка отправки Релей","кнопка сохранила исходящее только этому собеседнику")
	if relay:check_containment(control("LinkPrivateContact_"+id) as Button,"выбранный собеседник")
	await snap("messages")
	if control("LinkPrivateProfile")!=null:
		await click_control(control("LinkPrivateProfile"))
		verify(game.active_page=="SOCIAL" and game.social_tab=="LINK_PROFILE" and str(game.get_meta("link_public_identity","you"))==id,"профиль физического адресата, не свой")
		if is_instance_valid(control("LinkIdentityBack")):
			await click_control(control("LinkIdentityBack"))
			verify(game.social_tab=="LINK_DM" and game.link_dm_peer==id,"возврат к тому же диалогу")
	verify(Inbox.restrict(c,id,"blocked",true),"фикстура ограничения лички")
	await go("LinkPrivateNav","LINK_DM")
	var deny:=control("LinkPrivateInput") as LineEdit
	verify(deny==null or not deny.is_visible_in_tree() or not deny.editable,"заблокированному нельзя писать даже со старым адресатом")
	verify(not Inbox.send(c,id,"неотправляемое"),"ни одного обхода блокировки через LINK")
	verify(Inbox.restrict(c,id,"blocked",false),"снятие тестового ограничения")
	await go("LinkPeopleNav","LINK_PEOPLE");await snap("people")
	verify(control("LinkPeopleResults")!=null,"выдача публичных игроков")
	var group:=G.create(c,"Вечерний состав")
	if verify(not group.is_empty(),"приватный чат тестового игрока"):
		verify(G.send(c,group,"Разминка в восемь. Кто свободен?"),"реальное сообщение в группе")
	game.set_meta("LinkGroupRoom",group)
	await go("LinkGroupsNav","GROUPS")
	if relay:
		check_caption(control("LinkGroupSend") as Button,"Отправить в группе")
	await snap("groups")
	verify(game.get_meta("LinkGroupRoom","")==group,"открыта своя группа")
	var locked:=control("LinkRoom_elo_3000")
	if is_instance_valid(locked):
		await click_control(locked)
		verify(control("LinkGroupInput")==null or not control("LinkGroupInput").is_visible_in_tree(),"недоступная комната без поля отправки")
	await go("LinkIdentityNav","LINK_PROFILE");await snap("profile")
	await go("LinkGuideNav","LINK_GUIDE");await snap("guide")
	if relay:
		var topic:Button
		for el in game.page_container.find_children("LinkTopic*","Button",true,false):
			if (el as Button).is_visible_in_tree():topic=el as Button;break
		check_containment(topic,"тема справочника")
		for key in ["DM","Groups","Classic","Faceit","HQ","Career"]:
			var tile:=control("LinkGuideRoute"+key)
			var glance:=false
			if is_instance_valid(tile):
				for row in tile.find_children("*","Label",true,false):
					var l:=row as Label
					if l.autowrap_mode!=TextServer.AUTOWRAP_OFF and not l.text.is_empty() and l.is_visible_in_tree() and l.size.x>=64 and l.size.y>=l.get_theme_font_size("font_size"):
						glance=true
			verify(glance,"видимая подпись справочника "+key)
	# Display authentic UI with ordinary synthetic, non-public-player identities; do not copy mockup actors.
	var room_name:=str(C.Rules.COMMUNITIES[0]);var seeded:=0
	var sample_texts:=["Есть пятый на вечер?","Могу к восьми. Подойдёт Mirage?","Да, давайте начнём с неё."]
	for person:Dictionary in c.faceit_players:
		var actor_id:=str(person.get("id",""))
		if not actor_id.begins_with("npc_") or person.has("reference_stats") or person.has("public_handle") or person.get("streamer_pack",false):continue
		var author:=C.Identity.npc_author(actor_id,person)
		if author.is_empty():continue
		author.merge({"text":sample_texts[seeded],"at":(int(c.day)-1)*1440+int(c.calendar.minute)-8+seeded,"kind":"PLAYER"})
		C.append(c,room_name,author);seeded+=1
		if seeded>=3:break
	await go("LinkSection_CLASSIC","COMMUNITY");await snap("classic")
	verify(control("LinkCommunityJoin")!=null,"реальное членство Classic")
	if relay:
		check_containment(control("LinkCommunity_"+room_name.replace(" ","_")) as Button,"выбранный сервер")
		var join:=control("LinkCommunityJoin") as Button
		check_caption(join,"членство в Classic")
		check_caption(control("LinkPublicSend") as Button,"Отправить в канале")
		check_caption(caption_button(control("LinkClassicWorkspace"),"Ответить"),"Ответить в канале")
		if is_instance_valid(join):
			var measured:=join.get_theme_font("font").get_string_size(join.text,HORIZONTAL_ALIGNMENT_LEFT,-1,join.get_theme_font_size("font_size")).x
			verify(not join.text.strip_edges().is_empty() and join.size.x>=measured+10.0, "читаемая подпись вступления: %.1f / %.1f"%[join.size.x,measured])
		var chip:=control("LinkRelayOwnChip")
		if is_instance_valid(chip) and chip.is_visible_in_tree():
			var found:=false
			for label:Node in chip.find_children("*","Label",true,false):
				var tag:=label as Label
				if tag.text=="RelayPilot" and tag.is_visible_in_tree() and tag.size.x>=tag.get_theme_font("font").get_string_size(tag.text,HORIZONTAL_ALIGNMENT_LEFT,-1,tag.get_theme_font_size("font_size")).x-1.0:found=true
			verify(found,"читаемый ник около аватара в шапке")
	var channel:=str(C.Rules.COMMUNITIES[0])
	verify(not C.member(c,channel),"сообщество не добавилось при просмотре")
	if await click_control(control("LinkCommunityJoin")):
		verify(C.member(c,channel),"вступление в выбранное сообщество")
		var public_input:=control("LinkPublicInput") as LineEdit
		if verify(public_input!=null and public_input.editable,"участник может писать в общий чат"):
			public_input.grab_focus();public_input.text="Проверка канала Релей";public_input.text_changed.emit(public_input.text)
			await click_control(control("LinkPublicSend"))
			var posts:Array=C.posts(c,channel)
			verify(not posts.is_empty() and posts.back().get("text","")=="Проверка канала Релей","сообщение оказалось в правильном публичном журнале")
		await click_control(control("LinkCommunityJoin"))
		verify(not C.member(c,channel),"выход восстанавливает запрет")
		var left:=control("LinkPublicInput") as LineEdit
		verify(left==null or not left.editable,"отправка недоступна после выхода")
	await go("LinkSection_HQ","LINK_HQ");await snap("hq")
	verify(control("LinkHQChat")!=null,"переход в чат реального штаба")
	await go("LinkOpenNEWS","","NEWS");await snap("news")
	if relay:check_caption(control("NewsSearchSubmit") as Button,"Найти в событиях")
	await go("LinkOpenAWARDS","","AWARDS");await snap("awards")
	if relay:
		for cfg in [["LinkRelayFriends","LINK_FRIENDS"],["LinkRelayRequests","LINK_REQUESTS"]]:
			await go(cfg[0],cfg[1])
			await snap(cfg[1].to_lower())
	for cfg in [["FaceitSocialBack","FRIENDS"],["LinkFaceitRequests","INCOMING"]]:
		var jump:=control(cfg[0])
		# In the narrow icon rail the shortcut lives inside the corresponding native LINK view.
		if relay and (not is_instance_valid(jump) or not jump.is_visible_in_tree()):
			await go("LinkRelayFriends" if cfg[1]=="FRIENDS" else "LinkRelayRequests","LINK_FRIENDS" if cfg[1]=="FRIENDS" else "LINK_REQUESTS")
			jump=caption_button(game.page_container,"Перейти в FACEIT")
		await click_control(jump)
		var gated:bool=game.active_page=="FACEIT" and game.faceit_login_required and game.get_meta("pending_faceit_social","")==cfg[1]
		var real:bool=game.active_page=="SOCIAL" and game.faceit_workspace and game.social_tab==cfg[1]
		verify(gated or real,str(cfg[1])+" открыл свой FACEIT или штатный вход")
		game.browser_shell.call("_address_entered","esports-career-simulator.local/link");await frames(6)
	if relay:
		game.browser_shell.call("open_site","faceit");game.call("_faceit_transition","switch","main");await frames(6)
		var session_ok:bool=game._faceit_can_resume()
		if verify(session_ok,"вход в настоящий тестовый FACEIT"):
			var rules:=preload("res://scripts/faceit_rules.gd")
			var social:=rules.social(c)
			var reqid:=""
			for person:Dictionary in c.faceit_players:
				var pid:=str(person.get("id",""))
				if pid==id or not pid.begins_with("npc_") or preload("res://scripts/link_faceit_connections.gd").faceit_profile_uid(person).is_empty():continue
				if not rules.friend_request_reason(c,pid).is_empty():continue
				reqid=pid;break
			if verify(not reqid.is_empty(),"получатель ожидающей заявки"):
				social.friend_requests[reqid]={"status":"PENDING","direction":"OUT","sent":int(c.day),"sent_minute":int(c.day)*1440+1}
			game.browser_shell.call("_address_entered","esports-career-simulator.local/link");await frames(6)
			await go("LinkRelayFriends","LINK_FRIENDS")
			verify(control("LinkRelayFriendsSearch")!=null,"вошедший видит поиск друзей именно активного аккаунта")
			await snap("friends-signed")
			await go("LinkRelayRequests","LINK_REQUESTS")
			await snap("requests-signed")
			check_caption(caption_button(control("LinkRelayRequestsView"),"Отменить"),"Отменить заявку")
			if not reqid.is_empty():
				var cancel:=caption_button(control("LinkRelayRequestsView"),"Отменить")
				if await click_control(cancel):
					var post:Dictionary=rules.social(c).friend_requests.get(reqid,{})
					verify(post.get("status","")!="PENDING","отмена записалась в настоящий реестр FACEIT")
	verify(int(c.day)==before_day and int(c.calendar.minute)==prev_minute and int(c.elo)==before_elo and hash(c.pro_career.get("amateur_circuit",{}))==before_mix,"день, минуты, ELO и турнирный архив не изменились")
	print("ROUTES RESULT %d CHECKS, %d FAILURES; window=%s, logical=%s, display=%s"%[count,fails,root.size,root.get_visible_rect().size,DisplayServer.get_name()])
	game.queue_free();await frames(3);saves.call("leave_slot");saves.call("delete_slot",1);quit(0 if fails==0 else 1)
