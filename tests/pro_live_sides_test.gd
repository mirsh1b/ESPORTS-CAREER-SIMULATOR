extends SceneTree

const Live=preload("res://scripts/pro_live_match_ui.gd")
const Format=preload("res://scripts/match_score_rules.gd")
const T=Color("#ff8b45")
const CT=Color("#69c8e8")

class Host extends Control:
	func _profile_button(_id: String,nick: String,_size: int,_arg: int) -> Button:
		var button:=Button.new()
		button.text=nick
		return button

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ui:=Host.new()
	root.add_child(ui)
	var view:=VBoxContainer.new()
	ui.add_child(view)
	view.set_meta("match_broadcast",true)
	view.size.x=1920
	var result:={"rounds":[],"our_score":0,"enemy_score":0,"won":false,
		"overtime_rules_version":Format.CURRENT,"scoreboard":[]}
	var session:={"simulator":{"starts_ct":false,"result":result},"human_side":1,
		"team_meta":{"0":{"name":"Alliance"},"1":{"name":"fnatic"}}}
	assert(not Live._team_zero_is_ct(result,session,"PRE-MATCH"))
	for n in range(1,31):
		var won:=n<=4 or n in [14,15,28] or (n>=20 and n<=26)
		result.our_score+=int(won)
		result.enemy_score+=int(not won)
		result.rounds.append({"side":"T" if n<=15 else "CT","winner":"YOU" if won else "OPPONENT",
			"our_score":result.our_score,"enemy_score":result.enemy_score,"reason":"ELIMINATION"})
		if n==15:
			assert(not Live._team_zero_is_ct(result,session,"LIVE · ROUND 15"))
			assert(Live._team_zero_is_ct(result,session,"HALFTIME · SIDE SWITCH"))
			assert(Live._team_zero_is_ct(result,session,"LIVE · ROUND 16"))
			for phase in ["LIVE · ROUND 15","HALFTIME · SIDE SWITCH","LIVE · ROUND 16"]:
				Live.refresh(ui,view,session,phase)
				var home:=view.find_child("ProLiveTeamHome",true,false)
				assert(home.get_child(0).color==(T if phase=="LIVE · ROUND 15" else CT))
				var feed:=view.find_child("ProLiveKillfeed",true,false)
				var labels:=feed.find_children("*","Label",true,false)
				assert(labels.any(func(l): return l.text=="Alliance" and l.get_theme_color("font_color")==T))
			print("PASS MR15 completed round, intermission and upcoming round")
	assert(result.our_score==14 and result.enemy_score==16)
	for i in 10: result.scoreboard.append({"team":int(i>=5),"name":"Игрок %d"%i})
	result.rounds.back().events=[{"type":"kill","actor":5,"target":0}]
	# Check the actual controls for the last live update and the final board.
	for phase in ["LIVE · ROUND 30","FINAL"]:
		Live.refresh(ui,view,session,phase)
		var hero:=view.find_child("ProBroadcastHero",true,false)
		var titles:=hero.find_children("*","Label",true,false)
		assert(titles.any(func(l): return l.text=="Alliance" and l.get_theme_color("font_color")==CT))
		assert(titles.any(func(l): return l.text=="fnatic" and l.get_theme_color("font_color")==T))
		assert(view.find_child("ProLiveTeamHome",true,false).get_child(0).color==CT)
		assert(view.find_child("ProLiveTeamAway",true,false).get_child(0).color==T)
		var timeline:=view.find_child("ProLiveTimeline",true,false)
		var tiles:=timeline.find_children("*","PanelContainer",true,false)
		assert(tiles.size()==30)
		for i in [0,14,15,29]:
			assert(tiles[i].find_children("*","ColorRect",true,false)[0].color==T)
			assert(tiles[i].tooltip_text.get_slice("·",2).strip_edges()=="T")
		for i in [4,19,27]:
			assert(tiles[i].find_children("*","ColorRect",true,false)[0].color==CT)
		assert(view.find_child("ProLiveKillActor_*",true,false).get_theme_color("font_color")==T)
		assert(view.find_child("ProLiveKillTarget_*",true,false).get_theme_color("font_color")==CT)
		print("PASS 14:16 ",phase," team colors, round winners, tooltips and events")
	for version in [Format.MR12,Format.CURRENT]:
		result.overtime_rules_version=version
		session.simulator.starts_ct=true
		result.rounds.clear()
		var limit:=Format.regulation(version)
		for n in range(1,limit+7):
			var ct:=n<=Format.half(version) or n>limit+3
			result.rounds.append({"side":"CT" if ct else "T"})
			assert(Live._team_zero_is_ct(result,session,"LIVE · ROUND %d"%n)==ct)
			if n in [limit,limit+3,limit+6]:
				assert(Live._team_zero_is_ct(result,session,"OVERTIME · SIDE SWITCH")==(n==limit+3))
				assert(Live._team_zero_is_ct(result,session,"LIVE · ROUND %d"%(n+1))==(n==limit+3))
		print("PASS ",Format.label(version)," overtime entry and both MR3 switches")
	ui.free()
	quit()
