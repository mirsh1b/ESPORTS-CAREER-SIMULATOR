extends SceneTree

const Workspace=preload("res://scripts/amateur_workspace.gd")
const MailUI=preload("res://scripts/player_mail_ui/folders.gd")
const R=preload("res://scripts/amateur_roster.gd")
const Game=preload("res://scripts/game_data.gd")
const Pro=preload("res://scripts/pro_career.gd")

class Host extends Control:
	var career: Dictionary
	var active_page:="CAREER"
	var page_scroll: ScrollContainer
	var page_container:=self
	var match_busy:=false
	var activity_busy:=false
	var room_open:=false
	var clock_running:=false
	var clock_step_active:=false
	var planner_running:=false
	var role_selecting:=false
	var dm_waiting:=false
	func _label(_text,_px,_color,_bold):
		return Label.new()
	func _button(_text,cb,_primary):
		var b:=Button.new()
		b.pressed.connect(cb)
		return b
	func _show_page(_page):
		pass

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ui:=Host.new()
	root.add_child(ui)
	var c:=Game.fresh_career()
	c.matches=15
	c.day=15
	var s:=Pro.state(c)
	var id:="npc_0123"
	c.faceit_players=[{"id":id,"name":"Scout","elo":2300,"preferred_role":"AWP","skill":81,"career_life":{"pro_maps":10}}]
	var social:=R.Rules.social(c)
	if not id in social.friends: social.friends.append(id)
	R.Dialogue.bond(social,id).trust=90
	s.amateur={"roster":[id],"created":1,"name":"Test","reserves":[]}
	ui.career=c
	var view:=Workspace.new()
	ui.add_child(view)
	view.ui=ui
	view.active=true
	view.club=s.amateur
	view.terms_day=c.day
	view.terms_box=VBoxContainer.new()
	view.add_child(view.terms_box)
	view._terms(id,"","Scout",true)
	var buttons:=view.terms_box.find_children("*","Button",true,false)
	assert(buttons.size()==6)
	buttons[4].pressed.emit()
	assert(not s.amateur.has("commitments"))
	assert(view.terms_box.find_children("*","Label",true,false).any(func(label):return "меньше" in label.text and label.visible))
	buttons[0].pressed.emit()
	assert(R.Commitment.until_day(s.amateur,id)==18)
	print("PASS negotiation controls, counteroffer without side effects, confirmed extension")
	var deal:={"tag":"AUR","wins":1,"review_maps":[{"map":"NUKE","rating":0.55,"opponent_name":"Test","score":"7:16","role":"AWP","facts":"K/D/A 8/17/4 · ADR 55.0"},{"map":"MIRAGE","rating":0.98,"opponent_name":"Test","score":"16:8"},{"map":"ANCIENT","rating":0.87,"opponent_name":"Test","score":"13:16"}]}
	Pro._coach_report(c,s,deal,0.8,0.98,true,"")
	var letter: Dictionary=c.player_mail.messages[0]
	assert(MailUI.subject(ui,letter)=="Отчёт тренера после просмотра")
	var body:=MailUI._body(ui,letter)
	assert("K/D/A 8/17/4" in body and "NUKE" in body and "0.180" in body)
	print("PASS mail reader renders report and actual player statistics")
	ui.free()
	quit()
