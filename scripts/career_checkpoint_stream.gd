extends RefCounted
const DailyPages=preload("res://scripts/daily_stat_pages.gd")
# Save Engine 2: write framed NRZ2 / compact NRZ3 checkpoints without constructing a
# single world-sized JSON String. NRZ3 has distinct magic so an older reader
# cannot mistake a packed table for a playable career. Frame indexes are disposable
# process-local acceleration data, never required to load or repair a save.
const Blocks=preload("res://scripts/career_field_blocks.gd")
var _collect: CapturedRows
const Rows = preload("res://scripts/career_row_codec.gd")
const Codec = preload("res://scripts/career_save_codec.gd")
const Cold = preload("res://scripts/cold_match_archive.gd")
const FRAME_CHARS := 512 * 1024
# Still NRZ3: independently decompressible Zstd frames, unchanged JSON and digests.
# Limit the wider window to large ordinary sections; cold pages must retain their
# original directly seekable boundaries. At most 6 MiB even for four-byte UTF-8.
const DENSE_FRAME_CHARS := 3 * FRAME_CHARS
const DENSE_SETTING := "career_storage/dense_frames"
const LARGE_ROWS := 128
# Bound the descriptor-only staging queue for unusually large careers.
const MAX_DEFERRED_FRAMES := 8192

class FrameLayout:
	static func parallel_memory() -> bool:
		const RESERVE:=2*1024*1024*1024
		var commit:=Codec.LoadBudget.new().remaining()
		if commit>=0 and commit<RESERVE: return false
		return int(OS.get_memory_info().get("available",0))>=RESERVE

	static func width(key: String,tables: bool) -> int:
		if not tables or key=="profile_match_archive" or OS.has_feature("web"): return FRAME_CHARS
		# Repeated column names and numbers benefit from a longer window.
		# Preserve small frames for unrelated fields and indexed cold pages.
		if key==Rows.PLAYERS: return DENSE_FRAME_CHARS
		return DENSE_FRAME_CHARS if (ProjectSettings.has_setting(DENSE_SETTING) and ProjectSettings.get_setting_with_override(DENSE_SETTING)) else FRAME_CHARS

var _frame_chars:=FRAME_CHARS
var _tables:=false
var _file: FileAccess
var _source: FileAccess
var _source_bytes := 0
var _hash: Codec.CheckpointDigest
var _parts := PackedStringArray()
var _chars := 0
var _total := 0
var _ok := true
var _section: Array = []
var _previous: Array = []
var _sections: Dictionary = {}
var _frame_index := 0
var _reused_frames := 0
var _encoded_frames := 0
var _frozen_reused := false
var _path := ""
var _allow_noop := false
var _edge := false
var _out_offset := Codec.HEADER_BYTES
var _deferred: Array[Dictionary] = []
var _previous_by_digest: Dictionary = {}
var _previous_index_ready := false
var _page_frames: Dictionary = {}
var _page_sources: Dictionary = {}
var _previous_page_frames: Dictionary = {}
var _previous_page_sources: Dictionary = {}
var _source_path: String=""
var _previous_checkpoint: Dictionary={}
var _reused_pages := 0
# Per verified file only. Never serialize this index or use it for recovery.
var _growth: Array=[]
var _old_growth: Array=[]
var _certified_days: Dictionary={}
var _daily: Dictionary={}
var _old_daily: Dictionary={}
var _daily_bytes:=0
var _daily_mode:=""

const CAPTURE_FIELDS:=["faceit_players","identity_knowledge_v1","match_archive"]

# Only the frozen byte payload goes to a helper. No JSON, career, files,
# shared hash contexts or publication state are accessed by these jobs.
class ExitPack:
	var raw: PackedByteArray
	var digest: String
	var packed := PackedByteArray()
	var task := -1
	var index := -1

	func encode() -> void:
		packed=raw.compress(FileAccess.COMPRESSION_ZSTD)

	# Prepared bytes may replace an in-memory frame only after exact
	# round-trip verification. A failed job leaves the raw frame untouched.
	func prepare() -> void:
		encode()
		if packed.is_empty() or packed.size()>=raw.size(): return
		if packed.decompress(raw.size(),FileAccess.COMPRESSION_ZSTD)!=raw: return
		digest=Codec._raw_digest(raw)

var _packs: Array[ExitPack]=[]
var _exit_lanes:=1
var _lanes:=1

