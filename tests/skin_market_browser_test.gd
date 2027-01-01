extends SceneTree
const Market = preload("res://scripts/skin_market.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var saves := root.get_node("SaveManager")
	var path := "user://skin_browser_probe_%d.json" % Time.get_ticks_usec()
	saves.set("save_path",path)
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file!=null)
	var old_key := str(Catalog.ITEMS[0].id)
	var legacy := {"earned_supply_version":1,"prices":{old_key:9400},"player_listings":{old_key:{"price":9400}},
		"friend_offer":{"id":old_key},"player_history":[{"amount":9400}]}
	file.store_string(JSON.stringify({"player_name":"SkinBrowserQA","elo":1550,"day":12,"role_choice_confirmed":true,"preferred_role":"ENTRY","skin_market":legacy}))
	file.close()
	root.size=Vector2i(1280,720)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Control
	game.set("preferences_path",path+".cfg")
	root.add_child(game)
	# Career boot now yields between restoration stages. Wait for the
	# actual terminal startup state, not just scene insertion.
	var boot_deadline := Time.get_ticks_msec()+90000
	while not bool(game.get("startup_finished")) and Time.get_ticks_msec()<boot_deadline:
		await process_frame
	if not bool(game.get("startup_complete")):
		push_error("Career startup failed: "+str(game.get("startup_stage")))
		game.queue_free()
		await process_frame
		quit(1)
		return
	await process_frame
	game.call("_set_ui_preferences","ru",1.0,false,false)
	await process_frame
	var browser := game.get("browser_shell") as Control
	assert(browser!=null,"The browser shell must exist after career startup")
	# New sessions intentionally start with only the internal home route.
	# Restore the catalog and open the skin site before inspecting its tab.
	var restored: Dictionary=game.get("career").skin_market
	assert(restored.quote_version==1 and restored.prices.is_empty())
	assert(restored.player_listings.is_empty() and restored.friend_offer.is_empty())
	assert(restored.player_history[0].amount==9400)
	var market := Market.state(game.get("career"))
	# Public stock is normally supplied by sales. This fixture needs two
	# searchable item types, plus a second unit after the test purchase.
	for row in Catalog.MARKET_ITEMS:
		if row==Catalog.ITEMS[0] or "Dragon Lore" in row.name: market["stock"][row.id]=2
	browser.call("restore_all_sites")
	browser.call("open_site","skins")
	await process_frame
	await process_frame
	var day := int(game.get("career")["day"])
	var skin_tab := browser.find_child("BrowserTab_skins",true,false) as Button
	assert(skin_tab!=null and skin_tab.text=="Торговая площадка")
	var shortcut := browser.find_child("BrowserSkinShortcut",true,false) as Button
	assert(shortcut!=null and not shortcut.is_visible_in_tree(),"Do not duplicate a visible skin tab")
	var order: Array = game.get("browser_state")["order"]
	assert(order.find("skins")>order.find("cybershoke"),"The skin marketplace follows the CYBERSHOKE site in the restored catalog")
	skin_tab.pressed.emit()
	assert(game.get("active_page")=="SKIN_MARKET" and not game.get("faceit_workspace"))
	var page := game.find_child("SkinMarketPage",true,false)
	assert(page!=null and not page is Window and page.get("market_view")=="market")
	assert(page.find_child("SkinMarketGrid",true,false).get_child_count()>0)
	assert(page.find_child("SkinMarketFilters",true,false)!=null)
	assert(not page.store.shade.visible)
	page.find_child("MarketModel1",true,false).pressed.emit()
	assert(page.page_grid.get_child_count()==1)
	var tile:=page.page_grid.get_child(0) as Button
	var selected:=str(Catalog.ITEMS[0].id)
	var before_hover:=Market.wallet(game.get("career"))
	tile.mouse_entered.emit()
	tile.mouse_exited.emit()
	assert(not page.store.shade.visible and Market.wallet(game.get("career"))==before_hover)
	Market.History.capture(market,selected,day-2,100)
	Market.History.capture(market,selected,day-1,102)
	tile.pressed.emit()
	assert(page.store.shade.visible and page.inspection_panel.is_visible_in_tree())
	assert(page.inspector.find_child("SkinMarketPriceChart",true,false).is_visible_in_tree())
	page.find_child("MarketDrawerClose",true,false).pressed.emit()
	assert(not page.store.shade.visible)
	page.find_child("MarketModel0",true,false).pressed.emit()
	assert(page.page_grid.get_child_count()==2)
	page.call("_view","owned")
	assert(page.page_grid.get_child_count()==page.PAGE_SIZE and page.page_picker.item_count==3)
	page.call("_view","cases")
	var cases:=page.find_child("SkinCasesPanel",true,false)
	assert(cases.shelf.cards.size()==3)
	cases.shelf.cards[1].contents.pressed.emit()
	assert(cases.choice==1,"Expected PRO, got %d"%cases.choice)
	assert(cases.catalog_panel.visible,"Catalog must be visible")
	assert(not cases.shelf.shelf.visible,"Hide case cards while browsing")
	cases.opening_tab.pressed.emit()
	assert(cases.shelf.shelf.visible and not cases.catalog_panel.visible)
	page.call("_view","market")
	var search := page.find_child("SkinMarketSearch",true,false) as LineEdit
	search.text="dragon lore"
	search.text_changed.emit(search.text)
	assert(page.find_child("SkinMarketGrid",true,false).get_child_count()>0)
	var c: Dictionary = game.get("career")
	var key := str(Catalog.ITEMS[0]["id"])
	var quote := Market.price(c,key)
	c["pro_career"]["balance"]=quote+10000
	search.text=str(Market.item(key)["name"])
	search.text_changed.emit(search.text)
	var action := page.find_child("SkinMarketTradeAction",true,false) as Button
	assert(action!=null and not action.disabled)
	page.call("_view","cases")
	cases=page.find_child("SkinCasesPanel",true,false)
	cases.shelf.cards[2][3].pressed.emit()
	assert(cases.confirmed_index==2 and cases.confirmed_count==3 and cases.confirmed_price==3*Market.Cases.price(market,2))
	cases.confirmation.canceled.emit()
	cases.confirmation.hide()
	assert(Market.wallet(c)==quote+10000)
	page.call("_view","market")
	action=page.find_child("SkinMarketTradeAction",true,false)
	action.pressed.emit()
	c["skin_market"]["prices"][key]=quote+1
	page.call("_trade")
	assert(Market.wallet(c)==quote+10000 and not key in c["skin_market"]["own"])
	c["skin_market"]["prices"][key]=quote
	page.call("refresh")
	action=page.find_child("SkinMarketTradeAction",true,false) as Button
	action.pressed.emit()
	page.call("_trade")
	(page.get("confirm") as ConfirmationDialog).hide()
	assert(Market.wallet(c)==10000 and key in c["skin_market"]["own"])
	page.call("_view","history")
	assert(page.get("market_view")=="history" and c["skin_market"]["player_history"].size()>0)
	page.call("_view","market")
	page.call("_reset_filters")
	page.call("_toggle_favorite",key)
	assert(key in c["skin_market"]["favorites"])
	var favorite := page.find_child("SkinMarketFavorites",true,false) as CheckBox
	favorite.set_pressed_no_signal(true)
	page.call("refresh")
	assert(page.find_child("SkinMarketGrid",true,false).get_child_count()==1)
	page.call("_reset_filters")
	var maximum := page.find_child("SkinMarketMaxPrice",true,false) as SpinBox
	maximum.set_value_no_signal(1)
	page.call("refresh")
	assert(page.find_child("SkinMarketGrid",true,false).get_child_count()==0)
	page.call("_reset_filters")
	page.call("_view","inventory")
	search.text=""
	search.text_changed.emit(search.text)
	assert(page.find_child("SkinMarketGrid",true,false).get_child_count()==1)
	var listing_action := page.find_child("SkinMarketListAction",true,false) as Button
	assert(listing_action!=null)
	listing_action.pressed.emit()
	page.call("_post_listing")
	(page.get("listing_dialog") as ConfirmationDialog).hide()
	assert(c["skin_market"]["player_listings"].has(key))
	page.call("_view","my_listings")
	var cancel := page.find_child("SkinCancel_"+key,true,false) as Button
	assert(cancel!=null)
	cancel.pressed.emit()
	assert(c["skin_market"]["player_listings"].is_empty() and key in c["skin_market"]["own"])
	var seller := {"id":"npc_market_qa","name":"Продавец","elo":1500}
	c["faceit_players"].append(seller)
	var finance:=Market._seed(c,market,seller,day)
	var other := str(Catalog.ITEMS[1].id)
	assert(Market.grant_npc_dm_drop(market,finance,other,seller.id))
	market.listings[seller.id]={"owner":seller.id,"id":other,"name":seller.name,"created":day,"expires":day+10,"markup":100}
	page.call("_browse_offers",other)
	assert(page.market_view=="peer" and page.rows_mode and page.display_switch.is_visible_in_tree())
	page.display_switch.pressed.emit()
	assert(not page.rows_mode and page.page_grid.get_child_count()==1)
	var before:=Market.wallet(c)
	for attempt in 2:
		page.page_grid.get_child(0).pressed.emit()
		var buy_offer:=page.find_child("MarketBuyOffer",true,false) as Button
		assert(buy_offer!=null and not buy_offer.disabled)
		buy_offer.pressed.emit()
		assert(page.pending_peer.owner==seller.id and page.pending_peer.id==other)
		var price:=int(page.pending_peer.amount)
		if attempt==0: market.listings[seller.id].markup=200
		page.confirm.hide()
		page.call("_trade")
		if attempt==0:
			assert(Market.wallet(c)==before and other in finance.ids and not other in market.own)
		else:
			assert(Market.wallet(c)==before-price and not other in finance.ids and other in market.own)
	page.call("_view","offers")
	assert(page.get("market_view")=="offers")
	browser.call("open_site","market")
	assert(game.get("active_page")=="MARKET")
	browser.call("open_site","skins")
	page=game.find_child("SkinMarketPage",true,false)
	assert(page!=null and page.get("market_view")=="offers")
	browser.call("open_site","faceit")
	browser.call("open_site","skins")
	assert(game.get("active_page")=="SKIN_MARKET" and not game.get("faceit_workspace"))
	browser.call("close_site","skins")
	assert(not game.get("browser_state")["tabs"].has("skins"))
	shortcut.pressed.emit()
	assert(game.get("active_page")=="SKIN_MARKET")
	browser.call("_address_entered","from-faceit-to-legend.local/skins")
	assert(game.get("active_page")=="SKIN_MARKET")
	assert(int(c["day"])==day)
	page=game.find_child("SkinMarketPage",true,false)
	page.call("_view","cases")
	page.find_child("OpenCaseRush",true,false).pressed.emit()
	assert(game.active_page=="CASE_RUSH")
	var rush=game.find_child("CaseRushPage",true,false)
	assert(rush.cards.size()==30 and rush.gallery.visible)
	rush.rush_search.text="__empty__"
	rush.rush_search.text_changed.emit(rush.rush_search.text)
	assert(rush.empty.visible)
	rush.empty.find_child("ShowAllResults",true,false).pressed.emit()
	assert(not rush.empty.visible and rush.rush_search.text.is_empty())
	rush.filters[2].pressed.emit()
	rush.rush_search.text="AWP"
	rush.rush_search.text_changed.emit("AWP")
	var matches: Array=rush.cards.filter(func(entry): return entry.button.visible)
	assert(matches.size()==1)
	matches[0].button.pressed.emit()
	var panel=rush.active_panel
	assert(panel.choice==matches[0].index and panel.catalog_scope.selected==1)
	assert(panel.catalog_panel.visible and panel.open_button.visible)
	assert(not panel.reels_box.visible and not panel.result_panel.visible)
	assert(panel.available_value.text=="%d из %d"%[Market.Cases.remaining(c),Market.Cases.MAX_DAILY])
	assert(panel.average_value.text==rush._cash(roundi(Market.Cases.expected_value(market,panel.choice))))
	var ticket: Label=matches[0].button.find_child("Cash",true,false)
	assert(ticket.text==rush._cash(Market.Cases.price(market,panel.choice)))
	assert(panel.open_button.text.ends_with(ticket.text))
	assert(panel.catalog_ids.size()==Market.Cases.Series.ROWS[panel.choice-3].items.size())
	for sort_mode in [3,4]:
		panel.catalog_sort.select(sort_mode)
		panel._catalog_filter_changed()
		var previous := 1.0 if sort_mode==3 else 0.0
		for id in panel.catalog_ids:
			var chance := Market.Cases.item_probability(panel.choice,id,market)
			assert(chance<=previous if sort_mode==3 else chance>=previous)
			previous=chance
		var first: Control=panel.catalog_grid.get_child(0)
		var label: Label=first.find_child("DropChance",true,false)
		var odds := Market.Cases.item_probability(panel.choice,panel.catalog_ids[0],market)
		assert(label.text==("%.4f%%"%(100.0*odds)).replace(".",","))
		assert(first.find_child("SkinCaseInspect",true,false).tooltip_text.contains(label.text))
		print("CASE RUSH AWP sort=",sort_mode," first=",label.text)
	var cash_before:=Market.wallet(c)
	panel.open_button.pressed.emit()
	assert(panel.confirmed_price==Market.Cases.price(market,panel.choice))
	panel.confirmation.canceled.emit()
	panel.confirmation.hide()
	assert(Market.wallet(c)==cash_before)
	rush._back()
	assert(rush.gallery.visible and rush.rush_search.text=="AWP")
	rush._market("inventory")
	assert(game.active_page=="SKIN_MARKET" and game.find_child("SkinMarketPage",true,false).market_view=="inventory")
	# Original profile inventory continues to work as a window with same logic.
	var skin_ui = load("res://scripts/skin_market_ui.gd")
	skin_ui.open_profile(game,{"id":"you","name":"SkinBrowserQA"})
	var window := game.get_node_or_null("SkinCollection") as Window
	assert(window!=null)
	assert(window.get_child_count()>0)
	window.queue_free()
	print("PASS: skin browser default tab, catalog search, inventory, peer offers, transfer separation, reopen, profile window and unchanged day")
	game.queue_free()
	await process_frame
	quit()
