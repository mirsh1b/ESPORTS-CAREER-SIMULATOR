extends Node

# The router and clock must share the same lazy references. One eager
# dependency would pull an entire site into the overview. Cache only
# scripts, never an instance of a page or any data from a career.
const FACEIT:="res://scripts/faceit_ui.gd"
const QUEUE:="res://scripts/faceit/queue_view.gd"
const DM:="res://scripts/cybershoke_ui.gd"
const AIM:="res://scripts/aim_hub_ui.gd"
const TEAMS:="res://scripts/hltv_teams/controller.gd"
const STATS:="res://scripts/stats_ui.gd"
const DARKNET:="res://scripts/darknet_ui.gd"
const RANKING:="res://scripts/hltv_teams/heritage/ranking.gd"
const SETTINGS:="res://scripts/career_ui/settings.gd"
const OBSERVER:="res://scripts/dm_view/arena.gd"
const IMPACTS:="res://scripts/dm_view/impact_layer.gd"
const FACEIT_REPORTS_UI:="res://scripts/faceit_reports_ui.gd"
const CLUB_MARKET_UI:="res://scripts/club_market_ui.gd"
const TOURNAMENT_UI:="res://scripts/tournament_ui.gd"
const PRO_STATS_UI:="res://scripts/pro_stats_ui.gd"
const CASE_RUSH:="res://scripts/case_rush.gd"
const SKIN_MARKET_UI:="res://scripts/skin_market_ui.gd"
const PLAYER_MAIL_UI:="res://scripts/player_mail_ui.gd"
const PC_STORE_PAGE:="res://scripts/pc_store_page.gd"
const HOUSING_PAGE:="res://scripts/housing_page.gd"
const FACEIT_MONTHLY_LADDER_UI:="res://scripts/faceit_monthly_ladder_ui.gd"
const GRANI:="res://scripts/grani/page.gd"
const DELIVERY:="res://scripts/delivery/page.gd"
const CYBER_CAREER_UI:="res://scripts/cyber_career_ui.gd"
const AWARDS_UI:="res://scripts/awards_ui.gd"
const PERSONAL_NEWS:="res://scripts/personal_news.gd"
const TRAINING_VIEW:="res://scripts/training/training_view.gd"
const CS_UPDATES_UI:="res://scripts/cs_updates_ui.gd"
const SCRIMS_UI:="res://scripts/scrims_ui.gd"
const LINK_SECTIONS:="res://scripts/link_sections.gd"
const SITES:=[QUEUE,AIM,STATS,DM,FACEIT_REPORTS_UI,FACEIT,TEAMS,RANKING,DARKNET,SETTINGS,OBSERVER,IMPACTS,
	CLUB_MARKET_UI,TOURNAMENT_UI,PRO_STATS_UI,
	CASE_RUSH,SKIN_MARKET_UI,PLAYER_MAIL_UI,
	PC_STORE_PAGE,HOUSING_PAGE,FACEIT_MONTHLY_LADDER_UI,
	GRANI,DELIVERY,CYBER_CAREER_UI,
	AWARDS_UI,PERSONAL_NEWS,TRAINING_VIEW,
	CS_UPDATES_UI,SCRIMS_UI,LINK_SECTIONS]
static var _scripts: Dictionary={}
static var _pending: Dictionary={}
var _next:=0

static func _finish_request(path: String) -> void:
	var worker: Thread=_pending[path]
	_pending.erase(path)
	var site:=worker.wait_to_finish() as Script
	if site!=null: _scripts[path]=site

static func _view(path: String) -> Variant:
	if path in _pending: _finish_request(path)
	if not _scripts.has(path): _scripts[path]=load(path)
	return _scripts[path]

static func can_prefetch() -> bool:
	return not OS.has_feature("web") and OS.get_processor_count()>=4 and int(OS.get_memory_info().get("available",0))>=2*1024*1024*1024