# Only used on a settled, paused exit. Seal complete JSON frames as UTF-8
# while capturing: retaining every row as UTF-32 until the writer joins
# otherwise costs almost four times the payload on a mature career.
# Never attach this marker to the live career or to either save format.
class CapturedRows:
	# Only a prehistory capture uses this reference. Keep its identity for
	# the next verified checkpoint without ever caching mutable rows.
	var frozen_source: Dictionary={}
	# Cap redundant raw copies per section in bytes, independent of frame
	# width and UTF-8 density. Raw-only frames and the two boundary frames
	# stay available. Never discard an unverified or incompressible frame.
	const RAW_COPY_BUDGET:=8*1024*1024
	var compact:=false
	var prefix: String
	var frames: Array[PackedByteArray] = []
	var _width:=FRAME_CHARS
	var raw_bytes:=0
	var buffer_bytes:=0
	var _pending := PackedStringArray()
	var _count := 0
	var _valid := true
	var _can_stage := false
	var _staging: Array[ExitPack]=[]
	var _stage_lanes:=1
	var _keep_raw:=false
	var _prepared: Dictionary={}
	var _staged: Dictionary={}
	var encoded_blocks: Array[PackedByteArray]=[]

	func _init(key: String,stage: bool=false,tables: bool=false) -> void:
		_width=FrameLayout.width(key,tables)
		_can_stage=stage and not OS.has_feature("web") and OS.get_processor_count()>2
		# Compact dictionary blocks are regrouped before compression. Prepared
		# outer frames cannot be reused there. Keep low-memory staging available.
		if _can_stage and FrameLayout.parallel_memory():
			if tables and key in Blocks.FIELDS: _can_stage=false
			elif OS.get_processor_count()>=8: _stage_lanes=3
		# Reserve the writer's prefix in the first frame; the writer still
		# supplies its own actual prefix, including the first-field exception.
		prefix=(Codec.FIELD_SEPARATOR if tables else ",")+JSON.stringify(key,"",true,true)+":"
		# _emit_blocks builds its inner dictionary with CapturedRows.new("").
		# Match those seams even in dense builds so an unchanged autosave
		# and a settled exit produce identical compressed dictionary blocks.
		if tables and key in Blocks.FIELDS:
			_width=FRAME_CHARS
			prefix=',"":'
		_count=prefix.length()

	func append(text: String) -> void:
		var cursor:=0
		while _valid and cursor<text.length():
			var take:=mini(_width-_count,text.length()-cursor)
			_pending.append(text if take==text.length() else text.substr(cursor,take))
			_count+=take
			cursor+=take
			if _count==_width: _seal()

	func _seal() -> void:
		if _pending.is_empty(): return
		var bytes:="".join(_pending).to_utf8_buffer()
		_pending.clear()
		_count=0
		if bytes.is_empty() or bytes.size()>Codec.CHUNK_BYTES:
			_valid=false
			return
		frames.append(bytes)
		raw_bytes+=bytes.size()
		buffer_bytes+=bytes.size()
		# Once the section outgrows the small-section fast path, the raw
		# prefix would otherwise stay resident until the entire save commits.
		# Only verified interior frames have a prepared replacement.
		if raw_bytes>RAW_COPY_BUDGET and not _prepared.is_empty():
			for index in _prepared:
				var pair: Array=_prepared[index]
				var size:=frames[index].size()
				_staged[index]=[size,pair[1]]
				frames[index]=pair[0]
				buffer_bytes-=size
			_prepared.clear()
		# Overlap compression + frame hashing with the next CPU batch.
		# Small sections on roomy machines can skip a decompression pass.
		if _can_stage and frames.size()>2:
			join_staged(_stage_lanes-1)
			if frames.size()==3 or frames.size()%32==0:
				_keep_raw=raw_bytes<=RAW_COPY_BUDGET and int(OS.get_memory_info().get("available",0))>=2*1024*1024*1024
			if not _can_stage: return
			var job:=ExitPack.new()
			job.index=frames.size()-2
			job.raw=frames[job.index]
			job.task=WorkerThreadPool.add_task(job.prepare,true,"Checkpoint memory frame")
			if job.task>=0: _staging.append(job)
			else: _can_stage=false

	# Each job owns a frozen byte buffer. Only the producer updates the
	# ordered frame list, and a failed job always leaves the raw frame intact.
	func join_staged(keep: int=0) -> void:
		while _staging.size()>keep:
			var job: ExitPack=_staging.pop_front()
			if WorkerThreadPool.wait_for_task_completion(job.task)!=OK:
				_can_stage=false
				continue
			if job.digest.length()!=64: continue
			if _keep_raw and raw_bytes<=RAW_COPY_BUDGET:
				_prepared[job.index]=[job.packed,job.digest]
				buffer_bytes+=job.packed.size()
			else:
				_staged[job.index]=[job.raw.size(),job.digest]
				frames[job.index]=job.packed
				buffer_bytes-=job.raw.size()-job.packed.size()

	func raw_frame(index: int,proof: Variant=null) -> PackedByteArray:
		if not _staged.has(index):
			if proof is Dictionary and _prepared.has(index): proof["digest"]=_prepared[index][1]
			return frames[index]
		var meta: Array=_staged[index]
		var raw:=decode_staged(frames[index],meta[0],meta[1])
		if not raw.is_empty() and proof is Dictionary: proof["digest"]=meta[1]
		return raw

	static func decode_staged(packed: PackedByteArray,size: int,digest: String) -> PackedByteArray:
		var raw:=packed.decompress(size,FileAccess.COMPRESSION_ZSTD)
		if raw.size()!=size or Codec._raw_digest(raw)!=digest: return PackedByteArray()
		return raw

	func prepared_frame(index: int) -> PackedByteArray:
		if _prepared.has(index): return _prepared[index][0]
		return frames[index] if _staged.has(index) else PackedByteArray()

	func finish() -> bool:
		_seal()
		join_staged()
		_staged.make_read_only()
		_prepared.make_read_only()
		frames.make_read_only()
		return _valid and not frames.is_empty()

	func text_frame(bytes: PackedByteArray) -> String:
		# A U+FEFF at the split is string data, not a byte-order mark.
		var marked:=PackedByteArray([32])
		marked.append_array(bytes)
		return marked.get_string_from_utf8().substr(1)

	func json_value() -> String:
		var pieces:=PackedStringArray()
		for i in range(frames.size()):
			var bytes:=raw_frame(i)
			if bytes.is_empty(): return ""
			pieces.append(text_frame(bytes))
		return "".join(pieces)

	func can_block() -> bool:
		if raw_bytes<2*1024*1024 or raw_bytes>Blocks.MAX_BYTES or frames.size()>1024: return false
		if frames.is_empty() or frames[0].is_empty() or frames[0][0]!=123: return false
		# A compressed frame can hide a dense UTF-8 payload larger than
		# the block reader permits. Keep that section on the raw stream.
		for index in _staged:
			if _staged[index][0]>Blocks.Block.LIMIT: return false
		return not frames.any(func(frame): return frame.size()>Blocks.Block.LIMIT)

func prepare_frozen_archive(archive: Dictionary,tables: bool) -> CapturedRows:
	# Called on a dedicated thread with the manager's recursively sealed
	# archive. Reuse the writer's exact ordering, separators and map encoder.
	var section:=CapturedRows.new("world_prehistory",true,tables)
	_collect=section
	_emit_value(archive,2,0,true)
	_collect=null
	if not section.finish() or not _ok: return null
	section.frozen_source=archive
	return section

static func captured(career: Dictionary) -> bool:
	for key in CAPTURE_FIELDS:
		if career.get(key) is CapturedRows: return true
	return false

