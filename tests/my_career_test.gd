extends SceneTree

const R=preload("res://scripts/my_career/results.gd")
const Profile=preload("res://scripts/my_career/profile.gd")
const Page=preload("res://scripts/my_career/page.gd")
const SAMPLE:=[
[0,16,11,26,15,1.48,25,2750,15],[1,16,13,22,18,1.24,24,2441,12],
 [3,12,16,17,21,0.89,-23,1960,8],[2,16,8,24,12,1.55,26,2440,14],
 [0,16,14,25,19,1.32,25,2631,13],[4,9,16,16,20,0.92,-25,1763,9],
 [1,13,16,21,20,1.1,-24,2254,11],[0,16,6,21,11,1.54,24,2191,12],
 [2,16,12,23,16,1.31,23,2500,13],[4,16,10,19,17,1.13,27,2126,8],
 [3,14,16,22,22,1.02,-26,2350,10],[0,16,11,25,17,1.38,24,2610,15],
 [1,16,9,20,14,1.3,25,2210,10],[2,11,16,17,20,0.96,-24,1900,8],
 [3,8,16,14,19,0.78,-25,1594,7],[4,16,14,25,21,1.26,26,2660,14],
 [0,16,12,24,19,1.21,25,2530,12],[1,10,16,18,18,1.07,-23,2020,10],
 [2,16,7,21,13,1.4,25,2170,12],[3,16,13,24,20,1.23,24,2580,14]
]

func _initialize() -> void:
	_run.call_deferred()

static func sample() -> Dictionary:
	var c:={"day":1473,"player_name":"mirsh1b","player_portrait":0,"preferred_role":"RIFLER","matches":1246,"elo":2846,
		"development":{"attributes":{},"maps":{},"potential":99,"peak_ovr":82.4,"consistency":82,"training_sessions":314,"birth_day":-5832,
			"age_exact":20.0,"is_player":true,"peak_age":23,"training_units":1460.0,"training_start_day":14,"age_day":1473,"pro_game_xp":82.0},
		"role_skills":{},"calendar":{"energy":86,"minute":1120},"dynamic_career":{"motivation":89},
		"condition":{"form":74,"fatigue":19,"strain":6,"confidence":81},"pro_career":{"balance":2480},
		"match_archive":[],"pro_stats":{"maps":[]}}
	var keys:=Profile.Attributes.MECHANICS+Profile.Attributes.MENTAL
	for i in 10: c.development.attributes[keys[i]]=[93,88,91,79,90,84,78,69,72,80][i]
	for i in 5:
		c.development.maps[Profile.Attributes.MAPS[i]]=[94,88,83,74,78][i]
		c.role_skills[Profile.ROLES[i]]=[92,84,76,67,62][i]
	var elo:=2846
	for i in SAMPLE.size():
		var a:Array=SAMPLE[i]
		c.match_archive.push_front({"day":c.day-i,"map":Profile.Attributes.MAPS[a[0]],"score":"%d:%d"%[a[1],a[2]],"kills":a[3],"deaths":a[4],
			"rating":a[5],"delta":a[6],"elo":elo,"damage":a[7],"headshots":a[8]})
		elo-=a[6]
	for j in 3:
		var board: Array=[]
		for i in 10:
			board.append(["you" if i==5 else "npc_"+str(i),"Игрок",int(i>=5),18,12,4,2160,9,16,1.35,"RIFLER"])
		c.pro_stats.maps.append({"id":j+1,"day":c.day-j*8,"tier":"T2","a":"A","b":"B","event":"Кубок","score_a":11,"score_b":16,"rounds":27,"map":"NUKE","rows":board})
	var teams:={"A":{"history":[]},"B":{"history":[]},"C":{"history":[]}}
	c.team_life={"teams":teams}
	c.aim_hub={"played":6,"elo":1672,"history":[]}
	c.cybershoke={"history":[]}
	for i in 6:
		var day:int=c.day-i*3
		var team:String="A" if i<4 else "C"
		var game:={"map":Profile.Attributes.MAPS[i%5],"our_score":16 if i%3!=1 else 12,"enemy_score":11 if i%3!=1 else 16,
			"won":i%3!=1,"scoreboard":[{"id":"you","team":0,"rating":[1.31,0.93,1.56,1.12,1.07,1.25][i],
			"kills":24-i,"deaths":15+i,"damage":2460-93*i,"headshots":12-i},{"id":"npc","team":1}]}
		var life=preload("res://scripts/team_life.gd")
		teams[team].history.append({"kind":"SCRIM","day":day,"report":life.scrim_report(game,0,"B",{"name":team},{"name":"Север"})})
		teams.B.history.append({"kind":"SCRIM","day":day,"report":life.scrim_report(game,1,team)})
		var weapon:String=["RIFLE","AWP","PISTOL"][i%3]
		c.aim_hub.history.append({"day":day,"a":"you","b":"npc","name":["Vega","mist","sunray","dev","Ken","rail"][i],
			"mode":weapon,"map":preload("res://scripts/aim_hub/common.gd").map_for_mode(weapon,i),
			"our_score":13 if i%3 else 10,"enemy_score":i+6 if i%3 else 13,"ranked":i!=2,"elo_delta":15 if i%3 else -14})
		c.cybershoke.history.append({"day":day,"map":["MIRAGE","DUST II","INFERNO"][i%3],"weapon":["AK-47","AWP","M4A1-S"][i%3],
			"minutes":15,"k":[112,76,101,93,65,108][i],"d":60+i,"hs":47-i})
	return c

