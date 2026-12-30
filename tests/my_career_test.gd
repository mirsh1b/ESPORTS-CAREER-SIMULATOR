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
		"development":{"attributes":{},"maps":{},"potential":99,"peak_ovr":82.4,"consistency":82,"training_sessions":314,"birth_day":-5832},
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
	return c

func _run() -> void:
	var c:=sample()
	var copy:Dictionary=c.duplicate(true)
	var face:=R.ranked(c)
	var pro:=R.official(c)
	assert(face.size()==20 and pro.size()==3)
	var last:=R.select(c,face,false,-20,Vector2i.ZERO)
	assert(last.values==["1,20","1,20","85,1","54%","65%"] and last.delta==153)
	assert(R.select(c,face,false,7,Vector2i.ZERO).count==7)
	var h:=R.select(c,pro,true,7,Vector2i.ZERO)
	assert(h.count==1 and h.rows[0].score=="16:11" and h.values==["1,35","1,50","80,0","50%","100%"])
	assert(R.select(c,pro,true,-1,Vector2i(c.day-16,c.day-8)).count==2)
	assert(R.select(c,face,false,-1,Vector2i(1,2)).values==["—","—","—","—","—"])
	assert(not R.select(c,face,false,30,Vector2i.ZERO).note.is_empty())
	assert(Profile.read(c).growth[0][1]=="82,4")
	assert(c==copy)
	var legacy:=c.duplicate(true)
	legacy.match_archive[0].erase("headshots")
	assert(R.select(legacy,R.ranked(legacy),false,-20,Vector2i.ZERO).values[3]=="—")
	legacy.stats_totals={"matches":1246,"rating_sum":1246,"headshots":20,"kills":100,"damage":3600,"deaths":50,"wins":623,"rounds":40}
	var all:=R.select(legacy,R.ranked(legacy),false,0,Vector2i.ZERO)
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
	assert(R.select(c,pro,true,0,Vector2i.ZERO).count==3)
	assert(R.select(c,face,false,365,Vector2i.ZERO).count==20)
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
	tile.pressed.emit()
	await _settle()
	var site:=game.page_container.find_child("MyCareer",true,false) as Page
	assert(site!=null and site.summary.rows.is_empty())
	await _capture("empty")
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
	site.focus_items["Контроль спрея"].mouse_entered.emit()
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
	assert(site.pro and site.summary.count==3)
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
	site._source(false)
	assert(site.summary.count==7)
	for i in range(1,7):
		site._switch(i)
		await _capture("section%d"%i)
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
		assert(site.page.size.x<=game.page_scroll.size.x+1)
		assert(site.page.size.y<=game.page_scroll.size.y+1)
		assert(site.find_child("ProfileHeader",true,false).size.y==250)
	game.career.player_name="Тест_очень_длинное_имя_игрока"
	site._render()
	await _capture("long")
	browser.open_site("home")
	await _settle()
	assert(game.active_page=="OVERVIEW")
	print("PASS: сайт, выборка FACEIT и HLTV, поиск, история, изменение размера")
