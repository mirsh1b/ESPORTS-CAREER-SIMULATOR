extends "res://scripts/faceit_ui/kit.gd"

const Friendships = preload("res://scripts/faceit_ui/friendships.gd")

static func accounts(ui, parent: Control) -> void:
	var state := Accounts.state(ui.career)
	var card: VBoxContainer = ui._card(parent, "АККАУНТЫ FACEIT", "УПРАВЛЕНИЕ АККАУНТАМИ", 0)
	card.add_child(ui._label(ui._t("ACTIVE") + ": " + Accounts.nickname(ui.career), 16, GREEN, true))
	card.add_child(ui._label("Навыки и карьера общие. ELO, друзья и история матчей у каждого аккаунта отдельные.", 12, MUTED, false))
	for id in state["own"]:
		var account: Dictionary = state["own"][id]
		var row := HFlowContainer.new()
		card.add_child(row)
		row.add_child(ui._label(ui._t("%s · %s · %d ELO · %d matches") % [str(account["name"]), ui._t("MAIN ACCOUNT" if id == "main" else "ALT ACCOUNT"), int(Accounts.value(ui.career, id, "elo", 650)), int(Accounts.value(ui.career, id, "matches", 0))], 13, WHITE, true))
		var active: bool = id == state["active"]
		var button: Button = ui._button("АКТИВЕН" if active else "СМЕНИТЬ АККАУНТ", Callable(ui, "_account_action").bind("switch", id), false)
		button.disabled = active or ui.match_busy or ui.activity_busy or ui.room_open
		row.add_child(button)
	var can_rename := Accounts.active_id(ui.career) == "main" and int(ui.career["matches"]) == 0
	if Accounts.free_slots(ui.career)>0 or can_rename:
		var entry := LineEdit.new()
		entry.placeholder_text = ui._t("FACEIT nickname")
		entry.max_length = 20
		card.add_child(entry)
		var actions := HFlowContainer.new()
		card.add_child(actions)
		if Accounts.free_slots(ui.career)>0:
			var create: Button = ui._button("СОЗДАТЬ АККАУНТ · $100", func(): ui._account_action("create", entry.text), true)
			create.disabled = ui.match_busy or ui.activity_busy or ui.room_open or not Accounts.can_afford_registration(ui.career)
			actions.add_child(create)
		if can_rename:
			var rename: Button = ui._button("ЗАДАТЬ НИКНЕЙМ ОСНОВНОГО АККАУНТА", func(): ui._account_action("rename", entry.text), false)
			rename.disabled = ui.match_busy or ui.activity_busy or ui.room_open
			actions.add_child(rename)
	if not ui.social_notice.is_empty():
		card.add_child(ui._label(ui.social_notice, 12, MUTED, false))

# Account control changes are a separate hypothesis from owning a smurf.
static func boost_inquiry(ui,parent: Control,id: String) -> void:
	var profile:=World.profile(ui.career,id)
	var uid:=BoostEvidence.account_uid(ui.career,profile)
	if uid.is_empty(): return
	var day:=int(ui.career.get("day",1))
	var ru: bool=ui.ui_language=="ru"
	var card: VBoxContainer=ui._card(parent,"ЧАСТНЫЙ РАЗГОВОР" if ru else "PRIVATE CONVERSATION","Только мнение знакомого, не доказательство" if ru else "A contact's opinion, not proof",0)
	card.name="BoostSuspicion"
	# Choose a real contact; do not reveal which NPC holds private evidence
	# before the player actually asks them.
	var picker:=OptionButton.new()
	picker.name="BoostRumorContact"
	picker.clip_text=true
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var social:=Rules.social(ui.career)
	var friends: Array=social.get("friends",[])
	for friend in friends:
		if not friend is String or friend==id or friend in social.get("blocked",[]) or friend in social.get("muted",[]): continue
		var contact:=Rules.contact_profile(ui.career,friend)
		if contact.is_empty(): continue
		picker.add_item(str(contact.get("name",friend)))
		picker.set_item_metadata(picker.item_count-1,friend)
	if picker.item_count>0:
		card.add_child(picker)
		var request := func():
			if picker.selected>=0: ui.call("_ask_boost_contact",id,str(picker.get_item_metadata(picker.selected)))
		var ask: Button=ui._button("Спросить знакомого" if ru else "Ask a contact",request,false)
		ask.name="BoostRumorAsk"
		ask.disabled=ui.match_busy or ui.activity_busy
		card.add_child(ask)
	else:
		var empty: Label=ui._label("Нет доступных знакомых для разговора." if ru else "No available contacts to ask.",12,MUTED,false)
		empty.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(empty)
	var notice: Dictionary=ui.get_meta("boost_contact_notice",{})
	if notice.get("uid")==uid and int(notice.get("day",0))==day:
		var message: Label=ui._label(str(notice.get("text","")),12,MUTED,false)
		message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.add_child(message)

