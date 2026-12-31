extends VBoxContainer

const SharedUI = preload("res://scripts/interface_ui.gd")
const InventoryArt = preload("res://scripts/steam_inventory_art.gd")
const HEADING_FONT = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const MONEY := Color("#83e5bb")
var store
var filter_switch: Button
var workspace: HBoxContainer
var rows_mode := false
var display_switch: Button
const Motion = preload("res://scripts/ui_motion.gd")
const Market = preload("res://scripts/skin_market.gd")
const Supply = preload("res://scripts/skin_supply.gd")
const SupplyCases = preload("res://scripts/skin_cases.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")
const Peer = preload("res://scripts/skin_peer_market.gd")
const History = preload("res://scripts/skin_market_history.gd")
const PriceChart = preload("res://scripts/skin_price_chart.gd")
const CasePanel = preload("res://scripts/skin_case_ui.gd")
const ACCENT := Color("#c2f77b")
const INK := Color("#f4f6fa")
const MUTED := Color("#a3abb8")
const BG := Color("#0c0e12")
const PANEL := Color("#16191f")
const EDGE := Color("#2c313b")
static var _market_theme: Theme

# Current catalog owns naming and order. The fallback reads older catalogs
# so the presentation can also be installed before a data update.
var rarity_options: Array[String] = [""]
var archive_label := ""
var view_memory: Dictionary = {}
var reset_filters_button: Button
var section_strip: PanelContainer
var page_picker: OptionButton
var current_offers: Dictionary = {}

static func _available_item(id: String) -> bool:
	var item := Market.item(id)
	return not item.is_empty() and not bool(item.get("archived",false))

var ui
var person: Dictionary
var root: VBoxContainer
var list: VBoxContainer
var summary: Label
var message: Label
var query: LineEdit
var market_view := "inventory"
var pending := ""
var confirm: ConfirmationDialog
var page_index := 0
const PAGE_SIZE := 48
const TILE_WIDTH := 174
const TILE_GAP := 7
var page_label: Label
var prev_button: Button
var next_button: Button
var finance_label: Label
var pending_peer: Dictionary = {}
var inbox_button: Button
var sort_picker: OptionButton
var selected_id := ""
var inspector: VBoxContainer
var embedded := false
var category_picker: OptionButton
var affordable_picker: CheckButton
var view_buttons: Dictionary = {}
var last_day := -1
var last_clock_refresh_stamp := -1
var page_grid: GridContainer
var catalogue_scroll: ScrollContainer
var toolbar: HFlowContainer
var paging_bar: HBoxContainer
var section_title: Label
var section_detail: Label
var section_count: Label
var facet_panel: PanelContainer
var inspection_panel: PanelContainer
var inspector_footer: VBoxContainer
var rarity_picker: OptionButton
var price_min: SpinBox
var price_max: SpinBox
var stock_picker: CheckBox
var favorite_picker: CheckBox
var wallet_value: Label
var collection_value: Label
var activity_value: Label
var layout_width := 1280.0
var wide_layout := false
var compact_layout := false
var pending_amount := -1
var pending_mode := ""
var pending_uid := ""
const AccountCases = preload("res://scripts/skin_cases.gd")
var listing_dialog: ConfirmationDialog
var listing_price: SpinBox
var listing_demand: Label
var listing_id := ""
var texture_paths: Dictionary = {}
var art_cache: Dictionary = {}

# Public collections only; no hidden account identities or synthetic copies.
var owned_index: Dictionary = {}
var owner_page := 0
const OWNER_PAGE_SIZE := 6
const REGISTRY_ACCENT := Color("#bef56e")
const KINDS := ["","rifle","awp","pistol","smg","heavy","knife","gloves"]

static func open_profile(host,p: Dictionary) -> void:
	if host.match_busy or host.activity_busy or host.room_open or host.planner_running: return
	if host.get_node_or_null("SkinCollection") != null or host.get_node_or_null("PlayerRoleChoice") != null: return
	var window := Window.new()
	window.name = "SkinCollection"
	window.title = "SKIN / MARKET · Инвентарь" if host.ui_language=="ru" else "SKIN / MARKET · Inventory"
	window.transient = true
	window.exclusive = true
	window.min_size = Vector2i(640,420)
	window.close_requested.connect(window.queue_free)
	host.add_child(window)
	# At the minimum window size, extra filter/finance rows must remain reachable.
	var pane := ScrollContainer.new()
	pane.follow_focus = true
	pane.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	window.add_child(pane)
	pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pane.offset_left = 18
	pane.offset_top = 18
	pane.offset_right = -18
	pane.offset_bottom = -18
	var content = load("res://scripts/skin_market_ui.gd").new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.add_child(content)
	content.theme = SharedUI.make_theme()
	content.setup(host,p,false)
	window.popup_centered(Vector2i(950,440) if Market.inventory(host.career,p).is_empty() else Vector2i(1120,700))


static func open_site(host: Control) -> void:
	var content = load("res://scripts/skin_market_ui.gd").new()
	content.name = "SkinMarketPage"
	host.page_container.add_child(content)
	content.setup(host,{"id":"you","name":str(host.career.get("player_name","ROOKIE"))},true)


