extends SceneTree

const GameData = preload("res://scripts/game_data.gd")
const Pro = preload("res://scripts/pro_career.gd")
const Market = preload("res://scripts/club_market.gd")
const Fixture = preload("res://tests/club_scout_fixture.gd")

const Action = preload("res://scripts/career/match_action.gd")
const Room = preload("res://scripts/team_scrims.gd")
const Slots=Room.Slots
const Captain = preload("res://scripts/scrim_captain.gd")
const Page = preload("res://scripts/scrims_ui.gd")
const Team = preload("res://scripts/team_life.gd")

const Tryouts=Market.Tryouts
const Prompt=preload("res://scripts/scrim_prompt.gd")
var game
var cmd
var events: Array=[]

func _answer(mode: String) -> void:
	await process_frame
	await process_frame
	if mode=="LIVE":
		assert(game.active_page=="SCRIMS" and not game.faceit_workspace)
		assert(game.get_node_or_null("ScrimCheckIn")==null)
		assert(game.page_container.has_node("ScrimLive"))
		assert(game.browser_shell.state.active=="scrims")
		game._show_page("CAREER")
		assert(game.active_page=="SCRIMS")
		assert(not game.shell_topbar.visible and game.fixed_page_bar.visible)
		var skip=game.fixed_page_bar.find_child("ScrimSkip",true,false)
		skip.pressed.emit()
		await create_timer(0.65).timeout
		assert(not skip.visible and game.page_container.find_child("ProLiveMVP",true,false)!=null)
		assert(game.page_container.get_combined_minimum_size().x<=1280)
		var back=game.fixed_page_bar.find_child("ScrimBack",true,false)
		assert(back.shortcut.events[0].keycode==KEY_ESCAPE)
		root.content_scale_size=Vector2i(2133,1200)
		for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
			root.size=resolution
			await process_frame
			await process_frame
			assert(game.page_container.get_combined_minimum_size().x<=game.page_scroll.size.x)
			assert(back.is_visible_in_tree() and back.get_global_rect().end.x<=root.get_visible_rect().size.x)
			print("PASS scrim board ",resolution," ",game.page_container.size)
		root.content_scale_size=Vector2i.ZERO
		root.size=Vector2i(1364,768)
		var event:=InputEventKey.new()
		event.keycode=KEY_ESCAPE
		event.pressed=true
		root.push_input(event)
		await process_frame
		assert(game.scrim_live==null)
		return
	var popup=game.get_node("ScrimCheckIn")
	assert(popup._panel.size.x>=500 and popup._panel.size.y>=270 and popup._owns_modal_input())
	if mode=="CHECKIN":
		popup.find_child("ScrimConfirm",true,false).pressed.emit()
	else: popup.close_requested.emit()

func _prompt(mode: String,slot: Dictionary,why: String,command) -> bool:
	events.append([mode,game.career.calendar.minute])
	assert(why.is_empty(),why)
	_answer(mode)
	if mode=="LIVE":
		cmd=command
	else:
		assert(game.clock_running)
	return await game.clock_advance._scrim_prompt(mode,slot,why,command)

func _skip(_mode,_slot,_why,_command) -> bool:
	return false

func _initialize() -> void:
	call_deferred("_run")

func _captain(original: Dictionary) -> void:
	var c:=original.duplicate(true)
	var leader:=Captain.identity(c)
	assert(leader not in ["","you"])
	# Exercise advance booking after all of today's invitation windows.
	c.calendar.minute=1280
	await Room.Calendar.advance(c,1)
	assert(Room.upcoming(c).size()==1)
	var slot: Dictionary=Room.upcoming(c)[0]
	assert(slot.day>c.day and slot.captain_id==leader and leader in slot.teams[0].ids)
	assert(not Room.cancel(c,slot.id))
	assert(not Room.request(c,slot.rival,slot.day,slot.start,"NUKE").ok)
	var groups:=Captain.Ballot.Groups
	var channel:=groups.team_key(c)
	assert(groups.messages(c,channel).back().event=="SCRIM")
	var seq: int=groups.state(c).message_seq
	assert(c.player_mail.messages[0].subject=="SCRIM_BOOKED" and slot.name in c.player_mail.messages[0].detail)
	c.team_life=JSON.parse_string(JSON.stringify(c.team_life))
	Captain.tick(c)
	assert(Room.upcoming(c).size()==1 and groups.state(c).message_seq==seq)
	assert(not Captain._free(c,slot.club,24))
	assert(Captain._free(c,slot.club,slot.day) and Captain._free(c,slot.rival,slot.day))
	await _rollover(c,slot)
	c.day=slot.day
	c.calendar.minute=slot.start
	Team.plan(c,c.day,true)
	Captain.tick(c)
	assert(Room.ready(c,slot).is_empty())
	var action:=Action.new()
	assert(action.execute(c,"scrim",slot.id)==Action.Outcome.LIVE)
	while not action.finished(): action.play_round()
	assert(action.settle_live())
	assert(Team.summary(c,slot.club).history[0].report.opponent==slot.rival)
	print("PASS autonomous IGL, mail, LINK, reload, member restrictions and booked map")

