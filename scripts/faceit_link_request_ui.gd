extends Button

# One view of the existing FACEIT request ledger. No account discovery or
# consent decisions here: the ordinary message handler owns both.
const Links = preload("res://scripts/link_faceit_connections.gd")
const Chat = preload("res://scripts/social_dialogue.gd")
const Identity = preload("res://scripts/identity_communication.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const World = preload("res://scripts/faceit_world.gd")

var _ui
var _profile := false
var _id := ""
var _peer_uid := ""
var _sender := ""
var _mode := ""
var _snapshot: Dictionary = {}
var _at := 0
var _serial := 0
var _clock: Timer

static func busy_reason(ui,profile_open: bool=false) -> String:
	if ui.role_selecting: return "Сейчас идёт выбор ролей. Переход будет доступен после выхода из комнаты матча."
	if ui.match_busy: return "Идёт матч FACEIT. Дождись его завершения и выйди из комнаты."
	if ui.room_open and not (profile_open and ui.has_method("_profile_room_settled") and ui._profile_room_settled()):
		return "Открыта комната матча FACEIT. Вернись к матчу и нажми «"+str(ui._t("BACK TO MATCHMAKING"))+"»."
	if ui.dm_waiting: return "Сначала выйди из очереди на Deathmatch."
	if ui.planner_running: return "Дождись завершения перемотки в календаре."
	if ui.activity_busy: return "Сначала заверши текущую активность."
	return ""

static func _busy(ui) -> bool:
	return not busy_reason(ui).is_empty()

static func _in_chat(ui,id: String) -> bool:
	return ui.faceit_workspace and ui.active_page=="SOCIAL" and ui.social_tab in ["FRIENDS","MESSAGES"] and ui.social_contact_id==id

static func _same_peer(ui,id: String,uid: String,sender: String) -> bool:
	if sender.is_empty() or sender!=Identity.active_uid(ui.career) or uid.is_empty(): return false
	var current:=World.profile(ui.career,id)
	return current.get("id")==id and Links.faceit_profile_uid(current)==uid

func configure(ui,peer: Dictionary,profile: bool,social: Dictionary,already_visible: bool=false) -> void:
	_ui=ui
	_profile=profile
	_id=str(peer.get("id",""))
	_peer_uid=Links.faceit_profile_uid(peer)
	_sender=Identity.active_uid(ui.career)
	_refresh(peer,social,already_visible)
	mouse_entered.connect(_sync_gate)
	focus_entered.connect(_sync_gate)
	pressed.connect(_activate)

func _sync_gate() -> void:
	if not is_instance_valid(_ui): return
	_present(int(_snapshot.get("remaining",0)))

func _refresh(peer: Dictionary,social: Dictionary,already_visible: bool=false) -> void:
	_at=Chat.minute(_ui.career)
	_serial=int(social.get("dialogue_serial",0))
	if already_visible:
		_snapshot={"state":"OPEN"}
	elif _id=="you":
		_snapshot={"state":"OPEN" if Links.visible(_ui.career,peer) else "HIDDEN"}
	elif _sender.is_empty() or _peer_uid.is_empty() or Links.faceit_profile_uid(peer)!=_peer_uid:
		_snapshot={"state":"UNAVAILABLE"}
	else:
		_snapshot=Links.faceit_request_info(_ui.career,social,_id,peer,_at)
		if _snapshot.state in ["ASK","REGISTER"] and not Rules.can_message_in(_ui.career,social,_id):
			_snapshot={"state":"RESTRICTED"}
	_mode=str(_snapshot.state)
	_sync_gate()
	if _mode in ["WAIT","COOLDOWN"]:
		if _clock==null:
			_clock=Timer.new()
			_clock.wait_time=0.5
			_clock.autostart=true
			_clock.timeout.connect(_update_wait)
			add_child(_clock)
		elif _clock.is_stopped(): _clock.start()
	elif _clock!=null:
		_clock.stop()

func _present(remaining: int) -> void:
	var phase:=str(_snapshot.get("phase",""))
	match _mode:
		"OPEN":
			text="Профиль LINK ↗" if _profile else "Профиль LINK"
			tooltip_text="Открыть доступный профиль LINK."
		"ASK":
			text="Попросить LINK"
			tooltip_text="Профиль пока скрыт. Сначала появится черновик в диалоге FACEIT. Отправка вручную. Решение за собеседником."
		"REGISTER":
			text="Создать LINK"
			tooltip_text="Сначала создай свой профиль LINK, затем вернись к собеседнику."
		"WAIT":
			text="LINK: прочитано" if phase=="READ" else "LINK: отправлено"
			tooltip_text="Ответа пока нет. Игрок может не ответить."
		"COOLDOWN":
			text="LINK: через "+Links.faceit_request_wait_text(remaining)
			tooltip_text=str({"ANSWERED":"Ответ в диалоге. Профиль пока недоступен.","WITHDRAWN":"Просьба отменена.","EXPIRED":"Время ожидания ответа истекло."}.get(phase,"Повторная просьба пока недоступна."))
			if bool(_snapshot.get("other_account",false)): tooltip_text="Запрос уже отправлен с другого аккаунта FACEIT."
		"RESTRICTED":
			text="LINK недоступен"
			tooltip_text="Переписка недоступна. Проверь блокировку и режим «Без звука»."
		_:
			text="Связь с LINK не раскрыта"
			tooltip_text="Для этого аккаунта нет доступной ссылки."
	if remaining>0: tooltip_text+=" Повторить через "+Links.faceit_request_wait_text(remaining)+" игрового времени."
	var blocked:=busy_reason(_ui,_profile and _mode=="OPEN")
	if _sender.is_empty(): blocked="Сначала войди в аккаунт FACEIT."
	disabled=not blocked.is_empty() or _mode not in ["ASK","OPEN","REGISTER"]
	if not blocked.is_empty(): tooltip_text=blocked

# Only a pending request needs a countdown. Update its label from game time,
# not real seconds; resolve permissions again only on delivery/boundaries.
func _receipt_changed(social: Dictionary) -> bool:
	# A read receipt can arrive before an answer, without a new chat serial.
	if _snapshot.get("phase")!="SENT": return false
	var request: Variant=social.get("bonds",{}).get(_id,{}).get(Links.FACEIT_REQUEST_FIELD)
	if not request is Dictionary or request.get("uid")!=_peer_uid: return false
	for row in social.get("dm_threads",{}).get(_id,[]):
		if row is Dictionary and row.get("source")=="PLAYER" and row.get("serial")==request.get("serial"):
			return row.get("delivery")=="READ"
	return false

func _update_wait() -> void:
	if not is_visible_in_tree() or not is_instance_valid(_ui): return
	if Identity.active_uid(_ui.career)!=_sender: return
	var social: Dictionary=_ui.career.get("faceit_social",{})
	var now:=Chat.minute(_ui.career)
	var remaining:=int(_snapshot["remaining"])-(now-_at)
	var expired:=_mode=="WAIT" and remaining<=Links.FACEIT_REQUEST_COOLDOWN-Links.FACEIT_REQUEST_LIFETIME
	if now<_at or expired or remaining<=0 or int(social.get("dialogue_serial",0))!=_serial or (now!=_at and _receipt_changed(social)):
		_refresh(World.profile(_ui.career,_id),social)
	elif now!=_at:
		_snapshot.remaining=remaining
		_at=now
		_present(remaining)

func _activate() -> void:
	if disabled or not is_visible_in_tree() or not is_instance_valid(_ui) or not _ui.faceit_workspace: return
	if not busy_reason(_ui,_profile and _mode=="OPEN").is_empty(): return
	if _profile:
		if _ui.active_page!="PROFILE" or _ui.profile_id!=_id: return
	elif not _in_chat(_ui,_id): return
	if _sender.is_empty() or Identity.active_uid(_ui.career)!=_sender: return
	# The route rechecks the exact UID and disclosure. Do not initialize the
	# whole social ledger and verify ownership twice on every open click.
	if _mode=="OPEN":
		if _id!="you" and _peer_uid.is_empty(): return
		_ui._open_link_identity(_id,_peer_uid)
		# A rejected shortcut stays on this page. Refresh only in that case;
		# never convert a stale open click into a request or registration.
		if is_instance_valid(self) and is_visible_in_tree() and _ui.faceit_workspace:
			_refresh(World.profile(_ui.career,_id),_ui.career.get("faceit_social",{}))
		return
	var old:=_mode
	_refresh(World.profile(_ui.career,_id),Rules.social(_ui.career))
	if disabled or old!=_mode: return
	match _mode:
		"REGISTER": _ui._set_social_tab("LINK_PROFILE")
		"ASK":
			# Navigation detaches this control. Bind only the account pair
			# and let the existing composer handle typing and manual send.
			var stage: Callable=_stage.bind(_ui,_id,_peer_uid,_sender)
			if _profile: _ui._open_social_contact(_id)
			stage.call_deferred()

static func _note(field: LineEdit,value: String) -> void:
	var stack:=field.get_parent().get_parent()
	var hint:=stack.find_child("PrivateHint",true,false) as Label
	if hint!=null:
		hint.clip_text=false
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		hint.text=value
		hint.tooltip_text=value
		hint.add_theme_color_override("font_color",Color("#ffb878"))

static func _stage(ui,id: String,uid: String,sender: String) -> void:
	if not is_instance_valid(ui) or not _in_chat(ui,id) or _busy(ui) or not _same_peer(ui,id,uid,sender): return
	if not Rules.can_message(ui.career,id): return
	if Links.faceit_request_state(ui.career,Rules.social(ui.career),id,World.profile(ui.career,id),Chat.minute(ui.career))!="ASK": return
	var field:=ui.page_container.find_child("SocialMessageInput",true,false) as LineEdit
	if field==null or not field.is_visible_in_tree() or not field.editable: return
	if field.text.is_empty() and str(ui.social_drafts.get(id,"")).is_empty():
		load("res://scripts/private_thread_ui.gd").draft(field,Links.FACEIT_REQUEST_TEXT)
	elif not Links.is_faceit_request(field.text):
		_note(field,"Черновик на месте. Отправь или очисти его, затем нажми «Попросить LINK».")
	field.grab_focus()
	ui.page_scroll.ensure_control_visible(field)

# A message containing an earlier grant is an open-only shortcut, never
# a request button when the account or its visibility later changes.
static func open_shared(ui,id: String,uid: String,sender: String) -> void:
	if not is_instance_valid(ui) or not _in_chat(ui,id) or _busy(ui) or not _same_peer(ui,id,uid,sender): return
	ui._open_link_identity(id,uid)

static func can_submit(ui,id: String,field: LineEdit,value: String) -> bool:
	if not Links.is_faceit_request(value): return true
	if _same_peer(ui,id,str(field.get_meta("link_peer_uid","")),str(field.get_meta("link_sender_uid",""))): return true
	_note(field,"Аккаунт изменился. Черновик не отправлен. Открой диалог заново.")
	return false