# Queue the landing pages and ladder first. Keep 3D maps and effects
# behind the tabs, so the server list can open without an observer.
# An early click consumes the same request. Never construct UI on a worker.
func _process(_delta: float) -> void:
	# Godot 4.8 leaves RefCounted objects behind when preloading these
	# script graphs via load_threaded_request. Own and join a single low
	# priority loader instead. Only the main thread touches either cache.
	if not _pending.is_empty():
		var active: String=_pending.keys()[0]
		var worker: Thread=_pending[active]
		if worker.is_alive(): return
		_finish_request(active)
	if _next>=SITES.size() or not can_prefetch():
		queue_free()
		return
	var path: String=SITES[_next]
	_next+=1
	if _scripts.has(path): return
	var cached:=ResourceLoader.get_cached_ref(path) as Script
	if cached!=null:
		_scripts[path]=cached
		return
	var loader:=Thread.new()
	if loader.start(ResourceLoader.load.bind(path,"Script"),Thread.PRIORITY_LOW)==OK:
		_pending[path]=loader

func _exit_tree() -> void:
	for path in _pending.keys(): _finish_request(path)

static var AimUI: Variant:
	get: return _view(AIM)

static var DMArena: Variant:
	get: return _view(OBSERVER)

static var DMImpacts: Variant:
	get: return _view(IMPACTS)

static var DMUI: Variant:
	get: return _view(DM)

static var FaceitLobby: Variant:
	get: return QueueView.Lobby

static var FaceitUI: Variant:
	get: return _view(FACEIT)

static var TrainingView: Variant:
	get: return _view(TRAINING_VIEW)

static var ProSceneView: Variant:
	get: return _view("res://scripts/career_ui/pro_scene.gd")

static var ProStatsUI: Variant:
	get: return _view(PRO_STATS_UI)

static var HLTVTeams: Variant:
	get: return _view(TEAMS)

static var ProLiveUI: Variant:
	get: return _view("res://scripts/pro_live_match_ui.gd")

static var StatsUI: Variant:
	get: return _view(STATS)

static var DarknetUI: Variant:
	get: return _view(DARKNET)

static var ClubMarketUI: Variant:
	get: return _view(CLUB_MARKET_UI)

static var TournamentUI: Variant:
	get: return _view(TOURNAMENT_UI)

static var AwardsUI: Variant:
	get: return _view(AWARDS_UI)

static var FaceitSeasonUI: Variant:
	get: return _view("res://scripts/faceit_season_ui.gd")

static var CareerSettings: Variant:
	get: return _view(SETTINGS)

static var GraniPage: Variant:
	get: return _view(GRANI)

static var DeliveryPage: Variant:
	get: return _view(DELIVERY)

static var PersonalNews: Variant:
	get: return _view(PERSONAL_NEWS)

static var MailUI: Variant:
	get: return _view(PLAYER_MAIL_UI)

static var CyberCareer: Variant:
	get: return _view(CYBER_CAREER_UI)

static var ScrimLive: Variant:
	get: return _view("res://scripts/scrim_live.gd")

static var HLTVRanking: Variant:
	get: return _view(RANKING)

static var ContractsWorkspace: Variant:
	get: return _view("res://scripts/contracts_workspace.gd")

static var AimDevelopmentUI: Variant:
	get: return _view("res://scripts/aim_development_ui.gd")

static var AimTrainingBoard: Variant:
	get: return _view("res://scripts/aim_training_board.gd")

static var MatchRoomView: Variant:
	get: return _view("res://scripts/faceit/match_room.gd")

static var MatchBoard: Variant:
	get: return _view("res://scripts/faceit/match_board.gd")

static var QueueView: Variant:
	get: return _view(QUEUE)

static var LiveCenter: Variant:
	get: return _view("res://scripts/faceit_live_center.gd")

static var IncidentDialog: Variant:
	get: return _view("res://scripts/faceit/incident_dialog.gd")

static var RoleDialog: Variant:
	get: return _view("res://scripts/faceit/role_dialog.gd")

static var ReportsUI: Variant:
	get: return _view(FACEIT_REPORTS_UI)

static var LinkSections: Variant:
	get: return _view(LINK_SECTIONS)

static var MatchDetails: Variant:
	get: return _view("res://scripts/profile_match_details_ui.gd")

static var CSUpdates: Variant:
	get: return _view(CS_UPDATES_UI)

static var MonthlyLadder: Variant:
	get: return _view(FACEIT_MONTHLY_LADDER_UI)

static var PCStore: Variant:
	get: return _view(PC_STORE_PAGE)

static var Housing: Variant:
	get: return _view(HOUSING_PAGE)

static var CaseRush: Variant:
	get: return _view(CASE_RUSH)

static var SkinMarket: Variant:
	get: return _view(SKIN_MARKET_UI)

static var Scrims: Variant:
	get: return _view(SCRIMS_UI)