func _rollover(original: Dictionary,slot: Dictionary) -> void:
	var c:=original.duplicate(true)
	# Start one minute before the booked date, with an existing reservation.
	c.day=int(slot.day)-1
	c.living_world.last_day=c.day
	Room.Calendar.Cups.state(c).last_day=c.day
	c.calendar.minute=1439
	var simulate:=func(_at: int,_minutes: int,_excluded: Array): pass
	await Room.Calendar.advance(c,1,false,[],null,simulate)
	var booked:=Room.Slots.on_day(c,c.day)
	var target: int=Team.pro_schedule(c,slot.club,c.day).target
	preload("res://tests/daily_test_report.gd").day(1,1,{"phase":"scrim_midnight","day":c.day,"booked_maps":booked.size(),"target_maps":target,"energy":c.calendar.energy})
	assert(c.day==slot.day and c.calendar.minute==0 and c.team_life.plan.day==c.day)
	assert(booked.filter(func(item):return item.id==slot.id).size()==1)
	assert(booked.size()==target)
	var seq: int=Captain.Ballot.Groups.state(c).message_seq
	var ids:=booked.map(func(item):return item.id)
	c.team_life=JSON.parse_string(JSON.stringify(c.team_life))
	Captain.tick(c)
	assert(Captain.Ballot.Groups.state(c).message_seq==seq)
	assert(Room.Slots.on_day(c,c.day).map(func(item):return item.id)==ids)
	print("PASS midnight kept advance booking, filled remaining maps and did not resend mail")

# Exercise a real four-map NPC schedule with the production deferred
# settlement path, independently of other clubs' simultaneous matches.
func _npc_block(original: Dictionary,tag: String) -> void:
	var c:=original.duplicate(true)
	var life:=Team.state(c)
	var planned:=Team.day_sessions(c,tag,c.day)
	var p:={"day":c.day,"sessions":[],"reserved":{},"ends":{},"by_person":{},"settled":false}
	life.plan=p
	for session in planned:
		if session.kind=="SCRIM": Team._book(p,"SCRIM",session.teams,session.start,session.duration,session.focus)
	assert(p.sessions.size()==4)
	var before:=int(Team.summary(c,tag).get("scrims",0))
	for session in p.sessions:
		var at:=Team.LifeTime.stamp(c.day,session.start)
		Team.finish_due(c,at)
		Team.advance(c,c.day,false,null,true,session.start)
		assert(life.pending_sessions.size()==1,"NPC map failed to start at %d"%session.start)
		var end:=int(life.pending_sessions[0].end)
		Team.finish_due(c,end-1)
		assert(life.pending_sessions.size()==1)
		Team.finish_due(c,end)
		Team.finish_due(c,end)
		assert(life.pending_sessions.is_empty())
		print("NPC ",tag," resolved at ",end," maps ",Team.summary(c,tag).scrims-before)
	assert(Team.summary(c,tag).scrims==before+4)
	assert(life.pending_people.is_empty())
	print("PASS NPC four maps, deferred results and repeat settlement guard")

func _odd_pool() -> void:
	var teams: Array=[]
	for i in 6:
		var ids: Array=[]
		for seat in 5: ids.append("test_%d_%d"%[i,seat])
		teams.append({"key":"club_%d"%i,"ids":ids,"played":0,"remaining":4 if i==0 else (0 if i==5 else 1),
			"bootcamp":false,"fixture":false,"rest_day":i==5})
	var p:={"day":8,"sessions":[],"reserved":{},"ends":{},"by_person":{}}
	Team._plan_scrims({},p,teams)
	var rivals: Array=[]
	for session in p.sessions:
		var pair: Array=session.teams
		assert(pair[0].key!=pair[1].key)
		if pair[0].key==teams[0].key: rivals.append(pair[1].key)
		if pair[1].key==teams[0].key: rivals.append(pair[0].key)
	assert(rivals.size()==4 and teams[5].played==0)
	for i in range(1,5):
		assert(rivals.count(teams[i].key)==1)
		assert(teams[i].played in [1,2])
	print("PASS lone intensive team, four different opponents, rest day protected")

