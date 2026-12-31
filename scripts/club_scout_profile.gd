extends "res://scripts/career_modal.gd"

const Staff = preload("res://scripts/club_scout_staff.gd")
const Chat = preload("res://scripts/club_scout_chat.gd")
const Inbox = preload("res://scripts/link_private_inbox.gd")
const Desk = preload("res://scripts/link_workspace_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")

var host
var employee: Dictionary
var in_thread:=false

static func open(ui,id: String) -> void:
	if not is_instance_valid(ui) or ui.career.is_empty() or ui.faceit_workspace: return
	if ui.match_busy or ui.activity_busy or ui.planner_running or ui.dm_waiting or ui.room_open or ui.role_selecting: return
	if ui.get_node_or_null("ClubScoutProfile")!=null or not Staff.is_scout(id): return
	if Inbox.LinkConsent._link_restricted(ui.career,"you",id): return
	var modal=load("res://scripts/club_scout_profile.gd").new()
	modal.name="ClubScoutProfile"
	modal.host=ui
	modal.employee=Staff.person(id)
	modal.in_thread=ui.active_page=="SOCIAL" and ui.social_tab=="LINK_DM" and ui.link_dm_peer==id
	modal.eyebrow_text="LINK   /   СКАУТИНГ КЛУБА"
	modal.heading_text=str(modal.employee["name"])
	modal.fit_content=true
	modal.desired_size=Vector2(800,780)
	modal.canceled.connect(modal.queue_free)
	modal.confirmed.connect(modal.queue_free)
	if not modal.in_thread:
		var career: Dictionary=ui.career
		modal.confirmed.connect(func():
			if not is_instance_valid(ui) or not is_same(career,ui.career) or Inbox.LinkConsent._link_restricted(ui.career,"you",id): return
			ui._open_link_dm(id))
	ui.add_child(modal)
	modal.popup_centered()

func _build_content() -> void:
	var id:=str(employee["id"])
	var tag:=str(employee["tag"])
	var c: Dictionary=host.career
	var registered:=not Inbox.Identity.player_author(c.get("link_channels",{})).is_empty()
	var s:=Inbox.existing_state(c) if registered else {}
	var progress:=Chat.rapport(s,employee,int(c.get("day",1)))
	var online:=Staff.presence(c,id)=="ONLINE"
	_panel.add_theme_stylebox_override("panel",surface(Desk.SURFACE,Desk.LINE,16))
	_eyebrow.add_theme_color_override("font_color",Desk.ACCENT)
	var identity:=Desk.card(_body,1.0,Desk.LIFT,12)
	var head:=Desk.h(identity,14)
	head.add_child(Desk.Icons.avatar(Art.avatar(id),74,Desk.MINT if online else Desk.DIM))
	var bio:=Desk.v(head,7)
	bio.add_child(caption(Staff.title(c,employee),19,Desk.TEXT,true))
	bio.add_child(caption(("На связи" if online else "Не в сети")+"   ·   "+Staff.hours(employee),16,Desk.MINT if online else Desk.DIM))
	if registered:
		bio.add_child(caption(str(progress["title"]),15,Desk.ACCENT,true))
		bio.add_child(caption(str(progress["note"]),14,Desk.DIM))
	if not str(employee.profile_id).is_empty():
		var profile:=Button.new()
		profile.text="FACEIT"
		profile.tooltip_text="Открыть профиль скаута"
		profile.pressed.connect(func():
			hide()
			host._open_profile(str(employee.profile_id),"FACEIT")
			queue_free())
		head.add_child(profile)
		head.add_child(Art.view(Art.logo(tag),Vector2(48,48)))
	_body.add_child(caption("НА ЧТО СМОТРЮ   /   "+str(employee["focus"]).to_upper(),16,Desk.ACCENT,true))
	_body.add_child(caption(str(employee["work"]),17,Desk.TEXT))
	var approach:=Desk.card(_body,1.0,Desk.WELL,11)
	approach.add_child(caption("Вторая проверка  /  "+str(employee["method_title"]),15,Desk.MINT,true))
	approach.add_child(caption(str(employee["method_note"]),16,Desk.TEXT))
	_body.add_child(caption("СОСТАВ СЕГОДНЯ",16,Desk.ACCENT,true))
	_body.add_child(caption(Chat.needs(c,tag),17,Desk.TEXT))
	_body.add_child(caption("ПОСЛЕДНИЙ ОБЗОР",16,Desk.ACCENT,true))
	_body.add_child(caption(Chat.activity(c,tag),16,Desk.TEXT))
	var signed:=Chat.Desk.signing(c,tag)
	if not signed.is_empty():
		var hire:=Desk.card(_body,1.0,Desk.LIFT,12)
		hire.add_child(caption("ИЗ ПОСЛЕДНИХ ПОДПИСАНИЙ   /   "+str(signed.get("tier","")),14,Desk.MINT,true))
		hire.add_child(caption(Chat.Desk.signing_line(signed),17,Desk.TEXT,true))
		var matches:=Chat.Desk._list(signed.get("official"))
		if matches.is_empty(): hire.add_child(caption("В этом разборе нет публичных официальных карт на позиции.",14,Desk.DIM))
		else:
			hire.add_child(caption("Официальные карты на этой роли, вошедшие в отбор:",14,Desk.DIM))
			for card in matches.slice(0,3):
				if Chat.Desk.card_valid(card): hire.add_child(caption(Chat.Desk.card_text(card),15,Desk.TEXT))
	_body.add_child(caption("Личный разбор можно запросить в диалоге. Общение в LINK не меняет оценку кандидата.",15,Desk.DIM))
	_safe_button=action("Вернуться в диалог" if in_thread else "Закрыть","secondary",_cancel)
	_actions.add_child(Desk.action(_safe_button,false))
	if not in_thread:
		var chat:=action("Написать в LINK" if registered else "Войти в LINK","primary",_confirm)
		_actions.add_child(Desk.action(chat,true,"MESSAGES"))
