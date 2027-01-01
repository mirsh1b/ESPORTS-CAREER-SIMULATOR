extends SceneTree
const Clock = preload("res://scripts/career_calendar.gd")
const Data = preload("res://scripts/game_data.gd")
const Choice = preload("res://scripts/role_choice.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://qa_market_transfers_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var fresh := Data.fresh_career()
	Choice.choose(fresh,"RIFLER")
	fresh["player_name"] = "TransferQA"
	fresh["day"] = 7
	Clock.state(fresh)["minute"] = 600
	assert(saves.call("save_career",fresh))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.mode = Window.MODE_WINDOWED
	var narrow: bool="--narrow" in OS.get_cmdline_user_args()
	if narrow:
		# A physically small window still uses the stock 2133px canvas when
		# project stretching is enabled. Exercise the real narrow *layout*.
		root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
		root.content_scale_size=Vector2i(1024,720)
	root.size = Vector2i(1024,720) if narrow else Vector2i(1920,1080)
	root.add_child(game)
	await process_frame
	var boot_deadline := Time.get_ticks_msec()+120000
	while not bool(game.get("startup_complete")):
		if bool(game.get("startup_finished")) or Time.get_ticks_msec()>=boot_deadline:
			push_error("Career startup failed: "+str(game.get("startup_stage")))
			quit(1)
			return
		await process_frame
	assert(game.get("startup_complete"))
	game.call("_set_ui_preferences","ru",1.0,false,false)
	var c: Dictionary = game.get("career")

	game.set("clock_running",false)
	# Synthetic transfer history only; exercises the genuine market page and buttons.
	var market:=preload("res://scripts/club_market.gd")
	var roster: Array=c.get("faceit_players",[])
	if roster.size()<80:
		_failed("Missing test population")
		return
	var world: Dictionary=market.state(c)
	var clubs: Array=world["clubs"].keys()
	clubs.sort()
	var data: Array=[]
	for i in range(80):
		data.append({"id":roster[i]["id"],"kind":(["SIGN","TRANSFER","TRANSFER","TRANSFER"][i%4]),"from":clubs[i%clubs.size()],"to":clubs[(i+1)%clubs.size()],"fee":i*100,"day":7})
	data[79]["agreement"]={"reason":"ROTATION","role":"ENTRY","duration":56,"previous_daily":110,"daily":140,"initial_bid":6500,"counter":true}
	world["news"]=data
	var ledger:=JSON.stringify(world["news"])
	var t:=Time.get_ticks_usec()
	game.call("_show_page","MARKET")
	var finance:=(Time.get_ticks_usec()-t)/1000.0
	for i in range(5): await process_frame
	t=Time.get_ticks_usec()
	game.call("_select_page_section","NEWS")
	var transfers:=(Time.get_ticks_usec()-t)/1000.0
	var first_draw:=-1.0
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		first_draw=(Time.get_ticks_usec()-t)/1000.0
	for i in range(5): await process_frame
	var list:=game.find_child("MarketNewsList",true,false)
	if list==null:
		_failed("Transfer route unavailable")
		return
	var layout_width:=preload("res://scripts/cyber_design.gd").width(game)
	if narrow and layout_width>=1170:
		_failed("Narrow layout fixture received %.0f logical px"%layout_width)
		return
	var rows: VBoxContainer=list.get("body")
	var buttons:=list.find_children("*","Button",true,false).size()
	if rows.get_child_count()!=80 or (narrow and buttons<160) or (not narrow and buttons>16):
		_failed("Invalid mounted count %d (slots %d)"%[buttons,rows.get_child_count()])
		return
	var next:=list.get("next") as Button
	var previous:=list.get("previous") as Button
	var picks: Array[Button]=[]
	var seen: Array[int]=[]
	var pages:=int(list.get("page_count"))
	if pages<2 or (not narrow and pages!=16):
		_failed("Unexpected page count: %d"%pages)
		return
	var pressed_last:=false
	for page in range(pages):
		picks=_picks(rows)
		if picks.is_empty() or (not narrow and picks.size()!=5):
			_failed("Incorrect visible tile count on page %d: %d"%[page+1,picks.size()])
			return
		for pick in picks:
			seen.append(int(pick.text.trim_suffix("›").replace("$","").replace(" ","")))
		if page<pages-1:
			next.pressed.emit()
			for i in range(3): await process_frame
		else:
			picks[-1].pressed.emit()
			pressed_last=true
			for i in range(3): await process_frame
	if seen.size()!=80:
		_failed("Not all transfers reachable")
		return
	for i in range(80):
		if seen[i]!=i*100:
			_failed("Transfer order changed at %d"%i)
			return
	if not _has_exact_text(game,"Мало игровой практики") or not _has_exact_text(game,"Первое предложение $6 500"):
		_failed("Negotiation details missing")
		return
	if not pressed_last or not _has_exact_text(game,"$7 900"):
		_failed("Last transfer details missing")
		return
	previous.pressed.emit()
	for i in range(3): await process_frame
	if int(list.get("page"))!=pages-2 or not _has_exact_text(game,"$7 900"):
		_failed("Previous-page navigation did not keep the selected transfer")
		return
	var content:=game.find_child("CyberMarketNews",true,false)
	var query:=content.find_children("*","LineEdit",true,false)[0] as LineEdit
	var kinds:=content.find_children("*","OptionButton",true,false)[0] as OptionButton
	query.grab_focus()
	query.text="notafile-search-no-such-nick"
	query.text_changed.emit(query.text)
	await create_timer(0.25).timeout
	for i in range(4): await process_frame
	if not _picks(rows).is_empty() or not query.has_focus():
		_failed("Empty search/focus is incorrect")
		return
	query.text=str(roster[79]["name"])
	query.text_changed.emit(query.text)
	await create_timer(0.25).timeout
	for i in range(4): await process_frame
	var matching:=_picks(rows)
	if matching.is_empty():
		_failed("Search did not find hidden-page record")
		return
	var hit:=false
	for pick in matching:
		if "$7 900" in pick.text: hit=true
	if not hit:
		_failed("Search did not find record 80")
		return
	query.text=""
	kinds.select(2)
	kinds.item_selected.emit(2)
	for i in range(4): await process_frame
	if rows.get_child_count()!=20:
		_failed("Kind filter did not retain all 20 signings")
		return
	game.call("_select_page_section","FINANCE")
	for i in range(5): await process_frame
	t=Time.get_ticks_usec()
	game.call("_select_page_section","NEWS")
	var cached:=(Time.get_ticks_usec()-t)/1000.0
	for i in range(4): await process_frame
	if not is_same(list,game.find_child("MarketNewsList",true,false)) or JSON.stringify(world["news"])!=ledger or kinds.selected!=2:
		_failed("Tab cache/filter or ledger parity broke")
		return
	var prior_instance:=list.get_instance_id()
	var filtered_count:=rows.get_child_count()
	game.call("_show_page","OVERVIEW")
	for i in range(4): await process_frame
	game.call("_show_page","MARKET")
	game.call("_select_page_section","NEWS")
	for i in range(4): await process_frame
	var reopened:=game.find_child("MarketNewsList",true,false)
	if reopened==null or reopened.get_instance_id()==prior_instance or reopened.get("body").get_child_count()!=80:
		_failed("Leaving and reopening market lost transfer records")
		return
	game.call("_select_page_section","ROSTER")
	for i in range(5): await process_frame
	for label:Label in game.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text=="Нет кандидатов в отчёте" and (label.size.x<100 or label.get_line_count()>2):
			_failed("Empty scouting report collapsed in a role row")
			return
	game.call("_select_page_section","AGENTS")
	for i in range(5): await process_frame
	var counter:=game.find_child("MarketAgentCounter",true,false) as Label
	if not counter or not counter.is_visible_in_tree() or counter.get_visible_line_count()!=1:
		_failed("Missing free-agent page count")
		return
	for arrow in ["MarketAgentPrevious","MarketAgentNext"]:
		var control:=game.find_child(arrow,true,false) as Button
		var text_width:=control.get_theme_font("font").get_string_size(control.text,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size")).x
		if control.size.x<text_width+control.get_theme_stylebox("normal").get_minimum_size().x:
			_failed("Truncated market navigation")
			return
	print("PASS: lazy market transfer cards"," cold_finance_ms=",finance," cold_80_transfers_ms=",transfers," first_draw_ms=",first_draw," cached_transfers_ms=",cached," mounted_buttons=",buttons," pages=",pages," filtered_rows=",filtered_count)
	quit()

func _picks(rows: VBoxContainer) -> Array[Button]:
	var found: Array[Button]=[]
	for control in rows.find_children("*","Button",true,false):
		if control.is_visible_in_tree() and control.text.ends_with("›"):
			found.append(control)
	return found

func _has_exact_text(node: Node, wanted: String) -> bool:
	for label in node.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text==wanted: return true
	return false

func _failed(message: String) -> void:
	push_error(message)
	quit(1)
