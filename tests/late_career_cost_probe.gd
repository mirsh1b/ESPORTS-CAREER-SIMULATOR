extends SceneTree
# Fixed inputs only. No career advancement, match simulation or disk save.
const Rolls=preload("res://scripts/calendar/arrival_rolls.gd")
const Growth=preload("res://scripts/player_attributes.gd")
const Rows=preload("res://scripts/career_row_codec.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ids: Array=["npc_0000","npc_900151","CAFÉ/玩家","npc_🚀"]
	for i in range(4,1495): ids.append("npc_%04d"%i)
	var native:=ClassDB.class_exists(&"NRNativeCoreV1")
	for day in [1,315,316,525]:
		var hour: int=day*24-1
		var start:=Time.get_ticks_usec()
		var reference:=Rolls._build(hour,hour+2,ids,false)
		var script_us:=Time.get_ticks_usec()-start
		if native and Rolls._native_hour(day,23,ids).size()!=9*ids.size():
			printerr("Native arrival kernel missing")
			quit(1)
			return
		start=Time.get_ticks_usec()
		var baseline:=OS.get_static_memory_usage()
		var actual:=Rolls._build(hour,hour+2,ids)
		var elapsed:=Time.get_ticks_usec()-start
		var previous:=OS.get_static_memory_usage()-baseline
		if preload("res://scripts/simulation_batches.gd").world:
			baseline=OS.get_static_memory_usage()
			var compact:=Rolls._build(hour,hour+2,ids,true,true)
			var current:=OS.get_static_memory_usage()-baseline
			for absolute in compact:
				var entry: Dictionary=compact[absolute]
				if entry.aim!=reference[absolute].aim or entry.due!=reference[absolute].due or entry.dm.size()!=4:
					printerr("Compact schedule mismatch")
					quit(1)
					return
				for q in 4:
					var window:=preload("res://scripts/npc_activity.gd").ranked_window(absolute/24+1,absolute%24*60+q*15)
					window.use_hour(entry,q)
					if window.prepared_index("newcomer")!=-1 or entry.dm[q].size()!=ids.size():
						quit(1)
						return
					for id in ids:
						var at:=window.prepared_index(id)
						if at<0 or window.values[at]!=reference[absolute].ranked[q][id] or window.values[at+4]!=reference[absolute].monthly[q][id]:
							printerr("Compact ranked roll mismatch")
							quit(1)
							return
			print("HOUR_MEMORY day=",day," previous=",previous," compact_with_dm=",current)
		var worker:=Thread.new()
		if worker.start(Rolls._build.bind(hour,hour+2,ids.duplicate()))!=OK:
			printerr("Arrival worker did not start")
			quit(1)
			return
		var threaded: Variant=worker.wait_to_finish()
		if actual!=reference or threaded!=reference:
			printerr("Arrival mismatch ",day)
			quit(1)
			return
		print("ARRIVAL_BATCH day=",day," native=",native," script_us=",script_us," selected_us=",elapsed)
		actual.clear() # Release before measuring the next block.
	var person:={"id":"npc_archive","skill":60.0,"day":1}
	var data:=Growth.ensure(person,"npc_archive")
	for count in [35,315,525]:
		for i in range(data.history_v1.size()+1,count+1):
			if i%10==0: data.attributes.aim+=0.01
			Growth.record_history(person,i)
		if not _inspect(person,count):
			printerr("History mismatch ",count)
			quit(1)
			return
	print("PASS late career fixed inputs native=",native)
	quit()

func _inspect(person: Dictionary,count: int) -> bool:
	var history: Array=person.development.history_v1
	if history.size()!=count or not is_same(history[-1].maps,history[-2].maps): return false
	var start:=Time.get_ticks_usec()
	var copy:=person.duplicate(true)
	var copy_us:=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	var wire:=Rows.encode(Rows.PLAYERS,person)
	var encode_us:=Time.get_ticks_usec()-start
	var decoded: Array=[JSON.parse_string(wire)]
	if not Rows.restore(Rows.PLAYERS,decoded): return false
	var restored: Array=decoded[0].development.history_v1
	var plain: Variant=JSON.parse_string(JSON.stringify(history,"",true,true))
	if restored!=plain: return false
	var view:=Growth.history_at(person.development,count)
	view.maps.clear()
	restored[-1].maps.clear()
	if restored[-2].maps.is_empty() or history[-1].maps.is_empty() or copy!=person: return false
	print("HISTORY_BATCH rows=",count," copy_us=",copy_us," encode_us=",encode_us," bytes=",wire.to_utf8_buffer().size())
	return true
