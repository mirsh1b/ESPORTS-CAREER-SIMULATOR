extends SceneTree

const Game=preload("res://scripts/game_data.gd")
const C=preload("res://scripts/amateur_circuit.gd")
const B=preload("res://scripts/mix_ballot.gd")
const Life=preload("res://scripts/living_world.gd")
const Channels=preload("res://scripts/link_channel_store.gd")

# No simulated days or matches. Each case is a separate registration snapshot.
func fixture(count: int,member: bool=false,boss: bool=false) -> Dictionary:
	var c:=Game.fresh_career()
	c.day=4
	c.calendar={"minute":900,"energy":100}
	c.matches=30
	c.living_world={"mixes":{},"next_mix":1,"events":[],"created":0}
	var ids: Array=[]
	for i in range(count):
		var id:="npc_%04d"%(i+1601)
		var p:={"id":id,"name":"Mix%d"%i,"elo":620+i,"skill":34.0,"matches":25,"npc_category":"GRINDER"}
		Life._init_player(p,4)
		c.faceit_players.append(p)
		if ids.size()<4 and (not member or not ids.is_empty() or (B.Rules.personality(id)=="TOXIC")==boss): ids.append(id)
	C.state(c)
	c.pro_career.amateur={"roster":ids,"name":"Test","matches":0,"wins":0,"titles":0,"created":4,"recruitment_v1":true}
	if member:
		c.pro_career.amateur.origin_mix="mix_test"
		c.pro_career.amateur.captain=ids.front()
	assert(Channels.register(c,"Rookie"))
	return c

func _initialize() -> void:
	controls()
	var c:=fixture(19)
	var busy:=fixture(19)
	for person in busy.faceit_players: person.npc_category="COMPETITIVE"
	assert(B.entry_reason(busy,9).contains("18:00"))
	assert(not B.apply(busy,9,B.Groups.team_key(busy)))
	var key:=B.Groups.team_key(c)
	assert(C.Format.upcoming(c)==[5,7,9])
	assert(B.apply(c,5,key) and not B.apply(c,5,key))
	assert(B.apply(c,9,key))
	assert(not C.auto_schedule(c))
	c.calendar.minute=C.Format.CLOSE
	assert(C.auto_schedule(c))
	var e:=C.current(c)
	assert(e.teams.size()==4 and e.reserved.size()==19 and C.Format.human_index(e)==0)
	assert(e.start==5 and C.Format.final_day(e)==6 and e.prize==90)
	assert(not C.auto_schedule(c))
	assert(B.decision(c,9).status=="ENTER")
	assert(B.Groups.messages(c,key).size()==3)
	assert(C.Format.final_day({"start":5})==12)
	print("PASS player captain, three recruited opponents, 20 distinct players, future entry and legacy final")
	var npc:=fixture(24)
	npc.calendar.minute=C.Format.CLOSE
	assert(C.auto_schedule(npc))
	assert(C.current(npc).reserved.size()==20 and C.Format.human_index(C.current(npc))==-1)
	var short:=fixture(18)
	assert(B.apply(short,5,B.Groups.team_key(short)))
	short.calendar.minute=C.Format.CLOSE
	assert(not C.auto_schedule(short) and C.current(short).is_empty())
	assert(B.decision(short,5).status=="OUT")
	print("PASS four NPC teams, insufficient roster rejected")
	var expired:=fixture(36,true)
	B.propose(expired)
	expired.calendar.minute=C.Format.CLOSE
	assert(not B.vote(expired,5,B.Groups.team_key(expired),true))
	assert(C.auto_schedule(expired) and C.Format.human_index(C.current(expired))<0)
	assert(B.decision(expired,5).status=="PASS")
	var stale:=fixture(36,true)
	B.propose(stale)
	var old_room:=B.Groups.team_key(stale)
	stale.pro_career.amateur.roster.pop_back()
	assert(not B.vote(stale,5,old_room,true))
	assert(not B.Groups.allowed(stale,old_room))
	print("PASS deadline, stale ballot and team room access")
	for boss in [false,true]:
		var joined:=fixture(48,true,boss)
		key=B.Groups.team_key(joined)
		assert(not B.apply(joined,5,key))
		B.propose(joined)
		B.propose(joined)
		assert(B.Groups.messages(joined,key).size()==1)
		var poll:=B.decision(joined,5)
		if boss:
			assert(poll.status=="ENTER" and poll.votes.is_empty())
			assert(not B.vote(joined,5,key,false))
		else:
			assert(poll.status=="VOTE" and poll.votes.size()==4)
			var saved: Dictionary=JSON.parse_string(JSON.stringify(joined))
			assert(B.vote(saved,5,key,true))
			var result:=B.decision(saved,5)
			assert(result.votes.size()==5 and (result.status=="ENTER")== (result.votes.values().count(true)>=3))
			assert(not B.vote(saved,5,key,false))
			joined=saved
		joined.calendar.minute=C.Format.CLOSE
		assert(C.auto_schedule(joined))
		assert((C.Format.human_index(C.current(joined))==0)==(B.decision(joined,5).status=="IN"))
		print("PASS LINK decision and draw, unilateral=",boss)
	quit()

class Room extends Control:
	var career: Dictionary
	var match_busy:=false
	var activity_busy:=false
	var planner_running:=false
	var clock_step_active:=false
	var saved:=0
	func _button(caption: String,cb: Callable,_primary: bool) -> Button:
		var b:=Button.new()
		b.text=caption
		b.pressed.connect(cb)
		return b
	func _save_faceit_social() -> void:
		saved+=1

func controls() -> void:
	for member in [false,true]:
		var ui:=Room.new()
		ui.career=fixture(36,member)
		var room:=B.Groups.team_key(ui.career)
		B.propose(ui.career)
		var body:=VBoxContainer.new()
		var side:=VBoxContainer.new()
		ui.add_child(body)
		ui.add_child(side)
		preload("res://scripts/link_mix_ui.gd").build(ui,body,side,room)
		var button:=ui.find_child("MixVoteNo" if member else "MixApply_5",true,false) as Button
		assert(button!=null)
		button.pressed.emit()
		assert(ui.saved==1)
		var entry:=B.decision(ui.career,5)
		if member: assert(entry.votes.size()==5 and not entry.votes.you)
		else: assert(entry.status=="ENTER")
		ui.free()
	print("PASS LINK registration and vote buttons")
