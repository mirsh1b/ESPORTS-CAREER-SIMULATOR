extends RefCounted
const DailyPages=preload("res://scripts/daily_stat_pages.gd")
const ChemistryRestore=preload("res://scripts/career_chemistry_restore.gd")
# Versioned lossless JSON container. Small and legacy saves remain plain JSON.
const MAGIC := "NRZ1"
const MIN_COMPRESS_BYTES := 1024 * 1024
# NRZ1 is a single allocation. Keep its historical corruption guard.
# NRZ2 has no total size policy limit: each frame is independently bounded.
const LEGACY_MAX_RAW_BYTES := 512 * 1024 * 1024
const CHUNK_MAGIC := "NRZ2"
const TABLE_MAGIC := "NRZ3"
# Top-level separators and field encoding flags use tabs. Row separators use LF,
# and neither can occur unescaped inside a compact JSON string.
const FIELD_SEPARATOR := ",\t"
const Blocks=preload("res://scripts/career_field_blocks.gd")
const Derived=preload("res://scripts/save_derived_data.gd")
const HistorySnapshot=preload("res://scripts/profile_history_snapshot.gd")
const MatchIdentities=preload("res://scripts/save_manager/match_identity_snapshot.gd")
const Rows = preload("res://scripts/career_row_codec.gd")
const VerifiedReadPipe = preload("res://scripts/career_verified_read_pipe.gd")
const NativeArchiveRead = preload("res://scripts/career_native_archive_read.gd")
const ArchiveLiterals = preload("res://scripts/career_archive_literal_read.gd")
const READ_PIPE_ENV := "NR_EXPERIMENT_LOAD_FRAME_PIPE"
const READ_PIPE_MIN_BYTES := 16 * 1024 * 1024
const SHORT_ROW_TAIL := 32 * 1024

const CHUNK_BYTES := 8 * 1024 * 1024
# Format selection threshold, not a save limit. Avoid a giant monolithic
# compression/decompression allocation long before the legacy size guard.
const CHUNKED_FROM_BYTES := 64 * 1024 * 1024
# A Godot String contains Unicode code points; UTF-8 can occupy four bytes
# each. Switch to bounded encoding conservatively before allocating a
# potentially 64 MiB contiguous byte buffer. NRZ2 is already readable.
const CHUNKED_FROM_CHARS := CHUNKED_FROM_BYTES / 4
const HEADER_BYTES := 76 # 4 magic, 8 uncompressed length, 64 ASCII SHA-256

# Owned by a single slot read. A Windows allocation failure can terminate
# the process before JSON.parse returns. Leave space for outstanding workers
# and the menu. A declined read must never trigger a retry on another file.
class LoadBudget:
	const RESERVE:=1024*1024*1024
	const CORE:=&"NRNativeCoreV1"
	const METHOD:=&"commit_free_bytes_v1"
	const PROBE:=&"probe_commit_window_v1"
	var supported:=ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,METHOD)
	var commit_free:=-1
	var exhausted:=false
	var probes_left:=2

	func remaining() -> int:
		return int(ClassDB.class_call_static(CORE,METHOD)) if supported else -1

	func probe_window() -> bool:
		return supported and ClassDB.class_has_method(CORE,PROBE) and ClassDB.class_call_static(CORE,PROBE)==true

	func check() -> bool:
		if exhausted: return false
		var previous:=commit_free
		commit_free=remaining()
		# A growable page file can still be at its initial size. Only probe
		# when a running read crosses the reserve, never from a size header.
		# Stop immediately if headroom has already fallen critically low.
		if previous>=RESERVE and commit_free>=256*1024*1024 and commit_free<RESERVE and probes_left>0:
			probes_left-=1
			if probe_window():
				commit_free=remaining()
				if commit_free<0:
					exhausted=true
					return false
				print("SAVE LOAD | commit headroom after probe (MiB) | ",commit_free>>20)
		exhausted=commit_free>=0 and commit_free<RESERVE
		return not exhausted

static func chunked(magic: String) -> bool:
	return magic==CHUNK_MAGIC or magic==TABLE_MAGIC

# Bind NRZ3 to its decoder. A flipped low bit of the final magic byte
# must not turn a packed row into a valid legacy NPC (or vice versa).
static func start_digest(ctx: HashingContext,tables: bool) -> bool:
	if ctx.start(HashingContext.HASH_SHA256)!=OK: return false
	return not tables or ctx.update(TABLE_MAGIC.to_ascii_buffer())==OK

# Same SHA-256 stream and NRZ3 domain prefix on both backends. Decline
# before consuming bytes, never accept a partially updated context.
class CheckpointDigest:
	const CORE:=&"NRNativeCoreV1"
	const METHOD:=&"career_sha256_v1"
	var _native: Callable
	var _stock: HashingContext

	func start(tables: bool) -> bool:
		# A rejected section seam can restart the same physical stream.
		_stock=null
		_native=Callable()
		if ClassDB.class_exists(CORE) and ClassDB.class_has_method(CORE,METHOD) and OS.get_environment("NR_DISABLE_NATIVE")!="1":
			_native=ClassDB.class_call_static(CORE,METHOD)
		if not _native.is_valid():
			_stock=HashingContext.new()
			if _stock.start(HashingContext.HASH_SHA256)!=OK: return false
		return not tables or update(TABLE_MAGIC.to_ascii_buffer())==OK

	func update(bytes: PackedByteArray) -> Error:
		if _stock!=null: return _stock.update(bytes)
		return OK if _native.call(bytes)==true else FAILED

	func finish() -> PackedByteArray:
		if _stock!=null: return _stock.finish()
		var result: Variant=_native.call()
		return result if result is PackedByteArray and result.size()==32 else PackedByteArray()

static func file_digest(path: String) -> String:
	var ctx:=CheckpointDigest.new()
	if not ctx.start(false) or ctx._stock!=null: return FileAccess.get_sha256(path)
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null: return ""
	var size:=file.get_length()
	var remaining:=size
	while remaining>0:
		var n:=mini(remaining,1024*1024)
		var block:=file.get_buffer(n)
		if block.size()!=n or ctx.update(block)!=OK: return ""
		remaining-=n
	if file.get_position()!=size or file.get_length()!=size: return ""
	return ctx.finish().hex_encode()