# The legacy fallback also needs raw JSON, never a quoted string or Object.
# Only the root and the non-cold branches of the match archive can contain
# capture markers. Unknown key shapes keep the original serializer.
static func fallback_json(career: Dictionary) -> String:
	career=DailyPages.portable(Cold.portable_for_fallback(career))
	career=Rows.Encounters.portable(Rows.NpcPages.portable(career,true))
	if not captured(career): return JSON.stringify(career,"",true,true)
	if compact_capture(career): return "" # never downgrade captured tuples to plain JSON
	return _captured_object(career,true)

static func _captured_object(data: Dictionary,root: bool) -> String:
	var keys:=data.keys()
	for key in keys:
		if not key is String: return JSON.stringify(data,"",true,true)
	keys.sort()
	var fields:=PackedStringArray()
	for key in keys:
		var value: Variant=data[key]
		var raw: String
		if value is CapturedRows: raw=value.json_value()
		elif root and key=="profile_match_archive" and value is Dictionary:
			raw=_captured_object(value,false)
		else: raw=JSON.stringify(value,"",true,true)
		if raw.is_empty(): return ""
		fields.append(JSON.stringify(key,"",true,true)+":"+raw)
	return "{"+",".join(fields)+"}"

static func compact_capture(career: Dictionary) -> bool:
	for k in Rows.FIELDS:
		var data: Variant=career.get(k)
		if data is CapturedRows and data.compact: return true
	return false

static func compact_tables(career: Dictionary) -> bool:
	var players: Variant=career.get(Rows.PLAYERS)
	var observers: Variant=career.get(Rows.KNOWLEDGE)
	if players is CapturedRows or observers is CapturedRows:
		return players is CapturedRows and observers is CapturedRows and players.compact and observers.compact
	if not players is Array or players.size()<LARGE_ROWS or not observers is Dictionary: return false
	# Restrict the new format to ordinary root keys accepted by the
	# section reader. Other saves keep their original full JSON fallback.
	for key in career:
		if not key is String or key.is_empty() or key.length()>150 or not key.is_valid_ascii_identifier(): return false
	for id in observers:
		if not id is String: return false
	return true

static func string_root(career: Dictionary) -> Dictionary:
	var convert:=false
	for key in career:
		if key is StringName: convert=true
		elif not key is String: return career
	if not convert: return career
	var out: Dictionary={}
	for key in career:
		var name:=str(key)
		if out.has(name): return career
		out[name]=career[key]
	return out

static func eligible(career: Dictionary) -> bool:
	if captured(career): return true
	if Cold.has_runtime_pages(career): return true
	for key in career:
		if not key is String: return false
	var archive: Variant = career.get("world_prehistory",{})
	var played: Variant = career.get("profile_match_archive",{})
	var roster: Variant = career.get("faceit_players",[])
	var own_matches: Variant = career.get("match_archive",[])
	var cold: Variant = played.get("cold_match_archive_v1",{}) if played is Dictionary else {}
	if cold is Dictionary and cold.get("index") is Dictionary and cold["index"].size()>=LARGE_ROWS: return true
	return (archive is Dictionary and archive.get("maps") is Array and archive["maps"].size()>=LARGE_ROWS) or (played is Dictionary and played.get("maps") is Dictionary and played["maps"].size()>=LARGE_ROWS) or (roster is Array and roster.size()>=LARGE_ROWS) or (own_matches is Array and own_matches.size()>=LARGE_ROWS)