func _daily(original: Dictionary) -> void:
	var histogram:=[0,0,0,0,0]
	for tag in original.club_market.clubs:
		var rest:=0
		for day in range(7,14):
			var count:=Slots.target(tag,day)
			histogram[count]+=1
			if count==0: rest+=1
		assert(rest<=1)
	assert(not histogram.has(0))
	print("PASS weekly targets by map count 0..4 ",histogram)
	var c:=original.duplicate(true)
	var club:=Room.key(c)
	var checked:=false
	var peak:=0
	for day in range(int(c.day),mini(int(c.pro_career.contract.end),70)):
		if Team.pro_schedule(c,club,day).target<2: continue
		c.day=day
		Team.plan(c,day,true)
		var instant:=original.duplicate(true)
		instant.day=day
		Team.plan(instant,day,false)
		assert(instant.team_life.plan.get("invites",[])==c.team_life.plan.get("invites",[]))
		assert(instant.team_life.plan.sessions.size()==c.team_life.plan.sessions.size())
		var counts: Dictionary={}
		for session in c.team_life.plan.sessions:
			if session.kind!="SCRIM" or session.teams[0].tier=="AMATEUR": continue
			for team in session.teams:
				counts[team.key]=counts.get(team.key,0)+1
				assert(counts[team.key]<=4)
				peak=maxi(peak,counts[team.key])
		if c.team_life.plan.get("invites",[]).size()<2: continue
		Captain.tick(c)
		var booked:=Slots.on_day(c,day)
		assert(booked.size()>=2)
		for i in range(1,booked.size()):
			assert(booked[i].start-booked[i-1].start>=Slots.LENGTH+Slots.BREAK_MINUTES)
		print("PASS captain accepted ",booked.size()," on day ",day)
		_npc_block(c,counts.find_key(4))
		# A captain who has already secured one map can find another even
		# before the calendar creates the new team plan (e.g. after signing).
		var partial:=original.duplicate(true)
		partial.day=day
		Team.state(partial)
		Slots.add(partial,booked[0].duplicate(true))
		Captain.tick(partial)
		var total:=Slots.daily_count(partial,club,day)
		assert(total>=2 and total<=Team.pro_schedule(partial,club,day).target)
		print("PASS captain filled partial day to ",total)
		checked=true
		break
	assert(checked)
	assert(peak==4)
	print("PASS NPC calendar peak ",peak)

var checkins: Array=[]

func _confirm(mode: String,slot: Dictionary,why: String,_command) -> bool:
	if mode=="CHECKIN":
		checkins.append(int(slot.start))
		assert(why.is_empty(),why)
	return true

func _four(original: Dictionary) -> void:
	var c:=original.duplicate(true)
	var times:=Slots.STARTS.duplicate()
	times.reverse()
	for at in times:
		for opp in Room.opponents(c,c.day):
			var result:=Room.request(c,opp.tag,c.day,at,"NUKE")
			if result.ok: break
	assert(Room.upcoming(c).size()==4)
	assert(Room.time_options(c,c.day)[600].contains("Четыре"))
	var live:=c.duplicate(true)
	Team.plan(c,c.day,true)
	assert(Team.day_sessions(c,Room.key(c),c.day).size()==4)
	# The signing fixture has just played three trials. Start the block rested.
	var rested: Dictionary={}
	for slot in Room.upcoming(live):
		for team in slot.teams:
			for id in team.ids:
				if rested.has(id): continue
				rested[id]=true
				Team.Form.update(live if id=="you" else Team.A.owner(live,id),"SLEEP",live.day,1.0,false,24,id!="you",480)
	var club:=Room.key(live)
	var before:=int(Team.summary(live,club).get("scrims",0))
	live.calendar.minute=Room.Slots.STARTS.front()-31
	var member:=Team.A.owner(live,Room.upcoming(live)[0].teams[0].ids[1])
	var prior: int=Team.Form.ensure(member).history.size()
	for at in Slots.STARTS:
		live.team_life=JSON.parse_string(JSON.stringify(live.team_life))
		if at==1125:
			var cup=preload("res://scripts/aim_hub/tournament.gd")._new_registration(live,live.day,2)
			cup.status="OPEN"
			var motivation=preload("res://scripts/aim_hub/motivation.gd")
			var registration=preload("res://scripts/aim_hub/registration.gd")
			assert(registration.entry_reason_for(live,cup,{"cup":{},"daily_cups":[cup]})=="SCRIM")
			for booking in Room.upcoming(live):
				for team in booking.teams:
					for id in team.ids:
						assert(motivation._cup_entry_conflict(live,id,cup))
						assert(not Slots.blocks_aim(live,id,int(cup.close)+1440))
			Room.reconcile(live)
			assert(Room.upcoming(live).map(func(b):return int(b.start))==[1125,1260])
			print("PASS late AIM signups blocked for both booked fives at 18:45 and 21:00")
		await Room.Calendar.advance(live,at-live.calendar.minute,false,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,Callable(),_confirm)
		print("Resolved ",live.team_life.scrim_log[0].state," ",live.calendar.minute," energy ",live.calendar.energy," fatigue ",Team.Form.ensure(live).fatigue)
		assert(live.team_life.scrim_log[0].state=="PLAYED")
		assert(Slots.daily_count(live,club,live.day)==4)
	assert(checkins==Slots.STARTS and Room.upcoming(live).is_empty())
	assert(Team.summary(live,club).scrims==before+4)
	assert(live.calendar.energy==20)
	var history: Array=Team.Form.ensure(member).history.slice(prior)
	assert(history.filter(func(row):return row.action=="MATCH").size()==4)
	assert(history.filter(func(row):return row.action=="REST").size()==3)
	print("PASS four calendar check-ins, live settlements and reloads")
	var first: Dictionary=Room.upcoming(c)[0]
	Slots.close(c,first,"PLAYED","")
	for i in 45: Slots.log_event(c,first,"DECLINED","")
	assert(c.team_life.scrim_log.size()==40)
	assert(Slots.daily_count(c,Room.key(c),c.day)==4)
	assert(not Room.request(c,first.rival,c.day,600,"NUKE").ok)
	print("PASS four reverse-order bookings and daily cap including completed maps")