func _practice(c:Dictionary) -> void:
	var scrims:=R.Practice.scrims(c)
	assert(scrims.size()==6 and scrims.front().opponent=="Север" and scrims.back().event=="C")
	var first:=R.select(c,scrims,R.SCRIMS,1,Vector2i.ZERO)
	assert(first.count==1 and first.values==["1,31","1,60","91,1","50%","100%"])
	var aim:=R.Practice.duels(c)
	assert(aim.size()==6 and aim[2].delta==null)
	var pair:=R.select(c,aim,R.AIM,-1,Vector2i(c.day-3,c.day))
	assert(pair.count==2 and pair.delta==1 and pair.values==["1672","2","1","1","50%","53%"])
	var visits:=R.Practice.sessions(c)
	assert(visits.size()==6)
	var dm:=R.select(c,visits,R.DM,1,Vector2i.ZERO)
	assert(dm.values==["1","112","60","1,87","42%","47"])
	var old:=c.duplicate(true)
	old.cybershoke.personal={"sessions":28,"k":1800,"d":900,"hs":900,"minutes":430}
	var daily:=preload("res://scripts/mode_daily_stats.gd")
	daily.dm(old.cybershoke,"you",c.day-17,"AK-47",[65,19,21],10)
	daily.dm(old.cybershoke,"you",c.day-15,"AK-47",[110,70,53],15)
	var segment:=R.select(old,visits,R.DM,-1,Vector2i(c.day-17,c.day-15))
	assert(segment.daily and segment.count==2 and segment.values[1]=="175" and segment.details.size()==1)
	assert(R.select(old,visits,R.DM,0,Vector2i.ZERO).values==["28","1800","900","2,00","50%","900"])
	for index in [R.SCRIMS,R.DM,R.AIM]:
		assert(R.select({},[],index,-20,Vector2i.ZERO).count==0)
	print("PASS: личные праки, дуэли AIM, сессии и дневные данные CYBERSHOKE")