# Source must be a previously verified primary (the manager checks its exact
# file digest). Every new checkpoint still receives an independent full
# verification before atomic publication. No dependency on an older file.
func write_checkpoint(path: String, career: Dictionary, source_path: String = "", previous: Dictionary = {}, frozen_archive: Dictionary = {}, allow_noop: bool = false, certified_days: Dictionary = {}) -> Dictionary:
	_certified_days=certified_days
	var prepared: Variant=career.get("world_prehistory")
	if prepared is CapturedRows: frozen_archive=prepared.frozen_source
	for key in career:
		if not key is String: return {}
	# Don't multiply Zstd scratch space on a machine already under pressure.
	# Only paused exit captures use this; ordinary autosave stays serial.
	if captured(career) and not OS.has_feature("web") and OS.get_processor_count()>2:
		var available:=int(OS.get_memory_info().get("available",-1))
		if available>=512*1024*1024: _exit_lanes=mini(OS.get_processor_count()-1,4)
	# The generic JSON serializer must never see a disk locator via an
	# unknown dictionary-key shape that bypasses the page emitter.
	if Cold.has_runtime_pages(career):
		for container in [career["profile_match_archive"],Cold.live_state(career),Cold.live_state(career)["pages"]]:
			for key in container:
				if not key is String: return {}
	_tables=compact_tables(career)
	career=Rows.NpcPages.portable(career,not _tables)
	if not _tables: career=Rows.Encounters.portable(career)
	# Three times the source per job: do not multiply peak Zstd scratch by all
	# four exit lanes. Periodic saves remain serial; no job ever reads live state.
	if FrameLayout.width(Rows.PLAYERS,_tables)>FRAME_CHARS: _exit_lanes=mini(_exit_lanes,2)
	if not _tables and compact_capture(career): return {}
	_hash=Codec.CheckpointDigest.new()
	if not _hash.start(_tables): return {}
	if not source_path.is_empty() and source_path!=path and not previous.is_empty():
		_source = FileAccess.open(source_path,FileAccess.READ)
		if _source!=null:
			_source_bytes=_source.get_length()
			if _source_bytes<=Codec.HEADER_BYTES or not Codec.chunked(_source.get_buffer(4).get_string_from_ascii()):
				_source.close()
				_source=null
	_path=path
	_allow_noop=allow_noop and _source!=null and not FileAccess.file_exists(path) and str(previous.get("digest","")).length()==64
	if not _allow_noop and not _open_output():
		if _source!=null: _source.close()
		return {}
	_edge=true
	_append("{")
	_flush()
	_edge=false
	var keys := career.keys()
	keys.sort()
	# Start the large independent JSON parses before the roster jobs.
	# NRZ3 has explicit top-level separators; NRZ2 retains sorted fields.
	if _tables and keys.size()>2:
		for field in ["team_life","cybershoke","aim_hub","team_chemistry","profile_match_archive"]:
			if keys.has(field):
				keys.erase(field)
				keys.push_front(field)
	var first := true
	var old_sections: Dictionary = previous.get("sections",{}) if _source!=null else {}
	if _source!=null:
		_previous_page_frames=previous.get("page_frames",{})
		_previous_page_sources=previous.get("page_sources",{})
		_source_path=source_path
		_previous_checkpoint=previous
		_old_growth=previous.get("growth_index",[])
		_old_daily=previous.get("daily_index",{})
	var trace:=OS.get_environment("NR_PROFILE_MAX")=="1" and not captured(career)
	var timings: Dictionary={}
	for key in keys:
		if not _ok: break
		var section_start:=Time.get_ticks_usec() if trace else 0
		_frame_chars=FrameLayout.width(key,_tables)
		_daily_mode=key if key in ["cybershoke","aim_hub"] else ""
		var raw_start:=_total
		var disk_start:=_out_offset
		var prefix := ("" if first else (Codec.FIELD_SEPARATOR if _tables else ","))+JSON.stringify(key,"",true,true)+":"
		var blocks: bool=_tables and (key in Blocks.FIELDS or key==Blocks.ARCHIVE) and (career[key] is Dictionary or career[key] is CapturedRows)
		if blocks: prefix+=Blocks.MARK
		first=false
		var old: Dictionary = old_sections.get(key,{})
		_section=[]
		_previous=old.get("frames",[])
		_previous_by_digest={}
		_previous_index_ready=false
		_frame_index=0
		# Only a recursively frozen archive explicitly identified by the main
		# thread can skip serialization. Reference identity alone is not safe.
		var frozen: bool=key=="world_prehistory" and not frozen_archive.is_empty() and is_same(career[key],frozen_archive)
		var reuse_frozen: bool = frozen and is_same(previous.get("frozen_archive"),frozen_archive) and old.get("prefix","")==prefix and not _previous.is_empty()
		if reuse_frozen:
			for frame in _previous:
				if not _reuse(frame):
					_ok=false
					break
			_frozen_reused=_ok
		else:
			_append(prefix)
			var depth := 1 if key=="faceit_players" else (3 if key=="profile_match_archive" else 2)
			if _tables and key in Rows.FIELDS and not career[key] is CapturedRows:
				_emit_table(key,career[key])
			elif blocks and key!=Blocks.ARCHIVE:
				_emit_blocks(career[key],depth)
			else:
				_emit_value(career[key],depth,1 if key=="profile_match_archive" else 0,frozen)
			_flush(true)
		if trace and key in [Rows.PLAYERS,Rows.KNOWLEDGE,"profile_match_archive","cybershoke","live_faceit"]:
			timings[key+"_us"]=Time.get_ticks_usec()-section_start
		_sections[key]={"prefix":prefix,"frames":_section,"raw_bytes":_total-raw_start,"stored_bytes":_out_offset-disk_start}
		_previous=[]
		_previous_by_digest={}
		_section=[]
		_frame_index=0
	if trace and _ok:
		timings["day"]=career.get("day",1)
		timings["reused_frames"]=_reused_frames
		timings["encoded_frames"]=_encoded_frames
		print("CHECKPOINT_PROFILE ",JSON.stringify(timings))
	if _ok:
		_edge=true
		_append("}")
		_flush()
		_edge=false
	# Compare the live extent again before using this source in a decision.
	# Final storage verification still reopens and checks the whole new file.
	if _ok and _source!=null and _source.get_length()!=_source_bytes: _ok=false
	var digest := ""
	if _ok and _total>0:
		digest=_hash.finish().hex_encode()
	# All data frames matched a verified source, and the complete logical
	# JSON digest agrees. Leave the verified primary untouched.
	if _ok and _file==null and _allow_noop and digest==previous.get("digest",""):
		if _source!=null: _source.close()
		_deferred.clear()
		return {"digest":digest,"unchanged":true,"reused_frames":_reused_frames,"encoded_frames":0,"raw_bytes":_total,"reused_pages":_reused_pages}
	# An insertion/removal/reordering can change the total digest even when
	# every individual frame was reused. Materialize the deferred frames.
	if _ok and _file==null: _open_output()
	if _ok and _file!=null and digest.length()==64:
		_file.seek(4)
		_file.store_64(_total)
		_file.store_buffer(digest.to_ascii_buffer())
		_file.flush()
		_ok=_file.get_error()==OK
	if _file!=null: _file.close()
	if _source!=null: _source.close()
	if not _ok or digest.length()!=64: return {}
	return {"digest":digest,"growth_index":_growth,"daily_index":_daily,"sections":_sections,"frozen_archive":frozen_archive,"reused_frames":_reused_frames,"encoded_frames":_encoded_frames,"frozen_reused":_frozen_reused,"raw_bytes":_total,"page_frames":_page_frames,"page_sources":_page_sources,"reused_pages":_reused_pages}

# Only detached snapshot rows enter a worker. A small contiguous range
# amortizes scheduling and joins without buffering the entire table.
class RowJob:
	var field: String
	var borrowed: Array[Dictionary]=[]
	var encoded: Array[String]=[]
	var before: Array=[]
	var after: Array=[]
	var task := -1

	func run() -> void:
		for row in borrowed:
			var i:=encoded.size()
			encoded.append(Rows.encode(field,row,before[i] if i<before.size() else null,after[i] if i<after.size() else null))
		borrowed.clear()

func _append_row(ids: Array,index: int,text: String,separator: String) -> void:
	if not _ok: return
	if text.is_empty():
		_ok=false
		return
	if index>0: _append(separator)
	if not ids.is_empty(): _append(JSON.stringify(ids[index],"",true,true)+":")
	_append(text)

