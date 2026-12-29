extends SceneTree
const Save=preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var manager:=Save.new()
	root.add_child(manager)
	var cards: Dictionary={}
	var detailed:=OS.get_environment("SAVE_BENCH_DETAILED")=="1"
	for i in (4003 if detailed else 20003):
		var id:="match_%d"%i
		cards[id]={"id":id,"day":floori(i/10.0)+1,"map":"Dust2","score":[13,i%12],"player":"Игрок","kills":i%31,"rating":i/37.0}
		if detailed:
			var board: Array=[]
			for j in 10:
				board.append({"id":"npc_%d"%j,"nickname":"Игрок %d"%j,"team":j%2,"kills":i%20+j,"deaths":i%10+j,"assists":j,"rating":float(i+j)/2048.0})
			cards[id]["scoreboard"]=board
	var ids:=cards.keys()
	ids.sort()
	var expected:=JSON.stringify(cards,"",true,true)
	var archive:={"maps":cards}
	var state:={"profile_match_archive":archive}
	var guard:={"field":"profile_match_archive","live":state,"origin":archive,"path":manager.save_path,
		"notify":Callable(),"can_capture":Callable(),"label":"Карточки"}
	var phase:=OS.get_environment("SAVE_BENCH_PHASE")
	var times: Array[int]=[]
	paused=true
	for trial in 6:
		var block:=Save.StreamCheckpoint.CapturedRows.new("maps")
		var start:=Time.get_ticks_usec()
		guard.deadline=start+manager.EXIT_SLICE_USEC
		assert(await manager._capture_exit_table(block,cards,ids,guard,true))
		var elapsed:=Time.get_ticks_usec()-start
		if trial>0: times.append(elapsed)
		assert(block.json_value()==expected)
		print("EXIT_CARDS ",phase," trial=",trial," rows=",cards.size()," capture_us=",elapsed)
	times.sort()
	print("EXIT_CARDS ",phase," detailed=",detailed," median_us=",times[2])
	for i in range(17,ids.size(),997):
		cards[ids[i]]["note"]="Длинная запись ".repeat(1200)
	var mixed:=Save.StreamCheckpoint.CapturedRows.new("maps")
	guard.deadline=0
	assert(await manager._capture_exit_table(mixed,cards,ids,guard,true))
	assert(mixed.json_value()==JSON.stringify(cards,"",true,true))
	print("EXIT_CARDS mixed archive OK")
	guard.can_capture=func() -> bool: return false
	guard.deadline=0
	var cancelled:=Save.StreamCheckpoint.CapturedRows.new("maps")
	assert(not await manager._capture_exit_table(cancelled,cards,ids,guard,true))
	print("PASS EXIT_CARDS cancelled capture")
	paused=false
	manager.free()
	quit()