func _blocked_dates(original: Dictionary) -> void:
	var c:=original.duplicate(true)
	var slot: Dictionary={}
	for opp in Room.opponents(c,c.day):
		var response:=Room.request(c,opp.tag,c.day,600,"MIRAGE")
		if response.ok:
			slot=response.slot
			break
	assert(not slot.is_empty())
	var battle=preload("res://scripts/battle_schedule.gd")
	for id in ["you",slot.teams[1].ids[0]]:
		var e:={"start":c.day,"round":0,"answer":"ACCEPTED" if id=="you" else "DECLINED",
			"human":0,"alive":[0],"booked":{id:true},"matches":[]}
		c.streamers_battle=e
		assert(Room.ready(c,slot).contains("Streamers Battle"))
		if id=="you":
			assert(not Room.time_options(c,c.day).values().has(""))
			assert(not Room.request(c,slot.rival,c.day,1260,"NUKE").ok)
		battle.release_scrims(c,e)
		assert(Room.upcoming(c).is_empty() and c.team_life.scrim_log[0].state=="CANCEL")
		e.round=3
		e.matches=[{"day":c.day,"lineups":[[id]]}]
		assert(Room.ready(c,slot).contains("Streamers Battle"))
		c.erase("streamers_battle")
		Slots.add(c,slot)
	var cup:={"results":[{"day":c.day,"participants":["you"]}]}
	c.pro_career.amateur_circuit={"archive":[cup]}
	assert(Room.ready(c,slot).contains("любительском кубке"))
	c.pro_career.erase("amateur_circuit")
	var event:=preload("res://scripts/pro_cup_schedule.gd").circuit_draft(c.day,1,"T3")
	slot.captain_id=slot.teams[0].ids[1]
	event.direct=[slot.rival]
	c.tournaments={"events":[event]}
	assert(Slots.official(c,slot.rival,c.day))
	assert(not Slots.official(c,slot.club,c.day))
	c.calendar.minute=600
	await Room.arrive(c,slot,Callable(),true)
	assert(c.player_mail.messages[0].subject=="SCRIM_CANCELLED")
	assert(c.player_mail.messages[0].detail.contains("10:00") and c.player_mail.messages[0].detail.contains("официального"))
	assert(Room.upcoming(c).is_empty() and c.team_life.scrim_log[0].state=="CANCEL")
	Slots.add(c,slot)
	c.calendar.minute=601
	Room.reconcile(c)
	assert(Room.upcoming(c).is_empty() and c.team_life.scrim_log[0].state=="CANCEL")
	print("PASS morning scrim cancelled for either side, late draw and played Streamers Battle")

func _future(original: Dictionary) -> void:
	var c:=original.duplicate(true)
	var target_day:=int(c.day)+1
	assert(Slots.official(c,Room.key(c),target_day))
	assert(not Room.time_options(c,target_day).values().has(""))
	target_day+=1
	var booked: Dictionary={}
	for opp in Room.opponents(c,target_day):
		var response:=Room.request(c,opp.tag,target_day,810,"NUKE")
		if response.ok:
			booked=response.slot
			break
	assert(not booked.is_empty())
	c.day=target_day
	c.calendar.minute=520
	Team.plan(c,target_day,true)
	var activity=load("res://scripts/npc_activity.gd")
	for t in booked.teams:
		for id in t.ids:
			if id=="you": continue
			var person:=Team.A.owner(c,id)
			assert(activity.commitment(c,person,target_day,780)=="TEAM PRACTICE")
			assert(not activity.can_play(c,person,target_day,745))
			assert(not activity.can_train_aim(c,person,target_day,760))
	for session in c.team_life.plan.sessions:
		assert(not Room.Slots.conflicts(c,target_day,session.teams,session.start,session.duration))
	assert(Team.day_sessions(c,booked.club,target_day).has(booked))
	print("PASS future date, nine NPC commitments and daily plan")