# An empty codec key means ordinary JSON array elements. In particular,
# prehistory maps keep their original comma separators, never NRZ3 seams.
func _emit_table(key: String,rows: Variant) -> void:
	var players:=key==Rows.PLAYERS
	var array:=rows is Array
	var separator:="," if key.is_empty() else ",\n"
	var ids: Array=[] if array else rows.keys()
	ids.sort()
	_append("[" if array else "{")
	var parallel:=not OS.has_feature("web") and WorkerThreadPool.get_caller_task_id()==-1 and OS.get_processor_count()>=4 and int(OS.get_memory_info().get("available",0))>=1024*1024*1024
	var width:=16 if players else (8 if array else 3)
	var lanes:=mini(4,maxi(2,OS.get_processor_count()-1)) if array else 3
	if _collect!=null: lanes=2 # Archive preparation overlaps the roster workers.
	var count: int=rows.size()
	var cursor:=0
	if players:
		_growth.resize(mini(count,2048))
		for i in _growth.size(): _growth[i]=Rows.GrowthIndex.new()
	while _ok and cursor<count:
		var first: Variant=rows[cursor] if array else rows[ids[cursor]]
		if not parallel or count-cursor<3 or not first is Dictionary:
			var before: Variant=_old_growth[cursor] if players and cursor<_old_growth.size() else null
			var after: Variant=_growth[cursor] if players and cursor<_growth.size() else null
			_append_row(ids,cursor,Rows.encode(key,first,before,after),separator)
			cursor+=1
			continue
		# Bounded helpers and the writer. Gather before starting any thread,
		# leaving malformed legacy rows to the serial path.
		var jobs: Array[RowJob]=[]
		var group_size:=mini(width,ceili(float(count-cursor)/lanes))
		var end:=cursor
		for lane in range(lanes):
			var job:=RowJob.new()
			job.field=key
			while end<count and job.borrowed.size()<group_size:
				var row: Variant=rows[end] if array else rows[ids[end]]
				if not row is Dictionary: break
				job.borrowed.append(row)
				if players:
					job.before.append(_old_growth[end] if end<_old_growth.size() else null)
					job.after.append(_growth[end] if end<_growth.size() else null)
				end+=1
			if job.borrowed.is_empty(): break
			jobs.append(job)
			if end==count or job.borrowed.size()<group_size: break
		for lane in range(jobs.size()-1):
			jobs[lane].task=WorkerThreadPool.add_task(jobs[lane].run,false,"Career archive rows")
		jobs.back().run()
		# Join even after a failed append. Only this writer owns punctuation,
		# frame boundaries, digests and the ordered output cursor.
		for lane in range(jobs.size()):
			var job:=jobs[lane]
			if job.task>=0:
				if WorkerThreadPool.wait_for_task_completion(job.task)!=OK:
					_ok=false
					continue
			elif lane<jobs.size()-1:
				job.run()
			for text in job.encoded:
				_append_row(ids,cursor,text,separator)
				cursor+=1
		if cursor!=end: _ok=false
	_append("]" if array else "}")

# Snapshot creation proved recursive immutability. Metadata changes
# independently, so cache only the date dictionary, never the book.
const DAILY_CACHE_BYTES:=32*1024*1024
func _daily_book(id: String,book: Dictionary) -> String:
	var days: Variant=book.get("days")
	if not days is Dictionary or not days.is_read_only() or _daily_bytes>=DAILY_CACHE_BYTES or not is_same(days,_certified_days.get(_daily_mode,{}).get(id)):
		return JSON.stringify(DailyPages.portable_book(book),"",true,true)
	var keys:=book.keys()
	for k in keys:
		if not k is String: return JSON.stringify(DailyPages.portable_book(book),"",true,true)
	keys.sort()
	var token:=_daily_mode+"/"+id
	var old: Array=_old_daily.get(token,[])
	var text: String
	var bytes: PackedByteArray
	if not old.is_empty() and is_same(days,old[0]):
		bytes=old[1]
		text=bytes.get_string_from_utf8()
	else:
		text=JSON.stringify(DailyPages.portable_days(days),"",true,true)
		bytes=text.to_utf8_buffer()
	_daily_bytes+=bytes.size()
	if _daily_bytes<=DAILY_CACHE_BYTES: _daily[token]=[days,bytes]
	return _book_json(book,keys,text)

# Only entries created above are eligible. The date dictionary is sealed
# recursively by the autosave owner. Metadata is always serialized afresh.
static func exit_book_json(book: Variant,old: Array) -> String:
	if not old.is_empty() and book is Dictionary and is_same(book.get("days"),old[0]):
		var keys: Array=book.keys()
		if keys.all(func(k): return k is String):
			keys.sort()
			return _book_json(book,keys,old[1].get_string_from_utf8())
	return JSON.stringify(DailyPages.portable_book(book),"",true,true)

static func _book_json(book: Dictionary,keys: Array,text: String) -> String:
	var parts:=PackedStringArray()
	for k in keys:
		parts.append(JSON.stringify(k)+":"+(text if k=="days" else JSON.stringify(book[k],"",true,true)))
	return "{"+",".join(parts)+"}"

# Both a detached checkpoint and the sliced exit capture feed the same
# bounded block writer. Retain the source byte stream for small dictionaries.
class BlockJob:
	var bytes: PackedByteArray
	var encoded: String
	var task: int=-1
	var parts: Array[PackedByteArray]=[]
	var target: CapturedRows
	func encode() -> void:
		var block:=Blocks.Block.encode(bytes)
		if not block.is_empty(): encoded=JSON.stringify(block)

	func prepare() -> void:
		for part in parts: bytes.append_array(part)
		encode()
		bytes=PackedByteArray()
		parts.clear()

# Prepare dictionary blocks while the owner captures the next field. Only
# sealed bytes cross this boundary. The original frames remain available
# for the ordinary writer on any failure, including a refused pool task.
class ExitBlocks:
	const MAX_STORED:=64*1024*1024
	var jobs: Array[BlockJob]=[]
	var stored:=0

	func drain(keep: int=0) -> void:
		while jobs.size()>keep:
			var job: BlockJob=jobs.pop_front()
			var ok:=WorkerThreadPool.wait_for_task_completion(job.task)==OK
			var target:=job.target
			if not ok or job.encoded.is_empty() or stored+job.encoded.length()>MAX_STORED:
				stored=MAX_STORED
				target.encoded_blocks.clear()
			else:
				# The block is just a number and standard Base64 in JSON.
				var text:=job.encoded.to_ascii_buffer()
				stored+=text.size()
				target.encoded_blocks.append(text)

	func submit(capture: CapturedRows) -> void:
		if stored>=MAX_STORED or not capture.can_block() or not capture._staged.is_empty(): return
		var i:=0
		while i<capture.frames.size():
			drain(3)
			if stored>=MAX_STORED:
				drain()
				capture.encoded_blocks.clear()
				return
			var job:=BlockJob.new()
			var size:=0
			while i<capture.frames.size() and size+capture.frames[i].size()<=Blocks.Block.LIMIT:
				job.parts.append(capture.frames[i])
				size+=capture.frames[i].size()
				i+=1
			job.target=capture
			job.task=WorkerThreadPool.add_task(job.prepare,true,"Exit dictionary block")
			if job.task<0:
				drain()
				capture.encoded_blocks.clear()
				return
			jobs.append(job)

