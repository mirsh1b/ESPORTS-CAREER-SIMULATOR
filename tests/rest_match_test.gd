extends "res://tests/aim_cup_clock_test.gd"

const Cups=Calendar.Cups
var decisions: Array=[]
var attend:=false
var credited:=0

func _click(host: Control) -> void:
	await process_frame
	var dialog:=host.get_node("MixMatchPrompt")
	var button:=dialog.find_child("MixMatchPromptJoin" if attend else "MixMatchPromptDecline",true,false) as Button
	assert(button!=null and button.is_visible_in_tree() and not button.disabled)
	if not attend:
		button.pressed.emit()
		assert(dialog.visible and button.text=="Да, пропустить")
	button.pressed.emit()

func _choose(info: Dictionary,warning: bool,reason: String) -> bool:
	assert(not warning and reason.is_empty(),reason)
	assert(info.energy>=info.cost and credited==17)
	decisions.append(info.title)
	var host:=Control.new()
	root.add_child(host)
	_click(host)
	var joined:=await preload("res://scripts/mix_match_prompt.gd").ask(host,info,warning,reason)
	host.queue_free()
	assert(joined==attend)
	return joined

func _credit(minutes: int,c: Dictionary) -> void:
	credited+=minutes
	Calendar.complete_rest(c,minutes)

func _rest(c: Dictionary,join: bool) -> Calendar.ManualRest:
	decisions.clear()
	credited=0
	attend=join
	assert(Calendar.begin(c,"REST"))
	var rest:=Calendar.ManualRest.new(c,_credit.bind(c))
	await Calendar.advance(c,30,true,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,_choose,Callable(),Callable(),Callable(),rest)
	assert(rest.done and credited==17 and decisions.size()==1)
	return rest

func _run() -> void:
	for join in [false,true]:
		var aim:=_fixture(["you","npc_0000"])
		var draw:=int(_reg(aim).close)
		_at(aim,draw-17)
		if join: aim.calendar.energy=4
		var rest:=await _rest(aim,join)
		assert(decisions==["Кубок AIM"] and rest.play_aim==join)
		assert(Aim._stamp(aim)==draw)
		assert(aim.aim_hub.cup.status==("ACTIVE" if join else "EXPIRED"))
		print("PASS AIM check-in join=",join)
	for join in [false,true]:
		var mix:=preload("res://tests/amateur_cup_cover_test.gd").fixture()
		# This isolated four-mix fixture has no professional transfer market.
		# The next show's invitations have already been sent.
		mix.streamers_battle={"start":10,"round":0,"answer":"NONE","teams":[],"alive":[]}
		mix.calendar.minute=1063
		var event:=Calendar.AmateurCircuit.current(mix)
		await _rest(mix,join)
		assert(event.results[0].kind==("PLAYED" if join else "FORFEIT"))
		assert(mix.calendar.minute>1080 if join else mix.calendar.minute==1080)
		print("PASS amateur check-in join=",join)
	var base:=Data.fresh_career()
	Calendar.World.ensure_world(base,Callable(),false)
	var t:=Cups.state(base)
	Cups.Schedule.activate(t,1)
	t.pro_calendar.circuit_v2=true
	base.day=2
	t.last_day=1
	Cups.prepare_draw(base,2)
	Cups.advance(base,false)
	base.day=3
	var event: Dictionary=t.events.filter(func(e):return e.tier=="T1")[0]
	var ps:=Calendar.Pro.state(base)
	ps.contract={"tag":event.teams[0],"tier":"T1","start":1,"end":100,"daily":20}
	ps.confidence=100
	var kickoff:=Cups.Schedule.club_time(base,3)
	Calendar.state(base).minute=kickoff-17
	base.calendar.energy=16
	assert(Cups.player_reserve(base,3)==1)
	for join in [false,true]:
		var c:=base.duplicate(true)
		await _rest(c,join)
		assert(decisions==["Официальный матч клуба"])
		assert(c.calendar.energy==(1 if join else 21))
		assert(c.pro_career.matches==int(join))
		if join: assert(c.calendar.minute>kickoff)
		else: assert(c.calendar.minute==kickoff and c.calendar.history[0].activity=="MISSED CLUB MATCH")
		print("PASS official check-in join=",join," minute=",c.calendar.minute)
	quit()
