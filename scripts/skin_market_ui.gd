extends "res://scripts/skin_market_ui/state.gd"

var layout_controller := preload("res://scripts/skin_market_ui/layout.gd").new(self)
var catalogue_controller := preload("res://scripts/skin_market_ui/catalogue.gd").new(self)
var inspector_controller := preload("res://scripts/skin_market_ui/inspector.gd").new(self)
var exchange_controller := preload("res://scripts/skin_market_ui/exchange.gd").new(self)
var tiles_controller := preload("res://scripts/skin_market_ui/tiles.gd").new(self)
var listings_controller := preload("res://scripts/skin_market_ui/listings.gd").new(self)
var registry_controller := preload("res://scripts/skin_market_ui/registry.gd").new(self)

func _catalog_constants() -> Dictionary:
	var schema: Script = Catalog
	return schema.get_script_constant_map()

func _prepare_rarity_options() -> void:
	var metadata := _catalog_constants()
	var labels: Array = metadata.get("RARITIES",[])
	archive_label=str(metadata.get("ARCHIVE_LABEL",""))
	if not labels.is_empty():
		for label in labels: rarity_options.append(str(label))
		return
	for item in Catalog.ITEMS:
		var grade := str(item.get("rarity",""))
		if not grade.is_empty() and not rarity_options.has(grade): rarity_options.append(grade)

# The archive is a useful inventory filter, not an offer category.
func _sync_inventory_filter() -> void:
	if archive_label.is_empty(): return
	if market_view=="inventory" and not rarity_options.has(archive_label):
		rarity_options.append(archive_label)
		rarity_picker.add_item(archive_label)
	elif market_view!="inventory" and rarity_options.back()==archive_label:
		if rarity_picker.selected==rarity_options.size()-1: rarity_picker.select(0)
		rarity_picker.remove_item(rarity_options.size()-1)
		rarity_options.pop_back()

func loc(ru: String,_en: String) -> String:
	return ru

func owns() -> bool:
	return str(person.get("id",""))=="you" and not AccountCases.account_uid(ui.career).is_empty()

func _feedback(text: String) -> void:
	message.text=text
	message.visible=not text.is_empty()

func _input(event: InputEvent) -> void:
	if not embedded or not store or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	if get_viewport().get_embedded_subwindows().any(func(w: Window): return w.visible): return
	if store.shade.visible:
		if event.keycode==KEY_ESCAPE:
			store.close()
			get_viewport().set_input_as_handled()
		return
	if event.keycode==KEY_SLASH and query.is_visible_in_tree() and not get_viewport().gui_get_focus_owner() is LineEdit:
		query.grab_focus()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if not embedded or not is_instance_valid(ui) or not is_instance_valid(confirm): return
	if int(ui.career.get("day",1))!=last_day and ui._live_page_safe():
		refresh_from_clock()

func refresh_from_clock() -> void:
	if not embedded or not is_instance_valid(confirm) or not is_instance_valid(listing_dialog): return
	if confirm.visible or listing_dialog.visible or ui.match_busy or ui.activity_busy or ui.planner_running: return
	if last_clock_refresh_stamp==ui._live_page_stamp(): return
	if market_view=="cases":
		var cases := list.get_node_or_null("SkinCasesPanel")
		if is_instance_valid(cases):
			if bool(cases.get("busy")): return
			var search := cases.get("catalog_search") as LineEdit
			if is_instance_valid(search) and search.has_focus(): return
			for modal in [cases.get("confirmation"),cases.get("item_dialog")]:
				if is_instance_valid(modal) and modal.visible: return
	refresh()

func _panel(parent: Container,fill: Color=PANEL,border: Color=EDGE,padding: int=8) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",_surface(fill,border,8,padding))
	parent.add_child(panel)
	return panel

func setup(host: Control,p: Dictionary,in_browser: bool = false) -> void:
	layout_controller.setup(host, p, in_browser)

func _fit_detail_panel() -> void:
	layout_controller._fit_detail_panel()

func _fit_workspace() -> void:
	layout_controller._fit_workspace()

func _style_tab(mode: String,button: Button) -> void:
	layout_controller._style_tab(mode, button)

func _view(next: String) -> void:
	catalogue_controller._view(next)

func _update_balances(collection_total: int) -> void:
	catalogue_controller._update_balances(collection_total)

func refresh() -> void:
	catalogue_controller.refresh()

func _fit_grid() -> void:
	catalogue_controller._fit_grid()

func _remember() -> void:
	catalogue_controller._remember()

func _store_view() -> void:
	catalogue_controller._store_view()

func _restore_view(memory: Dictionary) -> void:
	catalogue_controller._restore_view(memory)

