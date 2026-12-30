extends SceneTree

# Independent kickoff snapshots. No calendar days elapse.
const Prompt=preload("res://scripts/scrim_prompt.gd")
const Fixture=preload("res://tests/amateur_cup_cover_test.gd")
const C=Fixture.C
const Calendar=Fixture.Calendar
const Clock=preload("res://scripts/clock/advance.gd")
var game
var clock
var seen: Array=[]
var frames:=false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	frames="--cover-frames" in OS.get_cmdline_user_args()
	root.mode=Window.MODE_WINDOWED
	root.borderless=true
	root.gui_embed_subwindows=true
	root.size=Vector2i(1920,1080)
	await process_frame
	game=Control.new()
	root.add_child(game)
	game.set_script(load("res://scripts/main.gd"))
	game.match_pacing_scale=0.15
	clock=Clock.new(game)
	game.add_child(clock)
	var c:=Fixture.fixture()
	# Like rest_match_test, this isolated four-mix career has no pro market.
	c.streamers_battle={"start":10,"round":0,"answer":"NONE","teams":[],"alive":[]}
	game.career=c
	var e:=C.current(c)
	e.teams[0].name="ХРАНИТЕЛИ СЕМЕНИ"
	e.teams[1].name="team_Shrek_79"
	c.calendar.minute=1079
	C.Activity.LifeTime.reserve(c.faceit_players[0],5,C.TIME,30,"DEATHMATCH")
	var choose:=func(offer: Dictionary) -> String: return offer.candidates[1].id
	var join:=func(info: Dictionary,warning: bool,reason: String) -> bool:
		assert(info.cup and not warning and reason.is_empty())
		return true
	await Calendar.advance(c,1,false,[],null,Callable(),{},Callable(),Callable(),Callable(),{},false,null,join,Callable(),choose,_live)
	assert(seen.size()==1 and e.results.size()==2)
	assert(e.results[0].maps[0].scoreboard==seen[0])
	var sub: String=e.results[0].changes[0]["in"]
	assert(seen[0].any(func(p): return p.id==sub))
	assert(c.calendar.minute==1080+e.results[0].duration_minutes and c.calendar.energy==80)
	print("PASS calendar kickoff, live semifinal, silent NPC pairing and one settlement")
	seen.clear()
	c=Fixture.fixture()
	game.career=c
	e=C.current(c)
	e.round=1
	e.finalists=[2,0]
	e.final_bo=3
	C.reserve(e,e.finalists)
	var reference:=c.duplicate(true)
	var expected:=await C.advance(reference,true)
	var played:=await C.advance(c,true,"",{},_live)
	assert(played==expected and played in [2,3] and seen.size()==played)
	var final: Dictionary=C.state(c).archive[0]
	var baseline: Dictionary=C.state(reference).archive[0]
	assert(final.results==baseline.results and final.player_prize==baseline.player_prize)
	for i in range(played): assert(final.results[0].maps[i].scoreboard==seen[i])
	print("PASS BO3 side B, map transition, stats, duration and prize match synchronous play")
	seen.clear()
	c=Fixture.fixture()
	game.career=c
	assert(await C.advance(c,false,"",{},_live)==0 and seen.is_empty())
	print("PASS no live window for a missed match")
	game.free()
	quit()

func _live(session: Dictionary) -> void:
	assert(session.simulator.result.rounds.is_empty())
	assert(session.map_number==seen.size()+1 and session.human_side==int(session.best_of==3))
	if frames and session.best_of==3:
		root.size=Vector2i(1280,720) if session.map_number==1 else Vector2i(2560,1440)
		await process_frame
	_operate(session)
	await clock._cup_live(session)
	assert(session.simulator.finished)
	seen.append(session.simulator.result.scoreboard.duplicate(true))

func _operate(session: Dictionary) -> void:
	await process_frame
	var popup:=game.get_node("MixCupLive") as Prompt
	assert(popup._owns_modal_input())
	var action: Button=popup.find_child("LiveMapAction",true,false)
	assert(popup.find_child("ProBroadcastHero",true,false)!=null)
	assert(popup.find_child("ProLiveTeamHome",true,false)!=null and popup.find_child("ProLiveTeamAway",true,false)!=null)
	var sim=session.simulator
	while sim.result.rounds.size()<5: await process_frame
	assert(not sim.finished and action.text=="К результату")
	var score: Label=popup.find_child("ProLiveScore",true,false)
	assert(score.text=="%d  :  %d"%[sim.result.our_score,sim.result.enemy_score])
	assert(popup.find_children("ProLivePlayer_*","Button",true,false).size()==10)
	assert(popup.find_child("ProLiveTimeline",true,false)!=null)
	assert(popup.find_child("ProLiveKillfeed",true,false)!=null)
	if frames:
		await RenderingServer.frame_post_draw
		var scroll: ScrollContainer=popup.find_children("*","ScrollContainer",true,false)[0]
		assert(not scroll.get_h_scroll_bar().visible)
		var home: Control=popup.find_child("ProLiveTeamHome",true,false)
		var away: Control=popup.find_child("ProLiveTeamAway",true,false)
		assert(home.size.x>900 and absf(home.size.x-away.size.x)<2)
		assert(home.get_global_rect().end.x<away.get_global_rect().position.x)
		print("LIVE frame ",root.size," logical ",root.get_visible_rect().size)
		root.get_texture().get_image().save_png("res://test-output/cup-live-%d.png"%root.size.x)
	if session.best_of==3: action.pressed.emit()
	while not sim.finished or action.text=="К результату": await process_frame
	var mvp:=popup.find_child("ProLiveMVP",true,false)
	assert(mvp!=null)
	var won: bool=bool(sim.result.won)!=(session.human_side==1)
	assert(mvp.find_children("*","Label",true,false).any(func(l): return l.text==("ПОБЕДА" if won else "ПОРАЖЕНИЕ")))
	var a:=int(session.wins_a)+int(sim.result.won)
	var b:=int(session.wins_b)+int(not sim.result.won)
	assert(action.text==("Закрыть" if C.Format.series_done(a,b,session.best_of) else "Следующая карта"))
	if frames and session.map_number==1:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://test-output/cup-end-%d.png"%root.size.x)
	action.pressed.emit()