static func account_inquiry(ui, parent: Control, id: String, direct: bool) -> void:
	# Do not present the old hidden-owner shortlist or guessed confidence as
	# evidence. Preserve its saved rows until stage 5/6 migration is defined.
	var recognition=load("res://scripts/identity_recognition_ui.gd")
	recognition.build(ui,parent,World.profile(ui.career,id),id)
	if Accounts.encountered(ui.career,id): boost_inquiry(ui,parent,id)
	if not direct and Rules.is_friend(ui.career,id):
		parent.add_child(ui._button("НАПИСАТЬ",Callable(ui,"_open_social_contact").bind(id),true))
	elif not direct and Accounts.encountered(ui.career,id) and not Rules.is_blocked(ui.career,id):
		Friendships.friendship_controls(ui,parent,id)

static func report_panel(ui, parent: Control, id: String) -> void:
	var card: VBoxContainer = ui._card(parent, "ПОЖАЛОВАТЬСЯ НА ИГРОКА", "Жалобы рассматриваются. Одних подозрений недостаточно.", 0)
	var picker := OptionButton.new()
	picker.name = "FaceitReportReason"
	for reason in Moderation.REASONS:
		picker.add_item(ui._t(reason))
	card.add_child(picker)
	var available := false
	for index in range(Moderation.REASONS.size()):
		var reason: String = Moderation.REASONS[index]
		if not Moderation.can_report(ui.career, id, reason):
			picker.set_item_disabled(index, true)
		elif not available:
			picker.select(index)
			available = true
	var submit: Button = ui._button("ОТПРАВИТЬ ЖАЛОБУ", func(): ui._submit_faceit_report(id, Moderation.REASONS[picker.selected]), false)
	submit.name = "FaceitReportSubmit"
	submit.disabled = ui.match_busy or ui.activity_busy or not available
	picker.item_selected.connect(func(index: int): submit.disabled = ui.match_busy or ui.activity_busy or not Moderation.can_report(ui.career, id, Moderation.REASONS[index]))
	card.add_child(submit)
	if not available:
		card.add_child(ui._label("Жалоба недоступна: нужен недавний матч или действует период ожидания.", 11, MUTED, false))
	for item in Moderation.personal_cases(ui.career):
		if item["target"] == id and bool(item["outgoing"]):
			card.add_child(ui._label("#%d · %s · %s" % [int(item["number"]), ui._t(str(item["reason"])), ui._t(str(item["status"]))], 12, MUTED, false))
			if int(item.get("elo_refund", 0)) > 0:
				card.add_child(ui._label(("+%d ELO возвращено" if ui.ui_language=="ru" else "+%d ELO refunded") % int(item["elo_refund"]), 13, GREEN, true))

static func moderation_center(ui, parent: Control) -> void:
	preload("res://scripts/faceit_reports_ui.gd").new().build(ui,parent)
