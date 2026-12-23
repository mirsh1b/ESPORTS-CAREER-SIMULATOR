extends "res://scripts/faceit_ui/kit.gd"

const Challenges = preload("res://scripts/faceit_ui/challenges.gd")
const Friendships = preload("res://scripts/faceit_ui/friendships.gd")

static func _open_request_count(state: Dictionary) -> int:
	var total := 0
	for request in state["friend_requests"].values():
		total += int(request.get("status","") in ["PENDING","INCOMING"])
	return total

# FACEIT requests: compact inbox, pending actions first, chronological archive.
# Only presentation changes here; Rules owns request lifetime and eligibility.
static func _request_surface(parent: Control, fill: Color, edge: Color, padding: int, accent: Color = Color.TRANSPARENT) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var skin := StyleBoxFlat.new()
	skin.bg_color=fill
	skin.border_color=edge if accent==Color.TRANSPARENT else accent
	skin.set_border_width_all(1)
	if accent!=Color.TRANSPARENT: skin.border_width_left=3
	skin.set_corner_radius_all(4)
	skin.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel",skin)
	parent.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",5)
	panel.add_child(stack)
	return stack

static func _request_metric(ui, parent: Control, caption: String, value: String, tint: Color) -> Label:
	var tile := _request_surface(parent,Color("#212121"),Color("#343434"),10)
	var panel := tile.get_parent() as PanelContainer
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x=125
	tile.add_child(ui._label(caption,12,MUTED,true))
	var count: Label=ui._label(value,24,tint,true)
	tile.add_child(count)
	return count

static func _request_status_caption(ui, entry: Dictionary, direction: String) -> String:
	var ru: bool=ui.ui_language=="ru"
	var status := str(entry.get("status",""))
	match status:
		"INCOMING": return "Требует ответа" if ru else "Needs your response"
		"PENDING": return "Ожидает ответа" if ru else "Awaiting response"
		"ACCEPTED": return "Принята" if ru else "Accepted"
		"DECLINED": return "Отклонена" if ru else "Declined"
		"EXPIRED":
			if direction=="OUT" and not entry.has("read_minute"): return "Истекла · без ответа" if ru else "Expired · no response"
			return "Истекла" if ru else "Expired"
		"CANCELLED": return "Отменена" if ru else "Cancelled"
		"FRIENDSHIP ENDED": return "Дружба завершена" if ru else "Friendship ended"
	return ui._t(status)

static func _request_row(ui, parent: Control, entry: Dictionary, p: Dictionary, direction: String, day: int, live: Variant) -> Dictionary:
	var id := str(entry["id"])
	var ru: bool=ui.ui_language=="ru"
	var status := str(entry.get("status",""))
	var active := status in ["PENDING","INCOMING"]
	var orange := Color("#ff780d")
	var tint := orange if active else (Color("#74d89c") if status=="ACCEPTED" else (Color("#ef9292") if status=="DECLINED" else MUTED))
	var card := _request_surface(parent,Color("#22201e") if active else Color("#1c1c1c"),Color("#333333"),9,orange if active else Color.TRANSPARENT)
	card.name="Request_"+id
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation",16)
	flow.add_theme_constant_override("v_separation",6)
	card.add_child(flow)
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x=205
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation",2)
	flow.add_child(identity)
	var profile: Button=ui._profile_button(id,str(p["name"]),44,205,"",true)
	profile.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	profile.add_theme_color_override("font_color",WHITE)
	profile.add_theme_color_override("font_hover_color",orange)
	profile.add_theme_font_size_override("font_size",16)
	identity.add_child(profile)
	var presence := Rules.presence(ui.career,id,ui.party_ids,live)
	var public_status := Rules.public_presence(ui.career,id,presence)
	var presence_label: Label=ui._label("● "+presence_text(ui,id,presence),12,presence_color(public_status),false)
	presence_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	presence_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	presence_label.tooltip_text=presence_text(ui,id,presence)
	identity.add_child(presence_label)
	var rating := HBoxContainer.new()
	rating.custom_minimum_size.x=112
	rating.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	rating.add_theme_constant_override("separation",6)
	flow.add_child(rating)
	var elo := int(p["elo"])
	rating.add_child(Portal.LevelBadge.make(elo,ru,34.0))
	var score := VBoxContainer.new()
	score.add_theme_constant_override("separation",1)
	rating.add_child(score)
	score.add_child(ui._label("ELO",10,MUTED,true))
	score.add_child(ui._label(str(elo),18,WHITE,true))
	var result := VBoxContainer.new()
	result.custom_minimum_size.x=168
	result.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	result.add_theme_constant_override("separation",3)
	flow.add_child(result)
	result.add_child(ui._label("СТАТУС" if ru else "STATUS",10,MUTED,true))
	var label: Label=ui._label(_request_status_caption(ui,entry,direction),13,tint,true)
	label.name="RequestStatus_"+id
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.add_child(label)
	if status=="PENDING" and not entry.has("read_minute"):
		result.add_child(ui._label("Не прочитано" if ru else "Unread",11,MUTED,false))
	var dates := VBoxContainer.new()
	dates.custom_minimum_size.x=172
	dates.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	dates.add_theme_constant_override("separation",2)
	flow.add_child(dates)
	var sent := int(entry.get("sent",day))
	dates.add_child(ui._label(("День %d · %d дн. назад" if ru else "Day %d · %d days ago")%[sent,maxi(0,day-sent)],12,WHITE,false))
	if not active and entry.has("resolved"):
		dates.add_child(ui._label(("Завершено: день %d" if ru else "Resolved: day %d")%int(entry["resolved"]),11,MUTED,false))
	elif active and entry.has("expires"):
		dates.add_child(ui._label(("Срок до дня %d" if ru else "Expires day %d")%int(entry["expires"]),11,MUTED,false))
	if active:
		# Preserve the existing guarded callbacks, restrictions and busy states.
		Friendships.friendship_controls(ui,card,id)
		return {"panel":card.get_parent(),"flow":flow,"status":label,"dates":dates}
	return {}

