extends SceneTree
const Settings=preload("res://scripts/game_settings.gd")
const Clock=preload("res://scripts/career_calendar.gd")
const Batch=preload("res://scripts/simulation_batches.gd")

const Pacing=preload("res://scripts/calendar/max_clock_pacing.gd")

func _initialize() -> void:
	if DisplayServer.get_name()!="headless":
		printerr("Use --headless for this test.")
		quit(2)
		return
	var initial_cap:=Engine.max_fps
	var initial_draw:=RenderingServer.render_loop_enabled
	var pacing:=Pacing.new()
	var initial_sleep:=OS.low_processor_usage_mode_sleep_usec
	Engine.max_fps=0
	OS.low_processor_usage_mode_sleep_usec=6900
	pacing.update(true,true)
	assert(OS.low_processor_usage_mode_sleep_usec==1000)
	pacing.update(true,false)
	assert(OS.low_processor_usage_mode_sleep_usec==6900)
	pacing.update(true,true)
	pacing.stop()
	assert(OS.low_processor_usage_mode_sleep_usec==6900)
	OS.low_processor_usage_mode_sleep_usec=500
	pacing.update(true,true)
	pacing.stop()
	assert(OS.low_processor_usage_mode_sleep_usec==500)
	OS.low_processor_usage_mode_sleep_usec=initial_sleep
	RenderingServer.render_loop_enabled=true
	for cap in Settings.FPS_LIMITS:
		Engine.max_fps=cap
		pacing.update(true)
		assert(Engine.max_fps==0 and RenderingServer.render_loop_enabled)
		pacing.stop()
		assert(Engine.max_fps==cap and RenderingServer.render_loop_enabled)
	Engine.max_fps=1
	pacing.update(true)
	pacing.update(true)
	assert(not RenderingServer.render_loop_enabled)
	Engine.max_fps=144
	pacing.update(true)
	pacing.update(false)
	assert(Engine.max_fps==144 and RenderingServer.render_loop_enabled)
	RenderingServer.render_loop_enabled=false
	pacing.update(true)
	pacing.stop()
	assert(not RenderingServer.render_loop_enabled and Engine.max_fps==144)
	RenderingServer.render_loop_enabled=initial_draw
	var path:="user://fps_validation_%d.cfg"%Time.get_ticks_usec()
	var cfg:=ConfigFile.new()
	cfg.set_value("settings","fps",1)
	cfg.set_value("settings","vsync",true)
	cfg.set_value("settings","volume",47)
	assert(cfg.save(path)==OK)
	var prefs:=Settings.load_settings(path)
	assert(prefs.fps==4 and not prefs.vsync and prefs.volume==47)
	assert(Settings.fps_labels()==["60","144","240","300","500"])
	for i in range(5):
		prefs.fps=i
		prefs.vsync=i==1
		assert(Settings.save_settings(prefs,path))
		var loaded:=Settings.load_settings(path)
		assert(loaded==prefs)
		Settings.apply(loaded)
		assert(Engine.max_fps==[60,144,240,300,500][i])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var native:=Batch.world
	Batch.world=false
	_check_owners(false)
	Batch.world=native
	if native: _check_owners(true)
	Engine.max_fps=initial_cap
	print("PASS MAX pacing, FPS settings and roster invalidation")
	quit(0)

func _check_owners(native: bool) -> void:
	var people:=[{"id":"a"},{"id":"b"}]
	var c:={"_calendar_checkpoint_inflight":true,"population_schema_v4":true,"catalog_media_removed_v1":true,"npc_generations":{"newcomers":0},"faceit_players":people}
	var schedule:=Clock.AimSchedule.new()
	var old:Dictionary={}
	for i in range(5):
		if i==2: people.reverse()
		if i==3: people[0]=people[0].duplicate()
		if i==4: people[0].id="a"
		var index:=Clock.DispatchIndex.new()
		index.aim=schedule
		var ok:=index.prepare(c)
		assert(ok==(i!=4))
		if not ok: continue
		# Native OWNERS can refresh a replacement in place for an unchanged ID.
		if native and i==3:
			assert(is_same(old,index.by_id))
			assert(is_same(schedule.roster[0],people[0]))
		else:
			assert(is_same(old,index.by_id)==(i==1))
		assert(is_same(index.by_id[people[0].id],people[0]))
		old=index.by_id
