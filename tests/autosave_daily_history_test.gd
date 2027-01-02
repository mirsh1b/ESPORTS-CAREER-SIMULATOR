extends SceneTree

const Save=preload("res://scripts/save_manager.gd")
const Daily=preload("res://scripts/mode_daily_stats.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var save:=Save.new()
	root.add_child(save)
	var c:={"player_name":"QA","elo":650,"day":365,"cybershoke":{},"aim_hub":{},"other":[{"a":1}]}
	var dm: Dictionary=c.cybershoke
	var aim: Dictionary=c.aim_hub
	Daily.dm(dm,"p",1,"AK-47",[5,4,3],15)
	Daily.dm(dm,"p",365,"AK-47",[9,8,7],15)
	Daily.dm_best(dm,"p",365,{"k":9})
	Daily.duel(aim,"p",365,"AWP",true,1500)
	var original:=c.duplicate(true)
	var a:=save._autosave_snapshot(c)
	var b:=save._autosave_snapshot(c)
	assert(is_same(a.cybershoke.profile_days.p.days,b.cybershoke.profile_days.p.days))
	assert(a.cybershoke.profile_days.p.days["365"].weapons["AK-47"].is_read_only())
	var path:="user://qa_daily_%d.json"%Time.get_ticks_usec()
	save.save_path=path
	assert(save.queue_autosave(c))
	var writable:=Daily.bucket(dm,"p",365)
	Daily.add_dm(writable,"AK-47",[2,0,1],10)
	Daily.update_dm_best(writable,{"k":11})
	assert(a.cybershoke.profile_days.p.days["365"].best.k==9 and writable.best.k==11)
	Daily.duel(aim,"p",365,"AWP",false,1550)
	Daily.cup(aim,"p",365,true,12)
	c.other[0].a=2
	var updated:=save._autosave_snapshot(c)
	assert(updated==c and a==original and b==original)
	assert(is_same(a.cybershoke.profile_days.p.days["1"],updated.cybershoke.profile_days.p.days["1"]))
	assert(updated.cybershoke.profile_days.p.days["365"].weapons["AK-47"]==[25,11,8,8])
	assert(updated.aim_hub.profile_days.p.days["365"].modes.AWP==[2,1])
	Daily.dm(dm,"p",366,"AK-47",[4,1,1],15)
	Daily.dm(dm,"p",365,"AK-47",[1,0,1],5)
	assert(not dm.profile_days.p.days.has("1") and updated.cybershoke.profile_days.p.days.has("1"))
	assert(updated.cybershoke.profile_days.p.days["365"].weapons["AK-47"][0]==25)
	assert(await save.flush_queued_saves())
	assert(Save.Codec.read_text(path)==JSON.stringify(original))
	assert(save.queue_autosave(c))
	assert(await save.flush_queued_saves())
	assert(Save.Codec.read_text(path)==JSON.stringify(c))
	assert(not FileAccess.file_exists(path+".bak"))
	for suffix in ["",".bak",".archive-index.json",".size-report.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("DAILY_SNAPSHOT writer, history and single checkpoint verified")
	dm.profile_days.p["extra"]={"tags":["legacy"]}
	var extended:=save._autosave_snapshot(c)
	dm.profile_days.p.extra.tags.append("new")
	assert(extended.cybershoke.profile_days.p.extra.tags==["legacy"])
	assert(is_same(extended.cybershoke.profile_days.p.days,dm.profile_days.p.days))
	var bad:={"days":{"1":{"data":[7]},"2":{"legacy":Vector2.ONE}}}
	dm.profile_days.p=bad
	var fallback:=save._autosave_snapshot(c)
	assert(not bad.days.is_read_only() and not bad.days["1"].data.is_read_only())
	assert(not is_same(bad.days,fallback.cybershoke.profile_days.p.days))
	var replacement:={"days":{"1":{"data":[1]}}}
	replacement.days.make_read_only()
	dm.profile_days.p=replacement
	var isolated:=save._autosave_snapshot(c)
	assert(isolated.cybershoke.profile_days.p.days["1"].data.is_read_only())
	# A large mixed career must have the same serialization with either
	# scheduling path and must not alias mutable input after the join.
	var people: Array[Dictionary]=[]
	for i in 513:
		people.append({"id":"npc_%04d"%i,"stats":{"events":[i,{"x":i}]}})
	var mixed:={"faceit_players":people,"live_faceit":{"active":[{"score":[1,2]}]},
		"npc_generations":{"retired":{"old":people.front()}},"other":{"values":[1,2]}}
	for i in 16: mixed.live_faceit.active.append({"score":[i,i+1]})
	var roster:=Save.HistorySnapshot.Roster.new()
	var owned:=save._autosave_snapshot(mixed,roster)
	var prior:=JSON.stringify(mixed,"",false,true)
	assert(JSON.stringify(owned,"",false,true)==prior and owned.faceit_players.is_same_typed(people))
	mixed.live_faceit.active[0].score[1]=7
	people[0].stats.events[1].x=-1
	mixed.other["values"][0]=42
	var second:=save._autosave_snapshot(mixed,roster)
	assert(roster.reused==512 and second==mixed and JSON.stringify(owned,"",false,true)==prior)
	assert(not is_same(mixed.live_faceit,second.live_faceit) and not is_same(people[0],second.faceit_players[0]))
	save.free()
	print("PASS daily history snapshot, nested writes, expiry, out-of-order results, replacement and fallback")
	quit()
