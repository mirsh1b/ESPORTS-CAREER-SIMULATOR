extends "res://scripts/faceit_ui/kit.gd"

const DecisionUI = preload("res://scripts/decision_ui.gd")

const Link = preload("res://scripts/faceit_ui/link.gd")
const ModerationModule = preload("res://scripts/faceit_ui/moderation.gd")

static func _contacts(ui, s: Dictionary, live: Variant) -> Array:
	var contacts: Array = []
	var projection: Dictionary={}
	var ids: Array = s["friends"].duplicate()
	if ui.social_tab=="MESSAGES":
		if not ui.social_contact_id.is_empty() and not ui.social_contact_id in ids:
			ids.append(ui.social_contact_id)
		var threads: Dictionary=s.get("dm_threads",{})
		var thread_ids: Array=threads.keys().filter(func(id): return threads[id] is Array and not threads[id].is_empty() and threads[id][0] is Dictionary)
		thread_ids.sort_custom(func(a,b):
			var first := int(threads[a][0].get("serial",0))
			var second := int(threads[b][0].get("serial",0))
			return first>second if first!=second else str(a)<str(b))
		for target in thread_ids.slice(0,80):
			if not target in ids:
				ids.append(target)
		for msg in s["dialogue_feed"]:
			var target := str(msg.get("id",""))
			if ids.size()>=80:
				break
			if not target in ids:
				ids.append(target)
	for raw in ids:
		var id := str(raw)
		var is_friend := Rules.is_friend_in(ui.career,s,id)
		if not is_friend and (ui.social_tab!="MESSAGES" or not Rules.can_message_in(ui.career,s,id)):
			continue
		var p := World.profile(ui.career, id)
		if p.is_empty():
			continue
		var bond := Dialogue.bond(s, id)
		var status := _social_status(ui, id, live,projection)
		var priority := 0 if status == "PARTY" else (1 if status in ["ONLINE","QUEUED FOR FACEIT"] else (2 if is_busy_presence(status) else 3))
		var latest: Array=Dialogue.thread_messages(s,id) if ui.social_tab=="MESSAGES" else []
		contacts.append({"id":id,"name":str(p["name"]),"elo":int(p["elo"]),"friend":is_friend,"status":status,"priority":priority,"favorite":bool(bond["favorite"]),"trust":int(bond["trust"]),"unread":Dialogue.unread(s,id) if ui.social_tab=="MESSAGES" else 0,"last_serial":int(latest[0].get("serial",0)) if not latest.is_empty() else 0})
	contacts.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if bool(a["favorite"]) != bool(b["favorite"]):
			return bool(a["favorite"])
		if ui.social_tab=="MESSAGES":
			if (int(a["unread"])>0)!=(int(b["unread"])>0): return int(a["unread"])>0
			if int(a["last_serial"])!=int(b["last_serial"]): return int(a["last_serial"])>int(b["last_serial"])
		if int(a["priority"]) != int(b["priority"]):
			return int(a["priority"]) < int(b["priority"])
		if int(a["trust"]) != int(b["trust"]):
			return int(a["trust"]) > int(b["trust"])
		return str(a["id"]) < str(b["id"]))
	return contacts

