extends RefCounted

const Desk=preload("res://scripts/link_workspace_ui.gd")
const Ballot=preload("res://scripts/mix_ballot.gd")
const Groups=preload("res://scripts/link_group_store.gd")
const Format=preload("res://scripts/amateur_format.gd")
const Dates=preload("res://scripts/career_dates.gd")
const GOLD:=Color("#ffd291")

static func open(ui) -> void:
	var room:=Groups.team_key(ui.career)
	if not room.begins_with("team:amateur:"): return
	ui.set_meta("LinkGroupRoom",room)
	ui._set_social_tab("GROUPS" if Groups.registered(ui.career) else "LINK_PROFILE")

static func _copy(parent: Control,value: String,px: int,color: Color) -> Label:
	var label:=Desk.line(parent,value,px,color)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.clip_text=false
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	return label

static func _act(ui,room: String,start: int,action: String) -> void:
	if ui.match_busy or ui.activity_busy or ui.planner_running: return
	if ui.clock_step_active and not await ui.clock_idle.await_player_boundary(): return
	if not Groups.allowed(ui.career,room): return
	var ok:=Ballot.apply(ui.career,start,room) if action=="ENTER" else Ballot.vote(ui.career,start,room,action=="YES")
	if not ok: ui.set_meta("mix_action_notice","Состав или срок заявки изменился. Проверь расписание.")
	ui._save_faceit_social()

static func _button(ui,parent: Control,title: String,action: Callable,primary: bool) -> Button:
	var b: Button=ui._button(title,action,false)
	parent.add_child(b)
	Desk.action(b,primary)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.disabled=ui.match_busy or ui.activity_busy or ui.planner_running
	return b

static func _identity(c: Dictionary,id: String) -> String:
	return "Ты" if id=="you" else str(Ballot.Inbox.author(c,id).get("name","Участник"))

static func next_game(c: Dictionary,parent: Control) -> void:
	var e: Dictionary=c.get("pro_career",{}).get("amateur_circuit",{}).get("event",{})
	if Format.player_reserve(e,int(e.get("day",0)))>0:
		var block:=Desk.card(parent,1.0,Color("#162f36"),12)
		_copy(block,"В СЕТКЕ    /    "+str(e.name),16,Desk.MINT)
		_copy(block,Format.fixture(e),18,Desk.TEXT)
	elif int(c.get("calendar",{}).get("minute",0))<1080:
		var info:=Ballot.match_info(c)
		if not info.is_empty():
			var block:=Desk.card(parent,1.0,Color("#162f36"),12)
			_copy(block,info.title+"  ·  "+info.details,17,Desk.MINT)

static func build(ui,body: Control,side: Control,room: String) -> void:
	var c: Dictionary=ui.career
	var captain:=Ballot.captain(c)
	var owner:=captain=="you"
	var ready:=Ballot.ready(c)
	if ui.has_meta("mix_action_notice"):
		_copy(body,str(ui.get_meta("mix_action_notice")),15,GOLD)
		ui.remove_meta("mix_action_notice")
	next_game(c,body)
	var header:=Desk.h(side)
	Desk.glyph(header,"EVENTS",21)
	_copy(header,"Турниры микса",20,Desk.TEXT)
	_copy(side,"Полуфинал BO1 в 18:00. Финал на следующий день в 18:00. Заявки до 22:00 накануне.",14,Desk.DIM)
	if not ready: _copy(side,"Нужна полная пятёрка без активного просмотра в клубе.",15,GOLD)
	if c.pro_career.get("amateur_circuit",{}).get("archive",[]).is_empty():
		_copy(side,"Первый розыгрыш только для ROOKIE.",14,GOLD)
	for day in Format.upcoming(c):
		var event:=Format.edition(day)
		var choice:=Ballot.decision(c,day)
		var tile:=Desk.card(side,1.0,Desk.LIFT,10)
		tile.add_theme_constant_override("separation",5)
		_copy(tile,event.name,17,Desk.TEXT)
		_copy(tile,"%s   ·   18:00   ·   Финал BO%d"%[Dates.date_text(day),event.final_bo],16,Desk.ACCENT)
		_copy(tile,"$%d каждому победителю"%event.prize,14,GOLD)
		match str(choice.get("status","")):
			"ENTER": _copy(tile,"✓ Заявка подана",15,Desk.MINT)
			"PASS": _copy(tile,"Пропускаем",15,Desk.DIM)
			"VOTE":
				_copy(tile,"Идёт голосование",15,Desk.MINT)
				_poll(ui,body,room,day,choice,ready)
			_:
				var reason:=Ballot.entry_reason(c,day)
				if owner and ready and not reason.is_empty():
					_copy(tile,reason,14,GOLD)
				elif owner and ready:
					var apply:=_button(ui,tile,"Заявить пятёрку",_act.bind(ui,room,day,"ENTER"),true)
					apply.name="MixApply_%d"%day
				elif not owner: _copy(tile,"Решает капитан" if Ballot.Rules.personality(captain)=="TOXIC" else "Ждём предложения",14,Desk.DIM)
	var roster:=Desk.card(side,1.0,Desk.WELL,10)
	roster.add_theme_constant_override("separation",5)
	var members: Array=["you"]+Ballot.team(c).get("roster",[])
	_copy(roster,"СОСТАВ    /    %d ИЗ 5"%members.size(),13,Desk.DIM)
	for id in members:
		var row:=Desk.h(roster,8)
		row.add_child(Desk.portrait(c,id,30))
		var player:=Desk.line(row,_identity(c,id),15,Desk.TEXT)
		player.tooltip_text=player.text
		if id==captain: Desk.line(row,"Капитан",13,Desk.MINT,false)

static func _poll(ui,body: Control,room: String,day: int,choice: Dictionary,ready: bool) -> void:
	var panel:=Desk.card(body,1.0,Color("#27233e"),13)
	panel.name="MixCupVote"
	panel.add_theme_constant_override("separation",7)
	var head:=Desk.h(panel)
	_copy(head,"ИДЁМ НА "+str(Format.edition(day).name).to_upper()+"?",17,Desk.ACCENT)
	Desk.line(head,"До %s, 22:00"%Dates.date_text(day-1).left(5),14,GOLD,false)
	_copy(panel,"%s в 18:00   ·   За — %d из 5   ·   Нужно 3"%[Dates.date_text(day),choice.votes.values().count(true)],16,Desk.TEXT)
	var votes:=HFlowContainer.new()
	panel.add_child(votes)
	for id in ["you"]+Ballot.team(ui.career).roster:
		var line:=Desk.h(votes,5)
		line.add_child(Desk.portrait(ui.career,id,30))
		var status: String="…" if not choice.votes.has(id) else ("за" if choice.votes[id] else "против")
		Desk.line(line,_identity(ui.career,id)+" · "+status,14,Desk.MINT if status=="за" else GOLD,false)
	if ready:
		var actions:=Desk.h(panel)
		_button(ui,actions,"Я за",_act.bind(ui,room,day,"YES"),true).name="MixVoteYes"
		_button(ui,actions,"Против",_act.bind(ui,room,day,"NO"),false).name="MixVoteNo"
