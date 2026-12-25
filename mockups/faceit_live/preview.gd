extends Control
const View = preload("res://scripts/faceit_live_view.gd")
func player(n: String,e: int,l: int,role: String,age: int,kda: String,adr: int,rating: float,idx: int) -> Dictionary:
	return {"id":n,"name":n,"elo":e,"level":l,"role":role,"age":age,"kda":kda,"adr":adr,"rating":rating,"avatar":"res://assets/facepack/npc_%04d.webp"%idx}
func _ready() -> void:
	var bg := ColorRect.new(); bg.color=View.BG; add_child(bg); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new(); add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := Label.new(); bar.text="  ESPORTS CAREER SIMULATOR   /   НАТИВНЫЙ МАКЕТ GODOT · ДЕМО-ДАННЫЕ"; bar.add_theme_font_size_override("font_size",14); bar.add_theme_color_override("font_color",View.MUTED); root.add_child(bar)
	var view := View.new(); view.demo=true; view.size_flags_vertical=Control.SIZE_EXPAND_FILL; root.add_child(view)
	var a := [player("XANTARES",3870,18,"RIFLER",31,"22/14/5",103,1.34,1),player("ultimate",3721,18,"AWP",23,"17/16/6",85,1.08,2),player("NertZ",3373,16,"SUPPORT",27,"15/17/5",67,0.96,3),player("siuhy",3705,17,"IGL",24,"11/15/8",61,1.04,4),player("HollowRelay",3182,15,"ENTRY",40,"8/20/2",30,0.43,5)]
	var b := [player("Spinx",3790,18,"RIFLER",26,"18/11/7",91,1.39,6),player("torzsi",3745,18,"AWP",24,"21/12/10",110,1.52,7),player("NBK-",3381,16,"SUPPORT",32,"16/15/4",64,1.11,8),player("kisserek",2957,14,"ENTRY",23,"12/17/2",49,0.71,9),player("headtr1ck",3017,15,"IGL",22,"11/15/7",63,0.94,10)]
	var rounds: Array=[]; var sa:=0; var sb:=0
	for i in range(21):
		var winner:=0 if i in [3,5,6,7,9,13,16,19] else 1
		sa+=int(winner==0); sb+=int(winner==1); rounds.append({"number":i+1,"winner":winner,"our_score":sa,"enemy_score":sb})
	var g: Dictionary={"id":"a","map":"ANCIENT","a":"XANTARES","b":"Spinx","sa":8,"sb":13,"elo":3517,"ea":3544,"eb":3490,"rounds":rounds,"players_a":a,"players_b":b,"pro":true,"favorite":true,"chat":["Раунд 21 · torzsi: gg","Раунд 20 · siuhy: nice try"]}
	var games: Array=[g]
	for e in [["b","MIRAGE","yuurih","m0NESY",7,9,3308],["c","INFERNO","w0nderful","Magisk",7,4,3211],["d","NUKE","makazze","krazy",18,18,3043],["e","ANUBIS","northside","byte77",13,11,1200]]:
		var copy:=g.duplicate(true); copy.merge({"id":e[0],"map":e[1],"a":e[2],"b":e[3],"sa":e[4],"sb":e[5],"elo":e[6],"ea":e[6],"eb":e[6],"rounds":[],"players_a":[],"players_b":[],"chat":[],"pro":false,"favorite":false,"friends":e[0]=="e","finished":e[0]=="e"},true); games.append(copy)
	view.set_data(games,"a")
	view.profile_requested.connect(func(id: String): bar.text="  ДЕМО · Открытие профиля: "+id+" · игровое состояние не изменено")
	view.favorite_requested.connect(func(id: String): bar.text="  ДЕМО · Избранное: "+id+" · игровое состояние не изменено")
