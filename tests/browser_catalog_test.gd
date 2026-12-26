extends SceneTree
const Browser=preload("res://scripts/browser_shell.gd")

class Fixture extends Control:
	var ui_language: String="ru"
	var active_page: String="OVERVIEW"
	var faceit_workspace: bool=false
	var match_busy: bool=false
	var activity_busy: bool=false
	var planner_running: bool=false
	var career: Dictionary={"day":42,"elo":1700,"calendar":{"energy":67},"player_name":"CatalogQA"}
	var faceit_tab: String="PLAY"
	var shown: int=0
	func _open_career_page(page: String) -> void:
		_show_page(page)
	func _show_page(page: String) -> void:
		active_page=page
		shown+=1

func _initialize() -> void:
	call_deferred("_run")

func settle() -> void:
	for i in range(5): await process_frame

func _run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.content_scale_size=Vector2i.ZERO
	root.size=Vector2i(1280,720)
	var save_path: String="user://browser_catalog_%d.json"%Time.get_ticks_usec()
	var saves:=root.get_node_or_null("SaveManager")
	if saves!=null: saves.set("save_path",save_path)
	var game:=Fixture.new()
	root.add_child(game)
	var host:=VBoxContainer.new()
	host.custom_minimum_size.x=900
	game.add_child(host)
	var browser:=Browser.new()
	host.add_child(browser)
	var memory: Dictionary={"tabs":{"home":{"history":[{"page":"OVERVIEW","workspace":false,"fields":{}},{"page":"NEWS","workspace":false,"fields":{}}],"index":1}},"order":["home"],"active":"home","aim_return":"home","catalog_version":Browser.CATALOG_VERSION}
	game.active_page="NEWS"
	browser.setup(game,memory)
	await settle()
	assert(memory["order"]==["home"])
	var old_home: Dictionary=memory["tabs"]["home"].duplicate(true)
	var old_career: Dictionary=game.career.duplicate(true)
	var catalog:=browser.add
	assert(catalog.text=="+ Сайты" and catalog.get_index()==0)
	assert(catalog.is_visible_in_tree() and catalog.size.x>=catalog.get_combined_minimum_size().x)
	assert(catalog.custom_minimum_size.x>=84)
	assert(catalog.get_global_rect().position.x<browser.tab_scroll.get_global_rect().position.x)
	var popup:=catalog.get_popup()
	assert(popup.get_item_index(Browser.RESTORE_ALL_ID)>=0)
	game.match_busy=true
	popup.id_pressed.emit(Browser.RESTORE_ALL_ID)
	assert(memory["order"]==["home"])
	game.match_busy=false
	popup.id_pressed.emit(Browser.RESTORE_ALL_ID)
	await settle()
	assert(memory["tabs"].size()==Browser.SITES.size())
	assert(memory["order"].size()==Browser.SITES.size())
	assert(memory["tabs"]["home"]==old_home)
	assert(game.shown==0 and game.active_page=="NEWS" and game.career==old_career)
	assert(not browser.restore_all_sites())
	assert(browser.overflow.visible)
	assert(browser.visible_sites().size()==Browser.MAX_VISIBLE_TABS)
	var hidden_count := 0
	var overflow_menu := browser.overflow.get_popup()
	for item in range(overflow_menu.item_count):
		if not overflow_menu.is_item_separator(item) and overflow_menu.get_item_id(item)!=Browser.MANAGE_TABS_ID:
			hidden_count += 1
	assert(hidden_count==Browser.SITES.size()-1-Browser.MAX_VISIBLE_TABS, "Overflow contains only openable sites; home is an internal anchor")
	assert(overflow_menu.get_item_index(Browser.MANAGE_TABS_ID)>=0)
	var last_site := str(memory["order"].back())
	assert(browser.toggle_pin(last_site))
	assert(last_site in browser.visible_sites() and browser.visible_sites().size()==Browser.MAX_VISIBLE_TABS)
	assert(browser.toggle_pin(last_site))
	browser.close_site("aim")
	assert(not memory["tabs"].has("aim"))
	browser.flush_memory()
	var loaded:=Browser.read_memory(save_path+Browser.MEMORY_SUFFIX)
	assert(not loaded["tabs"].has("aim") and loaded["catalog_version"]==Browser.CATALOG_VERSION)
	assert(loaded["order"]==memory["order"])
	# Language rebuild and restart keep deliberately closed sites closed.
	var order: Array=memory["order"].duplicate()
	browser.queue_free()
	await settle()
	browser=Browser.new()
	host.add_child(browser)
	game.ui_language="en"
	browser.setup(game,loaded)
	await settle()
	assert(loaded["order"]==order and not loaded["tabs"].has("aim"))
	assert(browser.add.text=="+ Сайты" and browser.add.get_index()==0)
	assert(browser._title("cs-updates")=="Обновления CS 2" and browser._title("settings")=="Настройки")
	browser.add.get_popup().id_pressed.emit(Browser.RESTORE_ALL_ID)
	assert(loaded["tabs"].has("aim"))
	print("PASS: catalog pinned at left, restore all sites, no duplicate, active route/history/career preserved, busy guard, reload and language")
	game.queue_free()
	await settle()
	quit()
