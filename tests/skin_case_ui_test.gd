extends SceneTree
const CasePanel = preload("res://scripts/skin_case_ui.gd")
const Market = preload("res://scripts/skin_market.gd")
const Cases = preload("res://scripts/skin_cases.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const MarketPage = preload("res://scripts/skin_market_ui.gd")
class MockHost extends Control:
	var career := {"day":1,"player_name":"QA","elo":650,"pro_career":{"balance":100000},"faceit_players":[]}
	var ui_language := "ru"
	var browser_shell: Control
	var match_busy := false
	var activity_busy := false
	var room_open := false
	var planner_running := false
	func _pause_clock(_x: bool): pass
func _initialize(): call_deferred("_run")
func _run():
	root.size=Vector2i(1280,720)
	var host := MockHost.new()
	root.add_child(host)
	var page := MarketPage.new()
	page.ui=host
	page.person={"id":"you"}
	host.add_child(page)
	Market.bootstrap(host.career,1)
	var path := "user://case_panel_recheck_%d.json"%Time.get_ticks_usec()
	root.get_node("SaveManager").set("save_path",path)
	var panel := CasePanel.new()
	page.add_child(panel)
	panel.position=Vector2(32,32)
	panel.size=Vector2(1130,600)
	panel.theme=preload("res://scripts/interface_ui.gd").make_theme()
	panel.setup(host,page)
	await process_frame
	assert(panel.case_cards.size()==3 and panel.triple_button!=null)
	assert(panel.catalog_ids.size()==Catalog.ITEMS.size())
	assert(panel.catalog_grid.get_child_count()==24)
	assert(panel.strip.get_child_count()>0 and not panel.reel_marker.visible)
	var seen := {}
	while true:
		for card in panel.catalog_grid.get_children():
			assert(not seen.has(card.name))
			seen[card.name]=true
		if panel.catalog_next.disabled: break
		panel.catalog_next.pressed.emit()
	assert(seen.size()==Catalog.ITEMS.size(),"Every catalog item must be reachable")
	panel.catalog_scope.select(1)
	panel._catalog_filter_changed()
	var expected_items := 0
	for tier in range(5): expected_items+=Cases.pool(panel.choice,tier).size()
	assert(panel.catalog_ids.size()==expected_items)
	panel.catalog_scope.select(0)
	panel.catalog_search.text="__not_a_skin__"
	panel._catalog_filter_changed()
	assert(panel.catalog_ids.is_empty() and panel.catalog_next.disabled)
	panel.catalog_grid.find_child("ShowAllResults",true,false).pressed.emit()
	assert(panel.catalog_search.text.is_empty())
	assert(panel.catalog_ids.size()==Catalog.ITEMS.size())
	# Exact per-item odds must sum to the case's complete probability mass.
	for index in range(3):
		var total := 0.0
		for row in Catalog.ITEMS:
			var id := str(row["id"])
			var chance := Cases.item_probability(index,id)
			assert(chance>=0.0)
			if Cases.item_case(id)!=index: assert(chance==0.0)
			total+=chance
		assert(absf(total-1.0)<0.000001)
	panel.catalog_page_jump.item_selected.emit(2)
	assert(panel.catalog_page==2)
	panel.catalog_weapon.select(1)
	panel._catalog_filter_changed()
	for id in panel.catalog_ids: assert(Market.item(id)["weapon"]==panel.catalog_weapon.get_item_text(1))
	panel.catalog_weapon.select(0)
	panel._catalog_filter_changed()
	assert(panel.catalog_ids.size()==Catalog.ITEMS.size())
	assert(ResourceLoader.exists("res://assets/cases/case_art.webp"))
	# Exercise real page permission logic, not an always-true mock.
	var initial_cash := Market.wallet(host.career)
	for gate in ["match_busy","activity_busy","room_open","planner_running"]:
		host.set(gate,true)
		panel._update()
		assert(panel.open_button.disabled and panel.triple_button.disabled)
		panel._confirm()
		panel._open()
		assert(Market.wallet(host.career)==initial_cash and int(host.career["skin_market"]["case_total"])==0)
		host.set(gate,false)
	panel._update()
	assert(not panel.open_button.disabled)
	# Logging out while a confirmation is open must invalidate the purchase.
	panel._confirm()
	assert(panel.confirmation.dialog_text.contains("×1 за $%d?\nРезультат"%panel.confirmed_price))
	host.career["faceit_accounts"]={"active":"main","own":{"main":{"account_uid":"faceit_you_main","owner":"you"}},"signed_in":false}
	panel.confirmation.confirmed.emit()
	panel.confirmation.hide()
	assert(Market.wallet(host.career)==initial_cash and int(host.career["skin_market"]["case_total"])==0)
	host.career["faceit_accounts"]["signed_in"]=true
	panel._update()
	panel._confirm()
	panel.confirmation.canceled.emit()
	panel.confirmation.hide()
	panel._open()
	assert(int(host.career["skin_market"]["case_total"])==0)
	panel._confirm()
	panel.confirmation.confirmed.emit()
	panel.confirmation.hide()
	await process_frame
	print("panel debug: ",panel.result_label.text," busy=",panel.busy," children=",panel.strip.get_child_count()," total=",host.career["skin_market"]["case_total"])
	assert(panel.busy and panel.strip.get_child_count()==17)
	assert(int(host.career["skin_market"]["case_total"])==1)
	var cash := Market.wallet(host.career)
	panel._open()
	assert(Market.wallet(host.career)==cash)
	await create_timer(2.7).timeout
	assert(not panel.busy and panel.result_label.text.contains("Выпало:"))
	var midpoint := panel.strip.position.x+panel.winning_card.position.x+panel.winning_card.size.x*0.5
	assert(absf(midpoint-panel.reel.size.x*0.5)<1.0)
	panel._open()
	assert(Market.wallet(host.career)==cash and int(host.career["skin_market"]["case_total"])==1)
	# One more opening that day leaves fewer than three available.
	assert(panel.triple_button.disabled)
	host.career["day"]=2
	panel._update()
	assert(not panel.triple_button.disabled)
	panel._confirm(3)
	assert(panel.confirmation.dialog_text.contains("×3 за $%d?\nРезультат"%panel.confirmed_price))
	panel.confirmation.canceled.emit()
	panel.confirmation.hide()
	panel._open()
	assert(int(host.career["skin_market"]["case_total"])==1)
	panel._confirm(3)
	panel.confirmation.confirmed.emit()
	panel.confirmation.hide()
	await process_frame
	await process_frame
	assert(panel.busy and panel.extra_tracks.size()==2 and panel.batch.size()==3)
	assert(int(host.career["skin_market"]["case_total"])==4)
	var triple_cash := Market.wallet(host.career)
	panel._finish()
	await process_frame
	assert(not panel.busy and Cases.remaining(host.career)==0 and panel.triple_button.disabled)
	for track in panel.extra_tracks:
		var lane: Control=track["reel"]
		var belt: HBoxContainer=track["strip"]
		var winner: Control=track["winner"]
		assert(absf(belt.position.x+winner.position.x+winner.size.x*0.5-lane.size.x*0.5)<1.0)
	panel._open()
	assert(Market.wallet(host.career)==triple_cash)
	assert(not FileAccess.file_exists(path),"Opening cases must not save the career")
	assert(root.get_node("SaveManager").call("save_career",host.career))
	var saved := FileAccess.open(path,FileAccess.READ)
	assert(saved!=null)
	var data: Dictionary=JSON.parse_string(saved.get_as_text())
	saved.close()
	assert(data["skin_market"]["case_last"]["id"]==host.career["skin_market"]["case_last"]["id"])
	assert(data["skin_market"]["case_last_batch"].size()==3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: case panel cancel, saved result, animation alignment and confirmation replay prevention")
	quit()
