extends RefCounted

const DecisionUI = preload("res://scripts/decision_ui.gd")

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _set_faceit_tab(tab: String) -> void:
	if scene.match_busy or scene.activity_busy or scene.role_selecting or scene.planner_running or not tab in ["PLAY","MATCHES","ACCOUNTS","AVATARS","REPORTS","LFG"]:
		return
	if (scene.faceit_login_required or not State.FaceitAccounts.signed_in(scene.career)) and tab!="ACCOUNTS":
		return
	if scene.has_meta("faceit_archive_view"): scene.remove_meta("faceit_archive_view")
	# A completed match is not a navigation lock. Live rooms are still guarded.
	scene.room_open=false
	scene.faceit_tab = tab
	scene._show_page("FACEIT")
	scene.page_scroll.set_deferred("scroll_vertical",0)

func _faceit_account_busy() -> bool:
	return scene.match_busy or scene.activity_busy or scene.room_open or scene.role_selecting or scene.planner_running or scene.dm_waiting or scene.clock_step_active or not scene.npc_party_host.is_empty() or State.FaceitAccounts.session_busy(scene.career)

func _faceit_transition(action: String, value: String = "", pin: String = "", position := 0) -> void:
	if not scene.party_ids.is_empty() or not scene.npc_party_host.is_empty():
		scene.social_notice=State.FaceitPortal.words(scene,"Leave the party before changing accounts.","Сначала покинь пати, затем меняй аккаунт.")
		scene._show_page("FACEIT")
		return
	if _faceit_account_busy():
		return
	var deleting_active := action == "delete" and State.FaceitAccounts.active_id(scene.career) == value
	var status := State.FaceitAccounts.transition(scene.career, action, value, pin, Callable(SaveManager, "stage_career"), position)
	if status == "OK":
		if action == "delete":
			var notice := State.FaceitPortal.words(scene,"Account permanently deleted.","Аккаунт удалён.")
			if deleting_active:
				_faceit_account_changed(notice, true)
			else:
				scene.social_notice = notice
				scene.faceit_tab = "ACCOUNTS"
				scene._show_page("FACEIT")
			return
		_faceit_account_changed(State.FaceitPortal.words(scene,"Account updated.","Аккаунт обновлён.") if action!="logout" else "", action=="logout")
		return
	if status == "SAVE_FAILED":
		scene.social_notice = State.FaceitPortal.words(scene,"Save failed. Account and balance were not changed.","Не удалось сохранить. Аккаунт и баланс не изменились.")
	elif action == "create" and not State.FaceitAccounts.can_afford_registration(scene.career):
		scene.social_notice = State.FaceitPortal.words(scene,"Registration requires $100.","Для регистрации необходимо $100.")
	else:
		scene.social_notice = State.FaceitPortal.words(scene,"Account action failed: check nickname, limit or PIN.","Действие не выполнено: проверь ник, лимит или PIN.")
	scene.faceit_tab = "ACCOUNTS"
	scene._show_page("FACEIT")

func _faceit_sign_in_input(id: String, pin: LineEdit) -> void:
	_faceit_transition("switch", id, pin.text if is_instance_valid(pin) else "")