# Keep all file operations and hashes on the writer. Jobs own only the
# bounded input for one block. Always join all lanes, including on failure.
func _write_blocks(jobs: Array[BlockJob]) -> void:
	for job in jobs:
		if job.task>=0 and WorkerThreadPool.wait_for_task_completion(job.task)!=OK: job.encode()
		if job.encoded.is_empty(): _ok=false
		if _ok:
			_append(",")
			_append(job.encoded)
	jobs.clear()

func _emit_blocks(value: Variant,depth: int) -> void:
	var capture: CapturedRows
	if value is CapturedRows:
		capture=value
	elif value is Dictionary:
		capture=CapturedRows.new("")
		_collect=capture
		_emit_value(value,depth)
		_collect=null
		if not capture.finish():
			_ok=false
			return
	else:
		_emit_value(value,depth)
		return
	if capture.frames.is_empty():
		_ok=false
		return
	# Unicode-heavy dense captures can exceed the numeric block limit.
	# Replay those frames directly through the normal stream instead.
	if not capture.can_block():
		_emit_captured(capture)
		return
	_append("["+JSON.stringify(Blocks.TAG))
	if not capture.encoded_blocks.is_empty():
		_lanes=_exit_lanes
		for text in capture.encoded_blocks:
			_append(",")
			_append(text.get_string_from_ascii())
		_append("]")
		_drain_packs()
		_lanes=1
		return
	var jobs: Array[BlockJob]=[]
	var bytes:=PackedByteArray()
	for i in range(capture.frames.size()+1):
		var last:=i==capture.frames.size()
		var part:=PackedByteArray() if last else capture.raw_frame(i)
		if not last and (part.is_empty() or part.size()>Blocks.Block.LIMIT):
			_ok=false
			break
		if last or bytes.size()+part.size()>Blocks.Block.LIMIT:
			var job:=BlockJob.new()
			job.bytes=bytes
			jobs.append(job)
			if not last and jobs.size()<_exit_lanes:
				job.task=WorkerThreadPool.add_task(job.encode,true,"Checkpoint dictionary block")
			if job.task<0:
				job.encode()
				_write_blocks(jobs)
				if not _ok: break
			bytes=PackedByteArray()
		bytes.append_array(part)
	_write_blocks(jobs)
	if _ok: _append("]")


# Split large containers only at safe JSON boundaries. Unknown dictionary
# key types and packed arrays use Godot's own serializer without conversion.
func _emit_value(value: Variant, depth: int, route: int=0, frozen: bool=false) -> void:
	if not _ok: return
	if value is CapturedRows:
		_emit_captured(value)
		return
	if route==3 and value is Dictionary:
		_emit_cold_pages(value)
		return
	if depth>0 and value is Array:
		_append("[")
		for i in range(value.size()):
			if not _ok: return
			if i>0: _append(",")
			_emit_value(value[i],depth-1)
		_append("]")
	elif depth>0 and value is Dictionary:
		var keys: Array = value.keys()
		for key in keys:
			if not key is String:
				if route==4: value=DailyPages.portable_ledger(value)
				elif depth==2 and not _daily_mode.is_empty(): value=DailyPages.portable_mode(value)
				_append(JSON.stringify(value,"",true,true))
				return
		keys.sort()
		_append("{")
		for i in range(keys.size()):
			if not _ok: return
			if i>0: _append(",")
			var key: String=keys[i]
			_append(JSON.stringify(key,"",true,true)+":")
			# The first checkpoint after a load has no reusable frames yet.
			# Only certified immutable maps enter the bounded row workers.
			if frozen and key=="maps" and value[key] is Array and value[key].is_read_only() and value[key].size()>=LARGE_ROWS:
				_lanes=_exit_lanes
				_emit_table("",value[key])
				_drain_packs()
				_lanes=1
				continue
			if route==4 and value[key] is Dictionary:
				_append(_daily_book(key,value[key]))
				continue
			if _tables and route==1 and key in Blocks.HOT:
				_emit_blocks(value[key],depth-1)
				continue
			var child_route := 2 if route==1 and key=="cold_match_archive_v1" else (3 if route==2 and key=="pages" else 0)
			if depth==2 and not _daily_mode.is_empty() and key=="profile_days": child_route=4
			_emit_value(value[key],depth-1,child_route)
		_append("}")
	else:
		_append(JSON.stringify(value,"",true,true))

# Frame boundaries coincide with individual cold-page JSON values. Existing
# NRZ2 readers still see the exact same concatenated JSON, but an indexed
# reader can seek to one page without decoding the rest of the career.
func _emit_cold_pages(pages: Dictionary) -> void:
	var keys := pages.keys()
	for key in keys:
		if not key is String:
			_append(JSON.stringify(pages,"",true,true))
			return
	keys.sort()
	_append("{")
	for i in range(keys.size()):
		if not _ok: return
		var key: String=keys[i]
		_append(("" if i==0 else ",")+JSON.stringify(key,"",true,true)+":")
		_flush()
		var start := _section.size()
		var page: Variant=pages[key]
		var disk: bool=page is Dictionary and Cold.is_disk_page(page)
		var resident: bool=page is Dictionary and Cold.is_resident_page(page)
		var sealed: bool=page is Dictionary and (Cold.is_sealed_packed(page) or disk or (resident and page.is_read_only() and Cold._resident_scalar_page(page)))
		var prior: Variant=_previous_page_frames.get(key)
		var can_reuse: bool=sealed and prior is Array and not prior.is_empty()
		if can_reuse:
			can_reuse=Cold.disk_matches(page,_source_path,_previous_checkpoint,prior) if disk else is_same(page,_previous_page_sources.get(key))
		if can_reuse:
			# Every byte belongs to the exact immutable packed object committed
			# previously. No JSON serialization of this page is necessary.
			for frame in prior:
				if not frame is Dictionary or not _reuse(frame):
					_ok=false
					return
				_frame_index+=1
			_reused_pages+=1
		else:
			var portable: Variant=Cold.materialize_page(page) if disk or resident else page
			# Never serialize a runtime locator or publish a missing page.
			if disk and (not portable is Dictionary or portable.is_empty()):
				_ok=false
				return
			_append(JSON.stringify(portable,"",true,true))
			_flush()
		if _ok:
			_page_frames[key]=_section.slice(start)
			if sealed: _page_sources[key]=page
	_append("}")

