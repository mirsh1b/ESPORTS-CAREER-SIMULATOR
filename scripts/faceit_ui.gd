extends "res://scripts/faceit_ui/kit.gd"

const AttributesModule = preload("res://scripts/faceit_ui/attributes.gd")
const Challenges = preload("res://scripts/faceit_ui/challenges.gd")
const Community = preload("res://scripts/faceit_ui/community.gd")
const Contacts = preload("res://scripts/faceit_ui/contacts.gd")
const Friendships = preload("res://scripts/faceit_ui/friendships.gd")
const Link = preload("res://scripts/faceit_ui/link.gd")
const Lobby = preload("res://scripts/faceit_ui/lobby.gd")
const ModerationModule = preload("res://scripts/faceit_ui/moderation.gd")
const Profile = preload("res://scripts/faceit_ui/profile.gd")
const Requests = preload("res://scripts/faceit_ui/requests.gd")
const Rivals = preload("res://scripts/faceit_ui/rivals.gd")
const RolesModule = preload("res://scripts/faceit_ui/roles.gd")

static func social(ui) -> void:
	if not ui.faceit_workspace:
		Link._link_social(ui)
		return
	var state := Rules.social(ui.career)
	if not ui.social_tab in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS"]: ui.social_tab="FRIENDS"
	# Party Hub has its own compact navigation and explicit back links.
	if ui.social_tab=="PARTNERS":
		Sessions.build(ui,ui.page_container)
		return
	var tabs := HFlowContainer.new()
	tabs.name = "SocialTabs"
	tabs.add_theme_constant_override("h_separation",5)
	tabs.add_theme_constant_override("v_separation",4)
	ui.fixed_page_bar.add_child(tabs)
	for item in [["FRIENDS","FRIENDS"],["INCOMING","INCOMING REQUESTS"],["OUTGOING","OUTGOING REQUESTS"],["INVITES","PARTY INVITES"],["MESSAGES","MESSAGES"],["COMMUNITY","COMMUNITIES"],["FILTERS","FILTERS"],["RIVALS","RIVALS"],["PARTNERS","Напарники"]]:
		var key := str(item[0])
		var title: String = str({"FRIENDS":"Друзья","INCOMING":"Входящие","OUTGOING":"Исходящие","INVITES":"Приглашения","MESSAGES":"Диалоги","COMMUNITY":"Сообщества","FILTERS":"Фильтры","RIVALS":"Соперники","PARTNERS":"Напарники","LFG":"Поиск пати"}[key])
		if key == "INVITES":
			var pending: int = state["invites"].size()+state["duel_offers"].size()
			if pending > 0:
				title += " (%d)" % pending
		if key in ["INCOMING","OUTGOING"]:
			var open := 0
			for request in Rules.request_rows(state,"IN" if key=="INCOMING" else "OUT"):
				open += int(request.get("status","") in ["PENDING","INCOMING"])
			if open>0:
				title += " (%d)" % open
		if key=="MESSAGES":
			var unread:=Dialogue.total_unread(state)
			if unread>0: title+=" (%d)"%unread
		var tab: Button = ui._button(title, Callable(ui, "_set_social_tab").bind(key), ui.social_tab == key) if ui.faceit_workspace else Link._link_button(ui,title,Callable(ui,"_set_social_tab").bind(key),ui.social_tab==key,Color("#a890ff"))
		tab.name = "SocialTab" + key
		SocialDesign.action(tab,ui.social_tab==key,key)
		tab.custom_minimum_size.y=32
		if ui.social_tab!=key:
			tab.add_theme_stylebox_override("normal",SocialDesign.skin(Color("#1b1b1b"),Color("#1b1b1b"),10,5))
		else:
			var active := SocialDesign.skin(Color("#302219"),Color("#302219"),10,5)
			active.border_width_bottom=3
			active.border_color=SocialDesign.ORANGE
			tab.add_theme_stylebox_override("normal",active)
			tab.add_theme_color_override("font_color",SocialDesign.ORANGE)
			tab.add_theme_color_override("icon_normal_color",SocialDesign.ORANGE)
		tabs.add_child(tab)
	# Rivals need neither a friend-presence scan nor the party toolbar.
	if ui.social_tab=="RIVALS":
		Rivals._rival_list(ui,state)
		return
	if ui.social_tab=="COMMUNITY":
		Community.community(ui)
		return
	var live := World.live_ids(ui.career)
	var contacts := Contacts._contacts(ui,state,live)
	SocialDesign.header(ui,contacts)
	match ui.social_tab:
		"INCOMING":
			Requests._social_requests(ui,state,"IN")
		"OUTGOING":
			Requests._social_requests(ui,state,"OUT")
		"INVITES":
			Requests._social_invites(ui, state)
		"MESSAGES":
			Contacts._social_workspace(ui,state,contacts)
		"FILTERS":
			Requests._social_filters(ui, state)
		_:
			Contacts._social_workspace(ui, state, contacts)