# Hash the UTF-8 bytes we already have, without another full String encoding.
# The digest is byte-for-byte identical to String.sha256_text() for valid JSON.
static func _raw_digest(raw: PackedByteArray) -> String:
	if raw.size()>=65536:
		var fast:=CheckpointDigest.new()
		if not fast.start(false) or fast.update(raw)!=OK: return ""
		return fast.finish().hex_encode()
	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK: return ""
	if ctx.update(raw) != OK: return ""
	return ctx.finish().hex_encode()

static func compressed(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return false
	var result := file.get_buffer(4).get_string_from_ascii() in [MAGIC,CHUNK_MAGIC,TABLE_MAGIC]
	file.close()
	return result

static func read_text(path: String) -> String:
	# Legacy tools expect a playable JSON object, not the physical tuples.
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null: return ""
	var tables:=file.get_buffer(4).get_string_from_ascii()==TABLE_MAGIC
	file.close()
	if tables:
		var data:=read_dictionary(path)
		return "" if data.is_empty() else JSON.stringify(data,"",true,true)
	return _read_bytes(path).get_string_from_utf8()

# Both framed formats parse sections without a world-sized UTF-32 string.
# Older NRZ2, NRZ1 and plain JSON always have the original fallback.
# Optional rehydration works only on detached dictionaries, after parsing
# a complete value. It must not publish data or have external side effects:
# the final digest can still reject the file, or framing can fall back.
static func read_dictionary(path: String,identity_only: bool=false,progress: Callable=Callable(),rehydrate: Callable=Callable()) -> Dictionary:
	var streamed:=_read_sectioned_dictionary(path,identity_only,progress,rehydrate)
	if streamed.is_empty(): streamed=_read_dictionary_fallback(path,identity_only,progress,rehydrate)
	if identity_only: streamed.erase("earned_world_upgrade_v1")
	return streamed

# Capture the physical SHA-256 from the exact NRZ2 bytes parsed on this one
# open handle. The manager still independently rechecks the live file after
# parsing and again at slot handover. Never substitute the logical JSON hash.
# Legacy fallback still takes its independent before/after hashes.
static func read_dictionary_with_file_digest(path: String,progress: Callable=Callable(),rehydrate: Callable=Callable(),on_players: Callable=Callable(),allow_resident: bool=false,budget: LoadBudget=null) -> Dictionary:
	var physical:=CheckpointDigest.new()
	var can_capture:=physical.start(false)
	if can_capture:
		var streamed:=_read_sectioned_dictionary(path,false,progress,rehydrate,physical,on_players,allow_resident,true,budget)
		if budget!=null and budget.exhausted: return {}
		if not streamed.is_empty():
			var digest:=physical.finish().hex_encode()
			return {"data":streamed,"digest":digest} if digest.length()==64 else {}
	var before:=file_digest(path)
	if before.length()!=64: return {}
	# Some NRZ2 files aren't section-framed. Don't retry the section parser;
	# if the optional hash couldn't start, keep the old non-capturing route.
	var data:=_read_dictionary_fallback(path,false,progress,rehydrate) if can_capture else read_dictionary(path,false,progress,rehydrate)
	return {"data":data,"digest":before}

# Verify every fragment before retiring old copies. Retain only the identity
# and migration flag, and bind the result to the file still on disk.
static func read_identity_receipt(path: String) -> Dictionary:
	var physical:=CheckpointDigest.new()
	if not physical.start(false): return {}
	var streamed:=_read_sectioned_dictionary(path,true,Callable(),Callable(),physical)
	if not streamed.is_empty():
		return {"data":streamed,"digest":physical.finish().hex_encode()}
	var digest:=file_digest(path)
	return {"data":_read_dictionary_fallback(path,true,Callable(),Callable()),"digest":digest}


static func _read_dictionary_fallback(path: String,identity_only: bool,progress: Callable,rehydrate: Callable) -> Dictionary:
	# A broken table must never be treated as an ordinary array of players.
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_buffer(4).get_string_from_ascii()==TABLE_MAGIC: return {}
	file.close()
	if progress.is_valid(): progress.call("decode",0,0)
	var raw:=_read_bytes(path,"",progress)
	if raw.is_empty(): return {}
	if progress.is_valid(): progress.call("json",0,0)
	var serialized:=raw.get_string_from_utf8()
	raw=PackedByteArray()
	if serialized.is_empty(): return {}
	var parser:=JSON.new()
	if parser.parse(serialized)!=OK or not parser.data is Dictionary: return {}
	var parsed: Dictionary=parser.data
	if identity_only: return {"player_name":parsed.get("player_name"),"elo":parsed.get("elo"),"earned_world_upgrade_v1":parsed.get("earned_world_upgrade_v1",0)}
	if rehydrate.is_valid(): rehydrate.call(parsed)
	return parsed

# Only a successfully parsed complete object fragment can delimit a section.
# The byte prefix is a hint, never a trusted JSON boundary. Original writers
# flush at the end of each top-level value; full frames are at least 512 KiB.
# If a candidate is inside a nested value, retain every byte and continue.
static func _parse_fragment(bytes: PackedByteArray) -> Dictionary:
	var parser:=JSON.new()
	if parser.parse(bytes.get_string_from_utf8())!=OK or not parser.data is Dictionary: return {}
	return parser.data

static func _parse_owned(bytes: PackedByteArray) -> Dictionary:
	var fast:=NativeArchiveRead.try_json(bytes)
	return _parse_fragment(bytes) if fast.is_empty() else fast

static func _restore_field(parsed: Dictionary,key: String,marked: bool,owned: bool,cache: MatchIdentities.PackedBoards) -> bool:
	var wire: Variant=null
	if marked:
		if cache!=null and key==MatchIdentities.ARCHIVE and parsed.get(key) is Dictionary:
			wire=parsed[key].get(MatchIdentities.FIELD)
		if not Blocks.restore(parsed,owned): return false
	if cache==null: return true
	# Release duplicates and old daily dictionaries before the roster grows,
	# including when low memory forces the field onto the serial reader.
	if key==MatchIdentities.ARCHIVE: MatchIdentities.compact_owned(parsed,cache,wire)
	elif key in DailyPages.MODES: DailyPages.compact_mode(parsed.get(key))
	return true

static func _parse_field(bytes: PackedByteArray,key: String,native_archive: bool,resident: bool,chemistry: ChemistryRestore,cache: MatchIdentities.PackedBoards) -> Dictionary:
	var parsed:=_parse_archive_or_fragment(key,bytes,native_archive,resident,true)
	if not _restore_field(parsed,key,Blocks.marked(bytes),true,cache): return {}
	if chemistry!=null and key==ChemistryRestore.Chemistry.FIELD and parsed.get(key) is Dictionary:
		chemistry.build(parsed[key])
	return parsed

# Only the private slot loader owns the decoded histories. Each worker
# restores one independent NRZ3 fragment. Merge in file order on the reader
# so duplicate observers across fragments are still rejected.
class TableBatch:
	var task:=-1
	var key: String
	var rows: Variant
	var ok:=false
	var link:=false
	var lazy:=false

	func decode(bytes: PackedByteArray,parse: Callable) -> void:
		var section: Dictionary=parse.call(bytes)
		if section.size()!=1 or not section.has(key): return
		rows=section[key]
		ok=Rows.restore(key,rows,key==Rows.PLAYERS or lazy,link)

# Only the private slot loader can defer independent, framed NRZ3 fields.
# Reserve key order on the reader. A worker owns the fragment, never the
# result dictionary, a file handle or a custom callback.
class FieldJob:
	var task:=-1
	var key: String
	var size: int
	var section: Dictionary={}

	func run(bytes: PackedByteArray,parse: Callable) -> void:
		section=parse.call(bytes)

	func join() -> bool:
		if task>=0 and WorkerThreadPool.wait_for_task_completion(task)!=OK: return false
		return section.size()==1 and section.has(key)

class TableQueue:
	# Field count alone does not bound the combined memory of an archive,
	# chemistry and training histories. Keep at most 160 MiB in flight.
	const FIELD_BYTES:=160*1024*1024
	var field_bytes:=0
	var retry_fields:=false
	var limit:=3
	var parallel_cap:=0
	var batches_since_sample:=0
	var link:=false
	var lazy:=false
	var background:=false
	var live:=false
	var identity_blocks: MatchIdentities.PackedBoards
	var field_limit:=2
	var chemistry: ChemistryRestore
	var budget: LoadBudget
	var fields: Array[FieldJob]=[]
	const MIB:=1024*1024

	# The physical and commit limits can move independently on Windows.
	func set_budget(memory: Dictionary, processors: int) -> int:
		var free:=int(memory.get("free",-1))
		if free<0: free=int(memory.get("available",-1))
		if budget!=null and budget.commit_free>=0:
			free=mini(free,budget.commit_free) if free>=0 else budget.commit_free
		limit=clampi(processors-2,2,10)
		if parallel_cap>0: limit=mini(limit,parallel_cap)
		# A row batch is capped at 2 MiB of input. A single archive field
		# can be 128 MiB. Keep large fields bounded independently so the
		# growing decoded roster does not serialize its remaining rows.
		if not background or free<2560*MIB:
			limit=mini(limit,3)
		elif free<3072*MIB:
			limit=mini(limit,6)
		if not background or free<4096*MIB:
			field_limit=2
		elif free<6144*MIB:
			field_limit=3
		else:
			# Leave room for roster rows when a slow archive is still running.
			field_limit=limit-1
		return free

	func schedule(key: String,bytes: PackedByteArray,parse: Callable) -> void:
		var job:=FieldJob.new()
		job.key=key
		job.size=bytes.size()
		field_bytes+=job.size
		job.task=WorkerThreadPool.add_task(job.run.bind(bytes,parse),true,"Read career field")
		if job.task<0: job.run(bytes,parse)
		fields.append(job)

	func join_field(result: Dictionary) -> bool:
		# A slow archive at the front must not block a completed small job.
		# _take_fragment already reserved each key in file order.
		var index:=0
		for i in fields.size():
			if fields[i].task<0 or WorkerThreadPool.is_task_completed(fields[i].task):
				index=i
				break
		var job: FieldJob=fields.pop_at(index)
		field_bytes-=job.size
		if not job.join():
			retry_fields=true
			return false
		result[job.key]=job.section[job.key]
		return true

	const MAX_BYTES:=2*1024*1024
	var pending: Array[TableBatch]=[]

	static func merge(key: String,rows: Variant,batches: Dictionary,on_players: Callable) -> bool:
		if key==Rows.PLAYERS and on_players.is_valid(): on_players.call(rows.duplicate())
		if not batches.has(key):
			batches[key]=rows
		elif key==Rows.PLAYERS:
			batches[key].append_array(rows)
		else:
			for id in rows:
				if batches[key].has(id): return false
				batches[key][id]=rows[id]
		return true

	func consume(batches: Dictionary,on_players: Callable) -> bool:
		var job: TableBatch=pending.pop_front()
		if job.task>=0 and WorkerThreadPool.wait_for_task_completion(job.task)!=OK: return false
		return job.ok and merge(job.key,job.rows,batches,on_players)

	func push(key: String,bytes: PackedByteArray,batches: Dictionary,on_players: Callable,parse: Callable,result: Dictionary) -> bool:
		# Field and roster jobs use the same pool. Count only outstanding
		# work, not completed fields awaiting their ordered merge.
		batches_since_sample+=1
		if batches_since_sample>=16:
			set_budget(OS.get_memory_info(),OS.get_processor_count())
			batches_since_sample=0
			# Only wait for a field when the new pool cannot accommodate
			# even one row. The next field still observes field_limit.
			while fields.size()>=limit:
				if not join_field(result): return false
		var slots:=limit
		for field in fields:
			if field.task>=0 and not WorkerThreadPool.is_task_completed(field.task): slots-=1
		while pending.size()>=maxi(1,slots):
			if not consume(batches,on_players): return false
		var job:=TableBatch.new()
		job.key=key
		job.link=link and key==Rows.KNOWLEDGE
		job.lazy=lazy
		job.task=WorkerThreadPool.add_task(job.decode.bind(bytes,parse),true,"Read career rows")
		if job.task<0: job.decode(bytes,parse)
		pending.append(job)
		return true

	func flush(batches: Dictionary,on_players: Callable) -> bool:
		while not pending.is_empty():
			if not consume(batches,on_players): return false
		return true

	func discard() -> void:
		for job in fields:
			if not job.join(): retry_fields=true
		fields.clear()
		for job in pending:
			if job.task>=0: WorkerThreadPool.wait_for_task_completion(job.task)
		pending.clear()

static func _private_roster(on_players: Callable) -> bool:
	return on_players.is_valid() and on_players.get_object() is HistorySnapshot.Restore and on_players.get_method()==&"submit"

# NRZ3 separates top-level ASCII keys explicitly. Cold-page boundaries also begin with
# commas, but must not trigger repeated parses of the whole match archive.
# Unknown keys/legacy framing retain the compatible full-reader fallback.
static func _frame_field(block: PackedByteArray,quote: int) -> String:
	if block.size()<=quote+2 or block[quote]!=34: return ""
	for i in range(quote+1,mini(block.size()-1,quote+160)):
		var ch:=int(block[i])
		if ch==34:
			return block.slice(quote+1,i).get_string_from_ascii() if block[i+1]==58 else ""
		if not ((ch>=48 and ch<=57) or (ch>=65 and ch<=90) or (ch>=97 and ch<=122) or ch==95): return ""
	return ""

# NRZ3 encodes whole rows separated by comma + LF. A JSON string can
# only contain escaped LF. Decode complete batches, retaining at most one
# partial row, instead of allocating a UTF-32 string for a lifetime roster.
static func _collect_rows(section: Dictionary,key: String,batches: Dictionary,identity_only: bool,on_players: Callable=Callable(),link: bool=false) -> bool:
	if section.size()!=1 or not section.has(key): return false
	if identity_only:
		return Rows.validate_players(section[key]) if key==Rows.PLAYERS else Rows.validate_observers(section[key])
	if key==Rows.PLAYERS:
		var seal:=_private_roster(on_players)
		if not Rows.restore_parsed(section[key],seal): return false
	elif not Rows.restore(key,section[key],link and _private_roster(on_players) and on_players.get_object().compact,link): return false
	return TableQueue.merge(key,section[key],batches,on_players)

static func _take_fragment(section: Dictionary,key: String,seen: Dictionary,result: Dictionary,identity_only: bool,tables: bool,batches: Dictionary,on_players: Callable=Callable(),link: bool=false) -> bool:
	# A split is accepted only if it yields precisely the intended field.
	# Ambiguous or unexpected framing is parsed by the legacy reader instead.
	if key.is_empty() or section.size()!=1 or not section.has(key) or seen.has(key): return false
	if tables and key in Rows.FIELDS:
		if not _collect_rows(section,key,batches,identity_only,on_players,link): return false
		if not identity_only:
			section[key]=batches[key]
			batches.erase(key)
	seen[key]=true
	if not identity_only or key in ["player_name","elo","earned_world_upgrade_v1"]: result[key]=section[key]
	return true

# Legacy streams flushed at 512 Ki Unicode characters, not bytes.
# Only inspect a potentially short final frame at an ordered key hint.
# This is a bounded slice of one frame, never a copy of the whole section.
# A hint still requires successful parsing, the expected key and the digest.
const LEGACY_FRAME_CHARS := 512 * 1024

static func _short_section_frame(part: PackedByteArray,previous_size: int) -> bool:
	if previous_size<LEGACY_FRAME_CHARS: return true
	if previous_size>=4*LEGACY_FRAME_CHARS or previous_size>part.size(): return false
	return part.slice(part.size()-previous_size).get_string_from_utf8().length()<LEGACY_FRAME_CHARS

static func _read_sectioned_dictionary(path: String,identity_only: bool=false,progress: Callable=Callable(),rehydrate: Callable=Callable(),physical: CheckpointDigest=null,on_players: Callable=Callable(),allow_resident: bool=false,defer_fields: bool=true,budget: LoadBudget=null) -> Dictionary:
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null: return {}
	# FileAccess.get_length on disk seeks to the end and back. Hold this
	# extent for the sequential read, then recheck the actual end at commit.
	var file_bytes:=file.get_length()
	if file_bytes<=HEADER_BYTES: return {}
	var header:=file.get_buffer(HEADER_BYTES)
	if header.size()!=HEADER_BYTES: return {}
	var magic:=header.slice(0,4).get_string_from_ascii()
	if not chunked(magic): return {}
	var tables:=magic==TABLE_MAGIC
	# FileAccess writes this format little-endian; hash the original header,
	# not an encoding reconstructed from interpreted values.
	var total:=header.decode_u64(4)
	var digest:=header.slice(12).get_string_from_ascii()
	if total<=0 or digest.length()!=64: return {}
	if total<READ_PIPE_MIN_BYTES: budget=null
	if budget!=null and not budget.check(): return {}
	if physical!=null and physical.update(header)!=OK: return {}
	var ctx:=CheckpointDigest.new()
	if not ctx.start(tables): return {}
	# Keep inexpensive/identity-only reads and the serial reference available.
	# Starting a helper never transfers ownership unless Thread.start succeeds.
	var pipe: VerifiedReadPipe
	var mode:=OS.get_environment(READ_PIPE_ENV)
	# Overlap verification with parsing on large slot opens only. Explicit
	# mode 0 keeps the serial reader available for troubleshooting.
	var pipeline:=mode=="1" or (mode.is_empty() and _private_roster(on_players) and OS.get_processor_count()>=4)
	if pipeline and not identity_only and total>=READ_PIPE_MIN_BYTES and not OS.has_feature("web") and OS.get_processor_count()>=2:
		var candidate:=VerifiedReadPipe.new()
		if candidate.start_read(file,file_bytes-HEADER_BYTES,total,CHUNK_BYTES,physical,ctx): pipe=candidate
	var queue: TableQueue
	if tables and not identity_only and _private_roster(on_players) and not OS.has_feature("web") and OS.get_processor_count()>=4 and WorkerThreadPool.get_caller_task_id()==-1:
		queue=TableQueue.new()
		queue.budget=budget
		queue.link=rehydrate==Derived.relink_knowledge
		queue.lazy=queue.link and on_players.get_object().compact
		queue.live=queue.lazy and on_players.get_object().live
		if queue.live: queue.identity_blocks=MatchIdentities.PackedBoards.new()
		queue.background=defer_fields and (queue.link or not rehydrate.is_valid()) and OS.get_processor_count()>=6 and total>=READ_PIPE_MIN_BYTES
		# A mature Windows career is allocator/memory-bandwidth bound.
		# On mid-sized desktops leave room for the history workers.
		var processors:=OS.get_processor_count()
		if queue.live and total>=128*1024*1024 and OS.get_name()=="Windows" and processors>=8 and processors<=12:
			queue.parallel_cap=6
		queue.set_budget(OS.get_memory_info(),OS.get_processor_count())
		if queue.background and queue.lazy and queue.field_limit>2:
			queue.chemistry=on_players.get_object().chemistry
	var result:=_parse_sections(file,file_bytes,total,tables,identity_only,progress,rehydrate,physical,ctx,pipe,on_players,allow_resident,queue,budget)
	if queue!=null: queue.discard()
	# Parser returns on *every* malformed shape; don't leave a bounded worker
	# waiting on backpressure or using a file/digest that fallback might reuse.
	var verified_end:=true
	if pipe!=null:
		verified_end=pipe.stop_and_join()
		if OS.get_environment("NR_TRACE_LOAD_FRAME_PIPE")=="1":
			print("VERIFIED RESTORE PIPE | frames=",pipe.decoded_frames," bytes=",pipe.decoded_bytes," largest_packet=",pipe.largest_packet," complete=",verified_end)
	if budget!=null and not budget.check(): return {}
	if queue!=null and queue.retry_fields:
		# A nested comma + tab may look like a top-level field. After all
		# workers have joined, retry once with synchronous seam validation.
		result.clear()
		if physical!=null:
			physical.finish()
			if not physical.start(false): return {}
		return _read_sectioned_dictionary(path,false,progress,rehydrate,physical,on_players,allow_resident,false,budget)
	if not verified_end: return {}
	if result.is_empty() or file.get_position()!=file_bytes or file.get_length()!=file_bytes or ctx.finish().hex_encode()!=digest: return {}
	if queue!=null and queue.live: on_players.get_object().identity_blocks=queue.identity_blocks
	return result

static func _parse_sections(file: FileAccess,file_bytes: int,total: int,tables: bool,identity_only: bool,progress: Callable,rehydrate: Callable,physical: CheckpointDigest,ctx: CheckpointDigest,pipe: VerifiedReadPipe,on_players: Callable=Callable(),allow_resident: bool=false,queue: TableQueue=null,budget: LoadBudget=null) -> Dictionary:
	var literals: ArchiveLiterals
	var native_archive:=not identity_only and NativeArchiveRead.enabled()
	# Only the explicit live-game restore call may hold resident ASCII. General
	# reads, identity reads, NRZ1/plain and the portable JSON API remain stock.
	var resident:=allow_resident and not identity_only and total>=NativeArchiveRead.RESIDENT_SECTION_MIN and NativeArchiveRead.resident_enabled()
	var use_literals:=not native_archive and tables and pipe!=null and OS.get_environment("NR_EXPERIMENT_LOAD_ARCHIVE_LITERALS")=="1"
	var link:=queue!=null and queue.link
	var batches: Dictionary={}
	var remaining:=total
	var physical_left:=file_bytes-HEADER_BYTES
	var result: Dictionary={}
	var seen: Dictionary={}
	var current_key: String=""
	var part:=PackedByteArray()
	var first:=true
	var closed:=false
	var previous_size:=0
	var failed_boundaries:=0
	while remaining>0:
		if budget!=null and not budget.check(): return {}
		var count: int
		var block: PackedByteArray
		if pipe!=null:
			block=pipe.next_block()
			count=block.size()
			if count==0: return {}
		else:
			if physical_left<8: return {}
			var frame_header:=file.get_buffer(8)
			if frame_header.size()!=8: return {}
			count=frame_header.decode_u32(0)
			var stored:=frame_header.decode_u32(4)
			if count<=0 or count>CHUNK_BYTES or count>remaining or stored<0 or stored>=count: return {}
			var payload_size:=count if stored==0 else stored
			if payload_size>physical_left-8: return {}
			physical_left-=8+payload_size
			block=file.get_buffer(payload_size)
			if block.size()!=payload_size: return {}
			if physical!=null and (physical.update(frame_header)!=OK or physical.update(block)!=OK): return {}
			if stored>0: block=block.decompress(count,FileAccess.COMPRESSION_ZSTD)
			if block.size()!=count or ctx.update(block)!=OK: return {}
		remaining-=count
		if progress.is_valid(): progress.call("sections",total-remaining,total)
		if first:
			first=false
			# Recognize the existing streaming writer's isolated opening brace.
			# Arbitrarily split legacy chunks never enter the fast parser.
			if count!=1 or block[0]!=123: return {}
			part.append(123)
			previous_size=count
			continue
		if tables and current_key in Rows.FIELDS:
			var split:=part.rfind(10)
			if split>=0:
				if split==0 or part[split-1]!=44: return {}
				var prefix:=('{"'+current_key+'":'+("[" if current_key==Rows.PLAYERS else "{")).to_ascii_buffer()
				var batch: PackedByteArray
				var close:=93 if current_key==Rows.PLAYERS else 125
				if pipe!=null and part.size()-split-1<=SHORT_ROW_TAIL:
					# Both hashes have already consumed these exact bytes. Copy
					# the short incomplete suffix, not a ~0.5 MiB completed head.
					prefix.append_array(part.slice(split+1))
					if part.resize(split+1)!=OK: return {}
					part[split-1]=close
					part[split]=125
					batch=part
				else:
					batch=part.slice(0,split-1)
					batch.append(close)
					batch.append(125)
					prefix.append_array(part.slice(split+1))
				# Keep oversized rows serial and preserve the original order at seams.
				if queue!=null and batch.size()<=TableQueue.MAX_BYTES:
					if not queue.push(current_key,batch,batches,on_players,_parse_owned,result): return {}
				else:
					if queue!=null and not queue.flush(batches,on_players): return {}
					# Same private native decoder/fallback as the bounded jobs.
					# Preserve stock parsing for public and custom-callback paths.
					var decoded:=_parse_owned(batch) if queue!=null else _parse_fragment(batch)
					if not _collect_rows(decoded,current_key,batches,identity_only,on_players,link): return {}
				part=prefix
		if remaining==0:
			if count!=1 or block[0]!=125: return {}
			part.append(125)
			var tail:=_try_archive_literals(literals,part) if literals!=null else _parse_archive_or_fragment(current_key,part,native_archive,resident,queue!=null)
			if tail.is_empty() and literals!=null and literals.leaf_count()>0:
				part=literals.original_bytes(part,true)
				literals=null
				tail=_parse_fragment(part)
			if seen.has(current_key): return {}
			if tables and not _restore_field(tail,current_key,Blocks.marked(part),queue!=null,queue.identity_blocks if queue!=null else null): return {}
			if queue!=null and not queue.flush(batches,on_players): return {}
			if not _take_fragment(tail,current_key,seen,result,identity_only,tables,batches,on_players,link): return {}
			part=PackedByteArray()
			if not identity_only and not link and rehydrate.is_valid(): rehydrate.call(tail)
			closed=true
			break
		if part.size()==1:
			current_key=_frame_field(block,0)
			if current_key.is_empty(): return {}
			if use_literals and current_key==ArchiveLiterals.FIELD: literals=ArchiveLiterals.new()
		# NRZ3 has unambiguous seams, even when archived page IDs sort
		# after the parent field. Only NRZ2 needs the short-frame heuristic.
		var quote:=2 if tables else 1
		if part.size()>1 and count>quote+1 and block[0]==44 and block[quote]==34 and (not tables or block[1]==9):
			var next_key:=_frame_field(block,quote)
			if not next_key.is_empty() and (tables or next_key>current_key) and (tables or _short_section_frame(part,previous_size)):
				if seen.has(current_key): return {}
				part.append(125)
				var cache:=queue.identity_blocks if queue!=null else null
				# Independent fields use the same archive decoder in a worker.
				# Keep custom callbacks and low-memory devices serial.
				var defer:=queue!=null and queue.background and current_key not in Rows.FIELDS and literals==null
				# A small compressed block can expand to several MiB. Keep
				# the reader feeding roster jobs while a worker decodes it.
				defer=defer and part.size()<=128*1024*1024 and (part.size()>=1024*1024 or (part.size()>=8192 and current_key in Blocks.FIELDS and Blocks.marked(part)))
				if defer:
					var free:=queue.set_budget(OS.get_memory_info(),OS.get_processor_count())
					defer=free>=1536*TableQueue.MIB and (budget==null or budget.commit_free<0 or budget.commit_free>=4096*TableQueue.MIB)
					# If memory fell during a field, drain excess jobs before
					# even the synchronous fallback allocates its decoded data.
					while (not defer and not queue.fields.is_empty()) or queue.fields.size()>=queue.field_limit or queue.field_bytes+part.size()>TableQueue.FIELD_BYTES:
						if not queue.join_field(result): return {}
					if budget!=null and not budget.check(): return {}
				if defer:
					queue.schedule(current_key,part,_parse_field.bind(current_key,native_archive,resident,queue.chemistry,cache))
					# _take_fragment reserves this position. join_field replaces
					# the placeholder only after checking the exact single key.
				var section: Dictionary={current_key:null} if defer else (_try_archive_literals(literals,part) if literals!=null else _parse_archive_or_fragment(current_key,part,native_archive,resident,queue!=null))
				if section.is_empty() and literals!=null and literals.leaf_count()>0:
					# Even when an unusual nested frame looked like a field seam,
					# continue with ORIGINAL unsplit bytes after the stock retry.
					part=literals.original_bytes(part,true)
					literals=null
					section=_parse_fragment(part)
				if not section.is_empty():
					if tables and not defer and not _restore_field(section,current_key,Blocks.marked(part),queue!=null,cache): return {}
					if queue!=null and not queue.flush(batches,on_players): return {}
					if not _take_fragment(section,current_key,seen,result,identity_only,tables,batches,on_players,link): return {}
					# Release the raw bytes before restoring shared references.
					# The same worker can reuse freed storage for later fields.
					part=PackedByteArray()
					if not identity_only and not link and rehydrate.is_valid(): rehydrate.call(section)
					# Both digests already consumed the original bytes. This
					# owned frame starts with the comma at the verified seam,
					# so replace it with a fragment brace without two copies.
					block[0]=123
					literals=ArchiveLiterals.new() if use_literals and next_key==ArchiveLiterals.FIELD else null
					part=literals.compact_block(block,0) if literals!=null else block
					current_key=next_key
					previous_size=count
					failed_boundaries=0
					continue
				part.resize(part.size()-1)
				failed_boundaries+=1
				if failed_boundaries>8: return {}
		part.append_array(literals.compact_block(block,part.size()) if literals!=null else block)
		if literals!=null and literals.must_replay():
			# Includes original marker text/Unicode escapes first encountered
			# in a later frame: release speculative strings immediately.
			part=literals.original_bytes(part,true)
			literals=null
		previous_size=count
	if tables and (not batches.is_empty() or not seen.has_all(Rows.FIELDS)): return {}
	if not closed or (pipe==null and physical_left!=0): return {}
	if queue!=null:
		while not queue.fields.is_empty():
			if not queue.join_field(result): return {}
	if tables: result.sort()
	return result

# Original bytes are retained through a native decline: legacy/unusual JSON
# still goes through exactly the same decoder, never a partial new result.
static func _parse_archive_or_fragment(key: String,part: PackedByteArray,native_archive: bool,resident: bool=false,owned: bool=false) -> Dictionary:
	if resident and key==NativeArchiveRead.FIELD and part.size()>=NativeArchiveRead.RESIDENT_SECTION_MIN:
		var candidate:=NativeArchiveRead.try_resident(part)
		if not candidate.is_empty(): return candidate
	if native_archive and key==NativeArchiveRead.FIELD and part.size()>=NativeArchiveRead.MIN_BYTES:
		var parsed:=NativeArchiveRead.try_parse(part)
		if not parsed.is_empty(): return parsed
	return _parse_owned(part) if owned else _parse_fragment(part)

static func _try_archive_literals(literals: ArchiveLiterals,part: PackedByteArray) -> Dictionary:
	var data:=literals.try_parse(part,_parse_fragment)
	if OS.get_environment("NR_TRACE_LOAD_FRAME_PIPE")=="1" and literals.leaf_count()>0:
		print("ARCHIVE LITERAL RESTORE | leaves=",literals.leaf_count()," bytes=",literals.captured_bytes," projected=",literals.projected)
	return data

# Verify disk contents without decoding a second giant JSON string or parsing
# a second career dictionary. Plain JSON and NRZ1 use identical UTF-8 digests.
static func verify_digest(path: String, expected: String) -> bool:
	if expected.length()!=64: return false
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null: return false
	var magic := file.get_buffer(4).get_string_from_ascii()
	if chunked(magic):
		var result := _read_chunked(file,expected,false,Callable(),magic==TABLE_MAGIC)
		file.close()
		return not result.is_empty()
	if magic==MAGIC:
		return not _read_nrz1(file,expected).is_empty()
	file.close()
	return FileAccess.get_sha256(path)==expected

static func _read_bytes(path: String, expected: String = "",progress: Callable=Callable()) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return PackedByteArray()
	var magic := file.get_buffer(4).get_string_from_ascii()
	if chunked(magic):
		var result := _read_chunked(file,expected,true,progress,magic==TABLE_MAGIC)
		file.close()
		return result.get("bytes",PackedByteArray())
	if magic != MAGIC:
		file.seek(0)
		var plain := file.get_buffer(file.get_length())
		file.close()
		if not expected.is_empty() and _raw_digest(plain)!=expected: return PackedByteArray()
		return plain
	return _read_nrz1(file,expected)

# The caller has consumed the magic. This helper owns and closes the file,
# avoiding a second open/read during NRZ1 checksum verification.
static func _read_nrz1(file: FileAccess, expected: String) -> PackedByteArray:
	if file.get_length() <= HEADER_BYTES:
		file.close()
		return PackedByteArray()
	var expected_size := file.get_64()
	var digest := file.get_buffer(64).get_string_from_ascii()
	if digest.length() != 64 or (not expected.is_empty() and digest!=expected) or expected_size <= 0 or expected_size > LEGACY_MAX_RAW_BYTES or file.get_length() - HEADER_BYTES > LEGACY_MAX_RAW_BYTES:
		file.close()
		return PackedByteArray()
	var packed := file.get_buffer(file.get_length() - HEADER_BYTES)
	file.close()
	var raw := packed.decompress(expected_size, FileAccess.COMPRESSION_ZSTD)
	# Decompression has completed; release compressed bytes before hashing.
	packed = PackedByteArray()
	if raw.size() != expected_size or _raw_digest(raw) != digest: return PackedByteArray()
	return raw

static func write_text(path: String, serialized: String) -> bool:
	return not write_text_digest(path,serialized).is_empty()

# Return the digest of the bytes actually serialized. The caller still verifies
# the saved file independently, but no longer encodes a second huge string
# merely to compute the expected checksum before calling this writer.
static func write_text_digest(path: String, serialized: String) -> String:
	# Bound the worst-case UTF-8 buffer before encoding, including Cyrillic
	# and supplementary Unicode. This selects an existing format earlier;
	# it changes frame boundaries/compression ratio, not the JSON bytes.
	if serialized.length()>=CHUNKED_FROM_CHARS:
		return _write_chunked_text(path,serialized)
	var raw := serialized.to_utf8_buffer()
	var digest := _raw_digest(raw)
	if digest.length()!=64: return ""
	if raw.size()>=CHUNKED_FROM_BYTES:
		return digest if _write_chunked(path,raw,CHUNK_BYTES,digest) else ""
	var packed := PackedByteArray()
	if raw.size() >= MIN_COMPRESS_BYTES:
		packed = raw.compress(FileAccess.COMPRESSION_ZSTD)
	var use_compression := not packed.is_empty() and packed.size() + HEADER_BYTES < raw.size()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return ""
	if use_compression:
		var raw_size := raw.size()
		raw = PackedByteArray()
		file.store_buffer(MAGIC.to_ascii_buffer())
		file.store_64(raw_size)
		file.store_buffer(digest.to_ascii_buffer())
		file.store_buffer(packed)
	else:
		packed = PackedByteArray()
		file.store_buffer(raw)
	# FileAccess.store_buffer is synchronous; don't retain the buffers
	# through the flush or the caller's independent verification.
	raw = PackedByteArray()
	packed = PackedByteArray()
	file.flush()
	var success := file.get_error() == OK
	file.close()
	return digest if success else ""


# Encode bounded character slices; even four-byte Unicode code points fit
# inside the existing frame limit. Hash the exact concatenated UTF-8 bytes.
# Header is patched only after all frames are written. A partial checkpoint
# has an invalid header and cannot be accepted by the recovery reader.
static func _write_chunked_text(path: String, serialized: String, chars_per_frame: int = 2 * 1024 * 1024) -> String:
	if serialized.is_empty() or chars_per_frame<=0 or chars_per_frame>CHUNK_BYTES/4: return ""
	var ctx:=HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256)!=OK: return ""
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return ""
	file.store_buffer(CHUNK_MAGIC.to_ascii_buffer())
	file.store_64(0)
	file.store_buffer("0".repeat(64).to_ascii_buffer())
	var total:=0
	var cursor:=0
	while cursor<serialized.length():
		var count:=mini(chars_per_frame,serialized.length()-cursor)
		var block:=serialized.substr(cursor,count).to_utf8_buffer()
		if block.is_empty() or block.size()>CHUNK_BYTES or ctx.update(block)!=OK:
			file.close()
			return ""
		var packed:=block.compress(FileAccess.COMPRESSION_ZSTD)
		var compress_block:=not packed.is_empty() and packed.size()<block.size()
		file.store_32(block.size())
		file.store_32(packed.size() if compress_block else 0)
		file.store_buffer(packed if compress_block else block)
		if file.get_error()!=OK:
			file.close()
			return ""
		total+=block.size()
		cursor+=count
	var digest:=ctx.finish().hex_encode()
	if digest.length()!=64:
		file.close()
		return ""
	file.seek(4)
	file.store_64(total)
	file.store_buffer(digest.to_ascii_buffer())
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	return digest if ok else ""

