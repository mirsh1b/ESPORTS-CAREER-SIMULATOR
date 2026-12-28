extends SceneTree
## Native navigation on a temporary in-memory account, without simulating a match.
const Chrome = preload("res://scripts/stats_ui/faceit_stats_chrome.gd")
var host
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool,reason: String) -> void:
	if not ok:
		failed=true
		push_error(reason)

func _check_sections(selected: String,built: Array) -> void:
	var subtitle := host.fixed_page_bar.find_child("FaceitStatsSubtitle",true,false) as Label
	_check(subtitle!=null and subtitle.text==Chrome.CAPTIONS[selected],"Wrong caption for "+selected)
	for id in Chrome.CAPTIONS:
		var section: Control=host.page_sections[id]
		_check(section.visible==(id==selected),"Wrong visible section "+id)
		_check(host.page_section_buttons[id].button_pressed==(id==selected),"Wrong active button "+id)
		_check((section.get_child_count()>0)==built.has(id),"Unexpected build state for "+id)
	print("STATS selected=",selected," built=",built," controls=",host.page_container.find_children("*","Control",true,false).size())

func _run() -> void:
	root.get_node("SaveManager").set("save_path","user://stats_sections_%d.json"%Time.get_ticks_usec())
	host=load("res://tests/contracts_layout_host.gd").new()
	host.career=preload("res://scripts/game_data.gd").fresh_career()
	host.faceit_session_confirmed=true
	host.animate_pages=false
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host._build_shell()
	host._show_page("STATS")
	await process_frame
	if host.active_page!="STATS" or host.page_sections.size()!=5:
		push_error("FACEIT stats page unavailable")
		quit(1)
		return
	var built := ["SUMMARY"]
	_check_sections("SUMMARY",built)
	var initial: Control=host.page_sections.SUMMARY.get_child(0)
	for id in ["MAPS","DETAILS","RECORDS","LAST","SUMMARY"]:
		host.page_section_buttons[id].pressed.emit()
		if not built.has(id): built.append(id)
		await process_frame
		_check_sections(id,built)
	_check(host.page_sections.SUMMARY.get_child(0)==initial,"Reopened overview rebuilt its widgets")
	_check(host.page_sections.LAST.find_child("FaceitStatsLastMatchEmpty",true,false)!=null,"Empty last match missing")
	# A shortcut and a full redraw both preserve selection. Only the redraw
	# retires old sections, so subsequent tabs read the refreshed account.
	host._select_page_section("MAPS")
	host.career.elo=1593
	host._show_page("STATS")
	await process_frame
	_check_sections("MAPS",["MAPS"])
	host._select_page_section("SUMMARY")
	_check_sections("SUMMARY",["MAPS","SUMMARY"])
	var current := false
	for label: Label in host.page_sections.SUMMARY.find_children("*","Label",true,false):
		if label.text=="1593": current=true
	_check(current,"New overview retained stale Elo")
	host.career.last_match={"map":"MIRAGE","our_score":13,"enemy_score":10}
	host._select_page_section("LAST")
	var sort := host.page_sections.LAST.find_child("StatsLastMatchSort",true,false) as OptionButton
	_check(is_instance_valid(sort),"Last match did not replace the empty state")
	if is_instance_valid(sort):
		sort.item_selected.emit(1)
		await process_frame
		_check_sections("LAST",["LAST"])
		_check(host.scoreboard_sort=="KILLS","Sort lost after report rebuild")
	host.queue_free()
	await process_frame
	print("FACEIT stats sections ","FAIL" if failed else "PASS")
	quit(1 if failed else 0)
