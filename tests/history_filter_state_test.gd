extends SceneTree

# Focused native archive regression: no game clock, personal saves or match
# simulation. Rebuild uses the same production builder as live refresh/resize.
const Archive=preload("res://scripts/stats_ui/archive.gd")

class Host extends Control:
	var career: Dictionary={"player_name":"HistoryQA","elo":2146,"faceit_accounts":{"active":"main","own":{"main":{"account_uid":"fixture-main"},"alt_1":{"account_uid":"fixture-alt"}}},"match_archive":[]}
	var stats_page:=0 # Unrelated statistics page must not be changed/read.
	var ui_language: String="ru"
	var page_scroll: ScrollContainer
	var pane: VBoxContainer
	var match_busy:=false
	var activity_busy:=false
	var room_open:=false
	var planner_running:=false
	func _button(caption: String,cb: Callable,_primary: bool) -> Button:
		var button:=Button.new()
		button.text=caption
		button.pressed.connect(cb)
		return button
	func _label(caption: String,fs: int,ink: Color,_strong: bool) -> Label:
		var label:=Label.new()
		label.text=caption
		label.add_theme_font_size_override("font_size",fs)
		label.add_theme_color_override("font_color",ink)
		return label
	func render() -> void:
		if is_instance_valid(pane):
			page_scroll.remove_child(pane)
			pane.queue_free()
		pane=VBoxContainer.new()
		pane.custom_minimum_size.x=1780
		page_scroll.add_child(pane)
		Archive.build_match_archive(self,pane,"FACEIT")
	func find_ui(path: String) -> Node:
		return pane.find_child(path,true,false)

var host: Host

func _initialize() -> void:
	call_deferred("_run")

func _row(n: int,mp: String,won: bool) -> Dictionary:
	return {"number":n,"map":mp,"opponent":"team_shared_%d"%n,"score":"16:7" if won else "7:16","won":won,"kills":15,"deaths":13,"assists":5,"adr":77.2,"rating":1.1,"elo":2146,"delta":23 if won else -23}

func _select(name: String,index: int) -> void:
	var option:=host.find_ui(name) as OptionButton
	option.select(index)
	option.item_selected.emit(index)

func _selected_map() -> String:
	var option:=host.find_ui("ArchiveMapFilter") as OptionButton
	return option.get_item_text(option.selected)

func _counter() -> String:
	var counter:=host.find_ui("ListPageCounter") as Label
	return counter.text if counter!=null else ""

func _is_default() -> bool:
	return (host.find_ui("ArchiveSearch") as LineEdit).text=="" and (host.find_ui("ArchiveMapFilter") as OptionButton).selected==0 and (host.find_ui("ArchiveResultFilter") as OptionButton).selected==0 and (host.find_ui("ArchiveSort") as OptionButton).selected==0 and _counter().begins_with("1 /")

func _require(ok: bool,reason: String) -> bool:
	if not ok:
		printerr("FAIL: ",reason)
		quit(1)
	return ok

func _run() -> void:
	root.size=Vector2i(1920,1080)
	host=Host.new()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.page_scroll=ScrollContainer.new()
	host.add_child(host.page_scroll)
	host.page_scroll.size=Vector2(1840,1000)
	var rows: Array=[]
	for i in 20: rows.append(_row(1+i,"INFERNO",true))
	for i in 5: rows.append(_row(21+i,"MIRAGE",false))
	host.career["match_archive"]=rows
	host.render()
	await process_frame
	if not _require(_is_default(),"initial archive defaults"): return
	var search:=host.find_ui("ArchiveSearch") as LineEdit
	search.text=" team_shared "
	search.text_changed.emit(search.text)
	_select("ArchiveMapFilter",1)
	_select("ArchiveResultFilter",1)
	_select("ArchiveSort",1)
	(host.find_ui("ListNext") as Button).pressed.emit()
	var page:=_counter()
	if not _require(page.begins_with("2 /"),"fixture did not reach filtered page two"): return
	host.stats_page=4 # Other statistics routes may use their own page index.
	var saved_career:=host.career.duplicate(true)
	host.render()
	await process_frame
	if not _require((host.find_ui("ArchiveSearch") as LineEdit).text==" team_shared " and _selected_map()=="INFERNO" and (host.find_ui("ArchiveResultFilter") as OptionButton).selected==1 and (host.find_ui("ArchiveSort") as OptionButton).selected==1 and _counter()==page,"filter/search/page lost during rebuild"): return
	if not _require(host.career==saved_career and host.stats_page==4,"history filter modified career or shared stats pagination"): return
	# A newly observed earlier-sorted map changes dropdown indices, not filter.
	rows.append(_row(26,"ANCIENT",true))
	host.render()
	if not _require(_selected_map()=="INFERNO" and _counter()==page,"stored map identity was replaced by dropdown index"): return
	# Preserve a committed selection even as its final records roll out.
	host.career["match_archive"]=[_row(26,"ANCIENT",true)]
	host.render()
	if not _require(_selected_map()=="INFERNO" and host.find_ui("FaceitArchiveMatch0")==null and (host.find_ui("ArchiveFoundCount") as Label).text=="НАЙДЕНО 0 ИЗ 1","missing map silently broadened results"): return
	host.career["match_archive"]=rows
	host.render()
	(host.find_ui("ArchiveReset") as Button).pressed.emit()
	host.render()
	if not _require(_is_default(),"explicit reset did not survive rebuild"): return
	# Account identity must clear UI state, even on a defensive direct rebuild.
	_select("ArchiveMapFilter",2)
	host.career["faceit_accounts"]["active"]="alt_1"
	host.render()
	if not _require(_is_default(),"filters leaked to another active account"): return
	_select("ArchiveResultFilter",2)
	host.career["faceit_accounts"]["active"]="main"
	host.render()
	if not _require(_is_default(),"switching back restored stale filters"): return
	if not _require(host.stats_page==4,"shared statistics page changed"): return
	print("PASS history filter state: rebuild/search/map/result/sort/page; stable map identity; reset; account switches; no career writes")
	quit()
