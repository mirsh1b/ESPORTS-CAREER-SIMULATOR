extends "res://scripts/main.gd"
# Isolated layout preview. No startup, simulation, input, saves or navigation.
func _ready() -> void:
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	var args:=OS.get_cmdline_user_args()
	if "--ui-review-quit" in args: Soundtrack.shutdown()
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
	if "--bracket" in args:
		set_meta("TournamentWorkspace",1)
		sample.events.append({"tier":"T1","name":"Premier Cup","start":33,"edition":1,"prize":120000,"teams":["NAVI","G2","FURIA"],"matches":[],"table":{},"finished":false})
		for tag in sample.events[0].teams:
			sample.events[0].table[tag]={"wins":0,"losses":0,"round_diff":0}
	HLTVScene.masthead(self,page_container,active_page)
	TournamentUI.hub(self,sample,{"event":cup})
	outer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var shield:=Control.new()
	add_child(shield)
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter=Control.MOUSE_FILTER_STOP

func _button(title: String,_callback: Callable,primary: bool) -> Button:
	var b:=super._button(title,func(): pass,primary)
	b.focus_mode=Control.FOCUS_NONE
	return b
