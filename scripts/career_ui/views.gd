extends Node

# The router and clock must share the same lazy references. One eager
# dependency would pull an entire site into the overview. Cache only
# scripts, never an instance of a page or any data from a career.
const FACEIT:="res://scripts/faceit_ui.gd"
const DM:="res://scripts/cybershoke_ui.gd"
const AIM:="res://scripts/aim_hub_ui.gd"
const TEAMS:="res://scripts/hltv_teams/controller.gd"
const SITES:=[FACEIT,AIM,DM,TEAMS]
static var _scripts: Dictionary={}
static var _pending:=""
var _next:=0

static func _finish_request() -> void:
	var path:=_pending
	_pending=""
	var site:=ResourceLoader.load_threaded_get(path)
	if site!=null: _scripts[path]=site

static func _view(path: String) -> Variant:
	if path==_pending: _finish_request()
	if not _scripts.has(path): _scripts[path]=load(path)
	return _scripts[path]

# Once the overview is visible, prepare the heaviest sites one at a time.
# An early click consumes the same request. Never construct UI on a worker.
func _process(_delta: float) -> void:
	if not _pending.is_empty():
		if ResourceLoader.load_threaded_get_status(_pending)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		_finish_request()
	if _next>=SITES.size() or OS.has_feature("web") or OS.get_processor_count()<4 or int(OS.get_memory_info().get("available",0))<2*1024*1024*1024:
		queue_free()
		return
	var path: String=SITES[_next]
	_next+=1
	if not _scripts.has(path) and ResourceLoader.load_threaded_request(path,"Script")==OK:
		_pending=path

func _exit_tree() -> void:
	# Hand back even an unfinished request when leaving the career.
	if not _pending.is_empty(): _finish_request()

static var AimUI: Variant:
	get: return _view(AIM)

static var DMUI: Variant:
	get: return _view(DM)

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
	get: return _view("res://scripts/stats_ui.gd")

static var ClubMarketUI: Variant:
	get: return _view("res://scripts/club_market_ui.gd")

static var TournamentUI: Variant:
	get: return _view("res://scripts/tournament_ui.gd")

static var AwardsUI: Variant:
	get: return _view("res://scripts/awards_ui.gd")

static var FaceitSeasonUI: Variant:
	get: return _view("res://scripts/faceit_season_ui.gd")

static var CareerSettings: Variant:
	get: return _view("res://scripts/career_ui/settings.gd")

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
	get: return _view("res://scripts/faceit/queue_view.gd")

static var LiveCenter: Variant:
	get: return _view("res://scripts/faceit_live_center.gd")

static var IncidentDialog: Variant:
	get: return _view("res://scripts/faceit/incident_dialog.gd")

static var RoleDialog: Variant:
	get: return _view("res://scripts/faceit/role_dialog.gd")