func _manual_checkin(original: Dictionary,slot: Dictionary) -> void:
	const clock=Room.Calendar
	var c:=original.duplicate(true)
	var dm:=clock.DM.state(c)
	var rival: String=slot.teams[1].ids[0]
	var mate: String=slot.teams[0].ids[1]
	var at:=clock.LifeTime.stamp(c.day,slot.start)
	c.calendar.minute=slot.start
	dm.bucket=at/15
	dm.roster_until=at+15
	for id in [rival,mate]:
		dm.servers[0].rows.append({"id":id,"joined_at":at-15})
		dm.ids[id]=true
	var why:=Room.ready(c,slot)
	assert("DM" in why and Team.A.owner(c,mate).name in why,why)
	var stages_at_start: Array=[]
	var skip:=func(stage,_slot,reason,_action):
		assert(reason.is_empty(),reason)
		stages_at_start.append(stage)
		return false
	var resumed:=Room.Calendar.ManualRest.new(c,func(_minutes):assert(false,"zero elapsed rest"))
	await clock.advance(c,30,true,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,Callable(),skip,Callable(),Callable(),resumed)
	assert(resumed.done and c.calendar.minute==slot.start and stages_at_start==["CHECKIN"])
	for id in [rival,mate]: assert(not dm.ids.has(id))
	assert(c.team_life.scrim_log[0].state=="MISSED")
	print("PASS both booked teams released from DM at a restored check-in")
	for join in [false,true]:
		c=original.duplicate(true)
		game.career=c
		c.calendar.minute=slot.start-17
		c.calendar.energy=16
		var credit:=Callable(game.activities_controller,"_credit_rest").bind(clock.stamp(c),false)
		var rest:=Room.Calendar.ManualRest.new(c,credit)
		var stages: Array=[]
		var prompt:=func(stage,_slot,reason,_action):
			assert(reason.is_empty(),reason)
			stages.append(stage)
			return join
		await clock.advance(c,30,true,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,Callable(),prompt,Callable(),Callable(),rest)
		rest.finish(c)
		assert(stages==(["CHECKIN","LIVE"] if join else ["CHECKIN"]))
		assert(c.calendar.energy==(1 if join else 21))
		assert(c.team_life.scrim_log[0].state==("PLAYED" if join else "MISSED"))
		var entry: Dictionary=c.calendar.history[1 if join else 0]
		assert(entry.activity=="REST" and entry.end.ends_with(clock.clock_text(slot.start)))
		assert(c.calendar.minute>slot.start if join else c.calendar.minute==slot.start)
		print("PASS rest interrupted at scrim join=",join," minute=",c.calendar.minute)
	game.career=original

