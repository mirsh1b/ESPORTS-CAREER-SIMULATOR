extends SceneTree

class DummyUI:
	var ui_language := "ru"

const Activity = preload("res://scripts/npc_activity.gd")
const LinkSections = preload("res://scripts/link_sections.gd")
const ModeStats = preload("res://scripts/profile_mode_stats.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var c: Dictionary = {
		"day":100,
		"npc_activity":{},
		"club_market":{"clubs":{"VRS044":{"tier":2}}},
		"team_life":{"teams":{"VRS044":{"history":[
			{"day":99,"kind":"SCRIM","report":{"board":[{"id":"you"}]}},
			{"day":98,"kind":"SCRIM","report":{"board":[{"id":"another_player"}]}}
		]}}}
	}
	var profile: Dictionary = {"id":"you","history":[]}
	Activity.record_calendar(c,100,"pro_individual_sessions")
	Activity.record_calendar(c,100,"pro_individual_minutes",30)
	Activity.record_calendar(c,100,"pro_team_sessions")
	Activity.record_calendar(c,100,"pro_team_minutes",75)
	Activity.record_calendar(c,100,"pro_demo")
	Activity.record_calendar(c,100,"pro_scrims",2)
	Activity.record_calendar(c,100,"pro_scrims")
	Activity.record_calendar(c,100,"unknown_activity")
	Activity.record_calendar(c,100,"pro_scrims",0)

	print("STAGE: записанные занятия и интенсивность календаря")
	var days: Dictionary = LinkSections._calendar_data(c,"you",profile,11,100)
	assert(days.has(100),"Completed professional work must appear on the exact day")
	var today: Dictionary = days[100]
	assert(int(today.get("pro_individual_minutes",0))==30)
	assert(int(today.get("pro_team_minutes",0))==75)
	assert(int(today.get("pro_demo",0))==1)
	assert(int(today.get("pro_scrims",0))==3)
	assert(not today.has("unknown_activity"))
	assert(LinkSections._calendar_level(today,0)==1,"Professional work counts as an active platform")
	assert(LinkSections._calendar_level(today,4)==4,"Professional activity intensity is capped at four")
	assert(int(days.get(99,{}).get("pro_scrims",0))==1,"Legacy scrims are backfilled from the actual participant board")
	assert(not days.has(98),"A scrim without this player's board entry is not attributed")

	print("STAGE: восстановление старых праков по реальным табло")
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	var restored_days: Dictionary = LinkSections._calendar_data(restored,"you",profile,11,100)
	assert(int(restored_days[100]["pro_team_minutes"])==75,"Calendar survives JSON save/load")
	print("STAGE: архив карьеры и 90-дневное окно LINK")
	restored.day=190
	Activity.record_calendar(restored,101,"pro_scrims")
	for i in 4:
		Activity.record_calendar(restored,190,"pro_scrims")
		restored.team_life.teams.VRS044.history.push_front({"day":190,"kind":"SCRIM","report":{"board":[{"id":"you"}]}})
	# The career ledger is permanent. Only the LINK view rolls forward.
	assert(restored.npc_activity.calendar["100"].pro_scrims==3)
	var recent:=LinkSections._calendar_data(restored,"you",profile,101,190)
	assert(not recent.has(100) and not recent.has(99))
	assert(recent[101].pro_scrims==1 and recent[190].pro_scrims==4)
	assert(LinkSections._calendar_detail(DummyUI.new(),190,recent[190]).contains("Прак: 4 карты"))
	assert(restored["npc_activity"]["calendar"].has("190"))

	var npc: Dictionary = {"id":"npc_calendar_probe","history":[],"npc_activity":{}}
	Activity.record_calendar(npc,100,"pro_team_sessions")
	var npc_career: Dictionary = {"day":100,"faceit_players":[npc]}
	var npc_view: Dictionary = {"id":"npc_calendar_probe","history":[]}
	var npc_days: Dictionary = LinkSections._calendar_data(npc_career,"npc_calendar_probe",npc_view,11,100)
	assert(int(npc_days.get(100,{}).get("pro_team_sessions",0))==1,"NPC calendar reads the physical owner's ledger, not the public profile copy")

	var empty: Dictionary = {"day":190}
	var no_records: Dictionary = LinkSections._calendar_data(empty,"you",profile,101,190)
	assert(no_records.is_empty(),"Plans without completed activity must not create calendar entries")

	var details:=LinkSections._calendar_detail(DummyUI.new(),100,{"faceit":2,"aim":1,"cups":2,"pro":5,"pro_scrims":2})
	assert(details.contains("FACEIT: 2 матча."),"FACEIT count must use correct Russian plural")
	assert(details.contains("AIM: 1 дуэль"),"One duel must use singular form")
	assert(details.contains("AIM: 2 кубка"),"Two cups must use the few form")
	assert(details.contains("HLTV: 5 карт"),"Five official maps must use the many form")
	assert(details.contains("Прак: 2 карты"),"Two scrim maps must use the few form")
	var faceit_plural_cases: Array=[[1,"матч"],[2,"матча"],[5,"матчей"],[21,"матч"],[22,"матча"],[25,"матчей"]]
	for plural_case in faceit_plural_cases:
		var count:=int(plural_case[0])
		var expected_word:=str(plural_case[1])
		var faceit_detail:=LinkSections._calendar_detail(DummyUI.new(),100,{"faceit":count})
		assert(faceit_detail.contains("FACEIT: %d %s."%[count,expected_word]),"Incorrect FACEIT plural for %d"%count)
	print("STAGE: архивы AIM HUB и CYBERSHOKE за выбранную дату")
	var duel := {"a":"you","b":"npc_calendar_probe","name":"Дуэлянт","day":100,"mode":"RIFLE","map":"aim_example","our_score":2,"enemy_score":1,"ranked":true,"elo_delta":18,"rounds":[0,1,0]}
	var public_duel := {"a":"npc_calendar_probe","b":"npc_calendar_other","a_name":"Дуэлянт","name":"Другой игрок","day":99,"mode":"AWP","our_score":1,"enemy_score":2,"ranked":true,"b_delta":16,"rounds":[1,0,1]}
	var compact := {"day":99,"opponent":"npc_calendar_probe","name":"Дуэлянт","mode":"AWP","score":2,"against":1,"ranked":true,"delta":16}
	var visit := {"day":100,"map_id":"mirage","minutes":22,"k":17,"d":16}
	var dated_career := {
		"day":100,
		"aim_hub":{"history":[duel],"npc_history":[public_duel],"npc_stats":{"npc_calendar_other":{"recent":[compact,compact.duplicate()]}},
			"profile_days":{"you":{"since":99,"days":{"99":{"played":2},"100":{"played":1}}}}},
		"cybershoke":{"history":[visit,{"day":98,"minutes":0,"elapsed_ticks":155}],"last_session":visit.duplicate(),
			"profile_days":{"you":{"since":99,"days":{"99":{"weapons":{"AK-47":[198,2,1,0]}}}}}}
	}
	var serialized := JSON.stringify(dated_career)
	var aim := ModeStats.dated_aim_duels(dated_career,profile,100)
	assert(aim.size()==1 and aim[0]["map"]=="aim_example" and aim[0]["rounds"]==[0,1,0],"AIM reports use the actual saved result")
	assert(ModeStats.dated_aim_duels(dated_career,profile,99).is_empty(),"Daily AIM count cannot create duel receipts")
	assert(ModeStats.dated_aim_duels(dated_career,{"id":"npc_alt_probe"},99).is_empty(),"A hidden identity must not open another player's archive")
	var public_duels := ModeStats.dated_aim_duels(dated_career,{"id":"npc_calendar_other"},99)
	assert(public_duels.size()==2 and public_duels[0]["rounds"]==[0,1,0] and not public_duels[1].has("rounds"),"Overlap hides exactly one duplicate, preserving a second equal-score duel and its actual coverage")
	assert(ModeStats.dated_dm_visits(dated_career,"you",100)==[visit],"The exact saved session uses its start day, with no second copy from last_session")
	assert(ModeStats.dated_dm_visits(dated_career,"you",98).size()==1,"A measured partial minute is a real visit")
	assert(ModeStats.dated_dm_visits(dated_career,"you",99).is_empty(),"A daily DM minute total cannot create a session")
	assert(ModeStats.dated_dm_visits(dated_career,"npc_calendar_probe",100).is_empty(),"No private visit records in an NPC profile")
	var dated_buckets := LinkSections._calendar_data(dated_career,"you",profile,11,100)
	assert(int(dated_buckets[99]["aim"])==2 and int(dated_buckets[99]["dm"])==198,"Dates still use their original daily counters even when individual results are missing")
	assert(JSON.stringify(dated_career)==serialized,"Reading dates and receipts must not rewrite career data")
	print("PASS: professional activity calendar storage, exact participants, legacy scrim recovery, career archive and 90-day view and Russian pluralization")
	quit()
