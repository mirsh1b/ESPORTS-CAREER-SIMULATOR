extends Control

const ClockRates = preload("res://scripts/clock/rates.gd")
const CareerColors = preload("res://scripts/career_ui/colors.gd")
const CareerShell = preload("res://scripts/career_ui/shell.gd")
const RestDialog = preload("res://scripts/calendar/rest_dialog.gd")
const MonthView = preload("res://scripts/calendar/month_view.gd")
const RoleDialog = preload("res://scripts/faceit/role_dialog.gd")
const IncidentDialog = preload("res://scripts/faceit/incident_dialog.gd")
const QueueView = preload("res://scripts/faceit/queue_view.gd")
const MatchBoard = preload("res://scripts/faceit/match_board.gd")
const MatchRoomView = preload("res://scripts/faceit/match_room.gd")
const TrainingView = preload("res://scripts/training/training_view.gd")
const PageRouter = preload("res://scripts/career_ui/page_router.gd")
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const Motion = preload("res://scripts/ui_motion.gd")
const DMProgress = preload("res://scripts/dm_progress.gd")
const MorningSkipSpeed = preload("res://scripts/morning_skip_speed.gd")
const LiveCenter = preload("res://scripts/faceit_live_center.gd")
const ProfileLiveMatch = preload("res://scripts/profile_live_match.gd")
const AgeUI = preload("res://scripts/player_age_ui.gd")
const Broadcast = preload("res://scripts/matchroom_broadcast.gd")
const MatchAnalysis = preload("res://scripts/match_analysis.gd")
const Memories = preload("res://scripts/career_memories.gd")
const PlayerMail = preload("res://scripts/player_mail.gd")
const CareerNetwork = preload("res://scripts/career_network.gd")
const MailUI = preload("res://scripts/player_mail_ui.gd")
var mail_filter := "ALL"
var mail_selected := 0
var mail_page := 0
var mail_notice := ""
var mail_query := ""
var mail_sort := 0
var mail_category := 0
const PartySessions = preload("res://scripts/party_sessions.gd")
const CaptainLFG = preload("res://scripts/faceit_party_recruitment.gd")
const NPCActivity = preload("res://scripts/npc_activity.gd")
const SharedQueue = preload("res://scripts/shared_faceit_queue.gd")
const Chronicle = preload("res://scripts/npc_career_history.gd")
const MemoryWatch=preload("res://scripts/runtime_memory_watch.gd")
const MemoryNativeIcons=preload("res://scripts/ui_native_icons.gd")
const MemoryBrowserArt=preload("res://scripts/browser_site_art.gd")
const MemoryPortraits=preload("res://scripts/player_portraits.gd")
const MemoryDMArt=preload("res://scripts/dm_loadout_art.gd")
var memory_watch: MemoryWatch
const Respect = preload("res://scripts/player_respect.gd")
const CareerAction = preload("res://scripts/career/match_action.gd")
const ProLiveUI = preload("res://scripts/pro_live_match_ui.gd")
const CyberDesign = preload("res://scripts/cyber_design.gd")
const VisualKit = preload("res://scripts/ui_visuals.gd")
const ExitDialogUI = preload("res://scripts/exit_dialog.gd")
const CareerModal = preload("res://scripts/career_modal.gd")
const BrowserShell = preload("res://scripts/browser_shell.gd")
var browser_shell: VBoxContainer
var browser_state := {}
var cyber_dashboard_script
var cyber_dashboard_checked := false
const ContractsWorkspace = preload("res://scripts/contracts_workspace.gd")
const CyberCareer = preload("res://scripts/cyber_career_ui.gd")
const DynamicCareer = preload("res://scripts/dynamic_career.gd")
const BuildInfo = preload("res://scripts/build_info.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const RecoveryMeter = preload("res://scripts/recovery_meter.gd")
const GameData = preload("res://scripts/game_data.gd")
const MatchSimulator = preload("res://scripts/match_simulator.gd")
const ComputeScheduler = preload("res://scripts/compute_scheduler.gd")
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const MatchIncidents = preload("res://scripts/match_incidents.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const FaceitAccounts = preload("res://scripts/faceit_accounts.gd")
const LinkConnections = preload("res://scripts/link_faceit_connections.gd")
const BoostEvidence = preload("res://scripts/identity_boost_evidence.gd")
const FaceitPortal = preload("res://scripts/faceit_portal.gd")
const FaceitPalette = preload("res://scripts/ui_neutral_palette.gd")
const CareerSettings = preload("res://scripts/career_ui/settings.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const RoleChoice = preload("res://scripts/role_choice.gd")
var role_choice_window: Window
const MatchmakingDesign = preload("res://scripts/faceit_matchmaking_design.gd")
const ProCareer = preload("res://scripts/pro_career.gd")
const ClubMarket = preload("res://scripts/club_market.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const GameSettings = preload("res://scripts/game_settings.gd")
const VisualAssets = preload("res://scripts/visual_assets.gd")
const PlayerProfile = preload("res://scripts/player_profile.gd")
const CareerProgress = preload("res://scripts/career_progress.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Planner = preload("res://scripts/career_planner.gd")
const PlannerUI = preload("res://scripts/career_planner_ui.gd")
const CalendarUI = preload("res://scripts/calendar_ui.gd")
const CalendarToday = preload("res://scripts/calendar_today_ui.gd")
const MonthUI = preload("res://scripts/calendar_month_ui.gd")
const CalendarJournal = preload("res://scripts/calendar_journal_ui.gd")
const AimUI = preload("res://scripts/aim_hub_ui.gd")
const AimDevelopmentUI = preload("res://scripts/aim_development_ui.gd")
const AimTrainingBoard = preload("res://scripts/aim_training_board.gd")
const DM = preload("res://scripts/cybershoke.gd")
const DMUI = preload("res://scripts/cybershoke_ui.gd")
const ProfileHover = preload("res://scripts/profile_hover.gd")
var dm_tab := "SERVERS"
var dm_server := 0
var dm_weapon := "AK-47"
var dm_style := "BALANCED"
var dm_notice := ""
var dm_waiting := false
var dm_stop := false
var dm_paused := true
var dm_speed := 1.0
var dm_lag_seconds := 0.0
var aim_mode := "RIFLE"
var aim_tab := "DUELS"
var aim_cup_id := ""
var aim_history_filter := "ALL"
var aim_history_index := -1
var aim_history_page := 0
var aim_return_page := "OVERVIEW"
var aim_notice := ""
var aim_opponent := ""
var aim_ranked_searching := false
var aim_search_intent: Dictionary = {}
var aim_cancel_requested := false
var aim_busy_ids: Array = []
var aim_live_session: Dictionary = {}
const FaceitRules = preload("res://scripts/faceit_rules.gd")
const SocialDialogue = preload("res://scripts/social_dialogue.gd")
const FaceitUI = preload("res://scripts/faceit_ui.gd")
const Roles = preload("res://scripts/role_system.gd")
const Tournaments = preload("res://scripts/tournaments.gd")
const TournamentUI = preload("res://scripts/tournament_ui.gd")
const Awards = preload("res://scripts/annual_awards.gd")
var faceit_award_season := 0
var awards_year := 0
const LiveFaceit = preload("res://scripts/live_faceit.gd")
const BG := InterfaceUI.BG
const SIDEBAR := InterfaceUI.SIDEBAR
const PANEL := InterfaceUI.PANEL
const PANEL_ALT := InterfaceUI.PANEL_ALT
const LINE := InterfaceUI.LINE
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const FAINT := InterfaceUI.FAINT
const ACCENT := InterfaceUI.ACCENT
const ACCENT_DARK := InterfaceUI.ACCENT_DARK
const RED := CareerColors.RED
const BLUE := CareerColors.BLUE
var career: Dictionary = {}
var live_world := LiveFaceit.new()
var live_watch := ""
var live_filter := "ALL"
var startup_complete := false
var overview_complete := false
var market_initialized := false
var startup_stage := "Reading career save"
var page_fade: Tween
var rendered_motion_route: Array = []
var map_cards: Array[Button] = []
var map_picker_ref: OptionButton
var active_page := "OVERVIEW"
var selected_map := "MIRAGE"
var page_container: VBoxContainer
var fixed_page_bar: VBoxContainer
var page_sections: Dictionary = {}
var page_section_buttons: Dictionary = {}
var section_preferences: Dictionary = {}
var section_key := ""
var top_title: Label
var career_status_label: Label
var nav_buttons: Dictionary = {}
var page_scroll: ScrollContainer
var find_match_button: Button
var match_status_label: Label
var queue_count_label: Label
var queue_console: Dictionary = {}
var match_busy := false
var activity_busy := false
var activity_name := ""
var activity_progress := 0
var activity_return_page := ""
var pro_live_session: Dictionary = {}
var pro_live_stage := ""
var pro_live_skip_requested := false

# Ordinary career time, not the independent DM/ROOM/Next Morning clocks.
var _max_pacing := preload("res://scripts/calendar/max_clock_pacing.gd").new()
const MorningStopButton = preload("res://scripts/morning_stop_button.gd")
var morning_stop_button: MorningStopButton
var _morning_requested := false
var _morning_cancel := false
var _morning_rearm_at := 0
var morning_speed := 1.0

# Presentation only: never write interpolated minutes into the career.
var morning_start_stamp := -1
var morning_target_stamp := -1
var morning_committed_stamp := -1
var morning_display_stamp := -1.0
var morning_motion := MorningSkipSpeed.new()
var morning_last_drawn := -1

# Optional wall-time diagnostics. No probe writes or timers when disabled.
var _morning_ui_trace: Dictionary = {}
var clock_running := false
var clock_speed := 1.0
var clock_step_active := false
var _player_boundary_pending := false

# A user action gets a rendered frame before any new world step or full redraw.
var clock_input_frame := -1
var global_clock_status: Label
var global_calendar_button: Button
var clock_toggle_buttons: Array[Button] = []

# Embedded arena buttons and the active DM top row share a keyboard-focus
# registry. Ordinary and room top rows are managed independently.
var clock_speed_buttons: Array[Button] = []
var clock_sleep_buttons: Array[Button] = []
var morning_speed_buttons: Array[Button] = []
var clock_accumulator := 0.0
var autosave_interval_minutes:=GameSettings.DEFAULT_AUTOSAVE_INTERVAL_MINUTES
var next_autosave_ms := 0
var _autosave_after_frame := -1
var close_requested := false
var closing_career := false
var _close_save_failed := false
var _returning_to_menu := false
var _quit_after_return := false
var _return_checkpoint_ready := false
var _stay_after_exit_save := false
var exit_dialog: CanvasLayer
var menu_return_confirmation: CanvasLayer
var close_restore_valid := false
var close_restore_clock_running := false
var close_restore_clock_accumulator := 0.0
var close_restore_room_paused := true
var clock_refresh_due := false
var clock_refresh_not_before := 0
var last_live_refresh := 0
var live_page_bucket := -1
var live_page_day := -1
var live_page_match_serial := -1
var live_page_refreshing := false
const LIVE_PAGE_MIN_MS := 750

# Keep automatic play dashboard rebuilds separate from cheap live counters.
const FACEIT_PLAY_REFRESH_MS := 1800
var _ui_stall_last_log: Dictionary = {}
var cyber_layout_band := -1
var cyber_resize_queued := false
var calendar_status_label: Label
var calendar_progress_label: Label
var calendar_energy_bar: Range
var calendar_condition_label: Label
var calendar_fatigue_bar: ProgressBar
var calendar_strain_meter: VBoxContainer
var faceit_strain_meter: VBoxContainer
var calendar_dashboard: Dictionary = {}
var calendar_week_offset := 0
var planner_day := 1
var planner_days := 0
var planner_start_day := 0
var planner_started_usec := 0
var planner_start_minute := 0
var planner_seconds_per_day := 0.0
var planner_target_day := 0
var planner_step_name := ""
const PLANNER_DISPLAY_INTERVAL_MS := 125
var planner_committed_stamp := -1
var planner_display_epoch := 0
var planner_display_last_ms := -1
var planner_drafts: Dictionary = {}
var planner_running := false
var planner_profile: Dictionary = {}
var planner_pending_page := ""
var planner_pending_site := ""
var planner_cancel := false
var calendar_start_stamp := ""
var room_quick_sim := false
var incident_window: Control
var incident_waiting := false
var incident_event: Dictionary = {}
var incident_answer := ""
var match_status := ""
var party_ids: Array = []

# Transient, per-member patience. No idle group is a permanent NPC reservation.
var party_idle: Dictionary = {}

# Transient like the existing lobby membership; never resurrect a stale party on reload.
var npc_party_host: Dictionary = {}
const NpcPartyDecisions = preload("res://scripts/npc_party_decisions.gd")
const NpcPartySession = preload("res://scripts/faceit/npc_party_session.gd")
var social_contact_id := ""
var social_notice := ""
var match_friend_notice := ""
var social_filter := ""
var social_tab := "FRIENDS"
var link_dm_peer := ""
var social_status_filter := 0
var social_drafts: Dictionary = {}
var social_presence_signature := ""
var social_show_inquiry := false
var pending_lobby: Dictionary = {}
var room_result: Dictionary = {}
var room_open := false
var room_round := 0
var room_score_label: Label
var room_phase_label: Label
var accept_dialog: ConfirmationDialog
var ladder_page := 0
var vote_map: OptionButton
var profile_id := "you"
var profile_tab := "FACEIT"
var faceit_tab := "PLAY"

# Website entry requires confirmation without deleting the selected saved account.
var faceit_login_required := false

# A successful local login belongs to this career scene, not a browser tab.
var faceit_session_confirmed := false

# Session ownership is independent of the currently displayed FACEIT page.
const FACEIT_PAGES := ["FACEIT","PROFILE","LADDER","STATS","SOCIAL","LIVE","FACEIT_SEASON","FACEIT_MONTHLY"]
var faceit_workspace := false
var faceit_sidebar: ScrollContainer
var faceit_top: HBoxContainer
var career_sidebar: ScrollContainer
var career_top: HBoxContainer
var shell_background: ColorRect
var shell_sidebar: PanelContainer
var shell_topbar: PanelContainer
var profile_return := "LADDER"
var profile_return_scroll := 0
var ladder_filter := "ALL"
var ladder_sort := "ELO"
var ladder_sort_ascending := false
var ladder_search := ""
var stats_page := 0
var cs_update_tab := "NOTES"
var cs_update_serial := -1
var ui_language := "ru"
var ui_scale := InterfaceUI.SCALE_DEFAULT
var animate_pages := true
var preferences_path := InterfaceUI.PREFS_PATH
var settings_path := GameSettings.PATH
var scoreboard_sort := "KILLS"
var scoreboard_ascending := false
var queue_generation := 0
var queue_clock_advancing := false
var queue_cancel_pending := false
var queue_cancel_refresh := true
var queue_search_info: Dictionary = {}
var queue_decline_note := ""
var match_pacing_scale := 1.0 # Regression tests can accelerate waits without changing the state machine.
const REST_SPEEDS := RestDialog.REST_SPEEDS
var rest_speed := 0 # No artificial timer at maximum speed.
var room_stage := "WARMUP"
var role_selecting := false
var requested_role := "ENTRY"
var requested_ct := ""
var insist_role := false
var role_preview: Dictionary = {}
var negotiation_context: Dictionary = {}
const Negotiation = preload("res://scripts/role_negotiation.gd")
var room_note_label: Label
var room_position_label: Label
var room_simulator: MatchSimulator
var room_paused := false
var room_speed := 1.0
var room_tactic := "AUTO_META"
var room_buy := "AUTO"
var room_pause_button: Button
var room_economy_label: Label
var room_cells: Array = []
var room_rows: Array[Control] = []
var room_journal: TextEdit
var room_journal_round := -1
var room_timeline: GridContainer
var room_timeline_round := -1
var room_details_open := false
const SEARCH_STEP_MINUTES := SharedQueue.POLL_MINUTES
const SEARCH_LIMIT_MINUTES := SharedQueue.MAX_WAIT_MINUTES
const MatchOffer = preload("res://scripts/faceit/match_offer.gd")
const ACCEPT_SECONDS := MatchOffer.ACCEPT_SECONDS
const WARMUP_SECONDS := 4.0
const ROUND_SECONDS := 1.0
const BREAK_SECONDS := 3.0
const FACEIT_ORANGE := CareerColors.FACEIT_ORANGE
var startup_finished := false
var startup_progress := 0
var aim_navigation := preload("res://scripts/aim/navigation.gd").new(self)
var aim_duels := preload("res://scripts/aim/duels.gd").new(self)
var aim_cups := preload("res://scripts/aim/cups.gd").new(self)
var dm_lobby := preload("res://scripts/dm/lobby.gd").new(self)
var dm_coaching := preload("res://scripts/dm/coaching.gd").new(self)
var dm_session := preload("res://scripts/dm/session.gd").new(self)
var clock_controls := preload("res://scripts/clock/controls.gd").new(self)
var clock_advance := preload("res://scripts/clock/advance.gd").new(self)
var clock_idle := preload("res://scripts/clock/idle.gd").new(self)
var clock_playback := preload("res://scripts/clock/playback.gd").new(self)
var clock_display := preload("res://scripts/clock/display.gd").new(self)
var clock_morning := preload("res://scripts/clock/morning.gd").new(self)