func _progression(c:Dictionary) -> void:
	var player:=Profile.read(c)
	assert(player.growth[6][1]=="93,0" and player.growth[7][1]=="1,00")
	assert(player.pro_level==Profile.ProGame.level(c.development))
	for i in 3:
		var tier:String=["T3","T2","T1"][i]
		var loss:=roundi(100*(1-Profile.ProGame.multiplier(player.pro_level,tier)))
		assert(player.penalties[i][1]==("−%d%%"%loss if loss else "0%"))
	var rookie:=Profile.read({})
	assert(rookie.pro_level==0 and rookie.penalties[0][1]=="−19%")
	assert(rookie.growth[6][1]==R.EMPTY and rookie.growth[7][1]==R.EMPTY)
	var veteran:=Profile.read({"development":{"pro_game_xp":1200.0}})
	for item in veteran.penalties: assert(item[1]=="0%")
	var limited:Dictionary=c.development.duplicate(true)
	limited.generation_caps_v2=true
	limited.attribute_caps={"aim":79}
	assert(Profile.read({"development":limited}).growth[1][1]=="97")
	print("PASS: уровень про-игры, штрафы, возрастной потолок и темп тренировок")

func _run() -> void:
	var c:=sample()
	var copy:Dictionary=c.duplicate(true)
	_progression(c)
	var attrs:Dictionary=c.development.attributes.duplicate()
	var scores:=Page.SkillRadar.averages(attrs)
	assert(is_equal_approx(scores[0],88.2) and is_equal_approx(scores[1],242.0/3.0) and scores[2]==70.5)
	attrs.erase("aim")
	assert(Page.SkillRadar.averages(attrs)==[null,scores[1],scores[2]])
	assert(Page.SkillRadar.averages({})==[null,null,null])
	_practice(c)
	var face:=R.ranked(c)
	var pro:=R.official(c)
	assert(face.size()==20 and pro.size()==3)
	var last:=R.select(c,face,R.FACEIT,-20,Vector2i.ZERO)
	assert(last.values==["1,20","1,20","85,1","54%","65%"] and last.delta==153)
	assert(R.select(c,face,R.FACEIT,7,Vector2i.ZERO).count==7)
	var h:=R.select(c,pro,R.HLTV,7,Vector2i.ZERO)
	assert(h.count==1 and h.rows[0].score=="16:11" and h.values==["1,35","1,50","80,0","50%","100%"])
	assert(R.select(c,pro,R.HLTV,-1,Vector2i(c.day-16,c.day-8)).count==2)
	assert(R.select(c,face,R.FACEIT,-1,Vector2i(1,2)).values==["—","—","—","—","—"])
	assert(not R.select(c,face,R.FACEIT,30,Vector2i.ZERO).note.is_empty())
	assert(Profile.read(c).growth[0][1]=="82,4")
	assert(c==copy)
	var legacy:=c.duplicate(true)
	legacy.match_archive[0].erase("headshots")
	assert(R.select(legacy,R.ranked(legacy),R.FACEIT,-20,Vector2i.ZERO).values[3]=="—")
	legacy.stats_totals={"matches":1246,"rating_sum":1246,"headshots":20,"kills":100,"damage":3600,"deaths":50,"wins":623,"rounds":40}
	var all:=R.select(legacy,R.ranked(legacy),R.FACEIT,0,Vector2i.ZERO)
	assert(all.values==["1,00","2,00","90,0","20%","50%"] and all.count==1246 and all.rows.size()==20)
	var recent:Dictionary=legacy.match_archive[-1].duplicate()
	recent.profile_match_id="101"
	legacy.match_archive[-1].erase("headshots")
	legacy.match_archive[-1].profile_match_id="101"
	legacy.faceit_history=[recent]
	assert(R.ranked(legacy).front().headshots==recent.headshots)
	assert(R.ranked(legacy).size()==20)
	assert(R.ranked({"faceit_history":[recent]}).front().elo==null)
	assert(c==copy)
	assert(not Profile.read({"faceit_accounts":{"own":{},"active":""}}).has_account)
	assert(R.select(c,pro,R.HLTV,0,Vector2i.ZERO).count==3)
	assert(R.select(c,face,R.FACEIT,365,Vector2i.ZERO).count==20)
	print("PASS: независимые архивы, периоды, сводки, пустые данные")
	if "--ui" in OS.get_cmdline_user_args(): await _integration(c)
	quit()