# NRZ2 header: magic, total UTF-8 bytes (u64), SHA-256 (64 ASCII).
# Each following frame: raw bytes (u32), stored bytes (u32; zero = plain),
# then payload. Never trust a declared total as an allocation size.
static func _write_chunked(path: String, raw: PackedByteArray, chunk_bytes: int = CHUNK_BYTES, known_digest: String="") -> bool:
	if raw.is_empty() or chunk_bytes<=0 or chunk_bytes>CHUNK_BYTES: return false
	var digest := _raw_digest(raw) if known_digest.is_empty() else known_digest
	if digest.length()!=64: return false
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_buffer(CHUNK_MAGIC.to_ascii_buffer())
	file.store_64(raw.size())
	file.store_buffer(digest.to_ascii_buffer())
	var cursor := 0
	while cursor<raw.size():
		var count := mini(chunk_bytes,raw.size()-cursor)
		var block := raw.slice(cursor,cursor+count)
		var packed := block.compress(FileAccess.COMPRESSION_ZSTD)
		var compress_block := not packed.is_empty() and packed.size()<count
		file.store_32(count)
		file.store_32(packed.size() if compress_block else 0)
		file.store_buffer(packed if compress_block else block)
		if file.get_error()!=OK:
			file.close()
			return false
		cursor+=count
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	return ok

