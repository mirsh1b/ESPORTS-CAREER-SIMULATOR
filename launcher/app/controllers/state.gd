extends Control

const Login = preload("res://account_login.gd")
const AccountsPage = preload("res://accounts_page.gd")
const ReleaseInfo = preload("res://account_release_info.gd")
const Auth = preload("res://account_auth.gd")
const Remember = preload("res://remembered_account.gd")
const BuildInfo = preload("res://build_info.gd")
const News = preload("res://release_news.gd")
const Playtime = preload("res://playtime.gd")
const Maintenance = preload("res://maintenance.gd")
const U = preload("res://updater.gd")
const SelfUpdate = preload("res://self_update.gd")
const SelfCleanup = preload("res://self_update_cleanup.gd")
const GameCache = preload("res://game_cache.gd")
var game_cache := GameCache.new()
const Build = preload("res://build_version.gd")
const PatchData = preload("res://patch_data.gd")
const WindowsGameProcess = preload("res://windows_game_process.gd")
const NativeHTTP = preload("res://native_http.gd")
const LauncherHome = preload("res://ui/launcher_home/launcher_home.gd")
const Glyph = preload("res://ui/launcher_home/glyphs.gd")
const HomeScene = preload("res://ui/launcher_home/launcher_home.tscn")
const Style = preload("res://ui/launcher_style.gd")
const ACCENT := Style.ACCENT
const WHITE := Style.WHITE
const MUTED := Style.MUTED
const GREEN := Style.GREEN
# Controllers replace complete manifests on install, rollback and refresh.
# Cache validity for presentation only. Disk operations and launch always
# validate their own inputs, including the full patch index and file hashes.
var local_display_ok := false
var remote_display_ok := false
var remote_source: Dictionary = {}
var _local: Dictionary = {}
var local: Dictionary:
	get: return _local
	set(value):
		remote_source={}
		_local=value
		local_display_ok=U.valid(value)
var _remote: Dictionary = {}
var remote: Dictionary:
	get: return _remote
	set(value):
		remote_source={}
		_remote=value
		remote_display_ok=U.valid(value)

# Only called with the private, fully validated worker snapshot. Retain the
# identity of its source until either manifest is replaced.
func accept_remote(source: Dictionary, snapshot: Dictionary) -> void:
	_remote=snapshot
	remote_display_ok=true
	remote_source=source

var account_release_info: ReleaseInfo
var busy := false
var online := false
var auto_update := true
var auto_retry_at_ms := 0
const AUTO_INSTALL_RETRY_MS := 300000
var game_pid := -1

# ShellExecute fallback has no Godot-owned process handle. Lock patching until
# the player explicitly confirms that the game is closed.
var direct_game_open := false
var direct_launch_offered := false
var launching := false
var launch_serial := 0
var launch_started_ms := 0
var launch_poll_ms := 0
var game_ready := false
var launch_cancelled := false
var recovery_button: Button
const LAUNCH_SLOW_MS := 15000
var launch_worker: Thread
var launch_session := ""
var _practice_login := false
var native_game_pid := -1
var migration_worker: Thread
var disk_worker: Thread
var storage_worker: Thread
var playtime_worker: Thread
var playtime_label: Label
var career_rank_icon: TextureRect
var career_elo_label: Label
var career_rank_label: Label
var career_refresh_at_ms := 0
var career_rank_level := -1
var playtime_next_ms := 0
const GAME_LOG := "user://game-startup.log"
var http: HTTPRequest
var play: Button
var repair: Button
var status: Label
var progress: ProgressBar
var percent: Label
var details: Label
var installed_label: Label
var available_label: Label
var installed_date_label: Label
var available_date_label: Label
var artem_available_label: Label
var soul_available_label: Label
var launcher_home: LauncherHome
var news_title: Label
var news_body: Label
var news_meta: Label
var news_excerpt: Label
var transfer_hint: Label
var news_cache: Dictionary = {}
var news_page := 0
var news_signature := ""
var news_content: Control
var overlay: Panel
var nav: Array[Button] = []
var start_ms := 0
var speed_sample_ms := 0
var speed_sample_bytes := 0
var speed_mbps := 0.0
var download_done := 0
var download_total := 0
var downloading := false
var patch_active := false
var patch_pause_requested := false
var manual_self_pending := false
var patch_self_probe_running := false
var self_retry_at_ms := 0
var range_jobs: Array[Dictionary] = []
var range_successes := 0
var settings: Dictionary = {}
var apartment_button: Button
var apartment_menu: PopupMenu
var pinned_commit := ""
var selected_tab := 0
var check_button: Button
var update_button: Button
var checking_remote := false
var pending_patch: Dictionary = {}
var discard_patch: Button
var tab_status: Label
var switch_button: Button
var self_button: Button
var self_version: Label
var self_remote: Dictionary = {}
var auto_self := true
const GAME_CHECK_SECONDS := ReleaseInfo.LIVE_SECONDS
const SELF_CHECK_INTERVAL_MS := 5000
var last_self_check_ms := -SELF_CHECK_INTERVAL_MS
var self_toggle: CheckButton
var self_status := ""
var preauth_open := false
var preauth_busy := false
var preauth_timer: Timer
var self_handoff_view: Dictionary={}
var preauth_login_screen: Login
var self_cleanup_done := false
const DOWNLOAD_LOG := "user://downloads.log"
var last_download_error := ""
var curl_download_path := ""
var native_http: NativeHTTP
var prefer_native := false

# Same thresholds as scripts/faceit_level_badge.gd and faceit_rules.gd.
static func career_level(elo: int) -> int:
	var limits: Array[int]=[500,750,900,1050,1200,1350,1530,1750,2000,2150,2385,2620,2855,3000,3235,3470,3705,3940,4175]
	for i in range(limits.size()):
		if elo<=limits[i]: return i+1
	return 20