func _select_item(id: String,ids: Array) -> void:
	inspector_controller._select_item(id, ids)

func _show_art(target: TextureRect,id: String,has_star: bool=false) -> void:
	inspector_controller._show_art(target, id, has_star)

func _inspection_header(id: String,row: Dictionary,source: String) -> void:
	inspector_controller._inspection_header(id, row, source)

func _show_item(ids: Array) -> void:
	inspector_controller._show_item(ids)

func _confirm(id: String) -> void:
	inspector_controller._confirm(id)

func _trade() -> void:
	inspector_controller._trade()

func _page(count: int) -> void:
	inspector_controller._page(count)

func _empty_peer(text: String) -> void:
	exchange_controller._empty_peer(text)

func _trade_row(id: String,large: bool=false) -> HBoxContainer:
	return exchange_controller._trade_row(id, large)

func _trade_column(parent: Container,caption: String,width: int) -> VBoxContainer:
	return exchange_controller._trade_column(parent, caption, width)

func _cases_allowed() -> bool:
	return exchange_controller._cases_allowed()

func _peer_allowed() -> bool:
	return exchange_controller._peer_allowed()

func _refresh_peer() -> void:
	exchange_controller._refresh_peer()

func _negotiate(owner: String,key: String,amount: SpinBox) -> void:
	exchange_controller._negotiate(owner, key, amount)

func _settle_peer() -> void:
	exchange_controller._settle_peer()

func _decline() -> void:
	exchange_controller._decline()

func _style_market_action(button: Button, active: bool, radius: int, padding: int) -> void:
	tiles_controller._style_market_action(button, active, radius, padding)

func _surface(fill: Color,border: Color,radius: int,padding: int) -> StyleBoxFlat:
	return tiles_controller._surface(fill, border, radius, padding)

func _label(value: String,font_size: int,color: Color) -> Label:
	return tiles_controller._label(value, font_size, color)

func _metric(parent: Container,title: String,color: Color) -> Label:
	return tiles_controller._metric(parent, title, color)

func _rarity(value: String) -> String:
	return tiles_controller._rarity(value)

func _wear(value: String) -> String:
	return tiles_controller._wear(value)

func _price_input(node_name: String,amount: int) -> SpinBox:
	return tiles_controller._price_input(node_name, amount)

func _filter_changed() -> void:
	tiles_controller._filter_changed()

func _reset_filters() -> void:
	tiles_controller._reset_filters()

func _mark_selected(tile: Button,selected: bool) -> void:
	tiles_controller._mark_selected(tile, selected)

func _tile_condition(grade: String,wear: String) -> String:
	return tiles_controller._tile_condition(grade, wear)

func _cash(amount: int) -> String:
	return tiles_controller._cash(amount)

func _tile_text(value: String,points: int,ink: Color) -> Label:
	return tiles_controller._tile_text(value, points, ink)

func _tile_price(id: String,price: int,estimate: bool) -> String:
	return tiles_controller._tile_price(id, price, estimate)

func _tile(id: String,price: int,ids: Array) -> Button:
	return tiles_controller._tile(id, price, ids)

func _fit_tile_height(tile: Button,content: Control) -> void:
	tiles_controller._fit_tile_height(tile, content)

func _toggle_favorite(id: String) -> void:
	tiles_controller._toggle_favorite(id)

func _browse_offers(id: String) -> void:
	listings_controller._browse_offers(id)

func _refresh_history() -> void:
	listings_controller._refresh_history()

func _open_listing(id: String) -> void:
	listings_controller._open_listing(id)

func _update_listing_demand() -> void:
	listings_controller._update_listing_demand()

func _post_listing() -> void:
	listings_controller._post_listing()

func _cancel_listing(id: String) -> void:
	listings_controller._cancel_listing(id)

func _refresh_my_listings() -> void:
	listings_controller._refresh_my_listings()

func _registry_matches(id: String,needle: String) -> bool:
	return registry_controller._registry_matches(id, needle)

func _add_registry_overview() -> void:
	registry_controller._add_registry_overview()

func _browse_registry(id: String) -> void:
	registry_controller._browse_registry(id)

func _open_catalogue_item(mode: String,id: String) -> void:
	registry_controller._open_catalogue_item(mode, id)

func _show_registry_item() -> void:
	registry_controller._show_registry_item()

func _step_owner_page(direction: int) -> void:
	registry_controller._step_owner_page(direction)

func _market_row(tile: Button,id: String,item: Dictionary,price: int,tint: Color) -> void:
	registry_controller._market_row(tile, id, item, price, tint)

func _empty_catalogue(no_supply: bool,invalid_range: bool) -> void:
	registry_controller._empty_catalogue(no_supply, invalid_range)
