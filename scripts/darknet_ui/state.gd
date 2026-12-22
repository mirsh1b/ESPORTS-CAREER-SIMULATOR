extends VBoxContainer

const UISizes = preload("res://scripts/interface_ui.gd")
const SharedUI = preload("res://scripts/interface_ui.gd")
const Data = preload("res://scripts/darknet_preview.gd")
const Trade = preload("res://scripts/darknet_trade.gd")
const Service = preload("res://scripts/darknet_service.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Market = preload("res://scripts/faceit_account_market.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const ContractView = preload("res://scripts/darknet_contract_panel.gd")
const DuoTimeline = preload("res://scripts/darknet_duo_timeline.gd")
const DuoStyle = preload("res://scripts/darknet_duo_style.gd")
const DuoChart = preload("res://scripts/darknet_contract_chart.gd")
const Room = preload("res://scripts/darknet_contract_room.gd")
const FinanceChart = preload("res://scripts/darknet_finance_chart.gd")
const MarketStatus = preload("res://scripts/darknet_market_status.gd")
const Dates = preload("res://scripts/career_dates.gd")
const BG := Color("#090e19")
const PANEL := Color("#111b2b")
const RAISED := Color("#1b2a40")
const EDGE := Color("#30435e")
const RED := Color("#ff7d98")
const MARKET_ACCENT := Color("#ff799c")
const TEXT := Color("#f5f3fc")
const MUTED := Color("#b1c2db")
const GREEN := Color("#63e4bf")
const PAGE_SIZE := 8
const AMBER := Color("#eab875")
const JOB_PAGE_SIZE := 6
var host: Control
var desktop
var c: Dictionary
var section := "market"
var selected := ""
var page := 0
var min_elo := Market.MIN_SALE_ELO
var max_elo := 10000
var max_price := 10000000
var needle := ""
var ascending := false
var notice := ""
var _service_pending := false
var form_account := ""
var root_body: VBoxContainer
var boost_mode := "customer"
var duo_view := "contract"
var duo_directory_page := 0
var duo_history_page := 0
var duo_history_filter := "all"
var job_page := 0
var job_sort := 0
var job_eligible := false
var draft_elo := -1
var draft_name: Variant=null
var name_pick:=0
var editing_profile := false

# Decorative links are drawn only on resize, behind the header controls.
var manual_order := true
var market_sort := 0
var finance_year := ""
var finance_month := 0
var live_form_refresh := Callable()
static var _platform_theme: Theme

static func platform_theme() -> Theme:
	if _platform_theme!=null: return _platform_theme
	var t := SharedUI.make_theme().duplicate(true) as Theme
	SharedUI.apply_control_skin(t,BG,PANEL,EDGE,RED,TEXT,MUTED)
	for state in ["normal","hover","pressed","disabled"]:
		t.set_stylebox(state,"OptionButton",SharedUI.surface(RAISED,RED if state=="hover" else EDGE,6))
	_platform_theme=t
	return t


static func open_site(ui: Control) -> void:
	if ui.get("top_title") is Label:ui.top_title.text="AnyELO"
	var site = load("res://scripts/darknet_ui.gd").new()
	site.name = "DarknetPage"
	ui.page_container.add_child(site)
	site.setup(ui)