func _home_checkin(booked: Dictionary) -> void:
	var layer:=CanvasLayer.new()
	layer.layer=Prompt.MODAL_LAYER-1
	layer.process_mode=Node.PROCESS_MODE_PAUSABLE
	game.add_child(layer)
	var host:=preload("res://apartment_preview/career_room.gd").new()
	host.resuming_slot=true
	game.career=booked.duplicate(true)
	game.startup_complete=true
	game.clock_speed=5.
	game.room_open=false
	preload("res://scripts/role_choice.gd").choose(game.career,"RIFLER")
	layer.add_child(host)
	var player=host.actor
	assert(host.state=="room" and host._room_clock and player.mode=="busy")
	var slot:Dictionary=Room.upcoming(game.career)[0]
	var trigger:=Callable(game.clock_advance,"_scrim_prompt")
	trigger.call("REMINDER",slot,"",null)
	var dialog=game.get_node("ScrimCheckIn")
	var pose:Vector3=player.camera.global_position
	await physics_frame
	await physics_frame
	assert(dialog.layer>layer.layer and dialog._owns_modal_input())
	assert(host.room_view.gui_disable_input and not player.can_process())
	assert(player.camera.global_position==pose)
	dialog.find_child("ScrimAcknowledge",true,false).pressed.emit()
	await process_frame
	assert(player.can_process() and not host.room_view.gui_disable_input and host.state=="room")
	print("PASS apartment reminder pauses and resumes the rising animation")
	for join in [false,true]:
		var c:=booked.duplicate(true)
		preload("res://scripts/role_choice.gd").choose(c,"RIFLER")
		game.career=c
		c.calendar.minute=slot.start-3
		game.clock_idle.run_clock_step(3)
		var deadline:=Time.get_ticks_msec()+15000
		while not game.has_node("ScrimCheckIn") and Time.get_ticks_msec()<deadline: await process_frame
		dialog=game.get_node("ScrimCheckIn")
		assert(game.clock_step_active and host.room_view.gui_disable_input)
		var key:=InputEventKey.new()
		key.keycode=KEY_F6
		key.pressed=true
		root.push_input(key)
		assert(host.state=="room")
		if not join:
			var decline=dialog.find_child("ScrimDecline",true,false)
			decline.pressed.emit()
			assert(dialog.visible and not player.can_process())
			decline.pressed.emit()
		else:
			host._desktop().set_pc_power(false)
			dialog.find_child("ScrimConfirm",true,false).pressed.emit()
			assert(host.state=="computer" and game.can_process() and not host.room_panel.visible)
			assert(player.global_position.is_equal_approx(player.station("desk").approach))
			assert(player.mode=="walk" and player.phase=="" and player.pc_state()=="on")
			assert(game.clock_speed==5. and not game.clock_running and not game.clock_idle.apartment_clock)
			assert(game.scrim_live!=null and game.page_container.has_node("ScrimLive"))
			game.fixed_page_bar.find_child("ScrimBack",true,false).pressed.emit()
		while game.clock_step_active and Time.get_ticks_msec()<deadline: await process_frame
		await process_frame
		assert(not game.clock_step_active and Room.upcoming(c).is_empty())
		assert(c.team_life.scrim_log[0].state==("PLAYED" if join else "MISSED"))
		assert(c.calendar.energy==(80 if join else 100))
		if join: host._return_to_room()
		assert(host.state=="room" and player.can_process() and not host.room_view.gui_disable_input)
		assert(game.clock_running and game.clock_idle.apartment_clock)
		print("PASS apartment check-in join=",join," energy=",c.calendar.energy," minute=",c.calendar.minute)
	host._open_computer()
	layer.free()