static func _social_requests(ui,state: Dictionary,direction: String, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	var ru: bool=ui.ui_language=="ru"
	var incoming := direction=="IN"
	var requests := VBoxContainer.new()
	requests.name="SocialIncomingRequests" if incoming else "SocialOutgoingRequests"
	requests.add_theme_constant_override("separation",9)
	parent.add_child(requests)
	var orange := Color("#ff780d")
	var rows := Rules.request_rows(state,direction)
	var pending: Array=[]
	var archive: Array=[]
	for entry in rows:
		if entry.get("status","") in ["PENDING","INCOMING"]: pending.append(entry)
		else: archive.append(entry)
	var header := _request_surface(requests,Color("#201d1b"),Color("#3d3027"),12,orange)
	header.add_child(ui._label(("Входящие запросы" if incoming else "Исходящие запросы") if ru else ("Incoming requests" if incoming else "Outgoing requests"),25,WHITE,true))
	var intro: Label=ui._label(("Управляй заявками в друзья и просматривай историю." if incoming else "Следи за отправленными заявками и ответами игроков.") if ru else ("Manage friend requests and review your history." if incoming else "Track sent requests and player responses."),13,MUTED,false)
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	header.add_child(intro)
	var metrics := HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation",8)
	metrics.add_theme_constant_override("v_separation",6)
	requests.add_child(metrics)
	var pending_count:=_request_metric(ui,metrics,"ОЖИДАЮТ" if ru else "PENDING",str(pending.size()) if incoming else "%d / 20"%pending.size(),orange)
	var archive_count:=_request_metric(ui,metrics,"ИСТОРИЯ" if ru else "HISTORY",str(archive.size()),WHITE)
	if not incoming:
		_request_metric(ui,metrics,"СЕГОДНЯ" if ru else "SENT TODAY","%d / 5"%int(state["request_count"]),WHITE)
		var limits: Label=ui._label("Срок действия исходящей заявки: 14 игровых дней" if ru else "Outgoing requests expire after 14 in-game days",12,MUTED,false)
		limits.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		requests.add_child(limits)
	var day := int(ui.career["day"])
	var live := Rules.live_owners(ui.career)
	var active_list := VBoxContainer.new()
	active_list.add_theme_constant_override("separation",5)
	requests.add_child(active_list)
	var active_title: Label=ui._label(("АКТИВНЫЕ ЗАЯВКИ · %d" if ru else "ACTIVE REQUESTS · %d")%pending.size(),15,orange,true)
	active_list.add_child(active_title)
	var cards: Dictionary={}
	for entry in pending:
		var p := World.profile(ui.career,str(entry["id"]))
		if p.is_empty(): continue
		cards[str(entry["id"])]=_request_row(ui,active_list,entry,p,direction,day,live)
	if cards.is_empty():
		var empty := _request_surface(active_list,Color("#1b1b1b"),Color("#333333"),12)
		empty.add_child(ui._label("Нет заявок, требующих ответа." if ru else "No requests awaiting a response.",13,MUTED,false))
	var history := VBoxContainer.new()
	history.add_theme_constant_override("separation",5)
	requests.add_child(history)
	var history_title: Label=ui._label(("ИСТОРИЯ ЗАЯВОК · %d" if ru else "REQUEST HISTORY · %d")%archive.size(),15,WHITE,true)
	history.add_child(history_title)
	var archived: Dictionary={}
	for entry in archive:
		var p := World.profile(ui.career,str(entry["id"]))
		if p.is_empty(): continue
		_request_row(ui,history,entry,p,direction,day,live)
		archived[str(entry["id"])]=true
	var placeholder: Control
	if archived.is_empty():
		var empty := _request_surface(history,Color("#1b1b1b"),Color("#333333"),12)
		empty.add_child(ui._label("Завершённых заявок пока нет." if ru else "No completed requests yet.",13,MUTED,false))
		placeholder=empty.get_parent() as Control
	if incoming:
		var statuses: Dictionary={}
		for entry in rows: statuses[entry["id"]]=entry.get("status","")
		requests.set_meta("incoming_view",{
			"day":day,"slot":Accounts.active_id(ui.career),"statuses":statuses,"cards":cards,"archived":archived,
			"active":active_list,"history":history,"placeholder":placeholder,"pending_count":pending_count,
			"archive_count":archive_count,"active_title":active_title,"history_title":history_title})

# Declining doesn't change the friend roster. Keep the existing profile, presence
# and Elo controls and move this one row in the same order as Rules.request_rows.
# If another request also changed, let the normal page render reconcile it.
static func refresh_declined_request(ui,id: String) -> bool:
	if ui.active_page!="SOCIAL" or not ui.faceit_workspace or ui.social_tab!="INCOMING": return false
	if ui.faceit_login_required or not Accounts.signed_in(ui.career): return false
	if not is_instance_valid(ui.page_container) or not is_instance_valid(ui.fixed_page_bar): return false
	var requests:=ui.page_container.get_node_or_null("SocialIncomingRequests") as VBoxContainer
	var tab:=ui.fixed_page_bar.get_node_or_null("SocialTabs/SocialTabINCOMING") as Button
	var notice:=ui.page_container.find_child("SocialActionNotice",true,false) as Label
	if requests==null or tab==null or notice==null: return false
	var view: Dictionary=requests.get_meta("incoming_view",{})
	if view.get("slot")!=Accounts.active_id(ui.career) or view.get("day")!=ui.career.get("day"): return false
	var statuses: Dictionary=view["statuses"]
	var cards: Dictionary=view["cards"]
	var archived: Dictionary=view["archived"]
	if statuses.get(id)!="INCOMING" or not cards.has(id): return false
	var rows:=Rules.request_rows(ui.career["faceit_social"],"IN")
	if rows.size()!=statuses.size(): return false
	var pending:=0
	var position:=1 # History heading occupies the first row.
	var target: Dictionary={}
	for row in rows:
		var key:=str(row["id"])
		if key==id:
			if row.get("status")!="DECLINED" or not row.has("resolved"): return false
			target=row
		elif row.get("status","")!=statuses.get(key): return false
		elif row.get("status","") in ["INCOMING","PENDING"]: pending+=1
		elif target.is_empty() and archived.has(key): position+=1
	if target.is_empty(): return false
	var item: Dictionary=cards[id]
	var panel: Control=item["panel"]
	if not is_instance_valid(panel) or panel.is_queued_for_deletion(): return false
	var ru: bool=ui.ui_language=="ru"
	var history: VBoxContainer=view["history"]
	var card:=_request_surface(history,Color("#1c1c1c"),Color("#333333"),9)
	card.name="Request_"+id
	history.move_child(card.get_parent(),position)
	item["flow"].reparent(card,false)
	var status: Label=item["status"]
	status.text=_request_status_caption(ui,target,"IN")
	status.add_theme_color_override("font_color",Color("#ef9292"))
	var dates: VBoxContainer=item["dates"]
	if dates.get_child_count()>1: dates.get_child(1).queue_free()
	dates.add_child(ui._label(("Завершено: день %d" if ru else "Resolved: day %d")%int(target["resolved"]),11,MUTED,false))
	panel.hide()
	panel.queue_free()
	cards.erase(id)
	archived[id]=true
	statuses[id]="DECLINED"
	if is_instance_valid(view["placeholder"]):
		view["placeholder"].queue_free()
		view["placeholder"]=null
	if cards.is_empty():
		var empty:=_request_surface(view["active"],Color("#1b1b1b"),Color("#333333"),12)
		empty.add_child(ui._label("Нет заявок, требующих ответа." if ru else "No requests awaiting a response.",13,MUTED,false))
	var done:=rows.size()-pending
	view["pending_count"].text=str(pending)
	view["archive_count"].text=str(done)
	view["active_title"].text=("АКТИВНЫЕ ЗАЯВКИ · %d" if ru else "ACTIVE REQUESTS · %d")%pending
	view["history_title"].text=("ИСТОРИЯ ЗАЯВОК · %d" if ru else "REQUEST HISTORY · %d")%done
	tab.text=ui._t("Входящие"+(" (%d)"%pending if pending>0 else ""))
	tab.tooltip_text=tab.text
	notice.text=ui._t(ui.social_notice)
	notice.visible=true
	ConnectionPalette.faceit_controls(card.get_parent())
	return true

static func _social_invites(ui, state: Dictionary, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	if state["invites"].is_empty() and not state["duel_offers"].is_empty(): ui.set_meta("SocialOffer",1)
	var views := RuntimeUI.workspace_tabs(ui,parent,"SocialOffer",["Пати (%d)"%state["invites"].size(),"1×1 (%d)"%state["duel_offers"].size()] if ui.ui_language=="ru" else ["Party (%d)"%state["invites"].size(),"1v1 (%d)"%state["duel_offers"].size()])
	var inbox: VBoxContainer = ui._card(views[0], "ВХОДЯЩИЕ ПРИГЛАШЕНИЯ В ПАТИ", "%d ОЖИДАЮТ ОТВЕТА" % state["invites"].size(), 0)
	inbox.name = "SocialInvites"
	if state["invites"].is_empty():
		inbox.add_child(ui._label("Пока нет приглашений. Друзья могут сами позвать тебя в игру." if ui.ui_language=="ru" else "No invitations. Friends can invite you to play.", 12, MUTED, false))
	for id in state["invites"]:
		var p := World.profile(ui.career, str(id))
		if p.is_empty():
			continue
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		inbox.add_child(row)
		var name_label: Button = ui._nickname_button(str(id),ui._t("%s · expires day %d") % [p["name"], int(state["invite_expiry"].get(id, 0))],13,WHITE)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		if state["opponent_party_offers"].has(id):
			row.add_child(ui._label("Соперник оценил твою игру" if ui.ui_language=="ru" else "Impressed opponent",11,GREEN,true))
		elif state.get("reciprocal_offers",{}).has(id):
			var initiative: Label = ui._label("Сам зовёт в пати" if ui.ui_language=="ru" else "Invited you to play",11,GREEN,true)
			initiative.name = "ReciprocalInvite_"+str(id)
			initiative.tooltip_text = "Помнит ваши совместные игры и приглашения." if ui.ui_language=="ru" else "Remembers your previous games and invitations."
			row.add_child(initiative)
		elif state["requeue_offers"].has(id):
			row.add_child(ui._label("ХОЧЕТ СЫГРАТЬ СНОВА",11,GREEN,true))
		var accept: Button = ui._button("ПРИНЯТЬ", Callable(ui, "_respond_invite").bind(str(id), true), true)
		var status := Rules.presence(ui.career,str(id),ui.party_ids)
		row.add_child(ui._label(presence_text(ui,str(id),status),12,presence_color(status),true))
		var reason := Rules.party_accept_reason(ui.career,str(id))
		accept.disabled = ui.match_busy or ui.activity_busy or (ui.party_ids.size() >= World.PARTY_LIMIT and not ui.party_ids.has(id)) or not reason.is_empty()
		accept.tooltip_text = ui._t(reason) if not reason.is_empty() else accept.text
		row.add_child(accept)
		if not reason.is_empty():
			row.add_child(ui._label(ui._t(reason),11,MUTED,false))
		var decline: Button = ui._button("ОТКЛОНИТЬ", Callable(ui, "_respond_invite").bind(str(id), false), false)
		decline.disabled = ui.match_busy or ui.activity_busy
		row.add_child(decline)

	if state["duel_offers"].is_empty():
		var empty: VBoxContainer=ui._card(views[1],"ВЫЗОВЫ НА 1×1" if ui.ui_language=="ru" else "1V1 CHALLENGES","",0)
		empty.add_child(ui._label("Нет активных вызовов" if ui.ui_language=="ru" else "No active challenges",13,MUTED,false))
	else:
		Challenges.duel_challenges(ui,views[1],{},"DuelOfferAccept_")

static func _social_filters(ui, state: Dictionary, parent: Control = null) -> void:
	if parent==null: parent=ui.page_container
	var restrictions: VBoxContainer = ui._card(parent, "ФИЛЬТРЫ ОБЩЕНИЯ", "", 0)
	restrictions.name = "SocialFilters"
	if state["muted"].is_empty() and state["blocked"].is_empty():
		restrictions.add_child(ui._label("Нет игроков в списке ограничений.", 13, MUTED, false))
	for kind in ["muted", "blocked"]:
		for id in state[kind]:
			var p := World.profile(ui.career, str(id))
			if p.is_empty():
				continue
			var button: Button = ui._button("%s · %s" % [p["name"], "СНЯТЬ МУТ" if kind == "muted" else "РАЗБЛОКИРОВАТЬ"], Callable(ui, "_set_npc_restriction").bind(str(id), kind, false), false)
			button.disabled = ui.match_busy or ui.activity_busy
			restrictions.add_child(button)
