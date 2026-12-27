extends SceneTree
# A sealed, file-only archive. No live career, calendar or matches.
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const Codec=preload("res://scripts/career_save_codec.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var path:="user://exit_pipeline_%d_%d.nrz"%[OS.get_process_id(),Time.get_ticks_usec()]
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