static func platform_theme() -> Theme:
	if _market_theme != null: return _market_theme
	var skin := SharedUI.make_theme().duplicate() as Theme
	SharedUI.apply_control_skin(skin,BG,PANEL,EDGE,ACCENT,INK,MUTED)
	for kind in ["Button","OptionButton"]:
		skin.set_stylebox("normal",kind,SharedUI.surface(PANEL,EDGE,3))
		skin.set_stylebox("hover",kind,SharedUI.surface(PANEL.lightened(0.10),ACCENT,3))
		var pressed := SharedUI.surface(Color("#34412a"),ACCENT,3)
		skin.set_stylebox("pressed",kind,pressed)
		skin.set_stylebox("hover_pressed",kind,pressed)
		skin.set_stylebox("disabled",kind,SharedUI.surface(BG,EDGE,3))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			skin.set_color(state,kind,INK)
		skin.set_color("font_disabled_color",kind,MUTED)
	_market_theme=skin
	return _market_theme


static func filter_items(ids: Array, needle: String) -> Array:
	var normalized := needle.strip_edges().to_lower()
	if normalized.is_empty(): return ids.duplicate()
	return ids.filter(func(id): return str(Market.item(str(id)).get("name","")).to_lower().contains(normalized))


# ----- Public ownership directory ------------------------------------------------
# The market uses one-copy-per-skin-ID inventories. A listing is a reference to
# an existing copy, not extra supply. Only the signed-in personal account is
# visible; NPC aliases and private account UIDs are never exposed here.
static func _registry_entry(index: Dictionary,id: String) -> Dictionary:
	if not index.has(id):
		index[id]={"owners":[],"stock":0,"npc_listed":0,"own_listed":0}
	return index[id]


static func _registry_add_owner(index: Dictionary,market: Dictionary,ids: Variant,owner: String,profile_id: String,nickname: String,archived: bool,listed: Dictionary,personal: bool=false) -> void:
	for raw in Market.clean(ids):
		var id := str(raw)
		if not _available_item(id): continue
		var entry := _registry_entry(index,id)
		var price := int(listed.get(id,0))
		entry["owners"].append({"id":profile_id,"name":nickname,"archived":archived,"self":personal,"earned":Supply.has(market,owner,id),"ask":price})
		if price>0:
			var counter := "own_listed" if personal else "npc_listed"
			entry[counter]=int(entry[counter])+1


static func build_owned_index(career: Dictionary) -> Dictionary:
	var index := {}
	var market: Dictionary=career.get("skin_market",{}) if career.get("skin_market",{}) is Dictionary else {}
	var day := int(career.get("day",1))
	# Ignore pre-migration warehouse quantities rather than counting seeded supply.
	if int(market.get("earned_supply_version",0))>=1:
		var stock: Variant=market.get("stock",{})
		if stock is Dictionary:
			for raw in stock:
				var id := str(raw)
				var amount := maxi(0,int(stock[raw]))
				if amount>0 and _available_item(id): _registry_entry(index,id)["stock"]=amount
	var lots := {}
	for lot in Peer.listings(career):
		var owner := str(lot.get("owner",""))
		var id := str(lot.get("id",""))
		if not owner.is_empty() and not id.is_empty() and int(lot.get("ask",0))>0:
			var by_item := {}
			by_item[id]=int(lot["ask"])
			lots[owner]=by_item
	var finance: Dictionary=market.get("npc",{}) if market.get("npc",{}) is Dictionary else {}
	var seen := {}
	var generations: Dictionary=career.get("npc_generations",{}) if career.get("npc_generations",{}) is Dictionary else {}
	var retired: Variant=generations.get("retired",{})
	var retired_rows: Array=retired.values() if retired is Dictionary else []
	for group in [career.get("faceit_players",[]),retired_rows]:
		if not group is Array: continue
		for p in group:
			if not p is Dictionary: continue
			var owner := str(p.get("id",""))
			if owner.is_empty() or owner=="you" or owner.begins_with("npc_alt_") or bool(p.get("is_alias",false)) or seen.has(owner): continue
			seen[owner]=true
			var record: Variant=finance.get(owner,{})
			if not record is Dictionary: continue
			var archived: bool = p.has("retired_day") or bool(p.get("retired",false)) or (retired is Dictionary and retired.has(owner))
			var nickname := str(p.get("faceit_name",p.get("name",owner)))
			_registry_add_owner(index,market,record.get("ids",[]),owner,owner,nickname,archived,{} if archived else lots.get(owner,{}))
	var uid := SupplyCases.account_uid(career)
	if not uid.is_empty():
		var own_ids: Variant=market.get("own",[]) if uid=="faceit_you_main" else market.get("account_items",{}).get(uid,[])
		var accounts: Dictionary=career.get("faceit_accounts",{})
		var active: String=str(accounts.get("active","main"))
		var account: Dictionary=accounts.get("own",{}).get(active,{})
		var nickname := str(account.get("name",career.get("player_name","ROOKIE")))
		var own_lots := {}
		if uid=="faceit_you_main":
			for lot in Peer.player_listings(career):
				var id := str(lot.get("id",""))
				if not id.is_empty() and int(lot.get("price",0))>0 and int(lot.get("expires",0))>day: own_lots[id]=int(lot["price"])
		_registry_add_owner(index,market,own_ids,uid,"you",nickname,false,own_lots,true)
	return index


static func _registry_lots(record: Dictionary) -> int:
	return int(record.get("stock",0))+int(record.get("npc_listed",0))+int(record.get("own_listed",0))