func _run() -> void:
	_odd_pool()
	var c := GameData.fresh_career()
	var s := Pro.state(c)
	Pro.scout(c)
	assert(s["invitations"].is_empty())
	c["elo"] = 2100
	c["skill"] = 90.0
	c.erase("development")
	c["role_skills"] = {}
	c["matches"] = 15
	Pro.scout(c)
	assert(s["invitations"].is_empty(),"A match counter alone is not evidence")
	Fixture.ranked(c,15,1.25)
	Pro._world_script().ensure_world(c)
	Fixture.rotation(c,0)
	var social: Dictionary=Pro.Rules.social(c)
	for b in Market.state(c).clubs.values():
		if b.tier!=0 or b.roster.is_empty(): continue
		var member_id: String=b.roster[0].id
		social.shared_matches[member_id]={"played":5,"wins":3,"our_rating_sum":5.75,"recent":[{"day":c.day}]}
	s["next_scout"]=c["day"]
	Pro.scout(c)
	assert(s["invitations"].size() >= 2)
	var tag := str(s["invitations"][0]["tag"])
	assert(Action.new().execute(c,"scrim","MIRAGE")==Action.Outcome.BLOCKED)
	var sponsor: String=Market.state(c).clubs[tag].roster[0].id
	assert(s.invitations[0].get("recommended_by")==sponsor)
	assert(Tryouts.recommend_human(c,Market.state(c).clubs[tag]).get("recommended_by")==sponsor)
	social.blocked.append(sponsor)
	assert(Tryouts.recommend_human(c,Market.state(c).clubs[tag]).is_empty())
	social.blocked.erase(sponsor)
	assert(Pro.start_trial(c,tag))
	assert(s.trial.recommended_by==sponsor)
	social.shared_matches.clear()
	for i in 3:
		assert(Pro.play(c,true,133+i,false))
	print("TRIAL ",tag," ",Pro.ScoutDesk.note(s,tag).get("review_maps",[]).size()," offer ",s.trial.get("offer"))
	assert(Pro.sign(c))
	var calendar:=Room.Calendar.state(c)
	calendar.minute=480
	calendar.energy=100
	await _captain(c)
	_daily(c)
	Market.state(c).clubs[tag]["captain"]="you"
	Captain.tick(c)
	assert(Room.upcoming(c).is_empty())
	await _four(c)
	await _blocked_dates(c)
	_future(c)
	var before: Array=[c.elo,c.matches]
	var slot: Dictionary={}
	var refused:=false
	for opp in Room.opponents(c,c.day):
		var response:=Room.request(c,opp.tag,c.day,600,"MIRAGE")
		if not response.ok:
			refused=true
			assert(not Room.request(c,opp.tag,c.day,600,"MIRAGE").ok)
			continue
		slot=response.slot
		break
	assert(refused and not slot.is_empty())
	assert(Action.new().execute(c,"scrim",slot.id)!=Action.Outcome.LIVE and calendar.energy==100)
	assert(not Room.request(c,slot.rival,c.day,630,"NUKE").ok)
	for team in slot.teams:
		for id in team.ids:
			assert(Team.reserved(c,id,c.day,565))
			assert(not Team.reserved(c,id,c.day,480))
			assert(not Team.session_spans(c,id,c.day).is_empty())
	var copy:=c.duplicate()
	copy.team_life=JSON.parse_string(JSON.stringify(c.team_life))
	copy.calendar=c.calendar.duplicate(true)
	assert(Team.reserved(copy,slot.teams[1].ids[0],c.day,600))
	assert(Room.cancel(copy,slot.id) and not Team.reserved(copy,slot.teams[1].ids[0],c.day,600))
	copy.team_life=c.team_life.duplicate(true)
	copy.calendar.minute=600
	await Room.arrive(copy,Room.upcoming(copy)[0],_skip,false)
	assert(copy.team_life.scrim_log[0].state=="MISSED" and copy.calendar.energy==100)
	assert(Room.upcoming(copy).is_empty() and Team.summary(copy,slot.club).is_empty())
	assert(not Team.summary(c,slot.club).has("scrims"))
	print("PASS negotiation, saved reservations, cancellation, no-show and overlap")
	game=Control.new()
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1364,768)
	root.add_child(game)
	game.set_script(load("res://scripts/main.gd"))
	game.career=c
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game._build_shell()
	game.faceit_workspace=true
	await _manual_checkin(c,slot)
	var booked:=c.duplicate(true)
	calendar.minute=569
	game.clock_running=true
	game.clock_speed=5.0
	game.clock_accumulator=0.5
	await Room.Calendar.advance(c,32,false,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,Callable(),_prompt)
	assert(events==[["REMINDER",570],["CHECKIN",600],["LIVE",600]])
	assert(Room.upcoming(c).is_empty() and calendar.minute==600+cmd.duration)
	assert(not game.clock_running and game.clock_accumulator==0.0 and game.clock_speed==5.0)
	assert(calendar.energy==80)
	assert(not cmd.settle_live())
	assert(cmd.participants.size()==10 and cmd.duration>0)
	var report: Dictionary=Team.summary(c,tag).history[0].report
	assert(report.board.size()==5 and report.opponent_board.size()==5)
	assert(report.round_log.size()==cmd.completed_rounds() and report.start_minute==600)
	assert(report.board.any(func(p):return p.id=="you"))
	assert([c.elo,c.matches]==before)
	print("PASS practice ",tag," ",report.own,":",report.enemy," ",report.opponent," rounds ",report.rounds)
	await process_frame
	await process_frame
	assert(game.scrim_live==null and not game.activity_busy and not game.fixed_page_bar.visible)
	var desk: Control=game.page_container.get_node("PracticeRoom")
	for i in 3:
		desk.call("_open",i)
		await process_frame
		assert(desk.get_combined_minimum_size().x<=1280)
		print("Tab ",i," ",desk.get_combined_minimum_size())
		if i==1:
			# One map is settled. Two more must leave the fourth offer enabled.
			for at in [900,1050,1200]:
				for opp in Room.opponents(c,c.day):
					if Room.request(c,opp.tag,c.day,at,"NUKE").ok: break
				assert(Room.Slots.daily_count(c,tag,c.day)==2+(at-900)/150)
				desk.refresh_from_clock()
				await process_frame
				var send:=desk.find_child("Propose_*",true,false) as Button
				assert(send!=null and send.disabled==(at==1200))
			print("PASS practice desk allows fourth proposal and disables fifth")
	assert(desk.find_children("*","OptionButton",true,false).size()==1)
	assert(desk.get_combined_minimum_size().x<=1280)
	print("PASS live view, practice desk and 1280px layout ",desk.get_combined_minimum_size())
	Market.state(c).clubs[tag].erase("captain")
	desk.call("_open",1)
	assert(desk.get("tab")==0 and desk.find_child("ScrimTab1",true,false)==null)
	assert(desk.find_child("ScrimTab2",true,false)!=null)
	var deal: Dictionary=s.contract
	s.contract={}
	desk.refresh_from_clock()
	assert(desk.find_children("*","OptionButton",true,false).is_empty())
	assert(desk.find_children("*","Button",true,false).size()==1)
	s.contract=deal
	await _home_checkin(booked)
	game.page_container.free()
	game.free()
	_npc(c)
	quit()


