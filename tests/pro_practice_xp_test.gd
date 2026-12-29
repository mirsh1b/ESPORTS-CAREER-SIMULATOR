extends SceneTree

const Skill=preload("res://scripts/pro_game_skill.gd")
const Pro=preload("res://scripts/pro_career.gd")
const Team=preload("res://scripts/team_life.gd")
const Fixture=preload("res://tests/club_scout_fixture.gd")

func _initialize() -> void:
	call_deferred("_run")

func _curve() -> void:
	var official:={}
	var trial:={}
	var scrim:={}
	Skill.record(official,"T2",24)
	Skill.record(trial,"T2",24,"TRIAL")
	Skill.record(scrim,"T2",24,"SCRIM")
	assert(is_equal_approx(official.pro_game_xp,1.0))
	assert(is_equal_approx(trial.pro_game_xp,0.45))
	assert(is_equal_approx(scrim.pro_game_xp,0.35))
	Skill.record(scrim,"AMATEUR",24,"SCRIM")
	assert(is_equal_approx(scrim.pro_game_xp,0.45))
	Skill.record(scrim,"AMATEUR",24,"CUP")
	assert(is_equal_approx(scrim.pro_game_xp,0.70))
	var prior:=scrim.duplicate()
	Skill.record(scrim,"T2",0,"TRIAL")
	Skill.record(scrim,"T1",24,"TRAIN")
	assert(prior==scrim)
	var mid:={"pro_game_xp":Skill._xp_for_level(30.0)}
	var before: float=mid.pro_game_xp
	Skill.record(mid,"T2",24,"SCRIM")
	assert(is_equal_approx(mid.pro_game_xp,before))
	for source in ["TRIAL","SCRIM"]:
		var near:={"pro_game_xp":Skill._xp_for_level(Skill.PRACTICE_CAP)-0.1}
		Skill.record(near,"T1",30,source)
		assert(is_equal_approx(near.pro_game_xp,Skill._xp_for_level(Skill.PRACTICE_CAP)))
		Skill.record(near,"T2",24)
		var saved:=near.duplicate()
		Skill.record(near,"T1",50,source)
		assert(saved==near and Skill.level(near)>Skill.PRACTICE_CAP)
	print("PASS fixed per-map XP, pre-contract cap, official progression, no veteran XP loss")

func _run() -> void:
	_curve()
	var c:=Pro.GameData.fresh_career()
	c.day=30
	c.elo=4500
	c.matches=20
	var s:=Pro.state(c)
	Fixture.ranked(c,20,1.4)
	Pro._world_script().ensure_world(c)
	Fixture.rotation(c,1)
	s.next_scout=c.day
	Pro.scout(c)
	assert(not s.invitations.is_empty())
	assert(Pro.start_trial(c,s.invitations[0].tag))
	var session:=Pro.prepare_live(c,true,709)
	assert(session.tier=="T2" and not s.trial.has("tier"))
	var sim=session.simulator
	assert(not Pro.finish_live(c,session,false))
	assert(Skill.level(c.development)==0.0)
	while not sim.finished: sim.play_round()
	var result: Dictionary=sim.result
	var count: int=result.rounds.size()
	var expected:={}
	Skill.record(expected,session.tier,count,"TRIAL")
	# Replay settlement on isolated copies of the same completed board.
	var practice:=c.duplicate(true)
	var teams: Array=[]
	for side in [0,1]:
		var t:={"key":session.ours.tag if side==0 else session.theirs.tag,"tier":"T2","ids":[],"roles":{}}
		for row in result.scoreboard:
			if row.team!=side: continue
			t.ids.append(row.id)
			t.roles[row.id]=row.role
		teams.append(t)
	assert(Pro.finish_live(c,session,false))
	assert(not Pro.finish_live(c,session,false))
	assert(is_equal_approx(c.development.pro_game_xp,expected.pro_game_xp))
	assert(s.matches==0 and s.appearances.T2==0 and s.history[0].tier=="T2")
	print("PASS real trial, saved tier, no official appearance, no duplicate settlement")
	var id: String=teams[1].ids[0]
	teams[1].trial_id=id
	var npc:=Team.A.owner(practice,id)
	npc.development.pro_game_xp=0.0
	var amateur:=practice.duplicate(true)
	var mixes:=teams.duplicate(true)
	for t in mixes: t.tier="AMATEUR"
	Team._settle_scrim(amateur,mixes,result.duplicate(true),count,amateur.day)
	assert(is_equal_approx(amateur.development.pro_game_xp,0.10))
	var challenge:=practice.duplicate(true)
	mixes[1].tier="T3"
	Team._settle_scrim(challenge,mixes,result.duplicate(true),count,challenge.day)
	assert(is_equal_approx(challenge.development.pro_game_xp,0.35))
	assert(is_equal_approx(Team.A.owner(challenge,id).development.pro_game_xp,0.35))
	print("PASS amateur challenge against a T3 five gives 0.35 XP to each side")
	var job:={"kind":"SCRIM","end":200,"day":practice.day,"teams":teams,"round_count":count,"result":Team._compact_scrim(result)}
	Team.state(practice).pending_sessions=[job]
	await Team.finish_due(practice,199)
	assert(practice.development.pro_game_xp==0.0)
	await Team.finish_due(practice,200)
	await Team.finish_due(practice,201)
	var regular:={}
	Skill.record(regular,"T2",count,"SCRIM")
	assert(is_equal_approx(practice.development.pro_game_xp,regular.pro_game_xp))
	assert(is_equal_approx(npc.development.pro_game_xp,expected.pro_game_xp))
	assert(practice.pro_career.matches==0 and practice.pro_career.appearances.T2==0)
	assert(practice.elo==c.elo and practice.matches==c.matches)
	print("PASS deferred pro scrim, visiting NPC paid once, amateur practice, unchanged Elo and official totals")
	quit()