static func conversation(ui, parent: Control) -> void:
	var s := Rules.social(ui.career)
	var id: String = ui.social_contact_id
	if not Rules.is_friend(ui.career, id):
		id = ""
	var card: VBoxContainer = ui._card(parent, "СООБЩЕНИЯ", "ЛИЧНЫЕ РЕАКЦИИ / ПАМЯТЬ О ДРУЗЬЯХ", 0)
	if not id.is_empty():
		var p := World.profile(ui.career, id)
		if not p.is_empty():
			card.add_child(ui._button("ВСЕ СООБЩЕНИЯ", Callable(ui, "_clear_social_contact"), false))
			card.add_child(ui._nickname_button(id,str(p["name"]),22,WHITE,true))
			Friendships.bond_panel(ui, card, id)
			var buttons := HFlowContainer.new()
			card.add_child(buttons)
			for action in Dialogue.ACTIONS:
				var button: Button = ui._button(ui._t(action), Callable(ui, "_social_action").bind(id, action), action == "CHECKIN")
				button.disabled = ui.match_busy or ui.activity_busy or not Dialogue.can_contact(ui.career, s, id) or Rules.presence(ui.career,id,ui.party_ids) not in ["ONLINE","PARTY","QUEUED FOR FACEIT"]
				buttons.add_child(button)
			card.add_child(ui._label("Одно действие в переписке за игровой час.", 11, MUTED, false))
			if Accounts.encountered(ui.career, id):
				ModerationModule.account_inquiry(ui, card, id, true)
	var count := 0
	for msg in s["dialogue_feed"]:
		if not id.is_empty() and msg["id"] != id:
			continue
		if msg["id"] in s["blocked"] or msg["id"] in s["muted"]:
			continue
		var p := World.profile(ui.career, str(msg["id"]))
		if p.is_empty():
			continue
		var row := VBoxContainer.new()
		card.add_child(row)
		var heading := "%s · %s · D%d %02d:%02d" % [p["name"], ui._t(str(msg["source"])), floori(float(msg["minute"]) / 1440.0) + 1, floori(float(int(msg["minute"]) % 1440) / 60.0), int(msg["minute"]) % 60]
		row.add_child(ui._label(heading, 12, GREEN, true))
		var body: Label = ui._label(Dialogue.message_text(msg,ui.ui_language), 14, WHITE, false)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(body)
		count += 1
		if count >= 12:
			break
	if count == 0:
		card.add_child(ui._label("Сообщений пока нет. Выбери друга, чтобы начать переписку.", 12, MUTED, false))

static func update_online_label(ui, label: Label, supplied: Dictionary={}) -> void:
	Lobby.update_online_label(ui, label, supplied)

static func _queue_activity(ui,card: Control) -> void:
	Lobby._queue_activity(ui, card)

static func refresh_online(ui,cooperative: bool=false,queue_event: bool=false) -> void:
	await Lobby.refresh_online(ui, cooperative, queue_event)

static func party(ui, card: Control) -> void:
	Lobby.party(ui, card)

