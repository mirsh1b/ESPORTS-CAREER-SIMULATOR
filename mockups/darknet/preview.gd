extends VBoxContainer
class Preview extends "res://scripts/darknet_ui.gd":
	func _job_rows(_s: Dictionary) -> Array:
		var jobs: Array=[]
		for i in 4:
			var start:=850+i*300
			jobs.append({"kind":"BOOST","id":"demo%d"%i,"client":"npc_000%d"%i,"start":start,"target":start+150,"price":Service.price(start,start+150),"created":32,"search_deadline":40+i})
		return jobs

	func _service_action(_kind: String,_token: String="",_nickname: Variant=null,_expected: Dictionary={}) -> void: pass
	func _trade(_kind: String,_uid: String,_price: int,_confirmed: bool=false) -> void: pass
	func _save(_kind: String,_id: String,_amount: int,_remove: bool=false) -> void: pass
	func _customer_action(_kind: String,_uid: String="",_target: int=0,_budget: int=100,_manual: bool=true,_expected: Dictionary={}) -> void: pass
	func _send_contract_message(_token: String,_input: LineEdit) -> void: pass

var career := {"day":33,"elo":925,"matches":25,"player_name":"Demo","pro_career":{"balance":0},"faceit_players":[]}
var ui_language := "ru"
var match_busy := false
var activity_busy := false
var planner_running := false
var room_open := false
var animate_pages := false
var party_ids := []
var page_scroll := ScrollContainer.new()

func _make_style(fill:Color,edge:Color,radius:int) -> StyleBoxFlat:
	return Preview.SharedUI.surface(fill,edge,radius)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Preview.BG)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--ui-review-quit" in args: get_node("/root/Soundtrack").shutdown()
	if not "--small" in args: get_window().size=Vector2i(1920,1080)
	var label := Label.new()
	label.text="   ПРОТОТИП GODOT     /     Демоданные · операции и сохранение отключены"
	add_child(label)
	page_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_child(page_scroll)
	var margin:=MarginContainer.new()
	margin.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for side in ["top","left","right"]: margin.add_theme_constant_override("margin_"+side,14)
	page_scroll.add_child(margin)
	var site:=Preview.new()
	margin.add_child(site)
	var section:="boost"
	for id in Preview.Data.SECTIONS:
		if "--"+id in args: section=id
	set_meta("darknet_view",{"section":section,"boost_mode":"customer" if "--customer" in args else ("duo" if "--duo" in args else "work")})
	var accounts:=Preview.Accounts.state(career)
	accounts.signed_in=not "--blocked" in args
	if "--registered" in args or "--edit" in args: career.darknet_service={"player_profile":{"registered":true,"claimed_elo":1825,"nickname":"Полночь"}}
	if "--boosters" in args:
		career.darknet_service={"player_profile":{"registered":true,"claimed_elo":1825,"nickname":"Полночь"},"reputation":{}}
		for i in 5:
			var id:="npc_%04d"%i
			career.faceit_players.append({"id":id,"elo":1500+i*200,"matches":65})
			career.darknet_service.reputation[id]={"done":3+i,"failed":1}
	await get_tree().process_frame
	site.editing_profile="--edit" in args
	site.setup(self)