func _faceit_delete_input(id: String) -> void:
	if _faceit_account_busy():
		return
	var account: Dictionary = State.FaceitAccounts.state(scene.career)["own"].get(id, {})
	if account.is_empty():
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "FaceitDeleteConfirm"
	dialog.title = State.FaceitPortal.words(scene,"Delete FACEIT account?","Удалить FACEIT-аккаунт?")
	dialog.ok_button_text = State.FaceitPortal.words(scene,"Delete permanently","Удалить навсегда")
	dialog.cancel_button_text = State.FaceitPortal.words(scene,"Cancel","Отмена")
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 390
	var warning := Label.new()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.text = State.FaceitPortal.words(scene,"Delete %s? Elo, matches and contacts of this account will be lost. Your character, skills and money will remain. No refund.","Аккаунт %s. Рейтинг, матчи и контакты этого аккаунта будут потеряны. Персонаж, навыки и деньги останутся. Возврата денег нет.") % str(account["name"])
	body.add_child(warning)
	if State.FaceitAccounts.state(scene.career)["own"].size() == 1:
		var last := Label.new()
		last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		last.text = State.FaceitPortal.words(scene,"This is your last account. Ranked play requires a new or purchased account.","Это последний аккаунт. Для рейтинговых матчей потребуется новый или купленный аккаунт.")
		body.add_child(last)
	var pin := LineEdit.new()
	pin.secret = true
	pin.max_length = 8
	pin.placeholder_text = State.FaceitPortal.words(scene,"Account PIN","PIN аккаунта")
	pin.visible = not str(account.get("pin_digest", "")).is_empty()
	body.add_child(pin)
	dialog.add_child(body)
	scene.add_child(dialog)
	dialog.confirmed.connect(func():
		_faceit_transition("delete", id, pin.text)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.get_ok_button().add_theme_stylebox_override("normal",scene._make_style(Color("#a92d35"),Color("#c33b44"),4))
	dialog.get_ok_button().add_theme_stylebox_override("hover",scene._make_style(Color("#cf4049"),Color("#ef646c"),4))
	dialog.get_ok_button().add_theme_stylebox_override("pressed",scene._make_style(Color("#822029"),Color("#a92d35"),4))
	DecisionUI.form(dialog,body,"FACEIT   /   АККАУНТ",DecisionUI.ROSE)

func _faceit_create_input(entry: LineEdit) -> void:
	if is_instance_valid(entry):
		_faceit_transition("create", entry.text, "", int(entry.get_meta("picker_slot",0)))

func _faceit_rename_input(entry: LineEdit) -> void:
	if is_instance_valid(entry):
		_faceit_transition("rename", entry.text)

func _faceit_sign_out() -> void:
	_faceit_transition("logout")

func _faceit_pin_input(old_pin: LineEdit, new_pin: LineEdit) -> void:
	if scene.match_busy or scene.activity_busy or scene.room_open or not is_instance_valid(old_pin) or not is_instance_valid(new_pin):
		return
	var ok := State.FaceitAccounts.set_local_pin(scene.career,old_pin.text,new_pin.text)
	if ok:
		scene.social_notice = State.FaceitPortal.words(scene,"Local PIN updated.","Локальный PIN обновлён.")
		if not SaveManager.stage_career(scene.career):
			scene.social_notice = "Не удалось сохранить прогресс. Он пока только в памяти."
	else:
		scene.social_notice = State.FaceitPortal.words(scene,"Incorrect current PIN or invalid new PIN.","Неверный текущий PIN или недопустимый новый PIN.")
	scene._show_page("FACEIT")

func _faceit_set_avatar(choice: int) -> void:
	if scene.match_busy or scene.activity_busy or scene.room_open:
		return
	if State.FaceitAccounts.set_avatar(scene.career,choice):
		if not SaveManager.stage_career(scene.career):
			scene.social_notice = "Не удалось сохранить прогресс. Он пока только в памяти."
		scene._show_page("PROFILE" if scene.active_page=="PROFILE" else "FACEIT")

func _reset_faceit_account_view(logged_out: bool = false) -> void:
	State.CaptainLFG.stop(scene,true)
	scene.faceit_session_confirmed = not logged_out and State.FaceitAccounts.signed_in(scene.career)
	scene.faceit_login_required = scene.faceit_workspace and not scene.faceit_session_confirmed
	if is_instance_valid(scene.browser_shell): scene.browser_shell.reset_faceit_routes()
	State.SharedQueue.release_human(scene.career)
	scene.clock_running = false
	scene.clock_accumulator = 0.0
	scene.queue_generation += 1
	scene.party_ids.clear()
	scene.npc_party_host.clear()
	scene.party_idle.clear()
	if scene.has_meta("party_waiting"): scene.remove_meta("party_waiting")
	if scene.has_meta("npc_party_cancel_departure"): scene.remove_meta("npc_party_cancel_departure")
	scene.pending_lobby = {}
	scene.room_result = {}
	scene.room_open = false
	scene.social_contact_id = ""
	# LINK routes/drafts belong to the person; account reset only clears FACEIT.
	if scene.faceit_workspace or not scene.social_tab in ["LINK_DM","LINK_PROFILE","GROUPS","COMMUNITY","LINK_GUIDE","LINK_HQ","LINK_PEOPLE","LINK_FRIENDS","LINK_REQUESTS"]:
		scene.social_tab = "FRIENDS"
	scene.social_drafts.clear()
	scene.social_filter = ""
	scene.social_status_filter = 0
	scene.social_show_inquiry = false
	scene.social_presence_signature = ""
	scene.match_friend_notice = ""
	scene.profile_id = "you"
	scene.profile_tab = "FACEIT"
	scene.profile_return = "LADDER"
	scene.profile_return_scroll = 0
	scene.ladder_filter = "ALL"
	scene.ladder_sort = "ELO"
	scene.ladder_sort_ascending=false
	scene.ladder_search = ""
	scene.ladder_page = 0
	scene.stats_page = 0
	if scene.has_meta("faceit_archive_filters"): scene.remove_meta("faceit_archive_filters")
	scene.section_preferences["FACEIT_HOME"] = "QUEUE"
	if State.FaceitAccounts.has_account(scene.career):
		State.FaceitRules.social(scene.career)
		State.FaceitRules.sync_season(scene.career)
	scene.match_status = ""
	scene.social_notice = ""
	scene.faceit_tab = "ACCOUNTS" if logged_out else "PLAY"

func _faceit_account_changed(notice: String, logged_out: bool = false) -> void:
	var destination: Dictionary=scene.get_meta("pending_faceit_profile",{})
	var social_destination := str(scene.get_meta("pending_faceit_social",""))
	if scene.has_meta("pending_faceit_profile"): scene.remove_meta("pending_faceit_profile")
	if scene.has_meta("pending_faceit_social"): scene.remove_meta("pending_faceit_social")
	_reset_faceit_account_view(logged_out)
	scene.social_notice = notice
	if not logged_out and scene._faceit_can_resume() and not destination.is_empty() and not State.FaceitWorld.profile(scene.career,str(destination.get("id",""))).is_empty():
		var origin: Dictionary=destination.get("origin",{})
		if not origin.is_empty(): scene.set_meta("faceit_profile_origin",origin)
		scene._open_profile(str(destination["id"]),str(destination.get("tab","")))
		return
	if not logged_out and scene._faceit_can_resume() and social_destination in ["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS","LFG"]:
		scene._open_faceit_social(social_destination)
		return
	scene._show_page("FACEIT")

func _account_action(action: String, value: String) -> void:
	_faceit_transition(action, value)

func _account_investigate(id: String, method: String) -> void:
	if scene.match_busy or scene.activity_busy:
		return
	if State.FaceitAccounts.investigate_method(scene.career, id, method):
		scene._save_faceit_social()

func _ask_boost_contact(target: String, contact: String) -> void:
	if scene.match_busy or scene.activity_busy or target==contact or not State.FaceitRules.is_friend(scene.career,contact) or State.FaceitRules.is_muted(scene.career,contact) or not State.FaceitRules.can_message(scene.career,contact): return
	var uid:=State.BoostEvidence.account_uid(scene.career,State.FaceitWorld.profile(scene.career,target))
	if uid.is_empty(): return
	var day:=int(scene.career.get("day",1))
	var ru:=scene.ui_language=="ru"
	var notice: String=""
	var status:=State.FaceitRules.presence(scene.career,contact,scene.party_ids)
	var shared:=false
	if not status in ["ONLINE",State.SharedQueue.STATUS]:
		notice="Знакомый сейчас недоступен." if ru else "Your contact is unavailable."
	else:
		var profile:=State.FaceitWorld.profile(scene.career,contact)
		var stamp:=State.BoostEvidence.Session.capture(scene.career,profile)
		var observer:=str(stamp.get("operator_id",""))
		var event: String="private-inquiry:%s:%s:%d"%[contact,uid,day]
		if not observer.is_empty():
			shared=State.BoostEvidence.discuss(scene.career,observer,"you",uid,State.BoostEvidence.history(profile),event,day,true)
		notice=("Знакомый замечал необычную игру. Это только его мнение, не доказательство." if ru else "Your contact noticed unusual play. This is an opinion, not proof.") if shared else ("Новых сведений от знакомого нет." if ru else "No new information from this contact.")
	scene.set_meta("boost_contact_notice",{"uid":uid,"day":day,"text":notice})
	if shared: scene._save_faceit_social()
	else: scene._show_page(scene.active_page)

func _submit_faceit_report(id: String, reason: String) -> void:
	if scene.match_busy or scene.activity_busy:
		return
	if State.Moderation.submit_player(scene.career, id, reason):
		scene._save_faceit_social()
