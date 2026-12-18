extends Control
## Native layout reference only. No career, networking, random generation or saves.
const Directory = preload("res://scripts/hltv_teams/directory.gd")
const Art = preload("res://scripts/visual_assets.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")
const Catalog = preload("res://scripts/game_data.gd")
const SAMPLE := [
	["chopper","Капитан",996,3115,0.98],["donk","Энтри-фраггер",30,3985,1.38],
	["sh1ro","Снайпер",17,3742,1.24],["tN1R","Рифлер",13,3420,1.09],["zweih","Саппорт",14,3318,1.03]
]

func _ready() -> void:
	add_child(preload("res://scripts/ui_text_readability.gd").new())
	var args:=OS.get_cmdline_user_args()
	if "--ui-review-quit" in args: Soundtrack.shutdown()
	await get_tree().process_frame
	await get_tree().process_frame
	get_window().mode=Window.MODE_WINDOWED
	get_window().borderless=true
	get_window().size=Vector2i(1280,720) if "--small" in args else (Vector2i(2560,1440) if "--big" in args else Vector2i(1920,1080))
	await get_tree().process_frame
	var ranking:bool="--ranking" in args
	var width:=get_viewport_rect().size.x
	K.block(self,0,0,width,125,K.DARK)
	K.txt(self,"HLTV     /     Нативный макет Godot     ·     Демоданные     ·     Область игрового браузера",54,0,width-108,125,24,K.MUTED,true)
	var page:=Directory.new()
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_top=125
	var teams:=[]
	var division:Dictionary=Catalog.SCENE_ROSTERS[2]
	var tags:=["NVP","AUR","VRS001","VRX","VRS005","VRS006","VRS007","VRS008","VRS009","VRS012","VRS011","VRS010","VRS013","VRS014","VRS015","VRS016"]
	for club in division.teams:
		var j:=tags.find(club.tag)
		var team:={"tag":club.tag,"name":club.name,"tier":"T1","own":false,"rating":club.rating,"rank":j+1,"logo":Art.logo(club.tag),"lineup":[],"points":[816,732,660,552,516,372,288,216,180,144,108,72,72,36,36,0][j],"titles":maxi(0,5-j),"wins":38-j,"series":51-j}
		if club.tag=="NVP":
			for entry in SAMPLE:
				var id:="npc_%04d"%entry[2]
				team.lineup.append({"id":id,"name":entry[0],"roles":{"heading":entry[1],"assignment":"","hint":entry[1]},"photo":load("res://assets/facepack/"+id+".webp"),"elo":entry[3],"rating":entry[4]})
		else:
			for n in club.players: team.lineup.append({"id":n,"name":n,"elo":3516-j*24})
		teams.append(team)
	var model:={"elo":2248,"tiers":{"T1":2100},"teams":teams,"prepare":func(_t,_d):pass,"meetings":_results,"hint":func(_b,_p):pass,"motion":false}
	if "--news" in args:
		var cups:=[]
		for j in 3:
			var start:=91-j*4
			var winner:=str(tags[j])
			var match_data:={"day":start+3,"a":winner,"b":tags[j+1],"a_maps":2,"b_maps":1,"winner":winner,"final":true,"maps":[{"map":"Ancient","a":13,"b":9},{"map":"Nuke","a":9,"b":13},{"map":"Mirage","a":13,"b":10}]}
			cups.append({"name":["Premier Cup","Masters Cup","Challenger Cup"][j],"start":start,"tier":"T%d"%(j+1),"edition":7,"teams":[winner,tags[j+1]],"matches":[match_data],"finished":true,"champion":winner,"prize":[120000,30000,6000][j]})
		model["career"]={"day":94,"tournaments":{"archive":cups}}
		model["source"]={}
		model["official_maps"]=[]
		for j in 7:
			model.official_maps.append({"day":93-j*2,"time":1100,"id":j+1,"event":"OFFICIAL","a":tags[j],"b":tags[j+1],"score_a":13,"score_b":9-j,"map":["Ancient","Mirage","Nuke"][j%3]})
	page.setup(model,"NEWS" if "--news" in args else "T1",ranking,{"selected":"NVP","compact":not "--cards" in args})
	var shield:=Control.new()
	add_child(shield)
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Let the directory finish its incremental list layout before capture.
	for i in 12: await get_tree().process_frame
	add_child(preload("res://mockups/review_capture.gd").new())

func _results(_tag:String)->Array:
	var out:=[]
	for row in [["AUR","ANCIENT",["13:9","9:13","13:10"]],["VRS005","MIRAGE",["13:8"]],["VRS007","NUKE",["13:10"]]]:
		var games:=[]
		for score in row[2]:
			games.append({"won":score!="9:13","id":games.size()+1,"map":row[1],"score":score})
		out.append({"a":"NVP","b":row[0],"opponent":row[0],"map":row[1],"won":true,"day":94-out.size(),"time":"—","tier":"T1","event":"Premier Cup","score":"2:1" if games.size()==3 else "1:0","id":out.size()+1,"games":games})
	return out
