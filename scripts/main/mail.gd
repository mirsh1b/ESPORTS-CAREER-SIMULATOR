extends Node

const State = preload("res://scripts/main/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func _mail_refresh() -> void:
	if scene.active_page!="INBOX": return
	scene._show_page("INBOX")
	scene.page_scroll.set_deferred("scroll_vertical",0)

func _mail_save() -> void:
	if not SaveManager.stage_career(scene.career):
		scene.mail_notice = "Не удалось поставить сохранение в очередь."

func _mail_open(id: int) -> void:
	if id!=0 and (scene.match_busy or scene.activity_busy or scene.planner_running): return
	scene.mail_selected=id
	scene.mail_notice=""
	var m := State.PlayerMail.find(scene.career,id)
	if State.PlayerMail.mark_read(scene.career,m):
		_mail_save()
	_mail_refresh()

func _mail_filter(value: String) -> void:
	scene.mail_filter=value
	scene.mail_page=0
	scene.mail_selected=0
	scene.mail_notice=""
	_mail_refresh()

func _mail_page(delta: int) -> void:
	scene.mail_page=maxi(0,scene.mail_page+delta)
	scene.mail_selected=0
	_mail_refresh()

func _mail_read_all() -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running: return
	State.PlayerMail.read_all(scene.career)
	_mail_save()
	_mail_refresh()

# An invitation can go stale during the same clock step as the click.
# Resolve the exact letter on committed time before granting guest passes.
func _mail_mix_action(action: String,id: int,key: String,expires: int) -> void:
	if scene.active_page!="INBOX" or scene.mail_selected!=id or key.is_empty(): return
	var account:=State.FaceitAccounts.active_id(scene.career)
	var running:=scene.clock_running
	var frame:=scene.clock_input_frame
	var guest_party:=scene.npc_party_host
	var was_guest:=not guest_party.is_empty()
	if not await scene._await_player_boundary(): return
	# A forced guest departure may have paused the clock during this wait.
	# A surviving group keeps its host object when another NPC takes over.
	var lost_guest:=was_guest and (scene.npc_party_host.is_empty() or not is_same(scene.npc_party_host,guest_party))
	if running and frame==scene.clock_input_frame and not lost_guest: scene.clock_running=true
	if scene.active_page!="INBOX" or scene.mail_selected!=id or State.FaceitAccounts.active_id(scene.career)!=account: return
	var m:=State.PlayerMail.find(scene.career,id)
	if m.get("kind")!="MIX" or m.get("tag")!=key or int(m.get("expires",0))!=expires: return
	var active:=State.PlayerMail.opportunity(scene.career,m)
	scene.mail_notice=""
	if active.is_empty() or active.get("key")!=key or int(active.get("expires",0))!=expires:
		scene.mail_notice="Срок ответа истёк." if int(scene.career["day"])>=expires else "Приглашение больше не действует."
		_mail_refresh()
		return
	if action=="check":
		_mail_refresh()
		return
	if action=="accept":
		var gate: String=State.Views.MailUI.mix_gate(scene)
		if not gate.is_empty():
			# The letter renders the live reason; never pin a stale failure above it.
			_mail_refresh()
			return
		var saved: Dictionary=m.get("terms",{})
		if saved.get("members")!=active.get("members") or saved.get("member_uids")!=active.get("member_uids"):
			scene.mail_notice="Состав изменился. Проверь актуальное приглашение."
			_mail_refresh()
			return
		var members:=State.CareerNetwork.accept_mix(scene.career,active)
		if members.is_empty():
			_mail_refresh()
			return
		State.CaptainLFG.stop(scene)
		scene.party_ids=members
		State.PartySessions.sync_idle(scene.career,scene.party_ids,scene.party_idle)
	elif action!="decline" or not State.CareerNetwork.decline_mix(scene.career,active):
		_mail_refresh()
		return
	m["status"]="ACCEPTED" if action=="accept" else "DECLINED"
	State.PlayerMail.mark_read(scene.career,m)
	State.PlayerMail.sync(scene.career)
	if not SaveManager.stage_career(scene.career):
		scene.mail_notice="Ошибка сохранения. Пати собрана только в памяти. Открой FACEIT → Играть." if action=="accept" else "Ошибка сохранения. Решение только в памяти."
	elif action=="accept":
		# Player-led, not an NPC-hosted ready check. Never initiate matchmaking.
		scene.faceit_login_required=not scene._faceit_can_resume()
		scene.section_preferences["FACEIT_HOME"]="QUEUE"
		scene._set_faceit_tab("PLAY")
		return
	else:
		scene.mail_notice="Приглашение отклонено."
	_mail_refresh()

func _mail_action(action: String,id: int) -> void:
	if scene.match_busy or scene.activity_busy or scene.planner_running: return
	var m := State.PlayerMail.find(scene.career,id)
	if m.is_empty(): return
	if m.get("kind")=="MIX" and action in ["check","accept","decline"]:
		await _mail_mix_action(action,id,str(m.get("tag","")),int(m.get("expires",0)))
		return
	var active := State.PlayerMail.opportunity(scene.career,m)
	if action=="accept" and not active.is_empty() and str(m.get("kind",""))=="OFFER" and not State.ProCareer.profile_link_ready(scene.career):
		scene._open_pro_link_setup()
		return
	scene.mail_notice=""
	if action=="archive":
		if not active.is_empty() or State.PlayerMail.requires_open(m): return
		m["archived"]=not bool(m.get("archived",false))
		# Archiving does not imply opening a letter or acknowledging a reward.
		scene.mail_selected=0
		_mail_save()
	else:
		var ok := false
		if not active.is_empty() and action in ["accept","decline"]:
			match str(m["kind"]):
				"BATTLE":
					ok=preload("res://scripts/streamers_battle.gd").reply(scene.career,m,action=="accept")
				"INTRO":
					if State.FaceitAccounts.active_id(scene.career)=="main" and State.FaceitAccounts.signed_in(scene.career):
						ok=State.FaceitRules.respond_friend(scene.career,str(m["tag"]),action=="accept")
				"TRIAL","OFFER":
					if action=="accept":
						ok=State.ProCareer.start_trial(scene.career,str(m["tag"])) if m["kind"]=="TRIAL" else State.ProCareer.sign(scene.career,str(m["tag"]))
					else:
						ok=State.ProCareer.decline_one(scene.career,str(m["kind"]),str(m["tag"]),int(m["expires"]))
		if ok:
			m["status"]="ACCEPTED" if action=="accept" else "DECLINED"
			State.PlayerMail.mark_read(scene.career,m)
			scene.mail_notice="Решение принято."
			State.PlayerMail.sync(scene.career)
			if not SaveManager.stage_career(scene.career):
				scene.mail_notice="Ошибка сохранения — решение только в памяти."
		else:
			scene.mail_notice="Предложение недоступно или условия не выполнены."
	_mail_refresh()

func _mail_clock_revision() -> int:
	# Bounded mailbox only: avoid rebuilding every 15 game minutes while
	# the player is reading. Day changes still refresh deadlines.
	var reader: Array=[]
	if scene.mail_selected!=0:
		var letter:=State.PlayerMail.find(scene.career,scene.mail_selected)
		if not letter.is_empty():
			reader=[scene.mail_selected,scene.room_open,scene.role_selecting,scene.dm_waiting,State.Views.MailUI.Links.destination(scene,letter)]
			# Availability of a mix, a friend request or a trial can change
			# without changing its letter. Preserve periodic action checks.
			if not State.PlayerMail.opportunity(scene.career,letter).is_empty() or letter.get("subject","")=="EXPIRY_REMINDER":
				reader.append(scene._live_page_stamp())
	return hash([int(scene.career.get("day",1)),State.PlayerMail.state(scene.career)["messages"],scene.match_busy,scene.activity_busy,scene.planner_running,scene.party_ids,State.FaceitAccounts.active_id(scene.career),State.FaceitAccounts.signed_in(scene.career),reader])

func _build_inbox() -> void:
	# Mail provides its own title, scoped theme and scrolling reading pane.
	scene.shell_topbar.hide()
	var mail: Variant=State.Views.MailUI
	scene.shell_background.color=mail.BG
	scene.page_container.theme=mail.platform_theme()
	scene.page_scroll.theme=scene.page_container.theme
	scene.page_scroll.add_theme_stylebox_override("panel",mail.paint(mail.BG))
	scene.page_container.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var margin := scene.page_container.get_parent() as MarginContainer
	if is_instance_valid(margin): margin.size_flags_vertical=Control.SIZE_EXPAND_FILL
	mail.build(scene,scene.page_container)
	scene.set_meta("mail_clock_revision",_mail_clock_revision())
