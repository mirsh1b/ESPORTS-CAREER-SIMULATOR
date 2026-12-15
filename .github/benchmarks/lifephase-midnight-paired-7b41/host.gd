extends "res://scripts/main.gd"
const ProbeCheckpoint = preload("res://scripts/identity_checkpoint.gd")
const ProbeDay = preload("res://tests/daily_test_report.gd")
const ProbeCal = preload("res://scripts/career_calendar.gd")
const ProbePlanner = preload("res://scripts/career_planner.gd")
const ProbeMeter = preload("res://tests/qa_midnight_probe_meter.gd")

var phase_name := ""
var expected_end := 0
var first_day := 0
var series: Array=[]
var really_blocked := false
var clean_read := false
var bad_order := false
var frame_start_us := 0
var frame_samples: Array[int]=[]
var stop_limit_us := 0
var wall_stop := false
var last_proof_stamp := -1

func _ready() -> void:
	set_process(false)

func _exit_tree() -> void:
	pass

func _show_page(page_id: String) -> void:
	active_page=page_id

func _refresh_clock(_with_population: bool=true) -> void:
	pass

func _planner_stop_requested() -> bool:
	if stop_limit_us>0 and Time.get_ticks_usec()>=stop_limit_us:
		planner_cancel=true
		wall_stop=true
	return super._planner_stop_requested()

func bench_frame() -> void:
	var now:=Time.get_ticks_usec()
	if frame_start_us>0: frame_samples.append(now-frame_start_us)
	frame_start_us=now

func _planner_show_committed_step(stamp: int,epoch: int) -> void:
	super._planner_show_committed_step(stamp,epoch)
	if stamp<=last_proof_stamp: bad_order=true
	last_proof_stamp=stamp
	if series.is_empty():
		really_blocked=ProbeCheckpoint.blocked(career) and not SaveManager.queue_social_save(career)
	var cal: Dictionary=career.get("calendar",{})
	var world: Dictionary=career.get("living_world",{})
	var aim: Dictionary=career.get("aim_hub",{})
	var tour: Dictionary=career.get("tournaments",{})
	var live: Dictionary=career.get("live_faceit",{})
	var dm: Dictionary=career.get("cybershoke",{})
	var mail: Dictionary=career.get("player_mail",{})
	var rows: Array=[]
	for room in dm.get("servers",[]):
		var slots: Array=[]
		for row in room.get("rows",[]):
			slots.append([row.get("id"),row.get("joined_at"),row.get("k"),row.get("d")])
		rows.append(slots)
	var aim_history: Array=aim.get("npc_history",[])
	var faceit_history: Array=live.get("recent",[])
	var mail_messages: Array=mail.get("messages",[])
	series.append([stamp,world.get("last_day"),dm.get("bucket"),JSON.stringify(rows,"",true,true).sha256_text(),
		live.get("serial"),live.get("completed_maps"),live.get("completed_rounds"),faceit_history[0].get("id","") if not faceit_history.is_empty() else "",
		aim_history[0] if not aim_history.is_empty() else {},tour.get("pending_series",[]).size(),tour.get("archive",[]).size(),
		mail_messages.size(),cal.get("minute"),career.get("pro_career",{}).get("balance")])
	if stamp==first_day*1440:
		ProbeDay.day(1,1,{"phase":phase_name,"game_day_settled":int(career["day"]),
			"clock_minute":int(cal["minute"]),"active_population":career["faceit_players"].size(),
			"live_maps":int(live.get("completed_maps",0)),"aim_recent_records":aim_history.size(),
			"elapsed_midnight_ms":float(planner_profile.get("midnight_us",0))/1000.0})

