extends SceneTree
# File-only checkpoint staging. Repeated notes exercise multibyte splits,
# including a leading U+FEFF that is part of the text. No gameplay.
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
const ROWS:=1536

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var phase:=OS.get_environment("SAVE_BENCH_PHASE")
	var path:="user://ram_exit_%d_%d.nrz"%[OS.get_process_id(),Time.get_ticks_usec()]
	var text:="Раунд \ufeff🦊 MIRAGE ".repeat(1024)
	var archive:=Stream.CapturedRows.new("match_archive",true)
	var expected:=HashingContext.new()
	assert(expected.start(HashingContext.HASH_SHA256)==OK)
	var started:=Time.get_ticks_usec()
	archive.append("[")
	assert(expected.update("[".to_utf8_buffer())==OK)
	for i in ROWS:
		var line:=("" if i==0 else ",")+JSON.stringify({"id":i,"map":"MIRAGE","note":text},"",true,true)
		assert(expected.update(line.to_utf8_buffer())==OK)
		archive.append(line)
		if (i+1)%384==0:
			print("RAM_EXIT ",phase," rows=",i+1," memory_bytes=",OS.get_static_memory_usage()," buffer_bytes=",archive.buffer_bytes)
	archive.append("]")
	assert(expected.update("]".to_utf8_buffer())==OK and archive.finish())
	var captured:=Time.get_ticks_usec()
	var actual:=HashingContext.new()
	assert(actual.start(HashingContext.HASH_SHA256)==OK)
	for i in archive.frames.size():
		var bytes:=archive.raw_frame(i)
		assert(not bytes.is_empty() and actual.update(bytes)==OK)
	assert(expected.finish()==actual.finish())
	assert(archive.frames.size()>32)
	print("RAM_EXIT ",phase," frames=",archive.frames.size()," raw_bytes=",archive.raw_bytes,
		" buffer_bytes=",archive.buffer_bytes," capture_us=",captured-started," memory_bytes=",OS.get_static_memory_usage())
	var start:=Time.get_ticks_usec()
	var report:=Stream.new().write_checkpoint(path,{"player_name":"Проба","elo":850,"match_archive":archive})
	assert(not report.is_empty() and Codec.verify_digest(path,report.digest))
	print("RAM_EXIT ",phase," digest=",report.digest," write_verify_us=",Time.get_ticks_usec()-start,
		" peak_bytes=",OS.get_static_memory_peak_usage())
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	print("PASS RAM_EXIT ",phase)
	quit()
