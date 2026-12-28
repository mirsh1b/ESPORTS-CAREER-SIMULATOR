extends SceneTree
# Synthetic archive only. Opaque fixed bytes make the payload size repeatable
# independently of how compressible any particular player's match history is.
const Save=preload("res://scripts/save_manager.gd")
const Cold=preload("res://scripts/cold_match_archive.gd")
const PAGES:=192
const COUNT:=PAGES*Cold.PAGE_ROWS

func _initialize() -> void:
	_run.call_deferred()

func _measure(stage: String,start: int) -> int:
	var now:=Time.get_ticks_usec()
	print("RAM_ARCHIVE ",JSON.stringify({"phase":OS.get_environment("SAVE_BENCH_PHASE"),
		"stage":stage,"pages":PAGES,"records":COUNT,"elapsed_us":now-start,
		"memory_bytes":OS.get_static_memory_usage(),"peak_bytes":OS.get_static_memory_peak_usage()}))
	return now

func _card(i: int,rng: RandomNumberGenerator) -> Dictionary:
	var data:=PackedByteArray()
	data.resize(1024)
	for at in range(0,data.size(),4): data.encode_u32(at,rng.randi())
	return {"map":"Мираж","serial":str(i),"payload":Marshalls.raw_to_base64(data)}

func _run() -> void:
	var save:=Save.new()
	root.add_child(save)
	var path:=ProjectSettings.globalize_path("user://archive_%d.nrz"%OS.get_process_id())
	save.save_path=path
	var archive:={"maps":{}}
	var career:={"player_name":"Архив","elo":850,"day":1,"profile_match_archive":archive}
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	var start:=_measure("start",Time.get_ticks_usec())
	for i in COUNT:
		archive.maps[str(i+1)]=_card(i,rng)
		if (i+1)%Cold.PAGE_ROWS==0: Cold.archive_unreferenced(archive,{})
	assert(Cold.live_state(career).pages.size()==PAGES and archive.maps.is_empty())
	start=_measure("fixture",start)
	assert(save._write(path,career))
	_measure("published",start)
	var digest:=FileAccess.get_sha256(path)
	print("RAM_ARCHIVE file_sha256=",digest," file_bytes=",FileAccess.get_size(path))
	assert(not digest.is_empty())
	start=Time.get_ticks_usec()
	assert(save._write(path,career) and FileAccess.get_sha256(path)==digest)
	_measure("repeat",start)
	rng.seed=1234
	for i in COUNT:
		assert(Cold.card(archive,str(i+1))==_card(i,rng))
		if (i+1)%2048==0: print("RAM_ARCHIVE verified=",i+1)
	Cold.clear_cache()
	save.free()
	assert(DirAccess.remove_absolute(path)==OK)
	DirAccess.remove_absolute(path+Save.CheckpointIndex.SUFFIX)
	DirAccess.remove_absolute(path+".size-report.json")
	print("PASS RAM_ARCHIVE_BENCH")
	quit()
