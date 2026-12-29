extends SceneTree
# A sealed, file-only archive. No live career, calendar or matches.
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
const Save=preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	_run.call_deferred()

func _check_blocks(path: String) -> void:
	# Non-ASCII data changes the number of frames that fit into each
	# dictionary block. The independent serial writer is the reference.
	var text:="Игрок 🎮".repeat(680000)
	var dict:={"field":text,"other":{"id":17.0}}
	var capture:=Stream.CapturedRows.new("team_chemistry",true,true)
	capture.append(JSON.stringify(dict,"",true,true))
	assert(capture.finish() and capture.can_block())
	var players: Array=[]
	for i in 128: players.append({"id":"npc_%d"%i})
	var state:={"elo":750,"player_name":"Проверка","faceit_players":players,"identity_knowledge_v1":{},"team_chemistry":capture}
	var serial:=Stream.new().write_checkpoint(path,state)
	assert(not serial.is_empty() and Codec.verify_digest(path,serial.digest))
	var hash:=FileAccess.get_sha256(path)
	assert(Codec.file_digest(path)==hash)
	var queue:=Stream.ExitBlocks.new()
	queue.submit(capture)
	queue.drain()
	if capture._staged.is_empty() and not OS.has_feature("web"):
		assert(capture.encoded_blocks.size()>=2)
	var staged:=Stream.new().write_checkpoint(path+".tmp",state)
	assert(staged.digest==serial.digest and FileAccess.get_sha256(path+".tmp")==hash)
	assert(Codec.read_dictionary(path+".tmp").team_chemistry==dict)
	# No partial list may escape a budget overrun, even mid-section.
	capture.encoded_blocks.clear()
	queue.stored=Stream.ExitBlocks.MAX_STORED-1
	queue.submit(capture)
	queue.drain()
	assert(capture.encoded_blocks.is_empty() and queue.jobs.is_empty())
	assert(Stream.new().write_checkpoint(path+".tmp",state).digest==serial.digest)
	print("EXIT_PIPELINE block encoding, byte comparison and fallback OK")

func _check_digest() -> void:
	var bytes:="Запись 🎮".repeat(32768).to_utf8_buffer()
	for tables in [false,true]:
		var reference:=HashingContext.new()
		assert(Codec.start_digest(reference,tables) and reference.update(bytes)==OK)
		var actual:=Codec.CheckpointDigest.new()
		assert(actual.start(tables))
		assert(actual.update(bytes.slice(0,51))==OK and actual.update(bytes.slice(51))==OK)
		assert(actual.finish()==reference.finish())
	print("EXIT_PIPELINE SHA-256 reference OK")

func _check_capture_budget() -> void:
	# Stage a real verified interior frame without depending on machine RAM.
	var capture:=Stream.CapturedRows.new("team_chemistry")
	capture._width=Stream.DENSE_FRAME_CHARS
	var chunk:="x".repeat(Stream.DENSE_FRAME_CHARS)
	capture.append("{\"text\":\"")
	capture.append(chunk)
	capture.append("🎮".repeat(Stream.DENSE_FRAME_CHARS))
	assert(capture.raw_bytes<=Stream.CapturedRows.RAW_COPY_BUDGET)
	var job:=Stream.ExitPack.new()
	job.raw=capture.frames[1]
	job.prepare()
	assert(job.digest.length()==64)
	capture._prepared[1]=[job.packed,job.digest]
	capture.buffer_bytes+=job.packed.size()
	assert(capture.raw_frame(1)==job.raw and capture.buffer_bytes>capture.raw_bytes)
	capture.append(chunk)
	capture.append("\"}")
	assert(capture.finish() and capture._prepared.is_empty())
	assert(capture.raw_bytes>Stream.CapturedRows.RAW_COPY_BUDGET)
	assert(capture._staged.size()==1 and capture.prepared_frame(1)==job.packed)
	assert(capture.raw_frame(1)==job.raw)
	assert(capture.buffer_bytes==capture.raw_bytes-job.raw.size()+job.packed.size())
	assert(capture.frames[0][0]==123 and capture.frames[-1][-1]==125)
	assert(job.raw.size()>Stream.Blocks.Block.LIMIT and not capture.can_block())
	print("EXIT_PIPELINE verified prefix released, byte accounting OK")

func _check_ordered_verification(path: String) -> void:
	const WIDTH:=512*1024
	var raw:=PackedByteArray()
	raw.resize(Codec.READ_PIPE_MIN_BYTES+1)
	for i in range(0,raw.size(),WIDTH):
		raw[i]=(i>>19)+1
	var digest:=Codec._raw_digest(raw)
	assert(Codec._write_chunked(path,raw,WIDTH))
	assert(Codec.verify_digest(path,digest))
	# Two large compressed frames are pending when the reader sees the
	# malformed third header. An immediate retry must own a clean queue.
	var file:=FileAccess.open(path,FileAccess.READ_WRITE)
	file.seek(Codec.HEADER_BYTES)
	for i in 2:
		assert(file.get_32()==WIDTH)
		var stored:=file.get_32()
		assert(stored>0 and stored<WIDTH)
		file.seek(file.get_position()+stored)
	var third:=file.get_position()
	file.store_32(0)
	file.close()
	assert(not Codec.verify_digest(path,digest))
	file=FileAccess.open(path,FileAccess.READ_WRITE)
	file.seek(third)
	file.store_32(WIDTH)
	file.close()
	assert(Codec.verify_digest(path,digest))
	# Different content with the expected digest in the file header.
	raw[WIDTH*2]+=1
	assert(Codec._write_chunked(path,raw,WIDTH,digest))
	assert(not Codec.verify_digest(path,digest))
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	print("EXIT_PIPELINE ordered verification, damaged frame and retry OK")

