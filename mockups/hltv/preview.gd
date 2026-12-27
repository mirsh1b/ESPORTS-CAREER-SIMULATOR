extends "res://scripts/main.gd"
# Isolated layout preview. No startup, simulation, input, saves or navigation.
func _ready() -> void:
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	add_child(preload("res://scripts/ui_text_readability.gd").new())
	var args:=OS.get_cmdline_user_args()
	if "--ui-review-quit" in args: Soundtrack.shutdown()
	get_window().mode=Window.MODE_WINDOWED
	get_window().borderless=true
	get_window().size=Vector2i(1280,720) if "--small" in args else (Vector2i(2560,1440) if "--big" in args else Vector2i(1920,1080))
	active_page="TOURNAMENTS"
	theme=CyberDesign.page_theme(active_page)
	var bg:=ColorRect.new()
	bg.color=CyberDesign.page_background(active_page)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pad:=MarginContainer.new()
	add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]: pad.add_theme_constant_override("margin_"+edge,28)
	var outer:=VBoxContainer.new()
	pad.add_child(outer)
	outer.add_child(_label("МАКЕТ GODOT     /     Демоданные   ·   Навигация и сохранение отключены",14,MUTED,true))
	page_scroll=ScrollContainer.new()
	page_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	outer.add_child(page_scroll)
	page_container=VBoxContainer.new()
	page_container.add_theme_constant_override("separation",12)
	page_container.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	page_scroll.add_child(page_container)
	career={"day":33,"pro_career":{"contract":{}}}
	var sample:={"player_titles":2,"player_prize":850,"next_start":38,"last_day":32,"events":[],"archive":[]}
	var cup:={"start":33,"day":40,"round":1,"final_bo":3,"teams":[{"name":"Orion"},{"name":"Lime"},{"name":"Nord"},{"name":"East"}],"finalists":[0,3],"results":[{"score":"13:9","map":"Mirage"},{"score":"7:13","map":"Nuke"}]}
	if "--bracket" in args or "--schedule" in args:
		if "--schedule" in args: set_meta("TournamentWorkspace",1)
		else: set_meta("hltv_tours_mode",4)
		set_meta("hltv_tours_entry","T1:7:30")
		set_meta("hltv_tours_match","preview/final/1")
		var event:={"id":"preview","tier":"T1","name":"Premier Cup","start":30,"edition":7,"prize":120000,"teams":["NVP","AUR","VRS001","VRS005","VRS006","VRX","VRS008","VRS007"],"matches":[],"table":{},"finished":false,"days":[30,31,33],"end":33,"format":"PLAYOFF_8"}
		sample.events.append(event)
		for tag in event.teams:
			event.table[tag]={"wins":0,"losses":0,"round_diff":0}
		for row in [["QF",0,30,"NVP","VRS007",10],["QF",1,30,"VRS005","VRS006",8],["QF",2,30,"AUR","VRS008",7],["QF",3,30,"VRS001","VRX",9],["SF",0,31,"NVP","VRS005",8],["SF",1,31,"AUR","VRS001",11],["FINAL",0,33,"NVP","AUR",10]]:
			var final:bool=row[0]=="FINAL"
			var maps:=[{"map":"Mirage","a":13,"b":row[5]}]
			if final: maps=[{"map":"Mirage","a":13,"b":9},{"map":"Nuke","a":9,"b":13},{"map":"Ancient","a":13,"b":10}]
			event.matches.append({"id":"preview/%s/%d"%[str(row[0]).to_lower(),row[1]+1],"stage":row[0],"slot":row[1],"day":row[2],"a":row[3],"b":row[4],"winner":row[3],"a_maps":2 if final else 1,"b_maps":1 if final else 0,"maps":maps})
	var nav:=preload("res://scripts/hltv_teams/navigation.gd").new()
	outer.add_child(nav)
	outer.move_child(nav,1)
	nav.setup(active_page,func(_key):pass)
	Views.TournamentUI.hub(self,sample,{"event":cup})
	outer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shield:=Control.new()
	add_child(shield)
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter=Control.MOUSE_FILTER_STOP

func _button(title: String,_callback: Callable,primary: bool) -> Button:
	var b:=super._button(title,func(): pass,primary)
	b.focus_mode=Control.FOCUS_NONE
	return b