func _npc(c: Dictionary) -> void:
	# Supply three stamped ranked cards for one test free agent. The club,
	# invitation, trial boards and market decision come from production code.
	var s:=Market.state(c)
	var index:=Market._profile_index(c)
	var archive: Dictionary=preload("res://scripts/profile_match_archive.gd").state(c)
	var p: Dictionary={}
	for free in Market.free_agents(c):
		if not str(free.get("career_life",{}).get("mix","")).is_empty() or free.has("retired_day"): continue
		if free.get("career_life",{}).get("club","")!="": continue
		p=free
		break
	print("POOL ",Market.free_agents(c).size()," candidate ",p.get("id")," ",p.get("skill"))
	assert(not p.is_empty())
	p.skill=95.0
	p.elo=2600
	p.matches=100
	p.history=[]
	for record in c.faceit_history.slice(0,3):
		var mid: String=record.profile_match_id
		var card: Dictionary=archive.maps[mid]
		var stamp: Dictionary=archive.identity_by_match[mid]
		stamp.erase("npc_scout_fixture_1")
		stamp[p.id]={"operator_id":p.id,"owner_id":p.id,"slot":p.id,"nick":p.name,"account_uid":p.get("faceit_account_uid","faceit_primary_"+p.id)}
		var row: Dictionary=card.scoreboard[1]
		row.id=p.id
		row.role=p.preferred_role
		row.rating=1.38
		var saved:=row.duplicate()
		saved.merge({"day":card.day,"map":card.map,"profile_match_id":mid,"won":true,"rounds":23,"score":"13:10"})
		p.history.append(saved)
	var contacts:=Tryouts.Contacts.ensure(c)
	var mate: Dictionary=index[s.clubs[Room.key(c)].roster[0].id]
	Tryouts.Contacts._store(contacts,Tryouts.Contacts.uid(mate),Tryouts.Contacts.uid(p),
		{"trust":68,"games":3,"last_day":c.day,"wins":2,"tension":0,"status":"CONTACT"},c.day)
	var referrals:=Tryouts.recommendations(c,s.clubs[Room.key(c)],Tryouts.Contacts.index(c),index,c.day)
	assert(referrals.get(p.id,{}).get("id")==mate.id)
	var w:=Market.Review.window(c,c.day)
	print("ranked ",Market.Review.report(w,p).samples," role ",p.preferred_role)
	Market._market_day(c,c.day,index)
	var offers: Array=s.clubs.values().filter(func(b):return b.has("tryout"))
	print("NPC offers ",offers.size())

	assert(offers.size()==1)
	var club: Dictionary=offers[0]
	var t: Dictionary=club.tryout
	assert(t.id==p.id and t.maps.is_empty() and not club.roster.any(func(d):return d.id==p.id))
	Market._sync_life(c,s,c.day,index)
	var ctx:=Market.lineup_context(c)
	var tier: String=["T3","T2","T1"][int(club.tier)]
	for minute in range(600,1350,60):
		if t.maps.size()==3: break
		var base:=Room._entry(c,club.tag,tier,false,ctx,minute)
		if base.is_empty(): continue
		var home:=Tryouts.visiting(c,base,c.day)
		if not home.has("trial_id") or Team.lineup(c,home,c.day,[],minute).size()!=5: continue
		for rival in s.clubs.values():
			if rival.tag in [Room.key(c),club.tag] or rival.tier!=club.tier: continue
			var enemy:=Room._entry(c,rival.tag,tier,false,ctx,minute)
			if enemy.is_empty() or Team.lineup(c,enemy,c.day,[],minute).size()!=5: continue
			var plan:={"day":c.day,"sessions":[],"reserved":{},"ends":{},"by_person":{},"settled":false}
			Team.state(c).plan=plan
			Team._book(plan,"SCRIM",[home,enemy],minute,100,"SCRIM")
			Team.advance(c,c.day,false,null,true,minute)
			Team.finish_due(c,Team.LifeTime.stamp(c.day,minute+100))
			assert(t.maps.size()>0)
			break
	print("Completed ",t.maps.size())
	assert(t.maps.size()==3)
	var report: Dictionary=Team.summary(c,club.tag).history[0].report
	assert(report.round_log.size()==report.rounds)
	assert(report.board.any(func(row):return row.id==p.id))
	var pay:=Market.Review.window(c,c.day)
	pay.taken={}
	pay.work={"ids":{},"roles":[],"with_maps":0,"with_official":0}
	var declined:=club.duplicate(true)
	for m in declined.tryout.maps: m.rating=0.6
	assert(not Tryouts.review(c,s,declined,pay,Market.free_agents(c),index))
	assert(declined.last_tryout.decision=="Не прошёл просмотр")
	var signed:=Tryouts.review(c,s,club,pay,Market.free_agents(c),index)
	print("NPC ",club.tag," ",club.last_tryout.decision," rating ",club.last_tryout.rating)
	assert(signed==club.roster.any(func(d):return d.id==p.id))
	assert(not club.has("tryout"))
	print("PASS referrals, NPC trial, rejection and roster decision")