func _check_shared_rows(path: String) -> void:
	var manager:=Save.new()
	root.add_child(manager)
	manager.save_path=path
	var notes:=["с".repeat(3*Stream.FRAME_CHARS)]
	var tail:=Stream.CapturedRows.new("notes",true)
	var guard:={"field":"notes","origin":notes,"live":{"notes":notes},"path":path,
		"deadline":0,"notify":Callable(),"can_capture":func() -> bool: return false}
	paused=true
	assert(not await manager._capture_exit_rows(tail,notes,2,guard))
	assert(tail.frames.size()>=3 and tail._staging.is_empty())
	paused=false
	print("EXIT_PIPELINE cancelled tail drained")
	var graph: Dictionary={}
	var players: Array=[]
	for i in 256:
		var id:="npc_%04d"%i
		players.append({"id":id})
		graph[id]={}
		for j in i:
			var other: String=players[j].id
			var row: Array=[i+1,j,2,11,63,264,50.3]
			row.make_read_only()
			graph[id][other]=row
			graph[other][id]=row
	var state:={"elo":750,"player_name":"Проверка","faceit_players":players,"identity_knowledge_v1":{},"team_chemistry":graph}
	var months: Dictionary={}
	var recent: Array=[]
	for i in range(11,0,-1):
		months[str(i)]={"label":"месяц %d"%i,"score":i+0.125}
		recent.append({"room":"зал №%d"%i,"players":["А","Б"]})
	state["monthly_faceit_ladder"]={"archive":months}
	state["live_faceit"]={"recent":recent}
	var maps: Dictionary={}
	for i in range(259,0,-1):
		var id:="матч_%d"%i
		maps[id]={"id":id,"rating":i/32.0,"map":"Dust2","score":[13,i%12]}
	maps["матч_11"]["note"]="Разбор карты ".repeat(128)
	var expected_maps:=JSON.stringify(maps,"",true,true)
	state["profile_match_archive"]={"maps":maps,"cold_match_archive_v1":{}}
	var expected:=JSON.stringify(graph,"",true,true)
	paused=true
	assert(await manager.queue_settled_save(state))
	assert(await manager.flush_queued_saves())
	paused=false
	var restored:=Codec.read_dictionary(path)
	assert(restored.monthly_faceit_ladder.archive==months)
	assert(restored.live_faceit.recent==recent)
	assert(restored.profile_match_archive.maps==JSON.parse_string(expected_maps))
	assert(JSON.stringify(maps,"",true,true)==expected_maps)
	assert(restored.team_chemistry==JSON.parse_string(expected))
	assert(JSON.stringify(graph,"",true,true)==expected)
	manager.free()
	preload("res://scripts/save_manager/exit_release.gd").new().run(state)
	assert(players.size()==256 and graph.size()==256)
	assert(is_same(graph.npc_0000.npc_0001,graph.npc_0001.npc_0000))
	assert(JSON.stringify(graph,"",true,true)==expected)
	for suffix in ["",".size-report.json"]:
		assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))==OK)
	print("EXIT_PIPELINE shared teammate rows and release OK")

func _run() -> void:
	var path:="user://exit_pipeline_%d_%d.nrz"%[OS.get_process_id(),Time.get_ticks_usec()]
	_check_digest()
	_check_capture_budget()
	_check_ordered_verification(path)
	await _check_shared_rows(path)
	_check_blocks(path)
	var section:=Stream.CapturedRows.new("match_archive")
	section.append("[")
	for i in 9:
		if i>0: section.append(",")
		section.append(JSON.stringify({"id":i,"text":"Раунд 💡 ".repeat(65536)}))
	section.append("]")
	assert(section.frames.size()>=8)
	var state:={"elo":750,"match_archive":section,"player_name":"Проверка"}
	# Stage several non-contiguous frames explicitly so the same test runs
	# on small machines and the low-memory path. Keep both edges intact.
	for i in [2,3,4,6]:
		var raw:=section.frames[i]
		section.frames[i]=raw.compress(FileAccess.COMPRESSION_ZSTD)
		section._staged[i]=[raw.size(),Codec._raw_digest(raw)]
	assert(section.finish())
	var initial:=Stream.new().write_checkpoint(path,state)
	assert(not initial.is_empty() and Codec.verify_digest(path,initial.digest))
	var file_hash:=FileAccess.get_sha256(path)
	print("EXIT_PIPELINE frames=",section.frames.size()," staged=",section._staged.size())
	# A bad interior frame must fail even when the next frame is already
	# being decoded. No unfinished reader may race a retry or stale file.
	for index in [2,3,6]:
		var record: Array=section._staged[index]
		var proof: String=record[1]
		record[1]="0".repeat(64)
		var attempt:=Stream.new().write_checkpoint(path+".tmp",state)
		assert(attempt.is_empty() and FileAccess.get_sha256(path)==file_hash)
		record[1]=proof
		var retry:=Stream.new().write_checkpoint(path+".tmp",state)
		assert(retry.digest==initial.digest and FileAccess.get_sha256(path+".tmp")==file_hash)
		print("EXIT_PIPELINE rejected=",index," retry_verified=true")
	var restored:=Codec.read_dictionary(path)
	assert(restored.match_archive.size()==9 and restored.match_archive[8].text=="Раунд 💡 ".repeat(65536))
	for suffix in ["",".tmp"]:
		assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))==OK)
	print("PASS exit frame verification and exact retry")
	quit()