# The verifier owns the file and hashes strictly in file order. A worker
# only sees one compressed frame, bounded by the usual CHUNK_BYTES checks.
class VerifyFrame:
	var bytes: PackedByteArray
	var count: int
	var task: int

	func decode() -> void:
		bytes=bytes.decompress(count,FileAccess.COMPRESSION_ZSTD)

	static func drain(queue: Array[VerifyFrame],ctx: CheckpointDigest,keep: int=0) -> bool:
		var ok:=true
		while queue.size()>keep:
			var frame: VerifyFrame=queue.pop_front()
			if WorkerThreadPool.wait_for_task_completion(frame.task)!=OK: ok=false
			if ok and (frame.bytes.size()!=frame.count or ctx.update(frame.bytes)!=OK): ok=false
		return ok

# Caller owns the file and has consumed the four-byte magic.
static func _read_chunked(file: FileAccess, expected: String, collect: bool,progress: Callable=Callable(),tables: bool=false) -> Dictionary:
	var file_bytes:=file.get_length()
	if file_bytes<=HEADER_BYTES: return {}
	var total := file.get_64()
	var digest := file.get_buffer(64).get_string_from_ascii()
	if total<=0 or digest.length()!=64 or (not expected.is_empty() and digest!=expected): return {}
	var ctx:=CheckpointDigest.new()
	if not ctx.start(tables): return {}
	var raw := PackedByteArray()
	var remaining := total
	var physical_left:=file_bytes-HEADER_BYTES
	var queue: Array[VerifyFrame]=[]
	var parallel:=not collect and not progress.is_valid() and total>=READ_PIPE_MIN_BYTES and not OS.has_feature("web") and OS.get_processor_count()>=4 and WorkerThreadPool.get_caller_task_id()==-1
	if parallel:
		var commit:=LoadBudget.new().remaining()
		parallel=(commit<0 or commit>=LoadBudget.RESERVE) and int(OS.get_memory_info().get("available",0))>=LoadBudget.RESERVE
	while remaining>0:
		# Break on error so even a malformed header joins previous jobs.
		if physical_left<8: break
		var count := file.get_32()
		var stored := file.get_32()
		if count<=0 or count>CHUNK_BYTES or count>remaining or stored<0 or stored>=count: break
		var payload_size := count if stored==0 else stored
		if payload_size>physical_left-8: break
		physical_left-=8+payload_size
		var block := file.get_buffer(payload_size)
		if block.size()!=payload_size: break
		if parallel and stored>0 and count>=128*1024:
			if not VerifyFrame.drain(queue,ctx,2): break
			var frame:=VerifyFrame.new()
			frame.count=count
			frame.bytes=block
			frame.task=WorkerThreadPool.add_task(frame.decode,true,"Verify checkpoint frame")
			if frame.task>=0:
				queue.append(frame)
				remaining-=count
				continue
			parallel=false
		if not queue.is_empty() and not VerifyFrame.drain(queue,ctx): break
		if stored>0: block=block.decompress(count,FileAccess.COMPRESSION_ZSTD)
		if block.size()!=count or ctx.update(block)!=OK: break
		if collect: raw.append_array(block)
		remaining-=count
		if progress.is_valid(): progress.call("decode",total-remaining,total)
	if not VerifyFrame.drain(queue,ctx) or remaining!=0: return {}
	if physical_left!=0 or file.get_position()!=file_bytes or file.get_length()!=file_bytes or ctx.finish().hex_encode()!=digest: return {}
	return {"bytes":raw}
