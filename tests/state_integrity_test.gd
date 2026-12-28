extends SceneTree
const Data = preload("res://scripts/game_data.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Live = preload("res://scripts/live_faceit.gd")
const Aim = preload("res://scripts/aim_hub.gd")
const Stats = preload("res://scripts/career_stats.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const Roles = preload("res://scripts/role_system.gd")
const Names = preload("res://scripts/npc_nicknames.gd")

func _initialize() -> void:
	var c := Data.fresh_career()
	c["calendar"] = {"minute":null,"energy":"broken","aim":[],"history":null}
	var clock := Calendar.state(c)
	assert(clock["minute"]==Calendar.MORNING and clock["energy"]==100 and clock["aim"]==0)
	assert(not Calendar.begin(c,"INVALID"))
	var development := Attributes.ensure(c)
	development["practice_v2"] = {"day":999,"used":INF,"sources":{"FACEIT":"broken"},"counts":{"FOCUS":null},"last":{"source":"FACEIT"}}
	var ledger := Attributes.progress_state(development)
	assert(ledger["used"]==0.0 and ledger["last"].is_empty() and ledger["sources"].is_empty())
	c["condition"] = "broken"
	assert(Attributes.preview_training(c,"AIM").has("gain"))
	c["condition"] = {}
	ledger["used"] = Attributes.DAILY_PRACTICE_LIMIT
	assert(Calendar.reason(c,"TRAINING")=="Daily learning budget exhausted.")
	assert(not Calendar.begin(c,"TRAINING"))
	assert(clock["energy"]==100 and clock["training"]==0)
	ledger["used"] = 0.0
	var teams := [[],[]]
	for i in range(10):
		teams[0 if i<5 else 1].append({"id":"npc_%04d"%i,"name":"P%d"%i,"elo":1000,"skill":50.0})
	var good := {"id":"7","seed":123,"rounds":5,"lobby":{"ours":teams[0],"theirs":teams[1],"our_avg":1000.0,"enemy_avg":1000.0,"map":"MIRAGE"}}
	var overlap := good.duplicate(true)
	overlap["id"]="8"
	c["live_faceit"] = {"active":[null,{"id":"bad"},good,overlap],"recent":null,"serial":0,"carry":999}
	c = Schema.normalize(c)
	var live := Live.new()
	var state := live.state(c)
	assert(state["active"].size()==1 and state["active"][0]["id"]=="7" and int(state["serial"])>=7)
	assert(int(state["carry"])<Live.ROUND_MINUTES)
	c["aim_hub"]={"elo":null,"mode_stats":null,"cup":{"status":"ACTIVE","stage":2,"remaining":["you"]}}
	var aim := Aim.state(c)
	assert(aim["elo"]==1000 and aim["cup"].is_empty() and aim.has("legacy_cup"))
	assert(aim["mode_stats"] is Dictionary)
	c["stats_totals"]={"kills":99,"wins":null}
	c["map_stats"]={"MIRAGE":null}
	var personal := {"role":"ENTRY","rating":1.0}
	for key in ["kills","deaths","assists","damage","headshots","multi","kas"]:
		personal[key]=1
	Stats.record(c,{"scoreboard":[personal],"map":"MIRAGE","won":true,"rounds":[{"side":"CT","winner":"YOU"}],"our_score":1,"enemy_score":0,"opponent":"test","elo_delta":0})
	assert(int(c["stats_totals"]["kills"])==100 and int(c["map_stats"]["MIRAGE"]["matches"])==1)
	var old_stats := Stats.safe_stats({"kills":25,"deaths":null})
	assert(int(old_stats["kills"])==25 and int(old_stats["deaths"])==0)
	assert(Schema.detailed_archive([{"number":1,"score":"13:10"}]).is_empty())
	assert(not Schema.valid_scoreboard_row({"id":"you","name":"Probe","rating":1.0}))
	var injured := Data.fresh_career()
	var repaired := Attributes.ensure(injured)
	var preserved_aim := float(repaired["attributes"]["aim"])
	repaired["attribute_caps"]["aim"] = null
	repaired["attributes"]["reaction"] = INF
	repaired["birth_day"] = INF
	injured["career_life"] = "broken"
	repaired = Attributes.ensure(injured)
	assert(is_finite(float(repaired["attributes"]["reaction"])))
	assert(is_finite(float(repaired["birth_day"])))
	assert(Attributes.attribute_limit(repaired,"aim")==Attributes.MAX_OVR)
	assert(float(repaired["attributes"]["aim"])==preserved_aim)
	repaired.erase("attribute_caps")
	repaired = Attributes.ensure(injured)
	assert(repaired["attribute_caps"].size()==10)
	injured["role_matches"] = {"LURK":null,"ENTRY":INF,"RIFLER":3}
	injured["role_skills"] = {"ENTRY":INF}
	Roles.init_profile(injured)
	assert(int(injured["role_matches"]["RIFLER"])==3 and int(injured["role_matches"]["ENTRY"])==0)
	assert(is_finite(float(injured["role_skills"]["ENTRY"])))
	var damaged := Data.fresh_career()
	damaged["faceit_accounts"] = {"own":null,"npc":[]}
	damaged["npc_generations"] = {"retired":{"npc_1001":null},"retired_aliases":{"npc_alt_1001_1":"broken"}}
	damaged = Schema.normalize(damaged)
	assert(damaged["recovery_archive"].has("retired/npc_1001"))
	assert(damaged["npc_generations"]["retired"].is_empty())
	Names.migrate(damaged)
	assert(bool(damaged["nickname_pack_v3"]))
	var alias_conflict := good.duplicate(true)
	alias_conflict["lobby"]["ours"][1]["id"] = "npc_alt_0000_1"
	assert(not Schema.valid_live_game(alias_conflict))
	var room_career := Data.fresh_career()
	room_career["faceit_players"] = teams[0]+teams[1]
	room_career["live_faceit"] = {"active":[good.duplicate(true)],"daily_completed":{"1":{"maps":null,"rounds":"broken"}}}
	var room_live := Live.new()
	room_live.reconcile_restored_rooms(room_career)
	assert(room_live.state(room_career)["active"].size()==1)
	_check_threaded_rooms(room_career.duplicate(true))
	room_career["faceit_players"].pop_back()
	room_live.reconcile_restored_rooms(room_career)
	assert(room_live.state(room_career)["active"].is_empty())
	assert(room_live.state(room_career)["recovery_rooms"].size()==1)
	assert(room_live.daily_counts(room_career,1)["maps"]==0)
	assert(not Schema.compatible(INF,0))
	_check_mail_recovery()
	print("PASS: malformed nested saves, duplicate live reservations, aim bracket repair, legacy stats and incomplete replay protection.")
	quit(0)

func _check_threaded_rooms(expected: Dictionary) -> void:
	var startup: Script=load("res://scripts/main/startup.gd")
	var active: Array=expected["live_faceit"]["active"]
	active.append(active[0].duplicate(true))
	expected["shared_faceit_queue"]={"human":{"ids":["npc_0001"]},"last_player_declines":2}
	var actual:=expected.duplicate(true)
	Live.new().reconcile_restored_rooms(expected)
	preload("res://scripts/shared_faceit_queue.gd").release_human(expected)
	preload("res://scripts/cybershoke.gd").recover(expected)
	var worker:=Thread.new()
	var step: Callable=startup.WorldRestore.restore_rooms.bind(Live.new())
	assert(worker.start(step.bind(actual))==OK)
	assert(worker.wait_to_finish()==true)
	assert(actual==expected)
	assert(actual["live_faceit"]["active"].size()==1)
	assert(actual["live_faceit"]["recovery_rooms"].size()==1)
	assert(actual["shared_faceit_queue"]["human"].is_empty())
	print("PASS: threaded room recovery matches serial restoration")

func _check_mail_recovery() -> void:
	var c := Data.fresh_career()
	c["player_mail"]={"serial":"broken","seen":{"bad":null},"messages":[null,{},{"id":12,"kind":"INFO","subject":"NOTICE","day":null,"terms":{"daily":"broken"}},{"id":12,"kind":"INFO","subject":"Duplicate"}]}
	c=Schema.normalize(c)
	var mail: Dictionary=c["player_mail"]
	assert(mail["messages"].size()==1)
	assert(mail["serial"]==12 and mail["seen"].is_empty())
	assert(mail["messages"][0]["day"]==c["day"] and mail["messages"][0]["terms"]["daily"]==0)
	assert(mail["messages"][0]["read"]==false)
	print("PASS: malformed mailbox recovery preserves valid letters and serial")
