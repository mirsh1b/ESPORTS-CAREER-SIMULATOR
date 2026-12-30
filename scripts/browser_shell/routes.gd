extends VBoxContainer

const LevelBadge = preload("res://scripts/faceit_level_badge.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const GameBrand = preload("res://scripts/game_brand.gd")
const Kit = preload("res://scripts/career_home_kit.gd")
const RankRoute = preload("res://scripts/hltv_teams/rank_route.gd")
const LOCAL_HOST := "esports-career-simulator.local"

# A local browser shell: no external web requests, no duplicate simulations.
const SharedUI = preload("res://scripts/interface_ui.gd")
const Art = preload("res://scripts/visual_assets.gd")
const SiteArt = preload("res://scripts/browser_site_art.gd")
const LinkVisuals = preload("res://scripts/link_visuals.gd")
const SITES := {
	"home": ["OVERVIEW", "Новая вкладка", "New tab"],
	"my-career": ["MY_CAREER", "Моя карьера"],
	"faceit": ["FACEIT", "FACEIT", "FACEIT"],
	"aim": ["AIM", "AIM HUB", "AIM Hub"],
	"scrims": ["SCRIMS", "Праки · Practice Room", "Праки"],
	"cybershoke": ["CYBERSHOKE", "CYBERSHOKE", "CYBERSHOKE"],
	"cs-updates": ["CS_UPDATES", "Обновления CS 2", "CS 2 Updates"],
	"messages": ["SOCIAL", "LINK", "LINK"],
	"mail": ["INBOX", "Почта", "Mail"],
	"housing": ["HOUSING", "Переезд и покупка квартир"],
	"pc-store": ["PC_STORE", "PC Store"],
	"delivery": ["DELIVERY", "Доставка еды"],
	"achievements": ["ACHIEVEMENTS", "Грани · Достижения"],
	"case-rush": ["CASE_RUSH", "CASE RUSH"],
	"skins": ["SKIN_MARKET", "Торговая площадка", "Skin Market"],
	"darknet": ["DARKNET", "AnyELO", "AnyELO"],
	"scene": ["CLUBS", "HLTV", "HLTV"],
	"settings": ["MENU", "Настройки", "Settings"]
}
const ROUTES := {"MY_CAREER":"my-career","ACHIEVEMENTS":"achievements","OVERVIEW":"home","NEWS":"messages","TRAINING":"aim","CALENDAR":"home","AWARDS":"messages","INBOX":"mail","FACEIT":"faceit","LADDER":"faceit","STATS":"faceit","FACEIT_SEASON":"faceit","FACEIT_MONTHLY":"faceit","LIVE":"faceit","AIM":"aim","SCRIMS":"scrims","CYBERSHOKE":"cybershoke","CS_UPDATES":"cs-updates","SOCIAL":"messages","CAREER":"scene","ROSTER":"scene","MARKET":"scene","HOUSING":"housing","PC_STORE":"pc-store","DELIVERY":"delivery","CASE_RUSH":"case-rush","SKIN_MARKET":"skins","DARKNET":"darknet","SCENE":"scene","CLUBS":"scene","PRO_STATS":"scene","TOURNAMENTS":"scene","MENU":"settings","PROFILE":"faceit"}
const VIEW_DEFAULTS := {"rank_tier":"","scene_section":"T3","club_focus_tag":"","ClubHubView":0,"monthly_ladder_global":false,"monthly_ladder_month":0,"monthly_ladder_page":0,"monthly_ladder_search":"","monthly_ladder_order":"RANK","ProfileFACEITView":0,"ProfileCAREERView":0,"ProfileSOCIALView":0,"ProfileModes":0,"ProfileMODESView":0,"ProfileCHEMISTRYView":0,"profile_return_scroll":0,"faceit_award_season":0,"season_top_page":0,"faceit_season_section":"TOP","faceit_tab":"PLAY","aim_tab":"DUELS","aim_platform_profile":"you","aim_cup_id":"","aim_opponent":"","aim_mode":"RIFLE","dm_tab":"SERVERS","dm_platform_profile":"you","dm_server":0,"aim_history_filter":"ALL","aim_history_index":-1,"aim_history_page":0,"social_tab":"FRIENDS","link_dm_peer":"","link_public_identity":"you","social_contact_id":"","social_filter":"","social_status_filter":0,"profile_id":"you","profile_tab":"FACEIT","profile_return":"LADDER","ladder_filter":"ALL","ladder_sort":"ELO","ladder_sort_ascending":false,"ladder_search":"","ladder_page":0,"stats_page":0,"cs_update_tab":"NOTES","cs_update_serial":-1,"live_filter":"ALL","live_watch":""}
const VIEW_FIELDS := {"SCENE":["scene_section"],"CLUBS":["club_focus_tag","ClubHubView","rank_tier"],"FACEIT_MONTHLY":["monthly_ladder_global","monthly_ladder_month","monthly_ladder_page","monthly_ladder_search","monthly_ladder_order"],"FACEIT":["faceit_tab","stats_page"],"AIM":["aim_tab","aim_platform_profile","aim_cup_id","aim_opponent","aim_mode","aim_history_filter","aim_history_index","aim_history_page"],"CYBERSHOKE":["dm_tab","dm_platform_profile","dm_server"],"SOCIAL":["social_tab","link_dm_peer","link_public_identity","social_contact_id","social_filter","social_status_filter"],"PROFILE":["profile_id","profile_tab","profile_return","profile_return_scroll","ProfileFACEITView","ProfileCAREERView","ProfileSOCIALView","ProfileModes","ProfileMODESView","ProfileCHEMISTRYView"],"LADDER":["ladder_filter","ladder_sort","ladder_sort_ascending","ladder_search","ladder_page"],"STATS":["stats_page"],"CS_UPDATES":["cs_update_tab","cs_update_serial"],"LIVE":["live_filter","live_watch"],"FACEIT_SEASON":["faceit_award_season","season_top_page","faceit_season_section"]}
const META_FIELDS := ["club_focus_tag","ClubHubView","monthly_ladder_global","monthly_ladder_month","monthly_ladder_page","monthly_ladder_search","monthly_ladder_order","link_public_identity","aim_platform_profile","dm_platform_profile","ProfileFACEITView","ProfileCAREERView","ProfileSOCIALView","ProfileModes","ProfileMODESView","ProfileCHEMISTRYView","season_top_page"]
const VIEW_ENUMS := {"monthly_ladder_order":["RANK","-RANK","ELO","-ELO","WINS","-WINS","PLAYED","-PLAYED","WR","-WR","PRIZE","-PRIZE"],"rank_tier":["","T1","T2","T3"],"scene_section":["T1","T2","T3","ALL_TEAMS","MIXES","GENERATIONS","NEWS"],"faceit_season_section":["TOP","MINE","ARCHIVE"],"live_filter":["ALL","FRIENDS","PROFESSIONALS","TOP ELO","FOLLOWING","RECENT"],"cs_update_tab":["NOTES","META"],"faceit_tab":["PLAY","MATCHES","ACCOUNTS","AVATARS","REPORTS","LFG"],"aim_tab":["DUELS","CUPS","HISTORY","LADDER","MONTHLY","PROFILES"],"aim_mode":["RIFLE","PISTOL","AWP"],"aim_history_filter":["ALL","RIFLE","PISTOL","AWP"],"dm_tab":["SERVERS","RECORDS","PERSONAL","ANALYTICS","SUBSCRIPTIONS","PROFILES","SEASON","COACH"],"social_tab":["FRIENDS","INCOMING","OUTGOING","INVITES","MESSAGES","COMMUNITY","FILTERS","RIVALS","PARTNERS","LFG","LINK_PROFILE","GROUPS","LINK_GUIDE","LINK_DM","LINK_HQ","LINK_PEOPLE","LINK_FRIENDS","LINK_REQUESTS"],"profile_tab":["ATTRIBUTES","FACEIT","CAREER","SOCIAL","MODES","CHEMISTRY"],"ladder_filter":["ALL","ROOKIE","SEMI-PRO","T3","T2","T1","LVL 1","LVL 2","LVL 3","LVL 4","LVL 5","LVL 6","LVL 7","LVL 8","LVL 9","LVL 10","ELITE"],"ladder_sort":["ELO","LEVEL","SEASON ELO","RATING","ADR","WIN RATE","MATCHES","K/D","HS %","AVG KILLS"]}
const FACEIT_ROUTES := ["FACEIT","PROFILE","LADDER","STATS","SOCIAL","LIVE","FACEIT_SEASON","FACEIT_MONTHLY"]
const MEMORY_SUFFIX := ".browser.json"
const MEMORY_VERSION := 1
const MAX_VISIBLE_TABS := 10
const MAX_PINNED_TABS := MAX_VISIBLE_TABS-1
const TAB_WIDTH_MIN := 108
const TAB_WIDTH_DEFAULT := 128
const TAB_WIDTH_MAX := 272
const MANAGE_TABS_ID := 1001
const RESTORE_ALL_ID := 1000
const CATALOG_VERSION := 3
const SITE_GROUPS := [
	["Соревнования","Competition",["my-career","faceit","scene","achievements"]],
	["Тренировки","Training",["aim","cybershoke","scrims"]],
	["Общение","Social",["messages","mail"]],
	["Торговля","Trading",["skins","case-rush","darknet","housing","pc-store","delivery"]],
	["Обновления","Updates",["cs-updates"]],
	["Система","System",["settings"]]
]
const Chrome = preload("res://scripts/browser_chrome.gd")
var _chrome: Chrome
var _skins: Dictionary = {}
var _clock_strip: PanelContainer
var _home_button: Button
var game: Control
var state: Dictionary
var tabs: HBoxContainer
var tab_scroll: ScrollContainer
var address: LineEdit
var back: Button
var forward: Button
var reload: Button
var add: MenuButton
var overflow: MenuButton
var _overflow_sites: Array = []
var _overflow_language := ""
var _tab_context: PopupMenu
var _context_site := ""
var _manager: AcceptDialog
var _manager_rows: VBoxContainer
var _manager_help: Label
var _manager_save: Timer
var hint: Label
var _restoring := false
var _signature := ""
var _last_busy := false
var _memory_path := ""
var _last_written := ""
var career_status: Label
var career_badge: TextureRect
var notification_button: Button
var _practice_button: Button
var social_notification_button: Button
var go_button: Button
var skin_shortcut: Button
var calendar_shortcut: Button
var settings_shortcut: Button
var _hint_error := false

# Native drag-and-drop changes only tab order, never the active route.
class TabButton extends Button:
	var browser: Control
	var site_id: String
	var _drop_edge := -1
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed and not disabled:
			browser.call("_show_tab_context",site_id)
			accept_event()
	func _process(_delta: float) -> void:
		var edge := -1
		if get_viewport().gui_is_dragging():
			var pos := get_local_mouse_position()
			if Rect2(Vector2.ZERO,size).has_point(pos) and _can_drop_data(pos,get_viewport().gui_get_drag_data()):
				edge = 0 if pos.x<size.x*0.5 else 1
		if edge!=_drop_edge:
			_drop_edge = edge
			queue_redraw()
	func _draw() -> void:
		if _drop_edge>=0:
			var x := 2.0 if _drop_edge==0 else size.x-2.0
			draw_line(Vector2(x,2),Vector2(x,size.y-2),get_theme_color("marker","BrowserFrame"),3.0,true)
	func _get_drag_data(_position: Vector2) -> Variant:
		if disabled or not is_instance_valid(browser) or browser.call("_busy"):
			return null
		var preview := Label.new()
		preview.text = text
		set_drag_preview(preview)
		return {"browser":browser,"site":site_id}
	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return is_instance_valid(browser) and not disabled and not browser.call("_busy") and data is Dictionary and data.get("browser")==browser and data.get("site") is String and data.get("site")!=site_id
	func _drop_data(position: Vector2, data: Variant) -> void:
		if _can_drop_data(position,data):
			browser.call_deferred("move_tab",str(data["site"]),site_id,position.x>=size.x*0.5)

class TabResizeHandle extends Control:
	var browser: Control
	var site_id: String
	var _dragging := false
	var _hovered := false
	var _start_x := 0.0
	var _start_width := 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(8,38)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_HSIZE
		focus_mode = Control.FOCUS_NONE
		tooltip_text = "Потяни край, чтобы изменить ширину вкладки"
		set_process(false)
		mouse_entered.connect(func():
			_hovered = true
			queue_redraw()
		)
		mouse_exited.connect(func():
			_hovered = false
			queue_redraw()
		)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				if is_instance_valid(browser) and not bool(browser.call("_busy")):
					_dragging = true
					_start_x = get_global_mouse_position().x
					_start_width = float(browser.call("tab_width",site_id))
					set_process(true)
					accept_event()
			elif _dragging:
				_finish_drag()
				accept_event()
		elif event is InputEventMouseMotion and _dragging:
			accept_event()

	func _process(_delta: float) -> void:
		if not _dragging:
			return
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_finish_drag()
			return
		if is_instance_valid(browser):
			var requested := roundi(_start_width+get_global_mouse_position().x-_start_x)
			browser.call("set_tab_width",site_id,requested,false)

	func _finish_drag() -> void:
		if not _dragging:
			return
		_dragging = false
		set_process(false)
		if is_instance_valid(browser):
			browser.call("flush_memory")
		queue_redraw()

	func _draw() -> void:
		var color := get_theme_color("marker" if _dragging else "grip","BrowserFrame")
		if _hovered and not _dragging: color = color.lightened(0.35)
		draw_line(Vector2(size.x*0.5,8),Vector2(size.x*0.5,size.y-8),color,2.0,true)


# Refresh only the local Theme. Browser state (including text focus, history,
# pinned order and in-progress drags) lives on the existing controls.
func _sync_chrome(site: String, page: String) -> void:
	var key := "calendar" if site == "home" and page == "CALENDAR" else site
	var changed := _chrome == null or _chrome.site != key
	if changed:
		if not _skins.has(key):
			_skins[key] = Chrome.new(key,SharedUI.make_theme())
		_chrome = _skins[key]
		theme = _chrome.skin
		add.get_popup().theme = theme
		overflow.get_popup().theme = theme
		_tab_context.theme = theme
		if is_instance_valid(_manager) and _manager.visible: _manager.theme = theme
		_home_button.theme_type_variation = &"BrowserActiveTool" if key == "home" else &"BrowserTool"
		calendar_shortcut.theme_type_variation = &"BrowserActiveTool" if key == "calendar" else &"BrowserTool"
		settings_shortcut.theme_type_variation = &"BrowserActiveTool" if key == "settings" else &"BrowserTool"
		notification_button.theme_type_variation = &"BrowserCurrent" if key == "mail" else &""
	# setup() runs before the persistent clock is added. Bind on the first
	# observed route too, even if it is the very same Home page.
	if not is_instance_valid(_clock_strip):
		_clock_strip = get_node_or_null("../GlobalTimeControls") as PanelContainer
		if not is_instance_valid(_clock_strip): return
	elif not changed:
		return
	_chrome.paint_clock(_clock_strip)

func _button(value: String, tip: String, action: Callable, button: Button = null) -> Button:
	if button==null:
		button = Button.new()
	button.text = value
	button.tooltip_text = tip
	button.custom_minimum_size = Vector2(34,34)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size",SharedUI.TextReadability.CONTROL_TEXT)
	button.pressed.connect(action)
	return button

func _title(site: String) -> String:
	return str(SITES[site][1])

func _tab_title(site: String) -> String:
	return "Жильё" if site=="housing" else _title(site)

func _default(site: String) -> Dictionary:
	var page := str(SITES[site][0])
	return {"page":page,"workspace":site=="faceit","fields":{"social_tab":"LINK_PROFILE","link_public_identity":"you"} if site=="messages" else {}}

func _ensure(site: String) -> void:
	if not state["tabs"].has(site):
		state["tabs"][site] = {"history":[_default(site)],"index":0}
		state["order"].append(site)

# Keep up to ten site tabs in the strip; pinned tabs stay visible and the active tab is promoted when needed.
func visible_sites() -> Array:
	var order: Array = state["order"].filter(func(id): return id!="home")
	var selected: Array = state.get("pinned", []).filter(func(id): return state["tabs"].has(id))
	for id in order:
		if selected.size() >= MAX_VISIBLE_TABS - 1: break
		if not selected.has(id): selected.append(id)
	selected = order.filter(func(id): return selected.has(id))
	if state["active"]!="home" and not selected.has(state["active"]): selected.append(state["active"])
	for id in order:
		if selected.size() >= MAX_VISIBLE_TABS: break
		if not selected.has(id): selected.append(id)
	return selected

# A favorite need not be open yet. In particular, a checkpoint on the
# start page must not forget favorites before "restore all" is used.
static func _clean_pins(raw: Variant) -> Array:
	var pins: Array = []
	if raw is Array:
		for id in raw:
			if id is String and id!="home" and SITES.has(id) and not pins.has(id) and pins.size()<MAX_PINNED_TABS:
				pins.append(id)
	return pins

static func _clean_tab_widths(raw: Variant, opened: Dictionary, pins: Array=[]) -> Dictionary:
	var widths := {}
	if raw is Dictionary:
		for site in raw:
			if not site is String or site=="home" or (not opened.has(site) and not pins.has(site)):
				continue
			var raw_width: Variant = raw[site]
			if (raw_width is int or raw_width is float) and is_finite(float(raw_width)):
				widths[site] = clampi(roundi(float(raw_width)),TAB_WIDTH_MIN,TAB_WIDTH_MAX)
	return widths

func _default_tab_width(site: String) -> int:
	if not SITES.has(site) or not is_instance_valid(game): return TAB_WIDTH_DEFAULT
	var font := get_theme_font("font","Button")
	# Keep auto-sized tabs readable across window resizes. Manual widths win.
	var width := font.get_string_size(_tab_title(site),HORIZONTAL_ALIGNMENT_LEFT,-1,SharedUI.TextReadability.SMALL_CONTROL_TEXT).x
	# Room for the icon, gap, close button (or pin), drag handle and margins.
	return clampi(ceili(width)+84,TAB_WIDTH_DEFAULT,TAB_WIDTH_MAX)

func tab_width(site: String) -> int:
	var widths: Dictionary = state.get("tab_widths",{})
	if not widths.has(site): return _default_tab_width(site)
	return clampi(int(widths[site]),TAB_WIDTH_MIN,TAB_WIDTH_MAX)

func _can_close(site: String) -> bool:
	return site!="home" and state["tabs"].has(site) and not state["pinned"].has(site)

func _busy() -> bool:
	return bool(game.get("match_busy")) or bool(game.get("activity_busy")) or bool(game.get("planner_running"))

func _snapshot() -> Dictionary:
	var page := str(game.get("active_page"))
	var values := {}
	for field in VIEW_FIELDS.get(page,[]):
		if field=="rank_tier": values[field]=RankRoute.tier(game)
		elif field=="scene_section": values[field]=game.get("section_preferences").get("PRO_SCENE","T3")
		elif field=="faceit_season_section": values[field]=game.get("section_preferences").get("FACEIT_SEASON_VIEW","TOP")
		else: values[field] = game.get_meta(field,VIEW_DEFAULTS[field]) if field in META_FIELDS else game.get(field)
	return {"page":page,"workspace":bool(game.get("faceit_workspace")),"fields":values}

func _set_view_field(field: String,value: Variant) -> void:
	if field=="rank_tier": RankRoute.set_tier(game,str(value))
	elif field in ["faceit_season_section","scene_section"]:
		var preferences: Dictionary=game.get("section_preferences")
		preferences["PRO_SCENE" if field=="scene_section" else "FACEIT_SEASON_VIEW"]=value
	elif field in META_FIELDS: game.set_meta(field,value)
	else: game.set(field,value)

# Nested tabs can change without rebuilding the page. Capture them at departure,
# together with the actual scroll offset, before the next site resets controls.
func remember_faceit_view() -> void:
	if _restoring: return
	var site := str(state.get("active",""))
	if not state["tabs"].has(site): return
	var route := _snapshot()
	if _route_site(route)!=site: return
	if bool(route["workspace"]) and not bool(game.call("_faceit_can_resume")): return
	var tab: Dictionary=state["tabs"][site]
	var previous: Dictionary=tab["history"][tab["index"]]
	if previous["page"]!=route["page"] or previous["workspace"]!=route["workspace"]: return
	var scroll := game.get("page_scroll") as ScrollContainer
	route["scroll_y"]=scroll.scroll_vertical if is_instance_valid(scroll) else 0
	tab["history"][tab["index"]]=route

func _route_site(route: Dictionary) -> String:
	if route["workspace"]:
		return "faceit"
	return str(ROUTES.get(route["page"],"home"))

# Called after native page navigation, including links inside the simulated sites.
func observe() -> void:
	if _restoring:
		return
	var route := _snapshot()
	var site := _route_site(route)
	_ensure(site)
	if site=="aim" and state["active"]!="aim":
		state["aim_return"] = state["active"]
	state["active"] = site
	var tab: Dictionary = state["tabs"][site]
	var current: Dictionary = tab["history"][tab["index"]]
	# Only route changes belong in history; filter updates and clock redraws do not.
	var same_profile := true
	if route["page"]=="SCENE":
		# Tiers, mixes and generations have the same site and page ID, but
		# represent distinct destinations for the browser arrows.
		same_profile=current["fields"].get("scene_section","T3")==route["fields"].get("scene_section","T3")
	elif route["page"]=="CLUBS": same_profile=current["fields"].get("club_focus_tag","")==route["fields"].get("club_focus_tag","")
	elif route["page"]=="PROFILE": same_profile=current["fields"].get("profile_id","you")==route["fields"].get("profile_id","you")
	elif route["page"]=="FACEIT":
		# LFG is a separate destination; its redraws are not new history.
		same_profile=(current["fields"].get("faceit_tab","")=="LFG")== (route["fields"].get("faceit_tab","")=="LFG")
	elif route["page"]=="SOCIAL":
		var old_tab := str(current["fields"].get("social_tab",""))
		var new_tab := str(route["fields"].get("social_tab",""))
		same_profile=old_tab==new_tab
		if same_profile:
			if new_tab=="LINK_DM":
				same_profile=current["fields"].get("link_dm_peer","")==route["fields"].get("link_dm_peer","")
			elif new_tab=="LINK_PROFILE":
				same_profile=current["fields"].get("link_public_identity","you")==route["fields"].get("link_public_identity","you")
			elif bool(route["workspace"]) and new_tab in ["FRIENDS","MESSAGES"]:
				same_profile=current["fields"].get("social_contact_id","")==route["fields"].get("social_contact_id","")
	elif route["page"]=="AIM": same_profile=current["fields"].get("aim_tab","")!="PROFILES" and route["fields"].get("aim_tab","")!="PROFILES" or (current["fields"].get("aim_tab","")==route["fields"].get("aim_tab","") and current["fields"].get("aim_platform_profile","you")==route["fields"].get("aim_platform_profile","you"))
	elif route["page"]=="CYBERSHOKE": same_profile=current["fields"].get("dm_tab","")!="PROFILES" and route["fields"].get("dm_tab","")!="PROFILES" or (current["fields"].get("dm_tab","")==route["fields"].get("dm_tab","") and current["fields"].get("dm_platform_profile","you")==route["fields"].get("dm_platform_profile","you"))
	if current["page"]==route["page"] and current["workspace"]==route["workspace"] and same_profile:
		# Native redraws must not erase a saved scroll position on the same
		# route. A different filter/view still starts from its normal position.
		if current.get("fields",{})==route["fields"] and current.has("scroll_y"): route["scroll_y"]=current["scroll_y"]
		tab["history"][tab["index"]] = route
	else:
		_hint_error = false
		tab["history"] = tab["history"].slice(0,int(tab["index"])+1)
		tab["history"].append(route)
		if tab["history"].size()>40:
			tab["history"].pop_front()
		tab["index"] = tab["history"].size()-1
	_update()

# Reopen missing sites without changing the active page or existing history.
# Hidden/overflowed tabs already exist and are not duplicated.
func restore_all_sites() -> bool:
	if _busy(): return false
	var count: int=state["tabs"].size()
	for site in SITES: _ensure(str(site))
	if state["tabs"].size()==count: return false
	_update()
	return true

func open_site(site: String) -> void:
	var legacy_page := "CAREER" if site=="team" else "MARKET" if site=="market" else ""
	if not legacy_page.is_empty():
		game.call("_open_career_page",legacy_page)
		return
	if bool(game.get("planner_running")) and SITES.has(site):
		game.call("_request_planner_site",site)
		return
	if _busy() or not SITES.has(site):
		return
	_ensure(site)
	remember_faceit_view()
	# Clicking the selected tab is not a reload. Preserve live controls, focus,
	# scroll and unsaved form input; the explicit reload button still rebuilds.
	if site==state["active"] and not _hint_error:
		var tab: Dictionary = state["tabs"][site]
		var current: Dictionary=tab["history"][tab["index"]]
		var visible := _snapshot()
		if current["page"]==visible["page"] and current["workspace"]==visible["workspace"] and current["fields"]==visible["fields"]:
			return
	if site=="faceit" and not bool(game.get("faceit_workspace")):
		if not bool(game.call("_faceit_can_resume")):
			game.call("_faceit_enter_site")
			return
		# Restore the last FACEIT route without reauthenticating or resetting account data.
		game.set("room_open",false)
	if site=="aim" and state["active"]!="aim":
		state["aim_return"] = state["active"]
	state["active"] = site
	_restore()

func leave_aim() -> void:
	if _busy():
		return
	var target := str(state.get("aim_return","home"))
	open_site(target if target!="aim" and state["tabs"].has(target) else "home")

func close_site(site: String) -> void:
	# Guard every entry point, including a stale menu action after pinning.
	if _busy() or not _can_close(site):
		return
	state["tabs"].erase(site)
	state["order"].erase(site)
	state["tab_widths"].erase(site)
	if state["active"]==site:
		var remaining: Array=state["order"].filter(func(id): return id!="home")
		state["active"] = str(remaining.back()) if not remaining.is_empty() else "home"
		if remaining.is_empty():
			state["tabs"]["home"]={"history":[_default("home")],"index":0}
		_restore()
	else:
		_update()

func go(step: int) -> void:
	if _busy() or (bool(game.get("faceit_workspace")) and bool(game.get("faceit_login_required"))):
		return
	var tab: Dictionary = state["tabs"][state["active"]]
	remember_faceit_view()
	var next := clampi(int(tab["index"])+step,0,tab["history"].size()-1)
	if next!=int(tab["index"]):
		tab["index"] = next
		_restore()

func refresh() -> void:
	if not _busy():
		game.call("_show_page",str(game.get("active_page")))

func _restore() -> void:
	var tab: Dictionary = state["tabs"][state["active"]]
	var route: Dictionary = tab["history"][tab["index"]]
	_restoring = true
	game.set("faceit_workspace",bool(route["workspace"]))
	game.set("faceit_login_required",bool(route["workspace"]) and not bool(game.call("_faceit_can_resume")))
	for field in VIEW_FIELDS.get(route["page"],[]):
		_set_view_field(field,route["fields"].get(field,VIEW_DEFAULTS[field]))
	game.call("_show_page",str(route["page"]))
	_restoring = false
	var restored := _snapshot()
	# The chooser is a transient gate. Do not overwrite the intended social
	# history entry with the account screen while authentication is pending.
	if bool(route["workspace"]) and (route["page"]=="SOCIAL" or (route["page"]=="FACEIT" and route["fields"].get("faceit_tab","")=="LFG")) and bool(game.get("faceit_login_required")):
		_hint_error=false
		_update()
		return
	if restored["workspace"]==route["workspace"] and restored["page"]==route["page"] and (not bool(restored["workspace"]) or not bool(game.get("faceit_login_required"))):
		var scroll := game.get("page_scroll") as ScrollContainer
		var offset := maxi(0,int(route.get("scroll_y",0)))
		if is_instance_valid(scroll): scroll.set_deferred("scroll_vertical",offset)
		restored["scroll_y"]=offset
	tab["history"][tab["index"]] = restored
	_hint_error = false
	_update()

func _address_entered(raw: String) -> void:
	if _busy():
		return
	var value := raw.strip_edges().to_lower().trim_suffix("/")
	# Only the explicit local host or a short local route is accepted.
	for host in [LOCAL_HOST,"from-faceit-to-legend.local","next-round.local"]:
		if value.begins_with("https://"+host+"/") or value.begins_with("http://"+host+"/"):
			value=value.split("://",false,1)[1]
		if value.begins_with(host+"/"):
			value=value.trim_prefix(host+"/")
			break
	# Resolve old addresses without opening duplicate site tabs.
	if value=="home/profile":
		game.call("_open_career_page","PROFILE")
		return
	if value in ["home/news","home/awards","home/training","team","market","hltv"]:
		value={"home/news":"messages/news","home/awards":"messages/awards","home/training":"aim/training","team":"scene/career","market":"scene/market","hltv":"scene"}[value]
	elif value.begins_with("team/") or value.begins_with("market/") or value.begins_with("hltv/"):
		value="scene/"+value.get_slice("/",1)
	if value=="scene/scene":value="scene/clubs"
	# Keep the persisted site key for old saves and bookmarks.
	if value=="link" or value.begins_with("link/"):
		value="messages"+value.substr(4)
	if value=="anyelo" or value.begins_with("anyelo/"):
		value="darknet"+value.substr(6)
	var parts := value.split("/",false)
	if value.contains(":") or parts.is_empty() or not SITES.has(parts[0]) or parts.size()>2:
		_show_error("Это игровой браузер. Выбери вкладку или нажми «+ Сайты».")
		return
	var site := str(parts[0])
	var page := str(SITES[site][0]) if parts.size()==1 else str(parts[1]).to_upper()
	if not ROUTES.has(page) or (ROUTES[page]!=site and not (site=="faceit" and page in FACEIT_ROUTES)):
		_show_error("Страница не найдена")
		return
	remember_faceit_view()
	_hint_error = false
	address.release_focus()
	# Explicit root navigation opens the FACEIT home. Only an unconfirmed
	# session needs authentication; authorized deep links retain their route.
	if site=="faceit":
		if parts.size()==1 or not bool(game.call("_faceit_can_resume")):
			game.call("_faceit_enter_site",false)
			_update()
			return
		if not bool(game.get("faceit_workspace")):
			game.set("room_open",false)
		game.set("faceit_login_required",false)
	game.set("faceit_workspace",site=="faceit")
	if page=="FACEIT":
		game.set("room_open",false)
	for field in VIEW_FIELDS.get(page,[]):
		_set_view_field(field,VIEW_DEFAULTS[field])
	if site=="messages" and page=="SOCIAL":
		game.set("social_tab","LINK_PROFILE")
	game.call("_show_page",page)
	_update()

func _show_error(message: String) -> void:
	_hint_error = true
	hint.text = message
	hint.show()

func open_inbox() -> void:
	if _busy():
		return
	remember_faceit_view()
	game.set("faceit_workspace",false)
	game.call("_show_page","INBOX")

func open_social_invites() -> void:
	if _busy():
		return
	var c: Dictionary = game.get("career")
	var social: Dictionary = c.get("faceit_social",{})
	var tab := "INVITES" if not social.get("invites",[]).is_empty() or not social.get("duel_offers",{}).is_empty() else "INCOMING"
	if social.get("invites",[]).is_empty() and not social.get("duel_offers",{}).is_empty(): game.set_meta("SocialOffer",1)
	game.call("_open_faceit_social",tab)

func refresh_status(known_unread: int = -1) -> void:
	# Rebind chrome references if a route rebuild detached an older control.
	if not is_instance_valid(career_badge) or not is_ancestor_of(career_badge):
		career_badge = find_child("BrowserCareerLevel",true,false) as TextureRect
	if not is_instance_valid(career_status) or not is_ancestor_of(career_status):
		career_status = find_child("BrowserCareerStatus",true,false) as Label
	if not is_instance_valid(notification_button) or not is_ancestor_of(notification_button):
		notification_button = find_child("BrowserNotifications",true,false) as Button
	if not is_instance_valid(social_notification_button) or not is_ancestor_of(social_notification_button):
		social_notification_button = find_child("BrowserSocialNotifications",true,false) as Button
	if not is_instance_valid(career_status) or not is_instance_valid(notification_button) or not is_instance_valid(social_notification_button):
		return
	var c: Dictionary = game.get("career")
	if c.is_empty():
		return
	var calendar: Dictionary = c.get("calendar",{})
	var pro: Dictionary = c.get("pro_career",{})
	var dynamic: Dictionary = c.get("dynamic_career",{})
	var contract: Dictionary = pro.get("contract",{})
	var team := str(contract.get("tag","Без команды"))
	# FACEIT already shows the signed-in account Elo; the global clock owns time.
	var parts := PackedStringArray([AgeUI.append_caption(str(c.get("player_name","ROOKIE")),c,int(c.get("day",1)),str(game.get("ui_language")))])
	var show_elo := not bool(game.get("faceit_workspace")) or not bool(c.get("faceit_accounts",{}).get("signed_in",true))
	var elo := int(c.get("elo",650))
	if is_instance_valid(career_badge):
		career_badge.visible = show_elo
		if show_elo: LevelBadge.refresh_rating(career_badge,elo)
	if show_elo:
		parts.insert(0,"%d ELO" % elo)
	parts.append(team)
	parts.append("$%d" % int(pro.get("balance",0)))
	parts.append("%s %d%%" % ["Энергия",int(calendar.get("energy",100))])
	parts.append("%s %.0f%%" % ["Мотивация",float(dynamic.get("motivation",70))])
	var status_text := "  ·  ".join(parts)
	if career_status.text!=status_text: career_status.text=status_text
	var social: Dictionary = c.get("faceit_social",{})
	var pending := known_unread
	# The clock already counted the same letters. Other callers still read the
	# current mailbox, without using a persistent cache that could go stale.
	if pending<0:
		pending=0
		var mailbox: Variant = c.get("player_mail",{})
		if mailbox is Dictionary and mailbox.get("messages") is Array:
			for letter in mailbox["messages"]:
				if letter is Dictionary and not bool(letter.get("read",false)) and not bool(letter.get("archived",false)):
					pending += 1
	var mail_text := "Почта"+(" (%d)"%pending if pending>0 else "")
	if notification_button.text!=mail_text: notification_button.text=mail_text
	var social_pending := 0
	if bool(c.get("faceit_accounts",{}).get("signed_in",true)):
		social_pending += social.get("invites",[]).size()+social.get("duel_offers",{}).size()
		var requests: Dictionary=social.get("friend_requests",{})
		for peer in requests:
			var entry: Variant=requests[peer]
			if entry is Dictionary and entry.get("status","")=="INCOMING":
				social_pending += 1
	if social_notification_button.visible!=(social_pending>0): social_notification_button.visible=social_pending>0
	var invitation_text := "Приглашения"+" (%d)"%social_pending
	if social_notification_button.text!=invitation_text: social_notification_button.text=invitation_text

# UI-only state is small, slot-local and never writes/overwrites the career.
# Reject malformed/foreign routes instead of replaying arbitrary properties.
static func sanitize_memory(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.get("version")!=MEMORY_VERSION or not raw.get("tabs") is Dictionary or not raw.get("order") is Array:
		return {}
	var result := {"tabs":{},"order":[],"active":"home","aim_return":"home","tab_widths":{},"catalog_version":clampi(int(raw.get("catalog_version",0)),0,CATALOG_VERSION) if raw.get("catalog_version",0) is int or raw.get("catalog_version",0) is float else 0}
	for site in raw["order"]:
		if not site is String or not SITES.has(site) or result["tabs"].has(site):
			continue
		var saved: Variant = raw["tabs"].get(site)
		if not saved is Dictionary or not saved.get("history") is Array:
			continue
		var history: Array = []
		var index := 0
		var raw_index: Variant = saved.get("index",0)
		var old_index := int(clampf(float(raw_index),0.0,1000000.0)) if (raw_index is int or raw_index is float) and is_finite(float(raw_index)) else 0
		var routes: Array = saved["history"]
		for n in range(maxi(0,routes.size()-40),routes.size()):
			var route: Variant = routes[n]
			if not route is Dictionary or not route.get("page") is String or not route.get("workspace") is bool:
				continue
			var page: String = route["page"]
			var workspace: bool = route["workspace"]
			if site=="faceit" and page=="LIVE": workspace=true
			if not ROUTES.has(page) or (workspace and (site!="faceit" or not page in FACEIT_ROUTES)) or (not workspace and (ROUTES[page]!=site or page=="FACEIT")):
				continue
			var fields := {}
			var saved_fields: Variant = route.get("fields",{})
			if saved_fields is Dictionary:
				for field in VIEW_FIELDS.get(page,[]):
					var value: Variant = saved_fields.get(field,VIEW_DEFAULTS[field])
					var fallback: Variant = VIEW_DEFAULTS[field]
					if fallback is bool and value is bool:
						fields[field]=value
					elif field=="monthly_ladder_month" and (value is int or value is float) and is_finite(float(value)):
						# Absolute calendar month keys exceed 10,000 (2026*12).
						fields[field]=int(clampf(float(value),0.0,120000.0))
					elif fallback is int and (value is int or value is float) and is_finite(float(value)):
						fields[field] = clampi(int(clampf(float(value),-1.0,10000.0)),-1 if field in ["aim_history_index","cs_update_serial"] else 0,6 if field=="social_status_filter" else (2 if field=="dm_server" else 10000))
					elif fallback is String and value is String:
						if VIEW_ENUMS.has(field) and not value in VIEW_ENUMS[field]:
							continue
						if field=="profile_return" and (not ROUTES.has(value) or value=="PROFILE" or (workspace and not value in FACEIT_ROUTES)):
							continue
						fields[field] = value.left(200)
			var clean := {"page":page,"workspace":workspace,"fields":fields}
			var offset: Variant=route.get("scroll_y",0)
			if (offset is int or offset is float) and is_finite(float(offset)):
				clean["scroll_y"]=int(clampf(float(offset),0.0,1000000.0))
			history.append(clean)
			if n<=old_index:
				index = history.size()-1
		if not history.is_empty():
			result["tabs"][site] = {"history":history,"index":index}
			result["order"].append(site)
	if result["tabs"].is_empty():
		return {}
	# Home is a mandatory internal route even when an older/damaged browser
	# sidecar has only non-home tabs. Do not start a session in a missing tab.
	if not result["tabs"].has("home"):
		result["tabs"]["home"]={"history":[{"page":"OVERVIEW","workspace":false,"fields":{}}],"index":0}
		result["order"].push_front("home")
	result["pinned"] = _clean_pins(raw.get("pinned",[]))
	result["tab_widths"] = _clean_tab_widths(raw.get("tab_widths",{}),result["tabs"],result["pinned"])
	var previous: Variant = raw.get("aim_return","home")
	if previous is String and previous!="aim" and result["tabs"].has(previous):
		result["aim_return"] = previous
	return result

static func read_memory(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>262144:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text())!=OK:
		return {}
	return sanitize_memory(parser.data)

func flush_memory() -> void:
	if is_instance_valid(_manager_save): _manager_save.stop()
	if _memory_path.is_empty() or state.is_empty():
		return
	var payload := state.duplicate(true)
	payload["version"] = MEMORY_VERSION
	var serialized := JSON.stringify(payload)
	if serialized==_last_written: return
	# The reader limit is measured in bytes, not Unicode code points.
	# Russian names/searches can occupy more than one UTF-8 byte per character.
	if serialized.to_utf8_buffer().size()>262144: return
	var temp := _memory_path+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file==null:
		return
	file.store_string(serialized)
	file.flush()
	var written:=file.get_error()==OK
	file.close()
	if not written:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(_memory_path))==OK:
		_last_written = serialized

func _update(force: bool = false) -> void:
	if not is_instance_valid(tabs):
		return
	var site: String = state["active"]
	var tab: Dictionary = state["tabs"][site]
	var route: Dictionary = tab["history"][tab["index"]]
	_sync_chrome(site,str(route["page"]))
	var signature := str(state["order"])+str(state["pinned"])+site+str(game.get("ui_language"))
	if force or signature!=_signature:
		_signature = signature
		var visible_order := visible_sites()
		var existing := {}
		for child in tabs.get_children():
			var key := str(child.get_meta("browser_site",""))
			if key.is_empty() or not visible_order.has(key):
				tabs.remove_child(child)
				child.queue_free()
			else:
				existing[key]=child
		# A visible-to-visible switch normally keeps the same overflow sites.
		# Preserve their popup and icons unless its contents actually changed.
		var hidden_sites: Array=[]
		for id in state["order"]:
			if id!="home" and not visible_order.has(id): hidden_sites.append(id)
		var language:=str(game.get("ui_language"))
		if force or _overflow_sites!=hidden_sites or _overflow_language!=language:
			_overflow_language=language
			_overflow_sites=hidden_sites
			var hidden_menu:=overflow.get_popup()
			hidden_menu.clear()
			for i in range(hidden_sites.size()):
				var hidden_id:=str(hidden_sites[i])
				hidden_menu.add_icon_item(SiteArt.icon(hidden_id),_title(hidden_id),i)
			if not hidden_sites.is_empty(): hidden_menu.add_separator()
			hidden_menu.add_item("Управление вкладками и размером…",MANAGE_TABS_ID)
			overflow.visible=true
			overflow.text="Ещё "+str(hidden_sites.size()) if not hidden_sites.is_empty() else "⋯"
			overflow.custom_minimum_size.x=62.0 if not hidden_sites.is_empty() else 30.0
		skin_shortcut.hide()
		for id in visible_order:
			if existing.has(id):
				var retained: HBoxContainer=existing[id]
				var order_index := visible_order.find(id)
				if retained.get_index()!=order_index: tabs.move_child(retained,order_index)
				var paint_key := [site==id,state["pinned"].has(id),tab_width(str(id)),_title(str(id))]
				if not force and retained.get_meta("browser_paint_key",[])==paint_key: continue
				retained.set_meta("browser_paint_key",paint_key)
				retained.custom_minimum_size.x = tab_width(id)
				var retained_button := retained.get_node_or_null("BrowserTab_"+str(id)) as Button
				var retained_close := retained.get_node_or_null("BrowserClose_"+str(id)) as Button
				if is_instance_valid(retained_button):
					retained_button.text=("★ " if state["pinned"].has(id) else "")+_tab_title(id)
					retained_button.tooltip_text=_title(id)+" · Перетащи вкладку или нажми ПКМ для управления"
					retained_button.theme_type_variation = &"BrowserCurrentTab" if site==id else &"BrowserTab"
				if is_instance_valid(retained_close):
					retained_close.visible = _can_close(id)
					retained_close.theme_type_variation = &"BrowserCurrentClose" if site==id else &"BrowserClose"
				continue
			var tab_row := HBoxContainer.new()
			tab_row.name = "BrowserTabRow_"+str(id)
			# The row owns the width: hiding × gives the label the extra
			# space without moving adjacent tabs or the drag handle.
			tab_row.custom_minimum_size.x = tab_width(id)
			tab_row.set_meta("browser_site",str(id))
			tab_row.set_meta("browser_paint_key",[site==id,state["pinned"].has(id),tab_width(str(id)),_title(str(id))])
			tab_row.add_theme_constant_override("separation",0)
			tabs.add_child(tab_row)
			tabs.move_child(tab_row,visible_order.find(id))
			var draggable := TabButton.new()
			draggable.browser = self
			draggable.site_id = str(id)
			var button := _button(("★ " if state["pinned"].has(id) else "")+_tab_title(id),_title(id)+" · Перетащи вкладку или нажми ПКМ для управления",open_site.bind(id),draggable)
			button.custom_minimum_size = Vector2(0,38)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.clip_text=true
			button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			button.icon = GameBrand._texture(GameBrand.COMPACT_PATH) if id=="home" else SiteArt.icon(str(id))
			button.add_theme_constant_override("icon_max_width",26 if id=="home" else 18)
			button.add_theme_constant_override("h_separation",6)
			if id=="messages": LinkVisuals.decorate(button,"LINK",Color("#ba96ff"),19)
			button.theme_type_variation = &"BrowserCurrentTab" if site==id else &"BrowserTab"
			button.name = "BrowserTab_"+str(id)
			tab_row.add_child(button)
			if id!="home":
				var close := _button("×","Закрыть вкладку",close_site.bind(id))
				close.visible = _can_close(id)
				close.custom_minimum_size = Vector2(24,38)
				close.theme_type_variation = &"BrowserCurrentClose" if site==id else &"BrowserClose"
				close.name = "BrowserClose_"+str(id)
				tab_row.add_child(close)
			var resize_handle := TabResizeHandle.new()
			resize_handle.name = "BrowserTabResize_"+str(id)
			resize_handle.browser = self
			resize_handle.site_id = str(id)
			tab_row.add_child(resize_handle)
		_reveal_active_tab.call_deferred()
	if not address.has_focus() and not _hint_error:
		var target_address := LOCAL_HOST+"/"+("link" if site=="messages" else "hltv" if site=="scene" else "anyelo" if site=="darknet" else site)
		if site=="home" and route["page"]=="OVERVIEW":
			target_address=""
			if address.placeholder_text!="Выбери сайт или введи его адрес": address.placeholder_text="Выбери сайт или введи его адрес"
		elif route["page"]!=SITES[site][0]:
			target_address += "/"+str(route["page"]).to_lower()
		if address.text!=target_address: address.text=target_address
	if not _hint_error:
		hint.hide()
	refresh_status()
	_set_enabled()

func _reveal_active_tab() -> void:
	if not is_instance_valid(tab_scroll) or not is_instance_valid(tabs): return
	var active := tabs.find_child("BrowserTab_"+str(state.get("active","home")),true,false) as Control
	if is_instance_valid(active) and active.is_inside_tree(): tab_scroll.ensure_control_visible(active.get_parent() as Control)

func _set_enabled() -> void:
	var busy := _busy()
	if busy:
		if is_instance_valid(_manager): _manager.hide()
		if is_instance_valid(_tab_context): _tab_context.hide()
	var tab: Dictionary = state["tabs"][state["active"]]
	back.disabled = busy or int(tab["index"])==0
	forward.disabled = busy or int(tab["index"])>=tab["history"].size()-1
	var busy_hint := "Заверши текущую активность."
	if is_instance_valid(_home_button):
		_home_button.disabled=busy
		SharedUI.set_button_hint(_home_button,busy_hint,"Стартовая страница")
	SharedUI.set_button_hint(back,busy_hint if busy else "Нет предыдущей страницы.","Назад")
	SharedUI.set_button_hint(forward,busy_hint if busy else "Нет следующей страницы.","Вперёд")
	reload.disabled = busy
	SharedUI.set_button_hint(reload,busy_hint,"Обновить страницу")
	add.disabled = busy
	SharedUI.set_button_hint(add,busy_hint,"Открыть сайт или восстановить все вкладки")
	overflow.disabled = busy
	SharedUI.set_button_hint(overflow,busy_hint,"Остальные открытые вкладки")
	address.editable = not busy
	address.tooltip_text = busy_hint if busy else "Внутренний адрес сайта в " + GameBrand.TITLE
	go_button.disabled = busy
	SharedUI.set_button_hint(go_button,busy_hint,"Перейти")
	skin_shortcut.disabled = busy
	SharedUI.set_button_hint(skin_shortcut,busy_hint,"Открыть торговую площадку скинов")
	calendar_shortcut.disabled = busy
	SharedUI.set_button_hint(calendar_shortcut,busy_hint,"Календарь карьеры")
	settings_shortcut.disabled = busy
	SharedUI.set_button_hint(settings_shortcut,busy_hint,"Настройки интерфейса")
	if is_instance_valid(_practice_button):
		_practice_button.disabled=busy
		SharedUI.set_button_hint(_practice_button,busy_hint,"Характеристики и проба CYBERSHOKE · правки применяются после подтверждения")
	notification_button.disabled = busy
	SharedUI.set_button_hint(notification_button,busy_hint,"Входящие письма")
	social_notification_button.disabled = busy
	SharedUI.set_button_hint(social_notification_button,busy_hint,"Заявки и приглашения FACEIT")
	for node in tabs.find_children("*","Button",true,false):
		node.disabled = not node.visible or (busy and not (bool(game.get("planner_running")) and str(node.name).begins_with("BrowserTab_")))

func _process(_delta: float) -> void:
	if is_instance_valid(game) and _busy()!=_last_busy:
		_last_busy = _busy()
		_set_enabled()
