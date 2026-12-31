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
const SITES:=[QUEUE,AIM,STATS,DM,FACEIT,TEAMS,RANKING,DARKNET,SETTINGS,OBSERVER,IMPACTS]
static var _scripts: Dictionary={}
static var _pending: Array[String]=[]
var _next:=0

static func _finish_request(path: String) -> void:
	_pending.erase(path)
	var site:=ResourceLoader.load_threaded_get(path)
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
	for i in range(_pending.size()-1,-1,-1):
		var active:=_pending[i]
		if ResourceLoader.load_threaded_get_status(active)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_finish_request(active)
	var limit:=2 if OS.get_processor_count()>=8 else 1
	if OS.get_processor_count()>=12: limit=3
	if _pending.size()>=limit: return
	if _next>=SITES.size() or not can_prefetch():
		_next=SITES.size()
		if _pending.is_empty(): queue_free()
		return
	var path: String=SITES[_next]
	_next+=1
	if not _scripts.has(path) and path not in _pending and ResourceLoader.load_threaded_request(path,"Script")==OK:
		_pending.append(path)

func _exit_tree() -> void:
	# Hand back even an unfinished request when leaving the career.
	while not _pending.is_empty(): _finish_request(_pending.back())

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
	get: return _view("res://scripts/training/training_view.gd")

static var ProSceneView: Variant:
	get: return _view("res://scripts/career_ui/pro_scene.gd")

static var ProStatsUI: Variant:
	get: return _view("res://scripts/pro_stats_ui.gd")

static var HLTVTeams: Variant:
	get: return _view(TEAMS)

static var ProLiveUI: Variant:
	get: return _view("res://scripts/pro_live_match_ui.gd")

static var StatsUI: Variant:
	get: return _view(STATS)

static var DarknetUI: Variant:
	get: return _view(DARKNET)

static var ClubMarketUI: Variant:
	get: return _view("res://scripts/club_market_ui.gd")

static var TournamentUI: Variant:
	get: return _view("res://scripts/tournament_ui.gd")

static var AwardsUI: Variant:
	get: return _view("res://scripts/awards_ui.gd")

static var FaceitSeasonUI: Variant:
	get: return _view("res://scripts/faceit_season_ui.gd")

static var CareerSettings: Variant:
	get: return _view(SETTINGS)

static var GraniPage: Variant:
	get: return _view("res://scripts/grani/page.gd")

static var DeliveryPage: Variant:
	get: return _view("res://scripts/delivery/page.gd")

static var PersonalNews: Variant:
	get: return _view("res://scripts/personal_news.gd")

static var MailUI: Variant:
	get: return _view("res://scripts/player_mail_ui.gd")

static var CyberCareer: Variant:
	get: return _view("res://scripts/cyber_career_ui.gd")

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