# Only detached bytes and scalar metadata go to workers. In particular,
# parallel readers must not index the same read-only container in Godot.
class FrameRead:
	var raw: PackedByteArray
	var index: int
	var digest: String
	var task:=-1

	func read(packed: PackedByteArray,size: int) -> void:
		raw=CapturedRows.decode_staged(packed,size,digest)

func _emit_aligned(value: CapturedRows) -> void:
	var first:=_parts[0].to_utf8_buffer()
	_parts.clear()
	_chars=0
	first.append_array(value.frames[0])
	var pending: Array[FrameRead]=[]
	var parallel:=_lanes>1 and not value._staged.is_empty() and WorkerThreadPool.get_caller_task_id()==-1
	var ahead:=2 if parallel and OS.get_processor_count()>=6 and FrameLayout.parallel_memory() else 1
	var next:=1
	var proof: Dictionary={}
	for i in value.frames.size():
		var current: FrameRead
		if not pending.is_empty() and pending[0].index==i: current=pending.pop_front()
		if current!=null and WorkerThreadPool.wait_for_task_completion(current.task)!=OK: _ok=false
		if not _ok: break
		while parallel and next<=i+ahead and next<value.frames.size():
			var index:=next
			next+=1
			if not value._staged.has(index): continue
			var meta: Array=value._staged[index]
			var job:=FrameRead.new()
			job.index=index
			job.digest=meta[1]
			job.task=WorkerThreadPool.add_task(job.read.bind(value.frames[index],meta[0]),true,"Checkpoint frame verification")
			if job.task<0:
				parallel=false
			else:
				pending.append(job)
		if i==0:
			_flush_bytes(first,value.frames.size()==1)
		elif current==null:
			proof.clear()
			var bytes:=value.raw_frame(i,proof)
			_flush_bytes(bytes,i==value.frames.size()-1,value.prepared_frame(i),str(proof.get("digest","")))
		else:
			_flush_bytes(current.raw,i==value.frames.size()-1,value.prepared_frame(i),current.digest)
	# A damaged frame or failed write must not leave work behind on retry.
	for job in pending:
		if WorkerThreadPool.wait_for_task_completion(job.task)!=OK: _ok=false

func _emit_captured(value: CapturedRows) -> void:
	if value.frames.is_empty():
		_ok=false
		return
	# Bound additional output buffers to three helpers, with one lane on
	# this independent writer. Drain before touching another field/page.
	if value.frames.size()>1: _lanes=_exit_lanes
	if _parts.size()!=1 or _parts[0]!=value.prefix:
		# The first field has no preceding comma; nested archive fields
		# can begin partway into a frame. Re-split using the actual prefix.
		for i in range(value.frames.size()):
			if not _ok: break
			var bytes:=value.raw_frame(i)
			if bytes.is_empty():
				_ok=false
				break
			_append(value.text_frame(bytes))
	else:
		_emit_aligned(value)
	_drain_packs()
	_lanes=1

func _drain_packs() -> void:
	# Never abandon a helper on a failed write. Serialize hashes, offsets,
	# deferred reuse and file output in exactly the original frame order.
	for job in _packs:
		if job.task>=0 and WorkerThreadPool.wait_for_task_completion(job.task)!=OK:
			_ok=false
		if not _ok: continue
		var stored:=job.packed.size() if not job.packed.is_empty() and job.packed.size()<job.raw.size() else 0
		_write_frame(job.raw,job.packed if stored>0 else job.raw,stored,job.digest)
		_encoded_frames+=1
	_packs.clear()

func _append(value: String) -> void:
	if _collect!=null:
		_collect.append(value)
		return
	var cursor := 0
	while _ok and cursor<value.length():
		# A final character can land exactly on the frame boundary. Only
		# flush eagerly when we know another character follows.
		if _chars==_frame_chars:
			_flush()
			if not _ok: return
		var count := mini(_frame_chars-_chars,value.length()-cursor)
		_parts.append(value.substr(cursor,count))
		_chars+=count
		cursor+=count

func _flush(end_of_field: bool=false) -> void:
	if not _ok or _chars==0: return
	var raw := "".join(_parts).to_utf8_buffer()
	_parts.clear()
	_chars=0
	_flush_bytes(raw,end_of_field)

