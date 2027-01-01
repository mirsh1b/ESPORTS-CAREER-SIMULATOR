extends SceneTree

# Independent kickoff snapshots. No complete career days elapse.
const Cups=preload("res://scripts/tournaments.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Clock=preload("res://scripts/clock/advance.gd")
var game
var clock
var seen: Array=[]

func _initialize() -> void:
	_run.call_deferred()

func _sign(c: Dictionary,tag: String) -> void:
	var player:=Cups.Pro.state(c)
	player.contract=Cups.Pro.terms(tag,c)
	player.contract.start=1
	player.contract.end=100
	player.confidence=100

func _run() -> void:
	game=Control.new()
	root.add_child(game)
	game.set_script(load("res://scripts/main.gd"))
	game.match_pacing_scale=0.1
	clock=Clock.new(game)
	game.add_child(clock)
	var c:=Cups.Data.fresh_career()
	c.world_seed=11072
	c.player_name="Official QA"
	c.day=9 # Wednesday
	Cups.World.ensure_world(c,Callable(),false)
	var s:=Cups.state(c)
	s.last_day=c.day-1
	s.next_start=17
	var tag:=str(Cups.Activity.regular_fixtures(c,c.day)[0].tag)
	_sign(c,tag)
	var kickoff:=Cups.Schedule.club_time(c,c.day)
	var cal:=Calendar.state(c)
	cal.minute=kickoff-1
	assert(Cups.player_reserve(c,c.day)==1)
	print("PASS reserved official fixture at ",kickoff)
	game.career=c
	game.clock_running=true
	game.clock_speed=0.0
	game.clock_accumulator=1.5
	var progress:=func(_at,_step,_excluded): pass
	await Calendar.advance(c,1,false,[],self,progress,{},Callable(),Callable(),Callable(),{},false,null,Callable(),Callable(),Callable(),_live)
	assert(seen.size()==1 and int(c.pro_career.matches)==1 and cal.matches==1)
	assert(c.pro_career.history[0].map==seen[0].map and cal.energy==100-Calendar.MATCH_ENERGY)
	assert(c.pro_career.history[0].score=="%d:%d"%[seen[0].our_score,seen[0].enemy_score])
	assert(cal.minute==kickoff+Cups.Activity.LifeTime.map_minutes(seen[0].rounds.size()))
	assert(not game.clock_running and game.clock_accumulator==0.0 and game.clock_speed==0.0)
	assert(Cups.player_reserve(c,c.day)==0)
	await Cups.advance(c,true,self,true,_live)
	assert(seen.size()==1 and c.pro_career.matches==1)
	print("PASS official kickoff, live rounds, skip to result, elapsed time and single settlement")

	seen.clear()
	c=Cups.Data.fresh_career()
	c.world_seed=11072
	c.player_name="Series QA"
	c.day=6
	Cups.World.ensure_world(c,Callable(),false)
	game.career=c
	s=Cups.state(c)
	Cups._start(s,3,c)
	s.last_day=c.day
	var e: Dictionary=s.events[0]
	_sign(c,e.teams[1])
	Calendar.state(c).minute=Cups.Schedule.club_time(c,c.day)
	game._morning_requested=true
	var series_start:=int(c.calendar.minute)
	await Cups._clock_series(c,s,e,e.teams[0],e.teams[1],c.day,true,true,self,{},_live)
	assert(seen.size()==1 and c.pro_career.matches==0 and s.pending_series.size()==1)
	# The calendar, not the view, starts subsequent maps at the previous map's end.
	await Calendar.advance(c,240,false,[],self,progress,{},Callable(),game._morning_stop_requested,Callable(),{},false,null,Callable(),Callable(),Callable(),_live)
	assert(seen.size() in [2,3] and c.pro_career.matches==seen.size())
	var series_end:=series_start
	for result in seen:
		series_end+=Cups.Activity.LifeTime.map_minutes(result.rounds.size())
	assert(game._morning_stop_requested() and c.calendar.minute==series_end)
	game.clock_morning.release_morning_skip()
	assert(s.pending_series.is_empty() and e.matches.size()==1)
	var series: Dictionary=e.matches[0]
	assert(series.maps.size()==seen.size() and series.a==e.teams[1])
	for i in seen.size():
		assert(series.maps[i].a==seen[i].our_score and series.maps[i].b==seen[i].enemy_score)
	assert(c.calendar.energy==100-Calendar.MATCH_ENERGY*seen.size())
	print("PASS BO3, player originally on side B, one broadcast per map and exact archived scores")

	seen.clear()
	c.day=9
	c.calendar.minute=Cups.Schedule.club_time(c,c.day)
	var fixture:={"name":"Regular club fixture","tier":e.tier,"regular":true}
	game.clock_running=true
	await Cups._clock_series(c,s,fixture,e.teams[1],e.teams[0],c.day,false,false,self,{},_live)
	assert(game.clock_running and seen.is_empty() and s.pending_series.size()==1 and not s.pending_series[0].human_map)
	print("PASS no broadcast when the club plays without the player")
	game.free()
	quit()

func _live(session: Dictionary) -> void:
	assert(session.official and session.human_side==0 and session.simulator.result.rounds.is_empty())
	assert(session.team_meta["0"].tag==game.career.pro_career.contract.tag)
	assert(session.map_number==seen.size()+1 and session.wins_a+session.wins_b==seen.size())
	_operate(session)
	await clock._cup_live(session)
	assert(session.simulator.finished)
	seen.append(session.simulator.result)

func _operate(session: Dictionary) -> void:
	await process_frame
	var popup=game.get_node("OfficialLive")
	assert(popup._owns_modal_input() and popup.find_child("ProBroadcastHero",true,false)!=null)
	var action: Button=popup.find_child("LiveMapAction",true,false)
	var sim=session.simulator
	while sim.result.rounds.size()<2: await process_frame
	assert(not sim.finished and action.text=="К результату")
	action.pressed.emit()
	while not sim.finished or action.text=="К результату": await process_frame
	var a:=int(session.wins_a)+int(sim.result.won)
	var b:=int(session.wins_b)+int(not sim.result.won)
	assert(action.text==("Закрыть" if maxi(a,b)*2>session.best_of else "Следующая карта"))
	action.pressed.emit()