static func season_summary(ui, card: Control) -> void:
	Lobby.season_summary(ui, card)

static func _link_button(ui, label_text: String, action: Callable, selected: bool, accent: Color) -> Button:
	return Link._link_button(ui, label_text, action, selected, accent)

static func link_page(ui, page: String) -> VBoxContainer:
	return Link.link_page(ui, page)

static func _link_social(ui) -> void:
	Link._link_social(ui)

static func link_guest(ui) -> void:
	Link.link_guest(ui)

static func _contacts(ui, s: Dictionary, live: Variant) -> Array:
	return Contacts._contacts(ui, s, live)

static func _social_workspace(ui, s: Dictionary, contacts: Array, parent: Control = null) -> void:
	Contacts._social_workspace(ui, s, contacts, parent)

static func refresh_contacts(ui) -> bool:
	return Contacts.refresh_contacts(ui)

static func _social_requests(ui,state: Dictionary,direction: String, parent: Control = null) -> void:
	Requests._social_requests(ui, state, direction, parent)

static func refresh_declined_request(ui,id: String) -> bool:
	return Requests.refresh_declined_request(ui, id)

static func _social_invites(ui, state: Dictionary, parent: Control = null) -> void:
	Requests._social_invites(ui, state, parent)

static func _social_filters(ui, state: Dictionary, parent: Control = null) -> void:
	Requests._social_filters(ui, state, parent)

static func profile(ui) -> void:
	Profile.profile(ui)

static func duel_block_reason(ui,id: String) -> String:
	return Challenges.duel_block_reason(ui, id)

static func refresh_duel_challenges(ui) -> void:
	Challenges.refresh_duel_challenges(ui)

static func duel_challenges(ui,parent: Control,result: Dictionary={},play_prefix: String="PostMatchDuelPlay_") -> void:
	Challenges.duel_challenges(ui, parent, result, play_prefix)

static func post_match(ui, parent: Control, result: Dictionary) -> void:
	RolesModule.post_match(ui, parent, result)

static func role_card(ui, parent: Control, p: Dictionary, editable: bool, compact: bool = false) -> void:
	RolesModule.role_card(ui, parent, p, editable, compact)

static func community(ui, parent: Control = null) -> void:
	Community.community(ui, parent)

static func pro_game_panel(ui,parent: Control,development: Dictionary) -> void:
	AttributesModule.pro_game_panel(ui, parent, development)

static func attribute_panel(ui, parent: Control, development: Dictionary) -> void:
	AttributesModule.attribute_panel(ui, parent, development)

static func friendship_history_panel(ui,parent: Control,id: String,current_teammate: bool = false) -> void:
	Friendships.friendship_history_panel(ui, parent, id, current_teammate)

static func friendship_controls(ui,parent: Control,id: String) -> void:
	Friendships.friendship_controls(ui, parent, id)

static func sorted_friends(s: Dictionary) -> Array:
	return Friendships.sorted_friends(s)

static func bond_panel(ui, card: Control, id: String) -> void:
	Friendships.bond_panel(ui, card, id)

static func condition_card(ui, parent: Control, profile: Dictionary, editable: bool) -> void:
	Friendships.condition_card(ui, parent, profile, editable)

static func accounts(ui, parent: Control) -> void:
	ModerationModule.accounts(ui, parent)

static func boost_inquiry(ui,parent: Control,id: String) -> void:
	ModerationModule.boost_inquiry(ui, parent, id)

static func account_inquiry(ui, parent: Control, id: String, direct: bool) -> void:
	ModerationModule.account_inquiry(ui, parent, id, direct)

static func report_panel(ui, parent: Control, id: String) -> void:
	ModerationModule.report_panel(ui, parent, id)

static func moderation_center(ui, parent: Control) -> void:
	ModerationModule.moderation_center(ui, parent)

static func _rival_list(ui,s: Dictionary, parent: Control = null) -> void:
	Rivals._rival_list(ui, s, parent)