static func _social_workspace(ui, s: Dictionary, contacts: Array, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	if ui.faceit_workspace and parent==ui.page_container:
		parent.size_flags_vertical=Control.SIZE_EXPAND_FILL
		# Both the page and its margin must participate in available-height
		# layout. The shell resets these on every route change.
		var margin:=parent.get_parent() as MarginContainer
		if is_instance_valid(margin): margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var workspace: BoxContainer
	if ui.faceit_workspace:
		workspace=BoxContainer.new()
		workspace.vertical=true
		workspace.resized.connect(SocialDesign.responsive_columns.bind(workspace,ui.page_scroll))
		SocialDesign.responsive_columns.call_deferred(workspace,ui.page_scroll)
	else:
		workspace=HBoxContainer.new() if ui.page_scroll.size.x>=880.0 else VBoxContainer.new()
	workspace.name = "SocialWorkspace" if ui.social_tab=="FRIENDS" else "SocialMessagesWorkspace"
	workspace.add_theme_constant_override("separation", 10)
	workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(workspace)
	var left: VBoxContainer = ui._card(workspace, "КОНТАКТЫ", "", 0)
	var right: VBoxContainer = ui._card(workspace, "", "", 0)
	right.name = "SocialContactDetails"
	var link: bool = not ui.faceit_workspace
	(left.get_parent().get_parent() as Control).size_flags_stretch_ratio = 0.58 if link else 0.53
	(right.get_parent().get_parent() as Control).size_flags_stretch_ratio = 1.42 if link else 1.47
	if link:
		for column in [left,right]:
			var frame: PanelContainer = column.get_parent().get_parent() as PanelContainer
			frame.add_theme_stylebox_override("panel",Link._link_style(Color("#111622"),Color("#252b3b")))
		left.add_theme_constant_override("separation",10)
		left.get_child(0).add_theme_font_size_override("font_size",19)
		left.get_child(0).add_theme_font_override("font",LinkSections.heading_font())
		(left.get_child(0) as Label).text = "Диалоги" if ui.ui_language=="ru" and ui.social_tab=="MESSAGES" else "Messages" if ui.social_tab=="MESSAGES" else ui._t("FRIENDS")
	else:
		for column in [left,right]:
			var frame: PanelContainer=column.get_parent().get_parent() as PanelContainer
			frame.add_theme_stylebox_override("panel",SocialDesign.skin(SocialDesign.SURFACE,SocialDesign.EDGE,0,0))
		left.add_theme_constant_override("separation",8)
		left.get_child(0).add_theme_font_size_override("font_size",19)
		(left.get_child(0) as Label).text="Контакты"
		right.add_theme_constant_override("separation",9)
	var search := LineEdit.new()
	search.name = "SocialSearch"
	search.placeholder_text = ("Поиск собеседников" if ui.ui_language=="ru" else "Search conversations") if ui.social_tab=="MESSAGES" else (ui._t("SEARCH FRIENDS") if link else "Поиск по нику")
	search.clear_button_enabled = true
	search.text = ui.social_filter
	if link:
		search.custom_minimum_size.y=39
		search.add_theme_font_size_override("font_size",15)
		search.add_theme_stylebox_override("normal",Link._link_style(Color("#1b2130"),Color("#343b50")))
	if not link:
		search.custom_minimum_size.y=38
		search.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#141414"),SocialDesign.EDGE,10,6))
		search.add_theme_stylebox_override("focus",SocialDesign.skin(Color("#141414"),SocialDesign.ORANGE,10,6))
	left.add_child(search)
	var filter := OptionButton.new()
	filter.name = "SocialStatusFilter"
	for item in ["ALL FRIENDS","AVAILABLE NOW","PINNED FRIENDS","IN TOURNAMENT","BUSY FRIENDS"]:
		filter.add_item(ui._t(item))
	filter.add_item("В матче")
	filter.add_item("Не в сети")
	filter.select(clampi(int(ui.social_status_filter),0,6))
	if link: filter.custom_minimum_size.y=34
	else: SocialDesign.action(filter)
	left.add_child(filter)
	if not link:
		var quick_filters := HBoxContainer.new()
		quick_filters.name="FaceitQuickStatusFilters"
		quick_filters.add_theme_constant_override("separation",4)
		left.add_child(quick_filters)
		var group := ButtonGroup.new()
		group.allow_unpress=true
		for entry in [[0,"Все"],[1,"В сети"],[5,"В матче"],[6,"Не в сети"]]:
			var mode_id := int(entry[0])
			var chip := Button.new()
			chip.text=str(entry[1])
			chip.toggle_mode=true
			chip.button_group=group
			chip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			SocialDesign.action(chip)
			chip.add_theme_font_size_override("font_size",12)
			chip.custom_minimum_size.y=29
			chip.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#202020"),Color("#343434"),4,3))
			chip.add_theme_stylebox_override("pressed",SocialDesign.skin(Color("#38271e"),SocialDesign.ORANGE,4,3))
			chip.set_pressed_no_signal(filter.selected==mode_id)
			quick_filters.add_child(chip)
			chip.pressed.connect(func():
				filter.select(mode_id)
				filter.item_selected.emit(mode_id))
			filter.item_selected.connect(func(index: int): chip.set_pressed_no_signal(index==mode_id))
	var results: Label = ui._label("", 11, MUTED, false)
	results.name = "SocialContactResults"
	left.add_child(results)
	var list := ItemList.new()
	list.name = "SocialContactList"
	list.custom_minimum_size = Vector2(0, clampf(ui.page_scroll.size.y*0.42,160.0,380.0) if link else clampf(ui.page_scroll.size.y*0.34,140.0,300.0))
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.fixed_icon_size = Vector2i(42,42) if link else Vector2i(36,36)
	list.max_columns = 1
	list.allow_reselect = true
	list.auto_height = false
	list.add_theme_constant_override("v_separation", 6)
	list.add_theme_font_size_override("font_size", 15)
	if not link:
		list.size_flags_vertical=Control.SIZE_EXPAND_FILL
		list.add_theme_stylebox_override("panel",SocialDesign.skin(Color("#171717"),SocialDesign.EDGE,6,6))
		list.add_theme_stylebox_override("selected",ui._make_style(Color("#372a23"),Color("#ff9251"),5))
		list.add_theme_stylebox_override("selected_focus",ui._make_style(Color("#372a23"),Color("#ff9251"),5))
	if link:
		list.size_flags_vertical=Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("v_separation",12)
		list.add_theme_stylebox_override("panel",Link._link_style(Color("#111622"),Color("#111622")))
		list.add_theme_stylebox_override("selected",Link._link_style(Color("#302553"),Color("#8e75da")))
		list.add_theme_stylebox_override("selected_focus",Link._link_style(Color("#302553"),Color("#8e75da")))
	left.add_child(list)
	if link or contacts.size()<=80:
		# Retain the native ItemList as the selection/filter model; visible rows
		# use native buttons with separate name, preview and presence labels.
		list.hide()
		var cards_scroll := ScrollContainer.new()
		cards_scroll.name="LinkContactScroll" if link else "FaceitContactScroll"
		cards_scroll.custom_minimum_size.y=clampf(ui.page_scroll.size.y*0.42,160.0,380.0) if link else clampf(ui.page_scroll.size.y*0.46,180.0,450.0)
		cards_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		cards_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		left.add_child(cards_scroll)
		var cards := VBoxContainer.new()
		cards.name="LinkContactCards" if link else "FaceitContactCards"
		cards.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cards.add_theme_constant_override("separation",6 if link else 3)
		cards_scroll.add_child(cards)
	var known := false
	for contact in contacts:
		known = known or contact["id"] == ui.social_contact_id
	if not known:
		ui.social_contact_id = ""
		ui.social_show_inquiry = false
	_fill_contacts(ui, list, results, contacts,s)
	_social_detail(ui, right, s, contacts)
	workspace.set_meta("contacts",contacts)
	search.text_changed.connect(func(value: String):
		contacts.assign(_contacts(ui,s,Rules.live_owners(ui.career)))
		ui.social_filter = value
		_fill_contacts(ui, list, results, contacts)
		_social_detail(ui, right, s, contacts))
	filter.item_selected.connect(func(index: int):
		contacts.assign(_contacts(ui,s,Rules.live_owners(ui.career)))
		ui.social_status_filter = index
		_fill_contacts(ui, list, results, contacts)
		_social_detail(ui, right, s, contacts))
	list.item_selected.connect(func(index: int):
		ui.social_contact_id = str(list.get_item_metadata(index))
		contacts.assign(_contacts(ui,s,Rules.live_owners(ui.career)))
		ui.social_show_inquiry = false
		_link_highlight_contacts(list)
		_social_detail(ui, right, s, contacts))

# When the user is typing in search, update the existing list in place
# instead of destroying the focused input or losing their filter.
static func refresh_contacts(ui) -> bool:
	var workspace := ui.page_container.find_child("SocialWorkspace" if ui.social_tab=="FRIENDS" else "SocialMessagesWorkspace",true,false) as Control
	if not is_instance_valid(workspace):
		return false
	var list := workspace.find_child("SocialContactList",true,false) as ItemList
	var results := workspace.find_child("SocialContactResults",true,false) as Label
	var right := workspace.find_child("SocialContactDetails",true,false) as Control
	if not is_instance_valid(list) or not is_instance_valid(results) or not is_instance_valid(right):
		return false
	var state := Rules.social(ui.career)
	var contacts: Array = workspace.get_meta("contacts",[])
	contacts.assign(_contacts(ui,state,Rules.live_owners(ui.career)))
	_fill_contacts(ui,list,results,contacts,state)
	_social_detail(ui,right,state,contacts)
	if ui.faceit_workspace: SocialDesign.refresh(ui,contacts)
	return true

static func _fill_contacts(ui, list: ItemList, results: Label, contacts: Array, prepared: Dictionary={}) -> void:
	list.clear()
	var club_context:=ClubBadge.ui_context(ui.career)
	var social_state:=Rules.social(ui.career) if prepared.is_empty() else prepared
	var card_parent := list.get_parent().find_child("FaceitContactCards" if ui.faceit_workspace else "LinkContactCards",true,false) as VBoxContainer
	var card_scroll := card_parent.get_parent() as ScrollContainer if card_parent!=null and ui.faceit_workspace else null
	var saved_scroll := card_scroll.scroll_vertical if card_scroll!=null else 0
	if card_parent!=null:
		for child in card_parent.get_children():
			card_parent.remove_child(child)
			child.queue_free()
	var query: String = str(ui.social_filter).strip_edges().to_lower()
	var mode: int = ui.social_status_filter
	for contact in contacts:
		if not query.is_empty() and not str(contact["name"]).to_lower().contains(query):
			continue
		if mode == 1 and not contact["status"] in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
			continue
		if mode == 2 and not bool(contact["favorite"]):
			continue
		if mode==3 and contact["status"] not in ["IN TOURNAMENT","PREPARING FOR TOURNAMENT","TEAM MATCH DAY"]:
			continue
		if mode==4 and contact["status"] in ["ONLINE","PARTY","QUEUED FOR FACEIT"]:
			continue
		if mode==5 and contact["status"]!="IN MATCH":
			continue
		if mode==6 and contact["status"]!="OFFLINE":
			continue
		var id:=str(contact["id"])
		# Contacts already contain a public projection from _contacts().
		var shown:=Rules.public_presence(ui.career,id,str(contact["status"]),club_context)
		var detail:=Rules.presence_detail(ui.career,id,shown)
		var status_text: String=ui._t(shown)+(" · "+detail if not detail.is_empty() else "")
		var avatar:=Art.account_avatar(ui.career,id)
		var text := "%s%s · %d · %s" % ["★ " if bool(contact["favorite"]) else "",contact["name"],contact["elo"],status_text]
		var index := list.item_count
		var restricted: bool=id in social_state["muted"] or Rules._blocked(social_state,id)
		if restricted:
			status_text="Без звука" if id in social_state["muted"] else "Заблокирован"
			text="%s · %s"%[contact["name"],status_text]
		var pending:=0 if restricted else Dialogue.unread(social_state,id)
		if pending>0: text+="  (%d)"%pending
		list.add_item(text,avatar)
		list.set_item_metadata(index, contact["id"])
		if card_parent!=null:
			var history:=[] if restricted else Dialogue.thread_messages(social_state,id).filter(func(item): return item.get("id")==id)
			var preview := "Нет сообщений" if ui.ui_language=="ru" else "No messages yet"
			if not history.is_empty():
				preview=Dialogue.message_text(history[0],ui.ui_language).replace("\n"," ").left(160)
				text += "\n"+preview
			if restricted: preview="Переписка приостановлена"
			var presence := presence_color(str(contact["status"]))
			if str(contact["status"]) in ["ONLINE","PARTY","QUEUED FOR FACEIT"]: presence=Color("#48d98b")
			if restricted: presence=SocialDesign.MUTED
			var display_name := ("★ " if bool(contact["favorite"]) else "")+str(contact["name"])
			var unread := pending
			var time_text := ""
			if not history.is_empty():
				time_text=PrivateThread.time_of(history[0].get("minute"))
			var card: Button
			if ui.faceit_workspace:
				card=SocialDesign.contact_card(ui,card_parent,avatar,display_name,preview,status_text,presence,int(contact["elo"]),unread,time_text)
				var caption:=card.find_child("SocialPreview",true,false) as Label
				if is_instance_valid(caption):
					caption.set_meta("previous",preview)
					var draft:=str(ui.social_drafts.get(id,"")).strip_edges()
					if not draft.is_empty() and not restricted:
						caption.text="Черновик: "+draft
						caption.add_theme_color_override("font_color",SocialDesign.ORANGE)
			else:
				if unread>0: display_name += "  (%d)"%unread
				if not time_text.is_empty(): display_name += "  ·  "+time_text
				card=LinkVisuals.contact_card(card_parent,avatar,display_name,preview,"%d Elo · %s"%[int(contact["elo"]),status_text],presence,false)
			card.name=("FaceitContact_%s" if ui.faceit_workspace else "LinkContact_%s")%str(contact["id"])
			card.set_meta("contact_index",index)
			var contact_nickname:=card.find_child("ContactNickname",true,false) as Label
			if contact_nickname!=null:
				ClubBadge.attach_current(ui,contact_nickname,str(contact["id"]),false,ClubBadge.INLINE_SIZE,club_context)
			card.tooltip_text=text
			card.pressed.connect(func():
				list.select(index)
				_link_highlight_contacts(list)
				list.item_selected.emit(index))
		list.set_item_tooltip(index, text)
		list.set_item_custom_fg_color(index,Color("#e8eaf4") if not ui.faceit_workspace else presence_color(str(contact["status"])))
		if str(contact["id"]) == ui.social_contact_id:
			list.select(index)
	if list.get_selected_items().is_empty():
		ui.social_show_inquiry = false
		ui.social_contact_id = ""
	results.text = "%d / %d · %s" % [list.item_count,contacts.size(),ui._t("CONTACTS")] if list.item_count > 0 else ui._t("No matching friends.")
	_link_highlight_contacts(list)
	if card_scroll!=null: card_scroll.set_deferred("scroll_vertical",saved_scroll)

static func _link_highlight_contacts(list: ItemList) -> void:
	var cards := list.get_parent().find_child("LinkContactCards",true,false) as VBoxContainer
	var faceit := false
	if cards==null:
		cards=list.get_parent().find_child("FaceitContactCards",true,false) as VBoxContainer
		faceit=true
	if cards==null: return
	var selected := list.get_selected_items()
	for card in cards.get_children():
		if card is Button:
			var active := int(card.get_meta("contact_index",-1)) in selected
			if faceit: SocialDesign.contact_style(card,active)
			else: LinkVisuals.contact_style(card,active)

# Merely browsing contacts must not open (and later mark as read) the
# first thread. Cards below use the same filtered list as explicit clicks.
static func _dialogue_start(ui, panel: Control, contacts: Array) -> void:
	var workspace:=ui.page_container.find_child("SocialWorkspace" if ui.social_tab=="FRIENDS" else "SocialMessagesWorkspace",true,false) as Control
	if not is_instance_valid(workspace): return
	var list:=workspace.find_child("SocialContactList",true,false) as ItemList
	if not is_instance_valid(list): return
	var wrapper:=ScrollContainer.new()
	wrapper.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	wrapper.size_flags_vertical=Control.SIZE_EXPAND_FILL
	wrapper.custom_minimum_size.y=190
	panel.add_child(wrapper)
	var body:=LinkDesk.v(wrapper,12)
	body.name="SocialInboxOverview"
	LinkDesk.line(body,"ЛИЧНАЯ ПЕРЕПИСКА  /  FACEIT",15,SocialDesign.ORANGE)
	var title:="Выбери собеседника" if list.item_count>0 else "Нет подходящих контактов"
	body.add_child(SocialDesign.caption(ui,title,28,SocialDesign.INK,true))
	var hint:=SocialDesign.caption(ui,"Открой диалог, чтобы прочитать сообщения или позвать игрока в пати." if list.item_count>0 else "Измени условия поиска или найди игрока в рейтинге.",16,SocialDesign.MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(hint)
	var current: Dictionary={}
	for row in contacts: current[str(row.id)]=row
	for index in mini(list.item_count,5):
		var id:=str(list.get_item_metadata(index))
		var contact: Dictionary=current.get(id,{})
		if contact.is_empty(): continue
		var item:=SocialDesign.surface(body,Color("#232323"),SocialDesign.EDGE,16,11)
		var bar:=LinkDesk.h(item,12)
		bar.add_child(LinkVisuals.avatar(Art.account_avatar(ui.career,id),46))
		var namebar:=LinkDesk.v(bar,2)
		LinkDesk.line(namebar,str(contact.name),18,SocialDesign.INK)
		var state:=Rules.social(ui.career)
		var restricted: bool=Rules._blocked(state,id) or id in state.get("muted",[])
		var status: String=str(contact.status)
		LinkDesk.line(namebar,"Переписка приостановлена" if restricted else presence_text(ui,id,status),14,SocialDesign.MUTED if restricted else presence_color(status))
		var unread:=0 if restricted else Dialogue.unread(state,id)
		if unread>0: LinkDesk.line(bar,"Новых: %d"%unread,15,SocialDesign.ORANGE,false)
		var open:=PrivateThread.action(bar,"Открыть",false,false,"MESSAGES")
		open.name="OpenThread"+str(index)
		open.pressed.connect(func():
			if not is_instance_valid(list) or index>=list.item_count or str(list.get_item_metadata(index))!=id: return
			list.select(index)
			list.item_selected.emit(index))
	if list.item_count==0:
		var find: Button=ui._button("Найти игроков",Callable(ui,"_show_page").bind("LADDER"),true)
		SocialDesign.action(find,true,"LFG")
		find.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		body.add_child(find)

static func _social_detail(ui, panel: Control, s: Dictionary, contacts: Array) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var id: String = ui.social_contact_id
	var contact: Dictionary = {}
	for row in contacts:
		if row["id"] == id:
			contact = row
			break
	if contact.is_empty():
		_dialogue_start(ui,panel,contacts)
		return
	var p := World.profile(ui.career, id)
	if p.is_empty():
		return
	var busy: bool=ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.dm_waiting or ui.role_selecting
	var account:=Accounts.active_id(ui.career)
	var status:=str(contact["status"])
	var restricted: bool=id in s["muted"] or id in s["blocked"] or Rules.is_blocked(ui.career,id)
	var current_teammate:=World.current_team_friend_ids(ui.career,"you").has(id)
	var bond:=Dialogue.bond(s,id)
	var wide: bool=ui.page_scroll.size.x>=1450.0
	var columns:=LinkDesk.h(panel,12)
	columns.name="FaceitThreadWorkspace"
	columns.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var chat:=LinkDesk.v(columns,10)
	chat.name="FaceitConversation"
	var header:=LinkDesk.h(chat,12)
	var status_tint:=SocialDesign.MUTED if restricted else presence_color(status)
	header.add_child(LinkVisuals.avatar(Art.account_avatar(ui.career,id),58,status_tint))
	var identity:=LinkDesk.v(header,2)
	var namebar:=LinkDesk.h(identity,10)
	var nick: Button=ui._nickname_button(id,str(p["name"]),24,WHITE,true)
	nick.clip_text=true
	nick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nick.alignment=HORIZONTAL_ALIGNMENT_LEFT
	nick.tooltip_text=str(p["name"])
	namebar.add_child(nick)
	var presence_bar:=LinkDesk.h(identity,10)
	SocialDesign.rank_line(ui,presence_bar,int(p["elo"]),26.0)
	var public_status:=("Без звука" if id in s["muted"] else "Заблокирован") if restricted else presence_text(ui,id,status)
	var presence_label:=LinkDesk.line(presence_bar,public_status,15,status_tint)
	presence_label.name="SocialPresence"
	presence_label.mouse_filter=Control.MOUSE_FILTER_PASS
	presence_label.tooltip_text=public_status
	var profile_action: Button=ui._button("Профиль FACEIT",Callable(ui,"_open_profile").bind(id,"FACEIT"),false)
	SocialDesign.action(profile_action,false,"LINK_PROFILE")
	profile_action.name="SocialOpenNativeProfile"
	profile_action.disabled=busy
	header.add_child(profile_action)
	var more:=MenuButton.new()
	more.name="SocialMoreActions"
	more.text=ui._t("MORE")
	more.flat=false
	SocialDesign.action(more)
	more.custom_minimum_size=Vector2(100,42)
	profile_action.custom_minimum_size.y=42
	more.disabled=busy
	header.add_child(more)
	var menu:=more.get_popup()
	menu.add_theme_font_override("font",LinkDesk.BOLD)
	menu.add_theme_font_size_override("font_size",19)
	menu.add_theme_constant_override("v_separation",18)
	menu.add_theme_constant_override("h_separation",12)
	menu.add_theme_stylebox_override("panel",SocialDesign.skin(Color("#20232b"),SocialDesign.EDGE,14,12))
	menu.add_theme_stylebox_override("hover",SocialDesign.skin(Color("#363039"),Color("#7a4934"),8,5))
	if Rules.is_friend(ui.career,id):
		menu.add_item(ui._t("UNPIN FRIEND" if bool(bond["favorite"]) else "PIN FRIEND"),0)
	menu.add_item(ui._t("UNMUTE" if id in s["muted"] else "MUTE"),1)
	if Accounts.encountered(ui.career,id): menu.add_item(ui._t("ACCOUNT INVESTIGATION"),2)
	if Rules.is_friend(ui.career,id) and not current_teammate:
		menu.add_separator()
		menu.add_item(ui._t("UNFRIEND"),3)
	var icons:=["BOOKMARK","UNMUTE" if id in s["muted"] else "MUTE","LFG","REMOVE_FRIEND"]
	for index in menu.item_count:
		if menu.is_item_separator(index): continue
		var action:=menu.get_item_id(index)
		menu.set_item_icon(index,LinkVisuals.icon(icons[action]))
		menu.set_item_icon_max_width(index,22)
		menu.set_item_icon_modulate(index,Color("#ff847e") if action==3 else Color("#ff925c"))
	menu.id_pressed.connect(_social_menu_action.bind(ui,panel,s,contacts,id,str(p["name"])))
	var side_scroll:=ScrollContainer.new()
	side_scroll.name="SocialDetailScroll"
	side_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	if wide:
		columns.add_child(side_scroll)
		side_scroll.custom_minimum_size.x=293
		side_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		side_scroll.size_flags_stretch_ratio=0.36
	else:
		var toggle:=PrivateThread.action(header,"Детали",false)
		toggle.name="SocialDetailsToggle"
		toggle.toggle_mode=true
		side_scroll.visible=false
		side_scroll.custom_minimum_size.y=175
		chat.add_child(side_scroll)
		toggle.toggled.connect(func(open: bool): side_scroll.visible=open)
	var details:=SocialDesign.surface(side_scroll,Color("#202021"),SocialDesign.EDGE,12,12)
	details.add_theme_constant_override("separation",10)
	var label:=LinkDesk.line(details,"ОБ ИГРОКЕ",14,SocialDesign.ORANGE)
	label.add_theme_font_override("font",LinkSections.heading_font())
	var about:=SocialDesign.flow(details)
	LinkSections.chip(about,ui._t(Rules.professional_label(ui.career,id)),Color("#c9c6c2"))
	var links=load("res://scripts/link_faceit_connections.gd")
	if links.person_fields_visible(ui.career,p) and not restricted:
		AgeUI.chip(about,p,int(ui.career.get("day",1)),ui.ui_language,Color("#ffb37b"))
		if Accounts.owner_id(id)==id and status!="RETIRED":
			var person:=Accounts.owner(ui.career,id)
			var day:=int(ui.career.get("day",1))
			var category:=Activity.display_category(person)
			LinkDesk.line(details,"%s  ·  Сегодня %d  ·  За неделю %d"%[ui._t(category),Activity.count(person,day),Activity.week_count(person,day)],14,SocialDesign.MUTED)
	var actions:=LinkDesk.v(details,7)
	var joined: bool=ui.party_ids.has(id)
	var invite: Button=ui._button("Убрать из пати" if joined else "Пригласить в пати",Callable(ui,"_toggle_party").bind(not joined,id),not joined)
	SocialDesign.action(invite,not joined,"INVITES")
	invite.name="SocialPartyAction"
	var reason:=Rules.party_invite_reason(ui.career,id)
	invite.disabled=busy or (not joined and (restricted or ui.party_ids.size()>=World.PARTY_LIMIT or not reason.is_empty()))
	var invite_reason: String=ui._t("Finish the current activity first.") if busy else ui._t("PARTY FULL") if not joined and ui.party_ids.size()>=World.PARTY_LIMIT else ui._t("PLAYER UNAVAILABLE") if restricted or (not reason.is_empty() and status not in ["ONLINE","QUEUED FOR FACEIT","PARTY"]) else ui._t(reason)
	RuntimeUI.set_button_hint(invite,invite_reason)
	actions.add_child(invite)
	if not joined and invite.disabled and not invite_reason.is_empty():
		var note:=SocialDesign.caption(ui,invite_reason,13,SocialDesign.MUTED)
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		actions.add_child(note)
	var join_party: Button=ui._button("Найти пати игрока",Callable(ui,"_open_npc_parties").bind(id),false)
	SocialDesign.action(join_party,false,"GROUPS")
	join_party.name="AskJoinNpcParty"
	join_party.disabled=busy or restricted or not ui.party_ids.is_empty() or status not in ["ONLINE","QUEUED FOR FACEIT"]
	RuntimeUI.set_button_hint(join_party,ui._t("Finish the current activity first.") if busy else ui._t("LEAVE YOUR PARTY FIRST") if not ui.party_ids.is_empty() else ui._t("PLAYER UNAVAILABLE"))
	actions.add_child(join_party)
	if not restricted:
		_faceit_request_button(ui,actions,s,p)
	var last:=PrivateThread.Moments.shared(s,id) if not restricted else {}
	var discuss: Button
	if not last.is_empty(): discuss=_recent_together(ui,details,last)
	LinkSections.divider(details)
	var relation:=LinkDesk.v(details,7)
	LinkDesk.line(relation,"ОТНОШЕНИЯ",14,SocialDesign.ORANGE)
	LinkDesk.line(relation,ui._t(Dialogue.relationship(s,id))+"  ·  "+ui._t(Dialogue.style(id)),15,SocialDesign.INK)
	for entry in [["TRUST","trust",Color("#63d6a1")],["CHEMISTRY","chemistry",Color("#83b9ff")],["TENSION","tension",Color("#ee8b7b")]]:
		SocialDesign.relation_meter(ui,relation,ui._t(entry[0]),int(bond[entry[1]]),entry[2])
	var initiative:=Rules.Reciprocity.summary(s,id,int(ui.career["day"]))
	if int(initiative["outgoing"])+int(initiative["played"])+int(initiative["incoming"])>0:
		var reciprocity:=LinkDesk.line(relation,"Пати за 30 дней: ты %d · друг %d"%[initiative["outgoing"],initiative["incoming"]],14,MUTED)
		reciprocity.name="PartyReciprocity"
		reciprocity.mouse_filter=Control.MOUSE_FILTER_PASS
		reciprocity.tooltip_text="Дни с принятыми твоими приглашениями: %d\nДни, когда играли в пати: %d\nДни с встречными приглашениями: %d"%[initiative["outgoing"],initiative["played"],initiative["incoming"]]
	var active:=func() -> bool:
		return is_instance_valid(ui) and ui.active_page=="SOCIAL" and ui.faceit_workspace and ui.social_tab in ["FRIENDS","MESSAGES"] and ui.social_contact_id==id and Accounts.active_id(ui.career)==account and is_same(s,Rules.social(ui.career))
	var on_read:=func(serials: Array) -> Dictionary:
		if not active.call(): return {}
		if Rules._blocked(s,id) or id in s.get("muted",[]): return {}
		var changed:=Dialogue.mark_visible(s,id,serials,Dialogue.minute(ui.career),ui.career)
		if changed:
			var workspace=ui.page_container.find_child("SocialMessagesWorkspace" if ui.social_tab=="MESSAGES" else "SocialWorkspace",true,false)
			if is_instance_valid(workspace):
				var list:=workspace.find_child("SocialContactList",true,false) as ItemList
				var results:=workspace.find_child("SocialContactResults",true,false) as Label
				if list!=null and results!=null: _fill_contacts(ui,list,results,contacts)
			var nav:=ui.fixed_page_bar.find_child("SocialTabMESSAGES",true,false) as Button
			var total:=Dialogue.total_unread(s)
			if nav!=null: nav.text="Диалоги"+(" (%d)"%total if total>0 else "")
		return {"changed":changed,"confirmed":PrivateThread.Reads.confirmed(Dialogue.thread_messages(s,id),serials,"serial",func(row): return Dialogue.owner_read(s,id,row))}
	var link_sender_uid:=LinkSender.active_uid(ui.career)
	var link_peer_uid: String=links.faceit_profile_uid(p)
	var extra:=func(column: Control,row: Dictionary):
		var reply: Variant=row.get("reply")
		if row.get("source")=="DIRECT" and reply is Dictionary and reply.get("link_shared",false)==true and links.faceit_shared_message_open(ui.career,p,row):
			var shortcut: Button=ui._button("Открыть профиль LINK",LinkRequest.open_shared.bind(ui,id,link_peer_uid,link_sender_uid),false)
			shortcut.name="SocialSharedLinkProfile"
			SocialDesign.action(shortcut,false,"LINK_PROFILE")
			column.add_child(shortcut)
	var transcript:=SocialDesign.surface(chat,Color("#141415"),Color("#313131"),13,10)
	(transcript.get_parent() as PanelContainer).size_flags_vertical=Control.SIZE_EXPAND_FILL
	PrivateThread.history(ui,transcript,s,id,false,Art.account_avatar(ui.career,id),"faceit-social-dm:"+account+":"+id,on_read,extra)
	var eligible: bool=not busy and Rules.can_message(ui.career,id)
	var guard:=func() -> bool:
		return active.call() and not ui.match_busy and not ui.activity_busy and not ui.planner_running and not ui.room_open and not ui.dm_waiting and not ui.role_selecting
	var edited:=func(value: String):
		if value.is_empty(): ui.social_drafts.erase(id)
		else: ui.social_drafts[id]=value
		var card:=ui.page_container.find_child("FaceitContact_"+id,true,false) as Button
		if is_instance_valid(card):
			var preview:=card.find_child("SocialPreview",true,false) as Label
			if is_instance_valid(preview):
				preview.text=str(preview.get_meta("previous","")) if value.strip_edges().is_empty() else "Черновик: "+value.strip_edges()
				preview.add_theme_color_override("font_color",SocialDesign.MUTED if value.strip_edges().is_empty() else SocialDesign.ORANGE)
	var commit:=func(input: LineEdit):
		if not Rules.can_message(ui.career,id): return
		# Capture the account and selected conversation before dispatch.
		input.editable=false
		_submit_message.call_deferred(ui,id,input,account,s)
	var open_topics:=func(input: LineEdit):
		if not Rules.can_message(ui.career,id): return
		var current: Dictionary=World.profile(ui.career,id)
		if current.is_empty(): return
		var shown:=Rules.public_presence(ui.career,id,Rules.presence(ui.career,id,ui.party_ids))
		var options:=Dialogue.suggestions(ui.career,s,id,shown,0.0,ui.ui_language)
		load("res://scripts/social_dialogue_menu.gd").open(ui,id,input,current,presence_text(ui,id,shown),ui._t(Dialogue.relationship(s,id)),int(bond["trust"]),options)
	var allow_party: bool=not invite.disabled and not joined and ui.npc_party_host.is_empty()
	var composer:=PrivateThread.compose(ui,chat,s,id,false,status,str(ui.social_drafts.get(id,"")),eligible,guard,edited,commit,open_topics,allow_party)
	composer.set_meta("link_peer_uid",link_peer_uid)
	composer.set_meta("link_sender_uid",link_sender_uid)
	if is_instance_valid(discuss):
		discuss.disabled=not eligible
		discuss.pressed.connect(func():
			if not guard.call() or not Rules.can_message(ui.career,id): return
			if PrivateThread.Moments.shared(s,id)!=last: return
			PrivateThread.draft(composer,PrivateThread.Moments.review_prompt(last)))
	if not restricted: PrivateThread.highlights(ui,details,chat,s,id,false)
	if ui.social_show_inquiry and Accounts.encountered(ui.career,id):
		ModerationModule.account_inquiry(ui,panel,id,true)
	RuntimeUI.stabilize_layout(panel)

static func _recent_together(ui, parent: Control, game: Dictionary) -> Button:
	LinkSections.divider(parent)
	LinkDesk.line(parent,"ПОСЛЕДНЯЯ ИГРА ВМЕСТЕ",14,SocialDesign.ORANGE)
	var card:=PanelContainer.new()
	card.name="SocialLatestSharedMap"
	card.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	card.custom_minimum_size.y=95
	parent.add_child(card)
	if str(game.map).to_upper() in Art.MAP_PHOTOS:
		var image:=TextureRect.new()
		image.texture=Art.map_art(str(game.map))
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.add_child(image)
	var overlay:=SocialDesign.surface(card,Color("#101013c4"),Color("#544640"),13,11)
	var heading:=LinkDesk.h(overlay,5)
	var arena:=LinkDesk.line(heading,str(game.map),21,WHITE)
	arena.tooltip_text=str(game.map)
	arena.mouse_filter=Control.MOUSE_FILTER_PASS
	var discuss:=PrivateThread.action(heading,"Обсудить",false,false,"MESSAGES")
	discuss.name="PrivateDiscussMap"
	discuss.custom_minimum_size.y=30
	discuss.add_theme_font_size_override("font_size",14)
	discuss.tooltip_text="Вставить в черновик вопрос о последней совместной игре."
	var score:=str(game.score)
	if game.won is bool: score+=("   Победа" if game.won else "   Поражение")
	var footer:=LinkDesk.h(overlay,8)
	LinkDesk.line(footer,score,17,SocialDesign.ONLINE if game.won==true else WHITE)
	if game.has("day") and int(game.day)<=int(ui.career.get("day",1)):
		LinkDesk.line(footer,"День %d"%int(game.day),14,SocialDesign.INK,false)
	return discuss

static func _faceit_request_button(ui, actions: Control, s: Dictionary, p: Dictionary) -> void:
	var link_action:=LinkRequest.new()
	link_action.name="SocialOpenLinkProfile"
	link_action.configure(ui,p,false,s)
	SocialDesign.action(link_action,false,"LINK_PROFILE")
	link_action.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#292335"),Color("#68528d"),10,5))
	link_action.add_theme_color_override("font_color",Color("#d9c7ff"))
	actions.add_child(link_action)

static func _submit_message(ui,id: String,input: LineEdit, account: String, state: Dictionary) -> void:
	if not is_instance_valid(ui) or not is_instance_valid(input) or not input.is_visible_in_tree() or input.is_queued_for_deletion(): return
	if ui.active_page!="SOCIAL" or not ui.faceit_workspace or ui.social_tab not in ["MESSAGES","FRIENDS"] or ui.social_contact_id!=id or Accounts.active_id(ui.career)!=account or not is_same(state,Rules.social(ui.career)): return
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.room_open or ui.dm_waiting or ui.role_selecting or not Rules.can_message(ui.career,id): return
	var value:=input.text.strip_edges()
	if not value.is_empty() and LinkRequest.can_submit(ui,id,input,value): ui._send_social_message(id,value)
	if is_instance_valid(input) and input.is_visible_in_tree(): input.editable=true

static func _social_menu_action(action: int, ui, panel: Control, s: Dictionary, contacts: Array, id: String, nickname: String) -> void:
	if not is_instance_valid(ui) or not is_instance_valid(panel):
		return
	if ui.match_busy or ui.activity_busy:
		return
	if action == 0:
		ui._favorite_friend(id)
	elif action == 1:
		ui._set_npc_restriction(id,"muted",not (id in s["muted"]))
	elif action == 2:
		if Accounts.encountered(ui.career,id):
			ui.social_show_inquiry = not ui.social_show_inquiry
			# Do not destroy/rebuild the emitting popup during its own signal.
			Callable(_social_detail).call_deferred(ui,panel,s,contacts)
	elif action == 3:
		var confirm := ConfirmationDialog.new()
		confirm.title="Удалить из друзей?"
		panel.add_child(confirm)
		confirm.confirmed.connect(Callable(ui,"_set_friend").bind(id,false))
		confirm.canceled.connect(confirm.queue_free)
		confirm.dialog_text=nickname
		DecisionUI.ask(confirm,"FACEIT   /   ДРУЗЬЯ",DecisionUI.ROSE,"Удалить")