func _settle() -> void:
	for i in 6: await process_frame

func _capture(key:String) -> void:
	await _settle()
	if DisplayServer.get_name()=="headless" or not "--capture" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var path:="user://"+key+".png"
	var error:=image.save_png(path)
	assert(error==OK)
	print("CAPTURE ",ProjectSettings.globalize_path(path)," ",image.get_size())

func _integration(sample_data:Dictionary) -> void:
	var path:="user://my_career_%d.json"%Time.get_ticks_usec()
	root.get_node("SaveManager").set("save_path",path)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"player_name":"mirsh1b","elo":1550,"day":12,"preferred_role":"RIFLER","role_choice_confirmed":true}))
	file.close()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1920,1080)
	var game:Control=load("res://scenes/main.tscn").instantiate()
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	while not game.startup_complete:
		if game.startup_finished:
			push_error("Не удалось открыть тестовую карьеру")
			quit(1)
			return
		await process_frame
	game.call("_set_ui_preferences","ru",1.0,false,false)
	await _settle()
	var browser=game.browser_shell
	var tile:=game.page_container.find_child("StartSite_my-career",true,false) as Button
	assert(tile!=null)
	var builds: Array[int]=[]
	var watch:=func(node: Node):
		if node is Button and node.name=="Tab0" and node.find_parent("MyCareer")!=null:
			builds.append(node.get_instance_id())
	node_added.connect(watch)
	tile.pressed.emit()
	await _settle()
	node_added.disconnect(watch)
	assert(builds.size()==1,"The initial overview must be built once after scrollbar layout")
	print("PASS: one initial career overview build")
	var site:=game.page_container.find_child("MyCareer",true,false) as Page
	assert(site!=null and site.summary.rows.is_empty())
	await _capture("empty")
	for index in [R.SCRIMS,R.DM,R.AIM]:
		site._source(index)
		assert(site.summary.count==0 and site.find_child("Match0",true,false)==null)
	site._source(R.FACEIT)
	browser.open_site("home")
	await _settle()
	# Only this isolated in-memory test receives the approved mock-up's snapshot.
	for key in sample_data:
		if sample_data[key] is Dictionary:
			if not game.career.has(key): game.career[key]={}
			game.career[key].merge(sample_data[key],true)
		else: game.career[key]=sample_data[key]
	browser.open_site("my-career")
	await _settle()
	site=game.page_container.find_child("MyCareer",true,false) as Page
	assert(site!=null and game.active_page=="MY_CAREER")
	print("SITE ",site.get_global_rect()," viewport ",site.get_viewport_rect())
	await _capture("career")
	for d in site.data.roles+site.data.maps+site.data.penalties+site.data.growth.slice(6):
		assert(site.focus_items.has(d[0]))
	site.focus_items["Штраф T1"].grab_focus()
	await _capture("tier_tip")
	assert(is_instance_valid(site.tip) and site.tip.get_global_rect().end.y<=site.get_viewport_rect().end.y)
	site.focus_items["Штраф T1"].release_focus()
	game.career.development.pro_game_xp=0
	site._refresh()
	assert(site.data.pro_level==0)
	await _capture("rookie")
	game.career.development.pro_game_xp=sample_data.development.pro_game_xp
	site._refresh()
	assert(site.data.pro_level>0)
	site._search()
	var search:=site.popup.find_child("Query",true,false) as LineEdit
	assert(site.popup.find_child("Found",true,false)!=null)
	search.text_changed.emit("несуществующий_параметр")
	assert(site.popup.find_child("Found",true,false)==null)
	search.text_changed.emit("")
	assert(site.popup.find_child("Found",true,false)!=null)
	search.text_changed.emit("штраф T2")
	site.popup.find_child("Found",true,false).pressed.emit()
	await _settle()
	assert(site.tab==0 and site.focus_items["Штраф T2"].has_focus())
	site.focus_items["Штраф T2"].release_focus()
	site._search()
	search=site.popup.find_child("Query",true,false) as LineEdit
	search.text_changed.emit("про-уровень")
	site.popup.find_child("Found",true,false).pressed.emit()
	await _settle()
	assert(site.tab==1 and site.focus_items["Уровень про-игры"].has_focus())
	site._switch(0)
	await _settle()
	var radar:=site.find_child("SkillRadar",true,false) as Page.SkillRadar
	assert(radar!=null and radar.rows[0].size()==5 and radar.rows[1].size()==3 and radar.rows[2].size()==2)
	for skill in site.data.skills: assert(site.focus_items.has(skill[0]))
	assert(radar.axes.size()==10 and radar.values.size()==10)
	var order:=[0,1,2,3,4,5,6,9,7,8]
	for i in order.size():
		# The same score must have the same radius in every direction.
		assert(is_equal_approx(radar.axes[i].length(),radar.axes[0].length()))
		var skill:Array=site.data.skills[order[i]]
		var point:=radar.find_child("Vertex%d"%i,true,false) as Button
		assert(point!=null and point.accessibility_name.begins_with(skill[0]+" · "+skill[1]))
		var center:=Vector2(radar.size.x/2,radar.CENTER_Y)
		var ratio:=float(skill[1])/100.0
		assert(is_equal_approx(radar.values[i],ratio))
		# K.place rounds hit areas to whole logical pixels.
		assert(point.get_rect().get_center()==(center+radar.axes[i]*ratio).round())
		point.mouse_entered.emit()
		assert(radar.active_skill==i and radar.skill_rows[i].modulate.a==1.0)
		assert(site.tip.get_child(0).text==skill[0])
		point.mouse_exited.emit()
		assert(radar.active_skill==-1)
	var vertex:=radar.find_child("Vertex8",true,false) as Button
	vertex.mouse_entered.emit()
	assert(radar.highlighted==2 and is_instance_valid(site.tip))
	assert(site.tip.get_global_rect().end.y<=radar.get_global_rect().position.y)
	await _capture("radar_tip")
	vertex.pressed.emit()
	vertex.mouse_exited.emit()
	assert(radar.pinned==2 and radar.highlighted==2)
	await _capture("skills_pinned")
	radar.find_child("Axis2",true,false).pressed.emit()
	assert(radar.pinned==-1 and radar.highlighted==-1)
	radar.find_child("Axis0",true,false).grab_focus()
	await _settle()
	assert(radar.highlighted==0 and site.tip.get_child(-1).get_visible_line_count()==site.tip.get_child(-1).get_line_count())
	radar.find_child("Axis0",true,false).release_focus()
	assert(radar.highlighted==-1)
	site.focus_items["Контроль спрея"].mouse_entered.emit()
	assert(radar.active_skill==2)
	await _capture("tip")
	assert(site.tip.size.y>110)
	assert(site.tip.get_child(-1).get_visible_line_count()==site.tip.get_child(-1).get_line_count())
	site.hide_tip()
	site._switch(4)
	site.find_child("Next",true,false).pressed.emit()
	assert(site.page_index==1)
	site.find_child("Match12",true,false).pressed.emit()
	await _capture("match")
	site.popup.find_child("Metric",true,false).mouse_entered.emit()
	assert(is_instance_valid(site.tip))
	site.close_popup()
	site._switch(0)
	site.find_child("Period",true,false).pressed.emit()
	await _capture("period")
	site.popup.find_child("Days7",true,false).pressed.emit()
	assert(site.summary.count==7)
	site.find_child("HLTV",true,false).pressed.emit()
	assert(site.mode==R.HLTV and site.summary.count==3)
	await _capture("hltv")
	site._switch(4)
	await _capture("hltv_matches")
	site._switch(0)
	site._periods()
	site.popup.find_child("From",true,false).text="31.02.2027"
	site.popup.find_child("Apply",true,false).pressed.emit()
	assert(is_instance_valid(site.popup))
	site.popup.find_child("From",true,false).text=R.Calendar.date_text(int(game.career.day)-8)
	site.popup.find_child("Apply",true,false).pressed.emit()
	assert(site.summary.count==2)
	for key in ["Scrims","DM","AIM"]:
		site.find_child(key,true,false).pressed.emit()
		assert(site.summary.count==6)
		await _capture(key)
		site.find_child("Match0",true,false).pressed.emit()
		await _capture(key+"_card")
		site.close_popup()
		site._switch(3)
		await _capture(key+"_maps")
		site._switch(4)
		await _capture(key+"_history")
		site._apply(7,Vector2i.ZERO)
		assert(site.summary.count==3)
		site._switch(0)
	site._source(R.FACEIT)
	assert(site.summary.count==7)
	for i in range(1,7):
		site._switch(i)
		await _capture("section%d"%i)
	site._switch(5)
	site.find_child("More",true,false).pressed.emit()
	assert(site.tab==4 and site.mode==R.SCRIMS and site.summary.count==3)
	site._source(R.FACEIT)
	site._search()
	var input:=site.popup.find_child("Query",true,false) as LineEdit
	input.text="Клатчи"
	input.text_changed.emit("Клатчи")
	await _capture("search")
	site.popup.find_child("Found",true,false).pressed.emit()
	await _settle()
	assert(site.tab==1)
	site._switch(4)
	site.find_child("Match0",true,false).pressed.emit()
	assert(is_instance_valid(site.popup))
	site.close_popup()
	site._switch(0)
	site._apply(0,Vector2i.ZERO)
	assert(not site.summary.note.is_empty())
	site._apply(-20,Vector2i.ZERO)
	for dimensions in [Vector2i(1280,720),Vector2i(2560,1440),Vector2i(1280,960)]:
		root.size=dimensions
		await _capture("size%d_%d"%[dimensions.x,dimensions.y])
		print("CAREER size=",dimensions," page=",site.page.size," available=",game.page_scroll.size)
		assert(site.page.size.x<=game.page_scroll.size.x+1)
		assert(site.page.size.y<=game.page_scroll.size.y+1)
		assert(site.find_child("ProfileHeader",true,false).size.y==250)
		var chart:=site.find_child("SkillRadar",true,false) as Page.SkillRadar
		for caption in chart.captions:
			for i in chart.axes.size():
				var vertex_button:=chart.find_child("Vertex%d"%i,true,false) as Button
				assert(not caption.get_rect().intersects(vertex_button.get_rect()))
			var title:=caption.get_child(1) as Label
			assert(title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x<=title.size.x)
		assert(chart.rows[0][4].get_global_rect().end.x+10<chart.find_child("Axis0",true,false).get_global_rect().position.x)
		assert(chart.find_child("Axis2",true,false).get_global_rect().end.x+10<chart.rows[2][1].get_global_rect().position.x)
	site._source(R.AIM)
	site._apply(-1,Vector2i(game.career.day-8,game.career.day))
	await _capture("AIM_range")
	assert(site.summary.count==3)
	site._source(R.DM)
	assert(site.summary.count==3 and site.view.period[R.DM]==7)
	site._source(R.FACEIT)
	game.career.player_name="Тест_очень_длинное_имя_игрока"
	site._render()
	await _capture("long")
	browser.open_site("home")
	await _settle()
	assert(game.active_page=="OVERVIEW")
	print("PASS: сайт, все пять режимов, поиск, история, изменение размера")