# The two producers use identical code-point boundaries; hashing, verified
# frame reuse and publication stay ordered on one writer. Only fresh byte
# compression can fan out, never a file operation or a read of live data.
func _flush_bytes(raw: PackedByteArray,end_of_field: bool=false,prepared: PackedByteArray=PackedByteArray(),verified_digest: String="") -> void:
	if raw.is_empty() or raw.size()>Codec.CHUNK_BYTES:
		_ok=false
		return
	# Existing NRZ2 section readers recognize a following top-level key
	# only after a short frame in BYTES. Less than FRAME_CHARS code points
	# can still exceed that threshold in UTF-8. End every such section
	# with a short frame, without inserting or dropping any JSON byte.
	# Every complete JSON value ends in an ASCII token.
	if end_of_field and raw.size()>=FRAME_CHARS and raw[-1]<128:
		_flush_bytes(raw.slice(0,raw.size()-1))
		if _ok: _flush_bytes(raw.slice(raw.size()-1))
		return
	# Only raw_frame supplies the digest of the bytes it has just verified
	# against the staged payload. Splits above intentionally hash anew.
	var digest := verified_digest if not prepared.is_empty() and verified_digest.length()==64 else Codec._raw_digest(raw)
	if digest.length()!=64:
		_ok=false
		return
	# Mutable branches are always serialized. Only identical UTF-8 frames
	# may reuse compressed bytes, so same-size edits are never missed.
	if _frame_index<_previous.size() and _previous[_frame_index].get("digest","")==digest and _reuse(_previous[_frame_index],raw,digest):
		_frame_index+=1
		return
	if not _ok: return
	# A lexicographic insertion or removal shifts offsets. Hash lookup
	# reuses exact unchanged frames regardless of their previous position.
	# Most retained frames still occupy the same index, and immutable
	# sections never need a search. Build this only after a positional miss.
	if not _previous_index_ready:
		_previous_index_ready=true
		for previous_frame in _previous:
			if previous_frame is Dictionary and previous_frame.get("digest") is String:
				_previous_by_digest[previous_frame["digest"]]=previous_frame
	var candidate: Dictionary=_previous_by_digest.get(digest,{})
	if not candidate.is_empty() and _reuse(candidate,raw,digest):
		_frame_index+=1
		return
	if not _ok: return
	# Only byte-identical validated interiors of an aligned section
	# reach this path. Preserve the writer's ordered hash and frame index.
	if not prepared.is_empty():
		if not _packs.is_empty(): _drain_packs()
		if not _ok: return
		_write_frame(raw,prepared,prepared.size(),digest)
		_encoded_frames+=1
		_frame_index+=1
		return
	if _lanes>1 and not _edge:
		var job:=ExitPack.new()
		job.raw=raw
		job.digest=digest
		_packs.append(job)
		if _packs.size()<_lanes and raw.size()>=65536:
			job.task=WorkerThreadPool.add_task(job.encode,true,"Checkpoint Zstd")
		# Use the writer for the last lane, tiny tails or a refused task.
		if job.task<0:
			job.encode()
			_drain_packs()
		_frame_index+=1
		return
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD) if not _edge else PackedByteArray()
	var stored := packed.size() if not packed.is_empty() and packed.size()<raw.size() else 0
	_write_frame(raw,packed if stored>0 else raw,stored,digest,-1,_edge)
	if not _edge: _encoded_frames+=1
	_frame_index+=1

func _reuse(frame: Dictionary, known_raw: PackedByteArray = PackedByteArray(), known_digest: String = "") -> bool:
	if _source==null: return false
	# A reused frame must not overtake any newly compressed predecessor.
	if not _packs.is_empty():
		_drain_packs()
		if not _ok: return false
	var offset := int(frame.get("offset",-1))
	if offset<Codec.HEADER_BYTES or offset>_source_bytes-8: return false
	# Contiguous reused frames already follow the current buffered read.
	if _source.get_position()!=offset: _source.seek(offset)
	var header := _source.get_buffer(8)
	if header.size()!=8: return false
	var count := header.decode_u32(0)
	var stored := header.decode_u32(4)
	if count<=0 or count>Codec.CHUNK_BYTES or stored<0 or stored>=count: return false
	var size := count if stored==0 else stored
	if size>_source_bytes-offset-8: return false
	var payload := _source.get_buffer(size)
	if payload.size()!=size: return false
	var raw := known_raw
	if raw.is_empty():
		raw=payload if stored==0 else payload.decompress(count,FileAccess.COMPRESSION_ZSTD)
	# _flush already hashed known_raw. For frozen frames we still hash the
	# decompressed source. Final checkpoint verification is unchanged.
	var actual_digest:=known_digest if not known_raw.is_empty() and known_digest.length()==64 else Codec._raw_digest(raw)
	if raw.size()!=count or actual_digest!=str(frame.get("digest","")): return false
	# The manager verified the prior physical file digest before reuse;
	# verification of the new file will independently decompress these bytes.
	_write_frame(raw,payload,stored,str(frame["digest"]),offset)
	_reused_frames+=1
	return _ok

# Open the staging file only when new bytes actually need to be written.
# Deferred entries hold offsets into an already verified source, not a second
# copy of its payload. The two fixed JSON edge bytes are the only literals.
func _open_output() -> bool:
	if _file!=null: return _ok
	_file=FileAccess.open(_path,FileAccess.WRITE)
	if _file==null:
		_ok=false
		return false
	_file.store_buffer((Codec.TABLE_MAGIC if _tables else Codec.CHUNK_MAGIC).to_ascii_buffer())
	_file.store_64(0)
	_file.store_buffer("0".repeat(64).to_ascii_buffer())
	for item in _deferred:
		if int(item["source"])>=0:
			if _source==null:
				_ok=false
				break
			var offset: int=item["source"]
			if _source.get_position()!=offset: _source.seek(offset)
			var size: int=item["size"]
			var bytes := _source.get_buffer(size)
			if bytes.size()!=size:
				_ok=false
				break
			_file.store_buffer(bytes)
		else:
			_file.store_32(int(item["count"]))
			_file.store_32(int(item["stored"]))
			_file.store_buffer(item["payload"])
		if _file.get_error()!=OK:
			_ok=false
			break
	_deferred.clear()
	if _file.get_error()!=OK or _file.get_position()!=_out_offset: _ok=false
	return _ok

func _write_frame(raw: PackedByteArray,payload: PackedByteArray,stored: int,digest: String,source_offset: int=-1,edge: bool=false) -> void:
	if not _ok: return
	if _hash.update(raw)!=OK:
		_ok=false
		return
	var offset := _out_offset
	var length := 8+payload.size()
	if _file==null and (source_offset>=0 or edge) and _deferred.size()<MAX_DEFERRED_FRAMES:
		var item: Dictionary={"source":source_offset,"size":length}
		if source_offset<0:
			item["count"]=raw.size()
			item["stored"]=stored
			item["payload"]=payload
		_deferred.append(item)
	else:
		if _file==null and not _open_output(): return
		_file.store_32(raw.size())
		_file.store_32(stored)
		_file.store_buffer(payload)
		if _file.get_error()!=OK:
			_ok=false
			return
	_out_offset+=length
	_total+=raw.size()
	_section.append({"offset":offset,"digest":digest})
