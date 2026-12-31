extends "res://scripts/save_manager/storage.gd"
const ChemistryRestore=preload("res://scripts/career_chemistry_restore.gd")
const RestoreChecks=preload("res://scripts/career_restore_checks.gd")

func _report_load(stage: String,done: int=0,total: int=0) -> void:
	_load_progress_lock.lock()
	_load_progress={"stage":stage,"done":done,"total":total}
	_load_progress_lock.unlock()

func load_progress() -> Dictionary:
	_load_progress_lock.lock()
	var value:=_load_progress.duplicate()
	_load_progress_lock.unlock()
	return value

func restore_in_progress() -> bool:
	return _restore_active
func _new_career() -> Dictionary:
	var data: Script = _dependency(DATA_PATH)
	if data == null:
		return {}
	var fresh: Variant = data.call("fresh_career")
	if not fresh is Dictionary or not _readable(fresh): return {}
	# Keep this out of schema defaults: normalizing an old save is not
	# evidence it has already passed through the inventory migration.
	fresh[SKIN_ARCHIVE_CLEANUP]=true
	return fresh

# Record actual wall-clock work, not a guessed percentage or ETA.
func _load_timing(label: String, started: int) -> int:
	var now := Time.get_ticks_msec()
	print("SAVE LOAD | ",label," | ",now-started," ms")
	return now

# Keep synchronous callers compatible. The graphical startup takes the
# cooperative route below; both use exactly the same migration stages.
func load_career() -> Dictionary:
	if _restore_active: return {}
	var context:=_prepare_career_restore()
	if context.is_empty(): return {}
	var restored: Dictionary=context["parsed"] if context.get("normalized",false) else _with_defaults(context["parsed"])
	return _finish_career_restore(context,restored,save_path,false)

func _normalize_owned_for_restore(schema: Script,parsed: Dictionary,linked: bool,chemistry: ChemistryRestore=null) -> Dictionary:
	# SaveSchema normalization is pure detached-data work. No scene nodes,
	# live career, UI, simulation or disk writes enter this worker.
	if not linked: HistorySnapshot.Restore.new().finish(parsed)
	var restored: Variant=schema.call("normalize",parsed,true,linked,true,chemistry,true)
	if not restored is Dictionary or not _readable(restored): return {}
	return restored

func load_career_cooperative() -> Dictionary:
	if _restore_active: return {}
	_restore_active=true
	_restore_generation+=1
	var generation:=_restore_generation
	var original_path:=save_path
	var original_slot:=active_slot
	await flush_queued_saves()
	ColdArchive.clear_cache()
	_clear_periodic_cache()
	_frozen_prehistory={}
	var selected:=_prepared_load
	_prepared_load={}
	_report_load("handover")
	# The entire privately owned restore (including migrations,
	# normalization and checkpoint writes) uses a single disk owner. The UI
	# never joins a running worker, and the worker emits no Node signals.
	var error:=_restore_normalize_thread.start(Callable(self,"_restore_owned").bind(original_path,original_slot,selected),Thread.PRIORITY_LOW)
	if error!=OK:
		_restore_active=false
		_report_load("failed")
		push_error("Cannot start career restore worker; original files retained.")
		return {}
	while _restore_normalize_thread.is_alive(): await get_tree().process_frame
	var value: Variant=_restore_normalize_thread.wait_to_finish()
	_restore_active=false
	_report_load("done")
	if generation!=_restore_generation or original_path!=save_path or original_slot!=active_slot:
		leave_slot()
		return {}
	_slot_summary_cache.erase(original_path)
	return value if value is Dictionary else {}

func _restore_owned(path: String,slot: int,selected: Dictionary) -> Dictionary:
	var context:=_prepare_owned_restore(path,slot,selected,true)
	if context.is_empty(): return {}
	var restored: Dictionary=context["parsed"]
	if not context.get("normalized",false):
		_report_load("normalize")
		var schema:=_dependency(SCHEMA_PATH)
		if schema==null: return {}
		restored=_normalize_owned_for_restore(schema,restored,bool(context.get("knowledge_linked",false)),context.get("chemistry"))
	context.erase("parsed")
	return _finish_career_restore(context,restored,path,true)

func _prepare_career_restore() -> Dictionary:
	_finish_autosave(true)
	ColdArchive.clear_cache()
	_clear_periodic_cache()
	_frozen_prehistory={}
	var selected:=_prepared_load
	_prepared_load={}
	return _prepare_owned_restore(save_path,active_slot,selected,false)

func _prepare_owned_restore(path: String,slot: int,selected: Dictionary,disk_only: bool) -> Dictionary:
	var load_started := Time.get_ticks_msec()
	# Revalidate the detached checkpoint before consuming it.
	var source_digest := ""
	if not selected.is_empty() and selected.get("slot_path","")==path and selected.get("signature","")==_slot_signature(path):
		var expected := str(selected.get("digest",""))
		var actual := Codec.file_digest(str(selected.get("path","")))
		if expected.length()==64 and expected==actual:
			source_digest=actual
		else:
			selected.clear()
	else:
		selected.clear()
	if selected.is_empty():
		selected=_prepare_primary_load(path,true,true) if disk_only else _recovery_source(path)
		if disk_only: source_digest=str(selected.get("digest",""))
	# Both a menu handover and a direct worker restore recheck the full
	# physical digest. Never lend a recovery candidate's proof to the primary.
	if source_digest.length()==64 and selected.get("path")==path:
		_verified_primary_digests[ProjectSettings.globalize_path(path)]=source_digest
		_identity_blocks=selected.get("identity_blocks")
	# Migrate only the selected career below; unrelated slots stay untouched.
	var phase_started := _load_timing("checkpoint handover" if not source_digest.is_empty() else "read / decompress / JSON",load_started)
	var parsed: Dictionary=selected.get("data",{})
	# Only the verified, in-memory receipt can carry this flag. A replaced
	# checkpoint loses the entire receipt during the digest check above.
	var normalized:=bool(selected.get("normalized",false))
	var linked:=bool(selected.get("knowledge_linked",false))
	var chemistry: Variant=selected.get("chemistry")
	var source: String=selected.get("path","")
	selected.clear()
	if parsed.is_empty():
		if slot > 0 or FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") or FileAccess.file_exists(path + ".tmp"):
			push_warning("Selected career is unreadable: " + path)
			return {}
		# A standalone scene without any checkpoint is a new career, not
		# corruption. The normal slot-based menu still requires a real slot.
		var fresh := _new_career()
		if fresh.is_empty(): return {}
		return {"fresh":true,"parsed":fresh}
	# Keep the selected file intact until all migrations and normalization
	# succeed. Commit their combined result once, including fallback loads.
	if disk_only: _report_load("migrate")
	# Don't load the combat module graph for an already migrated checkpoint.
	var combat: Dictionary={}
	if RestoreChecks.needs_combat_history(parsed):
		var recovery:=_dependency("res://scripts/combat_history_recovery.gd")
		if recovery==null: return {}
		combat=recovery.call("migrate",parsed)
	if int(combat.get("matches",0))>0:
		print("Combat history recovery: ",combat["matches"]," matches (",path,")")
	phase_started=_load_timing("combat history migration",phase_started)
	return {"parsed":parsed,"knowledge_linked":linked,"chemistry":chemistry,"source":source,"normalized":normalized,
		"commit":source!=path or bool(combat.get("changed",false)),
		"upgrade_pending":int(parsed.get("earned_world_upgrade_v1",0))<1,
		"load_started":load_started,"phase_started":phase_started}

func _finish_career_restore(context: Dictionary,restored: Dictionary,path: String,disk_only: bool=false) -> Dictionary:
	if restored.is_empty(): return {}
	if bool(context.get("fresh",false)): return restored
	var source: String=context["source"]
	var commit: bool=context["commit"]
	var upgrade_pending: bool=context["upgrade_pending"]
	var load_started: int=context["load_started"]
	var phase_started: int=_load_timing("normalize career / NPC histories and relationships",int(context["phase_started"]))
	if disk_only: _report_load("repair")
	if upgrade_pending:
		commit=true
		var stat_repair := _dependency("res://scripts/combat_stat_reconciliation.gd")
		var supply := _dependency("res://scripts/skin_supply.gd")
		if stat_repair==null or supply==null: return {}
		var prior: Dictionary={}
		if bool(stat_repair.call("needs_evidence",restored)):
			prior=_read(path+".pre_combat_history_v1.bak")
			if prior.is_empty(): prior=_read(source)
		stat_repair.call("reconcile",restored,prior)
		prior.clear()
		if restored.get("skin_market") is Dictionary: supply.call("ensure",restored["skin_market"])
		# Preserve existing fatigue, form and player awake penalty. Unknown
		# historical NPC sleep debt starts neutral rather than being fabricated.
		var people: Array=restored.get("faceit_players",[]).duplicate()
		people.append(restored)
		for person in people:
			if not person is Dictionary: continue
			if not person.get("condition") is Dictionary: person["condition"]={}
			var condition: Dictionary=person["condition"]
			if not condition.has("sleep_debt_minutes"): condition["sleep_debt_minutes"]=0.0
			if not condition.has("sleep_debt"): condition["sleep_debt"]=0.0
		restored["earned_world_upgrade_v1"]=1
	# Only a full restore may change archived skin holdings.
	if not bool(restored.get(SKIN_ARCHIVE_CLEANUP,false)):
		var cleanup := _dependency("res://scripts/skin_archive_migration.gd")
		if cleanup==null: return {}
		var changes: Variant = cleanup.call("plan",restored)
		if not changes is Dictionary: return {}
		if not changes.is_empty():
			restored["skin_market"].merge(changes,true)
			commit=true
		# With no affected holdings/links the next ordinary save can persist
		# this flag; don't force a full-world rewrite for an empty migration.
		restored[SKIN_ARCHIVE_CLEANUP]=true
	if restored.get("skin_market") is Dictionary and int(restored["skin_market"].get("quote_version",0))<1:
		var skin_exchange := _dependency("res://scripts/skin_market.gd")
		if skin_exchange==null: return {}
		skin_exchange.call("upgrade_prices",restored["skin_market"])
	# Restore only missing, independently proven DARKNET indexes.
	var index_repair := _dependency("res://scripts/darknet_index_repair.gd")
	if index_repair==null: return {}
	var missing: Dictionary=index_repair.call("plan",restored)
	if not missing.is_empty():
		index_repair.call("apply",restored)
	var legacy_loans:=RestoreChecks.has_legacy_loan_profiles(restored)
	if legacy_loans or RestoreChecks.has_removed_services(restored):
		var services=load("res://scripts/darknet_service.gd")
		if services!=null:
			if legacy_loans: services.repair_legacy_loan_profiles(restored)
			# A repaired loan can change the active contracts. Check again.
			if not legacy_loans or RestoreChecks.has_removed_services(restored):
				services.retire_removed_services(restored,int(restored.get("day",1)))
	phase_started=_load_timing("market / stats / DARKNET migrations",phase_started)
	if disk_only: _report_load("history")
	_prepare_prehistory(restored)
	phase_started=_load_timing("validate / freeze immutable prehistory",phase_started)
	if RestoreChecks.has_results(restored):
		var recovery := _dependency("res://scripts/faceit_result_recovery.gd")
		if recovery!=null and int(recovery.call("apply",restored))>0: commit=true
	if commit:
		if not _save_restored_checkpoint(path,restored,disk_only):
			push_error("Не удалось записать обновлённую карьеру: "+path)
			return {}
	else:
		# Direct scene loads may bypass menu maintenance.
		_cleanup_slot_backups(path)
	_load_timing("result recovery / migration checkpoint",phase_started)
	_load_timing("restore total (excluding menu read)",load_started)
	return restored


func _save_restored_checkpoint(path: String,restored: Dictionary,disk_only: bool) -> bool:
	if not disk_only: return _write(path,restored)
	_report_load("checkpoint")
	var saved:=_write_disk(ProjectSettings.globalize_path(path),restored,_snapshot_archive(restored))
	if saved: ColdArchive.apply_compaction(ColdArchive.live_state(restored),_cold_compaction_result)
	_cold_compaction_result={}
	return saved

# Wait for a settled safe point without consuming the due interval or
# copying state repeatedly. The actual queue still checks writer ownership.
func autosave_deferred(career: Dictionary) -> bool:
	return IdentityCheckpoint.blocked(career) or _autosave_thread.is_alive() or not _pending_social_snapshot.is_empty() or (has_save_failure() and not retry_due())

# Nonblocking periodic save; explicit saves and slot changes still join first.
# There is at most one writer and a busy writer never queues stale snapshots.
func queue_autosave(career: Dictionary) -> bool:
	if IdentityCheckpoint.blocked(career): return false
	if not _readable(career):
		return false
	_finish_autosave(false)
	if _autosave_thread.is_started() or (has_save_failure() and not retry_due()):
		return false
	var trace:=OS.get_environment("NR_PROFILE_MAX")=="1"
	var started:=Time.get_ticks_usec() if trace else 0
	var snapshot:=_autosave_snapshot(career,_roster_cache(career))
	var captured_at:=Time.get_ticks_usec() if trace else 0
	_writing_days=_sealed_days
	var queued:=_start_autosave(save_path,snapshot,ColdArchive.live_state(career))
	if not queued: _writing_days={}
	if trace:
		print("AUTOSAVE_PROFILE ",JSON.stringify({"day":career.get("day",1),"snapshot_us":captured_at-started,"queued":queued,"roster_reused":_periodic_roster.reused,"roster_helpers":_periodic_roster.helpers}))
	return queued

# Coalesced writer primitive retained for storage compatibility and tests.
# Live-career actions only stage state; they must never call this method.
func queue_social_save(career: Dictionary) -> bool:
	if IdentityCheckpoint.blocked(career): return false
	if not _readable(career):
		return false
	_finish_autosave(false)
	if _autosave_thread.is_started():
		# A newer snapshot supersedes the queued one. Release the old owned
		# dictionary before deep-copying the current world, not afterwards.
		_pending_social_snapshot = {}
		_pending_social_snapshot = _career_snapshot(career)
		_pending_social_path = save_path
		_pending_social_cold_target=ColdArchive.live_state(career)
		return true
	return _start_autosave(save_path,_career_snapshot(career),ColdArchive.live_state(career))

var _exit_archive_worker: Thread

# Once the activity has settled and the scene is paused, capture the largest
# branches in bounded groups instead of cloning an entire second roster.
# Small careers retain the regular snapshot. For large ones the remainder
# follows the same sliced path, with immutable prehistory and cold pages.
func queue_settled_save(career: Dictionary,on_prepare: Callable=Callable(),can_capture: Callable=Callable()) -> bool:
	var path:=save_path
	var guard:={"live":career,"path":path,"can_capture":can_capture,"notify":on_prepare,"next_note":0}
	if not _capture_current(guard) or not _readable(career): return false
	if not _pending_social_snapshot.is_empty() and _pending_social_path!=path:
		if on_prepare.is_valid(): on_prepare.call("Дожидаемся записи другого слота.")
		await flush_queued_saves()
		if not _capture_current(guard) or not _readable(career): return false
	var pending_before:=_pending_social_snapshot
	# Match the disk writer before checking eligibility. A StringName added
	# during play must not force a full deep copy of a large career on exit.
	var source:=StreamCheckpoint.string_root(career.duplicate())
	guard["compact"]=StreamCheckpoint.compact_tables(source)
	# On the first exit after loading, there are no verified frames to
	# reuse yet. Only the already-certified immutable archive can overlap
	# capture. Do not compete with another writer or its mutable cache.
	var archive:=_snapshot_archive(career)
	var worker: Thread
	var encoder: StreamCheckpoint
	if (not archive.is_empty() and guard["compact"] and archive.maps.size()>=StreamCheckpoint.LARGE_ROWS
			and _exit_archive_worker==null and not _autosave_thread.is_started()
			and not is_same(_stream_checkpoint_cache.get("frozen_archive"),archive) and _exit_helpers()>=4):
		encoder=StreamCheckpoint.new()
		worker=Thread.new()
		if worker.start(encoder.prepare_frozen_archive.bind(archive,true))==OK:
			_exit_archive_worker=worker
	var snapshot:=await _capture_settled_sections(career,source,guard,pending_before)
	# Join on cancellation, ownership change and failed capture too. The
	# ordinary writer remains the fallback if preparation was unavailable.
	if worker!=null and worker.is_started():
		while worker.is_alive(): await get_tree().process_frame
		var section: Variant=worker.wait_to_finish()
		_exit_archive_worker=null
		if section is StreamCheckpoint.CapturedRows and is_same(snapshot.get("world_prehistory"),archive):
			snapshot["world_prehistory"]=section
	if snapshot.is_empty() or not _capture_current(guard) or not _readable(career): return false
	if not is_same(pending_before,_pending_social_snapshot): return false
	# Keep the old pending save until the replacement is complete. The same
	# single writer applies previous cold-page acknowledgements before launch.
	if _autosave_thread.is_started():
		if not _pending_social_snapshot.is_empty() and _pending_social_path!=path: return false
		_pending_social_snapshot=snapshot
		_pending_social_path=path
		_pending_social_cold_target=ColdArchive.live_state(career)
		return true
	return _start_autosave(path,snapshot,ColdArchive.live_state(career))

func _capture_settled_sections(career: Dictionary,source: Dictionary,guard: Dictionary,pending_before: Dictionary) -> Dictionary:
	guard["deadline"]=Time.get_ticks_usec()+EXIT_SLICE_USEC
	if StreamCheckpoint.eligible(source) and source.keys().all(func(k: Variant) -> bool: return k is String):
		for key in StreamCheckpoint.CAPTURE_FIELDS:
			var rows: Variant=source.get(key)
			if key=="identity_knowledge_v1":
				if not rows is Dictionary: continue
			elif not rows is Array: continue
			var count:int=rows.size()
			# Compact NRZ3 needs both tables, including an empty observer book.
			if count<StreamCheckpoint.LARGE_ROWS and not (guard["compact"] and key==Rows.KNOWLEDGE): continue
			var keys: Array=[]
			if rows is Dictionary:
				keys=rows.keys()
				if not keys.all(func(k: Variant) -> bool: return k is String): continue
				keys.sort()
			var capture:=StreamCheckpoint.CapturedRows.new(key,true,guard.get("compact",false))
			guard["field"]=key
			guard["label"]=EXIT_TABLE_LABELS.get(key,"Данные карьеры")
			if not await _capture_exit_table(capture,rows,keys,guard): return {}
			source[key]=capture
	if not _capture_current(guard) or not _readable(career): return {}
	if not is_same(pending_before,_pending_social_snapshot): return {}
	var snapshot: Dictionary
	var tail_started:=Time.get_ticks_msec()
	if StreamCheckpoint.captured(source):
		snapshot=await _capture_exit_tail(career,source,guard)
	else:
		snapshot=_career_snapshot(source)
	var validate_usec: Variant=guard.get("maps_validate_usec")
	print("SAVE EXIT | remainder | ",Time.get_ticks_msec()-tail_started," ms | maps_ms=",guard.get("maps_ms","-"),
		" maps_validate_ms=",float(validate_usec)/1000.0 if validate_usec is int else "-",
		" capture_json_wait_ms=",float(guard.get("capture_json_wait_usec",0))/1000.0,
		" previous_writer=",_autosave_thread.is_started())
	return snapshot

func has_save_failure() -> bool:
	return _failed_saves.has(save_path)

func retry_due() -> bool:
	return has_save_failure() and not _autosave_thread.is_started() and Time.get_ticks_msec() >= int(_failed_saves[save_path])

# Thread retains its bound Callable until wait_to_finish(). Move the owned
# snapshot out of that binding on the writer, so joining a previous autosave
# does not synchronously destroy thousands of nested rows on the UI thread.
func _write_owned(absolute: String, handoff: Array, frozen_archive: Dictionary) -> bool:
	var owned: Dictionary=handoff.pop_back()
	if not StreamCheckpoint.captured(owned):
		if OS.get_environment("NR_PROFILE_MAX")!="1": return _write_disk(absolute,owned,frozen_archive)
		var write_start:=Time.get_ticks_usec()
		var day: int=int(owned.get("day",1))
		var ok:=_write_disk(absolute,owned,frozen_archive)
		print("AUTOSAVE_PROFILE ",JSON.stringify({"day":day,"writer_us":Time.get_ticks_usec()-write_start,"ok":ok}))
		return ok
	var started:=Time.get_ticks_msec()
	var saved:=_write_disk(absolute,owned,frozen_archive)
	print("SAVE EXIT | writer | ",Time.get_ticks_msec()-started," ms | ok=",saved)
	return saved

# Await the latest queued checkpoint without freezing input. Explicit slot
# switches and transactional operations retain their synchronous semantics.
func flush_queued_saves(on_stage: Callable=Callable()) -> bool:
	var last_stage:=""
	while _autosave_thread.is_started() or not _pending_social_snapshot.is_empty():
		_finish_autosave(false)
		if _autosave_thread.is_started() or not _pending_social_snapshot.is_empty():
			if on_stage.is_valid():
				var current:=_current_write_stage()
				if current!=last_stage:
					last_stage=current
					on_stage.call(current)
			await get_tree().process_frame
	return not has_save_failure()


func _process(_delta: float) -> void:
	_finish_autosave(false)

func _exit_tree() -> void:
	# A menu close must not abandon an in-flight recovery/atomic file replacement.
	if _exit_archive_worker!=null:
		_exit_archive_worker.wait_to_finish()
		_exit_archive_worker=null
	if _slot_scan_thread.is_started(): _slot_scan_thread.wait_to_finish()
	if _restore_normalize_thread.is_started(): _restore_normalize_thread.wait_to_finish()
	_finish_autosave(true)

# Ordinary actions mutate the live career; only the periodic checkpoint and
# explicit session exit write it to disk. Transaction callbacks validate the
# in-memory state without creating another snapshot or touching the filesystem.
func stage_career(career: Dictionary) -> bool:
	return _readable(career)


func save_career(career: Dictionary) -> bool:
	if IdentityCheckpoint.blocked(career): return false
	if not _readable(career):
		return false
	var saved := _write(save_path, career)
	if not saved:
		push_warning("Career save failed: " + save_path)
	return saved

# Emergency exit may be requested while a gameplay coroutine is stuck or
# halfway through an activity. Capture the current owned snapshot immediately;
# the normal writer still verifies the .tmp bytes before replacement.
# If the new write fails, report whether recovery is possible from
# the previous primary, interrupted .tmp or legacy backup.
func save_career_emergency(career: Dictionary) -> Dictionary:
	if not IdentityCheckpoint.blocked(career) and _readable(career):
		# Keep one owned snapshot for both attempts. The writer validates the
		# temporary bytes before replacing the primary.
		var snapshot := _career_snapshot(career)
		for attempt in range(2):
			if _write(save_path,snapshot):
				return {"saved":true,"recoverable":true,"source":"current_checkpoint","attempts":attempt+1}
			# A transient filesystem/rename failure can clear on an immediate
			# retry. _write_disk understands and recovers its own verified .tmp.
			if attempt==0:
				continue
	var fallback := _recovery_source(save_path)
	var source := str(fallback.get("path",""))
	var recoverable := not fallback.is_empty()
	fallback.clear()
	return {"saved":false,"recoverable":recoverable,"source":"last_verified_checkpoint" if recoverable else "none","recovery_file":source}


# Emergency exit runs while the game tree is paused. Only process_frame is
# awaited here; the same serialized writer and verified recovery protocol
# remain authoritative. No scene-tree access from the worker.
func _emergency_disk_report(absolute: String, snapshot: Dictionary, frozen_archive: Dictionary = {}) -> Dictionary:
	if not snapshot.is_empty():
		for attempt in range(2):
			if _write_disk(absolute,snapshot,frozen_archive):
				return {"saved":true,"recoverable":true,"source":"current_checkpoint","attempts":attempt+1}
	var fallback := _recovery_source(absolute)
	var source := str(fallback.get("path",""))
	var recoverable := not fallback.is_empty()
	fallback.clear()
	return {"saved":false,"recoverable":recoverable,"source":"last_verified_checkpoint" if recoverable else "none","recovery_file":source}

func save_career_emergency_cooperative(career: Dictionary) -> Dictionary:
	var path := save_path
	var snapshot: Dictionary = {}
	if not IdentityCheckpoint.blocked(career) and _readable(career):
		snapshot = _career_snapshot(career)
	# Supersede only a pending snapshot for this same slot.
	if not snapshot.is_empty() and _pending_social_path==path:
		_pending_social_snapshot = {}
		_pending_social_path = ""
		_pending_social_cold_target={}
	await flush_queued_saves()
	var absolute := ProjectSettings.globalize_path(path)
	var worker := Thread.new()
	var result: Dictionary
	var frozen_archive := _snapshot_archive(snapshot)
	if worker.start(Callable(self,"_emergency_disk_report").bind(absolute,snapshot,frozen_archive),Thread.PRIORITY_NORMAL)==OK:
		while worker.is_alive():
			await get_tree().process_frame
		var report: Variant = worker.wait_to_finish()
		result = report if report is Dictionary else {"saved":false,"recoverable":false,"source":"unknown"}
	else:
		result = _emergency_disk_report(absolute,snapshot,frozen_archive)
	if bool(result.get("saved",false)): ColdArchive.apply_compaction(ColdArchive.live_state(career),_cold_compaction_result)
	_cold_compaction_result={}
	_slot_summary_cache.erase(path)
	_record_save_result(path,bool(result.get("saved",false)))
	return result

func reset_career() -> Dictionary:
	var fresh: Dictionary = _new_career()
	if fresh.is_empty():
		return {}
	return fresh if save_career(fresh) else {}


func valid_name(nickname: String) -> bool:
	var value := nickname.strip_edges()
	if value.length() < 2 or value.length() > 20:
		return false
	for i in range(value.length()):
		var code := value.unicode_at(i)
		if code < 32 or code == 127 or code in [0x2028, 0x2029, 0x202e, 0x202d]:
			return false
	return true


func migrate_legacy() -> void:
	_finish_autosave(true)
	_import_legacy_owned(false)

func migrate_legacy_cooperative() -> void:
	await flush_queued_saves()
	if _slot_scan_thread.is_started(): return
	_report_load("legacy")
	if _slot_scan_thread.start(Callable(self,"_import_legacy_owned").bind(true),Thread.PRIORITY_LOW)!=OK: return
	while _slot_scan_thread.is_alive(): await get_tree().process_frame
	_slot_scan_thread.wait_to_finish()
	_report_load("done")
	_slot_summary_cache.erase(slot_path(1))

func _import_legacy_owned(disk_only: bool) -> void:
	var marker := slot_directory.path_join(".legacy_imported")
	if FileAccess.file_exists(marker):
		return
	if not _has_unimported_legacy(): return
	# Occupied slot 1 cannot import legacy data. Avoid decoding the obsolete world.
	var target := slot_path(1)
	# A migrated pending file can be the slot's only recovery source.
	for suffix in ["", ".tmp", ".bak", ".migration-older-tmp"]:
		if FileAccess.file_exists(target + suffix): return
	var legacy := _read_recoverable(legacy_path)
	if legacy.is_empty(): return
	if not _save_restored_checkpoint(slot_path(1),legacy,disk_only):
		return
	SlotArtifacts.remove_backups(ProjectSettings.globalize_path(legacy_path),int(legacy.get("earned_world_upgrade_v1",0))<1)
	var file := FileAccess.open(marker, FileAccess.WRITE)
	if file != null:
		file.store_string("1")
		file.close()


func _slot_signature(path: String) -> String:
	var parts := PackedStringArray()
	for suffix in ["", ".bak", ".tmp", ".migration-older-tmp"]:
		var file_path: String = path + str(suffix)
		if not FileAccess.file_exists(file_path):
			parts.append("-")
			continue
		var length := FileAccess.get_size(file_path)
		if length < 0:
			parts.append("?")
			continue
		parts.append("%d:%d" % [FileAccess.get_modified_time(file_path),length])
	return "|".join(parts)

# Preview only. Do not apply a partial migration while listing careers.
func _scan_slot_summary(slot: int,path: String,read_only: bool=false) -> Dictionary:
	var signature := _slot_signature(path)
	var selected := _recovery_source(path)
	var parsed: Dictionary=selected.get("data",{})
	var source: String=selected.get("path","")
	selected.clear()
	var exists := FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") or FileAccess.file_exists(path + ".tmp") or FileAccess.file_exists(path+".migration-older-tmp")
	var info := {"slot":slot,"occupied":exists,"damaged":exists}
	if not parsed.is_empty():
		var modified := FileAccess.get_modified_time(source) if not source.is_empty() else 0
		info = {"slot":slot,"occupied":true,"damaged":false,"name":str(parsed.get("player_name","ROOKIE")),"elo":int(parsed.get("elo",650)),"day":int(parsed.get("day",1)) if parsed.get("day") is int or parsed.get("day") is float else 1,"matches":int(parsed.get("matches",0)) if parsed.get("matches") is int or parsed.get("matches") is float else 0,"modified":modified}
		info["player_portrait"] = Portraits.choice(parsed)
	# Publish only disposable display metadata, never a career or its backups.
	if read_only and not parsed.is_empty() and source==path and signature==_slot_signature(path):
		_write_launcher_profile(ProjectSettings.globalize_path(path),parsed,true)
	return {"signature":signature,"info":info,"source":source}

func _scan_slot_summaries(jobs: Array) -> Dictionary:
	var result := {}
	for job in jobs:
		var path: String=job["path"]
		result[path]=_scan_slot_summary(int(job["slot"]),path,bool(job.get("read_only",false)))
	return result

# The launcher profile is deliberately display-only. It is not inserted into
# the verified slot cache and cannot bypass load/repair validation.
func _browser_profile(slot: int,path: String) -> Dictionary:
	if _temp_is_newer(path) or not FileAccess.file_exists(path): return {}
	if FileAccess.file_exists(path+".migration-older-tmp") and not FileAccess.file_exists(path+".migration-older-tmp.retired"): return {}
	var bytes:=FileAccess.get_size(path)
	if bytes<0: return {}
	var modified:=FileAccess.get_modified_time(path)
	var file:=FileAccess.open(path+".launcher-profile.json",FileAccess.READ)
	if file==null: return {}
	if file.get_length()>8192:
		file.close()
		return {}
	var summary: Variant=JSON.parse_string(file.get_as_text())
	file.close()
	if not summary is Dictionary or summary.get("version")!=1: return {}
	if summary.get("bytes")!=bytes or summary.get("modified")!=modified: return {}
	if not summary.get("name") is String or str(summary["name"]).strip_edges().is_empty(): return {}
	var elo: Variant=summary.get("elo")
	if not (elo is int or elo is float) or not is_finite(float(elo)) or float(elo)!=floorf(float(elo)) or float(elo)<0 or float(elo)>9007199254740991.0: return {}
	var partial: Dictionary={"slot":slot,"occupied":true,"damaged":false,"name":str(summary["name"]),"elo":int(elo),"day":0,"matches":0,"player_portrait":0,"modified":modified,"preview_only":true,"preview_identity":true,"unverified":true}
	for key in ["day","matches","player_portrait"]:
		var value: Variant=summary.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or float(value)!=floorf(float(value)) or float(value)<0 or float(value)>9007199254740991.0: return partial
	if not Portraits.valid(summary["player_portrait"]): return partial
	return {"slot":slot,"occupied":true,"damaged":false,"name":str(summary["name"]),"elo":int(summary["elo"]),"day":int(summary["day"]),"matches":int(summary["matches"]),"player_portrait":int(summary["player_portrait"]),"modified":modified,"preview_only":true}

# Cheap menu-only information. Never decode or migrate a world just to draw navigation.
# Unverified files stay occupied and cannot be mistaken for an empty slot.
func browser_slot_info(slot: int) -> Dictionary:
	var path := slot_path(slot)
	if path.is_empty(): return {}
	var signature := _slot_signature(path)
	var cached: Dictionary = _slot_summary_cache.get(path,{})
	if cached.get("signature","")==signature and cached.get("info") is Dictionary:
		if bool(cached["info"].get("occupied",false)) or slot!=1 or not _has_unimported_legacy():
			return cached["info"].duplicate()
	var profile:=_browser_profile(slot,path)
	if not profile.is_empty(): return profile
	var modified := -1
	for suffix in ["",".tmp",".bak",".migration-older-tmp"]:
		if FileAccess.file_exists(path+suffix):
			modified = maxi(modified,FileAccess.get_modified_time(path+suffix))
	if modified<0 and slot==1 and _has_unimported_legacy():
		for suffix in ["",".tmp",".bak",".migration-older-tmp"]:
			if FileAccess.file_exists(legacy_path+suffix):
				modified = maxi(modified,FileAccess.get_modified_time(legacy_path+suffix))
	return {"slot":slot,"occupied":modified>=0,"damaged":false,"unverified":modified>=0,"modified":modified,"name":"Слот %02d"%slot,"elo":0,"day":0,"matches":0,"player_portrait":0}

func _has_unimported_legacy() -> bool:
	return not FileAccess.file_exists(slot_directory.path_join(".legacy_imported")) and (FileAccess.file_exists(legacy_path) or FileAccess.file_exists(legacy_path+".tmp") or FileAccess.file_exists(legacy_path+".bak") or FileAccess.file_exists(legacy_path+".migration-older-tmp"))

func browser_slots() -> Array:
	var snapshots := []
	for slot in range(1,SLOT_COUNT+1):
		snapshots.append(browser_slot_info(slot))
	return snapshots

# Use the same view of the files for the Continue action and the slot cards.
# Never retain a snapshot across visits or use it to authorize a load.
func browser_latest_slot(snapshots: Array=[]) -> int:
	var latest := 0
	var modified := -1
	if snapshots.size()!=SLOT_COUNT: snapshots=browser_slots()
	for slot in range(1,SLOT_COUNT+1):
		var info: Dictionary=snapshots[slot-1]
		if bool(info.get("occupied",false)) and not bool(info.get("damaged",false)) and int(info.get("modified",-1))>modified:
			latest = slot
			modified = int(info["modified"])
	return latest

func slot_scan_running() -> bool:
	return _slot_scan_thread.is_started()

# Only the menu calls this, while career controls are disabled. Keep exactly
# one low-priority disk owner; release each decoded world before the next slot.
func prime_slot_summaries(only_slot: int=0, read_only: bool=false) -> void:
	await flush_queued_saves()
	var jobs: Array=[]
	for slot in range(1,SLOT_COUNT+1):
		if only_slot>0 and slot!=only_slot: continue
		var path:=slot_path(slot)
		var cached: Dictionary=_slot_summary_cache.get(path,{})
		if cached.get("signature","")!=_slot_signature(path) or not cached.get("info") is Dictionary:
			jobs.append({"slot":slot,"path":path,"read_only":read_only})
	if jobs.is_empty(): return
	var error:=_slot_scan_thread.start(Callable(self,"_scan_slot_summaries").bind(jobs),Thread.PRIORITY_LOW)
	if error!=OK: return # Existing synchronous slot_info fallback.
	while _slot_scan_thread.is_alive():
		await get_tree().process_frame
	var summaries: Variant=_slot_scan_thread.wait_to_finish()
	_cold_compaction_result={}
	if not summaries is Dictionary: return
	for path in summaries:
		var entry: Dictionary=summaries[path]
		if entry.get("signature","")==_slot_signature(str(path)):
			_slot_summary_cache[path]=entry

# Large legacy slots without a current launcher summary must not consume
# seconds and gigabytes merely to draw the career browser. They remain
# occupied and clickable; explicit opening still validates every byte.
func slot_preview_is_expensive(slot: int) -> bool:
	var path := slot_path(slot)
	if path.is_empty(): return false
	for suffix in ["",".tmp",".bak",".migration-older-tmp"]:
		# Large archives need no header read to classify their preview.
		if not FileAccess.file_exists(path+suffix): continue
		if FileAccess.get_size(path+suffix)>=8*1024*1024: return true
		var file := FileAccess.open(path+suffix,FileAccess.READ)
		if file==null: continue
		var bytes := file.get_length()
		var magic := file.get_buffer(4).get_string_from_ascii() if bytes>=4 else ""
		var raw_bytes := file.get_64() if magic in [Codec.MAGIC,Codec.CHUNK_MAGIC,Codec.TABLE_MAGIC] and bytes>=12 else bytes
		file.close()
		if raw_bytes>=64*1024*1024 or bytes>=8*1024*1024: return true
	return false

# Normal primary loads do a single full JSON decode on the existing disk
# worker. The original source is validated before/after reading. Recovery
# paths retain their existing priority, verification and repair behavior.
func _prepare_primary_load(path: String,compact_history: bool=false,live: bool=false,budget: Codec.LoadBudget=null,for_scene: bool=false) -> Dictionary:
	var started := Time.get_ticks_msec()
	if budget==null: budget=Codec.LoadBudget.new()
	var signature:=_slot_signature(path)
	var candidates: Array[String]=[]
	if _temp_is_newer(path): candidates.append(path+".tmp")
	candidates.append(path)
	if not candidates.has(path+".tmp"): candidates.append(path+".tmp")
	if not FileAccess.file_exists(path+".migration-older-tmp.retired"): candidates.append(path+".migration-older-tmp")
	candidates.append(path+".bak")
	for candidate in candidates:
		if not FileAccess.file_exists(candidate): continue
		_report_load("verify" if candidate==path else "recovery")
		var absolute:=ProjectSettings.globalize_path(candidate)
		# Hash the physical NRZ2 frames as they are read, without a separate
		# walk of an unchanged large file before the decode.
		var histories:=HistorySnapshot.Restore.new()
		histories.compact=compact_history
		histories.live=live
		if compact_history: histories.chemistry=ChemistryRestore.new()
		var opened:=Codec.read_dictionary_with_file_digest(absolute,Callable(self,"_report_load"),DerivedData.relink_knowledge,histories.submit,candidate==path,budget)
		if budget.exhausted:
			# This is not a damaged checkpoint. Join outstanding profile
			# workers and leave all recovery candidates untouched.
			histories.finish({})
			_report_load("low_memory")
			return {}
		if compact_history and histories.identity_blocks==null: MatchIdentities.compact_owned(opened.get("data",{}))
		histories.finish(opened.get("data",{}))
		if live and histories.identity_blocks==null:
			for mode in StreamCheckpoint.DailyPages.MODES:
				StreamCheckpoint.DailyPages.compact_mode(opened.get("data",{}).get(mode))
		var digest: String=opened.get("digest","")
		var parsed: Dictionary=opened.get("data",{})
		if digest.length()!=64 or not _readable(parsed): continue
		_report_load("verify")
		if signature!=_slot_signature(path): return {}
		var receipt:={"slot_path":path,"path":candidate,"signature":signature,"digest":digest,"data":parsed,"knowledge_linked":true,"chemistry":histories.chemistry}
		var archive: Variant=parsed.get(MatchIdentities.ARCHIVE)
		if candidate==path and histories.identity_blocks!=null and archive is Dictionary and archive.has(ColdArchive.FIELD):
			if histories.identity_blocks.accepts_count(archive.get(MatchIdentities.FIELD)):
				receipt["identity_blocks"]=histories.identity_blocks
		_load_timing("worker read / decompress / JSON",started)
		# Only a detached, current primary can overlap normalization with
		# the independent physical recheck. Never publish before the join.
		if for_scene and candidate==path:
			var schema:=ResourceLoader.get_cached_ref(SCHEMA_PATH) as Script
			if schema!=null and schema.can_instantiate() and _can_normalize_early(parsed):
				var verifier:=Thread.new()
				if not OS.has_feature("web") and FileAccess.get_size(absolute)>=8*1024*1024 and verifier.start(Codec.file_digest.bind(absolute),Thread.PRIORITY_LOW)==OK:
					receipt=_normalize_scene_slot(receipt,schema)
					if verifier.wait_to_finish()!=digest or signature!=_slot_signature(path): return {}
					return receipt
				if Codec.file_digest(absolute)!=digest: return {}
				return _normalize_scene_slot(receipt,schema)
		if Codec.file_digest(absolute)!=digest: return {}
		return receipt
	return {}

static func _can_normalize_early(data: Dictionary) -> bool:
	return int(data.get("earned_world_upgrade_v1",0))>=1 and not RestoreChecks.needs_combat_history(data)

func _prepare_scene_slot(path: String,loading_scene: String) -> Dictionary:
	var receipt:=_prepare_primary_load(path,true,true,null,not loading_scene.is_empty())
	# The launcher profile uses the same slot worker as the verified read.
	# Never label a damaged primary with a fallback's details.
	if receipt.get("path")==path and receipt.get("signature")==_slot_signature(path):
		_write_launcher_profile(ProjectSettings.globalize_path(path),receipt["data"],true)
	return receipt

func _normalize_scene_slot(receipt: Dictionary,schema: Script) -> Dictionary:
	var data: Dictionary=receipt["data"]
	if not _can_normalize_early(data): return receipt
	var start:=Time.get_ticks_msec()
	_report_load("normalize")
	var ready:=_normalize_owned_for_restore(schema,data,true,receipt.get("chemistry"))
	if ready.is_empty(): return {}
	receipt["data"]=ready
	receipt["normalized"]=true
	receipt.erase("chemistry")
	_load_timing("normalize before scene handover",start)
	return receipt

func open_slot_for_load(slot: int,loading_scene: String="") -> bool:
	while _restore_active: await get_tree().process_frame
	_prepared_load={}
	await flush_queued_saves()
	var path:=slot_path(slot)
	if path.is_empty() or _slot_scan_thread.is_started(): return false
	_report_load("verify")
	var error:=_slot_scan_thread.start(Callable(self,"_prepare_scene_slot").bind(path,loading_scene),Thread.PRIORITY_LOW)
	if error!=OK:
		_report_load("failed")
		return false
	while _slot_scan_thread.is_alive(): await get_tree().process_frame
	var result: Variant=_slot_scan_thread.wait_to_finish()
	if load_progress().get("stage")=="low_memory": return false
	_report_load("done")
	if not result is Dictionary or result.is_empty(): return false
	var prepared: Dictionary=result
	if prepared.get("signature","")!=_slot_signature(path): return false
	_clear_periodic_cache()
	_frozen_prehistory={}
	_stream_checkpoint_cache={}
	active_slot=slot
	save_path=path
	_prepared_load=prepared
	return true

func slot_info(slot: int) -> Dictionary:
	_finish_autosave(true)
	var path := slot_path(slot)
	if path.is_empty(): return {}
	var signature := _slot_signature(path)
	var cached: Dictionary = _slot_summary_cache.get(path,{})
	if cached.get("signature","") == signature and cached.get("info") is Dictionary:
		return cached["info"].duplicate()
	var entry:=_scan_slot_summary(slot,path)
	# A damaged file may be replaced by an external recovery tool.
	if not bool(entry["info"].get("damaged",false)):
		_slot_summary_cache[path]=entry
	return entry["info"].duplicate()


func set_slot_portrait(slot: int, index: int) -> bool:
	if not Portraits.valid(index): return false
	var gallery:=_dependency("res://scripts/player_portraits.gd")
	if gallery==null or gallery.texture(index)==null: return false
	_finish_autosave(true)
	var path := slot_path(slot)
	if path.is_empty(): return false
	var parsed := _read_recoverable(path)
	if parsed.is_empty(): return false
	parsed["player_portrait"] = index
	return _write(path, parsed)


func latest_slot() -> int:
	var latest := 0
	var modified := -1
	for slot in range(1, SLOT_COUNT + 1):
		var info := slot_info(slot)
		if bool(info.get("occupied", false)) and not bool(info.get("damaged", false)) and int(info.get("modified", 0)) > modified:
			latest = slot
			modified = int(info["modified"])
	return latest


func open_slot(slot: int) -> bool:
	if _restore_active: return false
	_prepared_load={}
	var info := slot_info(slot)
	if not bool(info.get("occupied", false)) or bool(info.get("damaged", false)):
		return false
	var path := slot_path(slot)
	# slot_info already validated the selected file. load_career will validate
	# it again when it actually needs the world, not just to open the slot.
	var selected: Dictionary=_slot_summary_cache.get(path,{})
	if (_temp_is_newer(path) or str(selected.get("source",""))!=path) and not repair_slot(slot):
		push_warning("Save recovery could not write primary; using recovery source.")
	_clear_periodic_cache()
	_frozen_prehistory = {}
	_stream_checkpoint_cache = {}
	active_slot = slot
	save_path = slot_path(slot)
	return true


# These methods are main-thread only. The worker receives only the
# newly allocated dictionary, and hands it back before any slot write.
func prepare_new_slot(slot: int, nickname: String, role: String = "ENTRY", birth_date: Variant = null, history_days: int = Dates.DEFAULT_WORLD_HISTORY_DAYS) -> Dictionary:
	if not Dates.WORLD_HISTORY_DAYS.has(history_days): return {}
	var birth_day := CreationBirth.resolved_day(birth_date,Dates.career_start_day(history_days))
	if birth_day==Dates.INVALID_DAY: return {}
	var path := slot_path(slot)
	if path.is_empty() or not valid_name(nickname) or bool(browser_slot_info(slot).get("occupied", false)):
		return {}
	var fresh: Dictionary = _new_career()
	if fresh.is_empty():
		return {}
	fresh["player_name"] = nickname.strip_edges()
	var choice: Script = _dependency("res://scripts/role_choice.gd")
	if choice == null or not bool(choice.call("choose",fresh,role)):
		return {}
	var accounts: Script = _dependency(ACCOUNTS_PATH)
	if accounts == null:
		return {}
	var state: Variant = accounts.call("state",fresh)
	# The hero turns 18 on arrival, after the NPC-only world history.
	fresh[CreationBirth.PENDING_FIELD]=birth_day
	return fresh if state is Dictionary and not state.is_empty() else {}

func create_slot(slot: int, nickname: String, role: String = "ENTRY", birth_date: Variant = null, history_days: int = Dates.DEFAULT_WORLD_HISTORY_DAYS) -> bool:
	var fresh := prepare_new_slot(slot,nickname,role,birth_date,history_days)
	if fresh.is_empty():
		return false
	var world_script: Script = _dependency("res://scripts/faceit_world.gd")
	if world_script == null:
		return false
	var task_script:=_dependency("res://scripts/world_generation_task.gd")
	if task_script==null: return false
	var generated: Variant=task_script.call("generate_new",world_script,fresh,Callable(),history_days)
	return generated is Dictionary and not generated.is_empty() and commit_new_slot(slot,generated)

func _prepare_slot_commit(slot: int, fresh: Dictionary) -> bool:
	if _restore_active: return false
	var path := slot_path(slot)
	if path.is_empty() or fresh.is_empty() or not valid_name(str(fresh.get("player_name", ""))) or bool(browser_slot_info(slot).get("occupied", false)):
		return false
	if bool(fresh.get("_world_generation_active",false)) or fresh.get("world_prehistory", {}).is_empty():
		push_error("Initial match history could not be generated; no slot was written.")
		return false
	var development: Variant = fresh.get("development")
	if fresh.has(CreationBirth.PENDING_FIELD) or (development is Dictionary and development.has("birth_day") and not CreationBirth.valid_day(development["birth_day"],int(fresh.get("day",1)))):
		return false
	for suffix in [".launcher-profile.json.tmp",".launcher-profile.json",".browser.json.tmp", ".browser.json"]:
		var stale := ProjectSettings.globalize_path(path + suffix)
		if FileAccess.file_exists(stale) and DirAccess.remove_absolute(stale) != OK:
			return false
	return true

func commit_new_slot(slot: int, fresh: Dictionary) -> bool:
	if not _prepare_slot_commit(slot,fresh): return false
	if not _write(slot_path(slot),fresh): return false
	return open_slot(slot)

# The generation task has joined, and this dictionary is privately owned by
# the loading screen. The normal verified disk writer is safe to use without
# copying the entire history. Keep the menu locked until the write completes.
func commit_new_slot_cooperative(slot: int, fresh: Dictionary) -> bool:
	if not _prepare_slot_commit(slot,fresh): return false
	var path := slot_path(slot)
	_finish_autosave(true)
	if not _start_autosave(path,fresh): return false
	while _autosave_thread.is_started():
		await get_tree().process_frame
		_finish_autosave(false)
	if _failed_saves.has(path): return false
	# _write_disk already verified the full serialized save before its atomic
	# replacement. No need to parse the same large archive twice on the UI.
	_clear_periodic_cache()
	_frozen_prehistory = {}
	active_slot = slot
	save_path = path
	return true


func delete_slot(slot: int) -> bool:
	if _restore_active: return false
	_finish_autosave(true)
	var path := slot_path(slot)
	if path.is_empty() or active_slot == slot:
		return false
	_failed_saves.erase(path)
	_slot_summary_cache.erase(path)
	# Mark migration before deleting slot 1 so the untouched legacy file cannot resurrect it.
	if slot == 1:
		var marker := slot_directory.path_join(".legacy_imported")
		# An existing marker already prevents resurrection. Do not parse a
		# potentially large obsolete career solely to discover that fact.
		if not FileAccess.file_exists(marker) and not _read_recoverable(legacy_path).is_empty():
			var file := FileAccess.open(marker, FileAccess.WRITE)
			if file == null:
				return false
			file.store_string("1")
			file.flush()
			var marker_written: bool = file.get_error() == OK
			file.close()
			if not marker_written:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(marker))
				return false
	# Explicit deletion must never leave a previous occupant's migration backup.
	var absolute := ProjectSettings.globalize_path(path)
	_verified_primary_digests.erase(absolute)
	if _stream_checkpoint_cache.get("path","")==absolute: _stream_checkpoint_cache={}
	return SlotArtifacts.remove(absolute)


func leave_slot() -> void:
	_restore_generation+=1
	# The exclusive restore worker still owns its captured path and caches.
	# The join path performs the actual reset after cancellation.
	if _restore_active: return
	_prepared_load={}
	_finish_autosave(true)
	ColdArchive.clear_cache()
	_clear_periodic_cache()
	_frozen_prehistory = {}
	_stream_checkpoint_cache = {}
	active_slot = 0
	save_path = SAVE_PATH


# Promote a validated recovery file without keeping another full copy.
func repair_slot(slot: int) -> bool:
	_finish_autosave(true)
	var path:=slot_path(slot)
	if path.is_empty(): return false
	var original:=ProjectSettings.globalize_path(path)
	var selected:=_recovery_source(original)
	if selected.is_empty(): return false
	var source: String=selected["path"]
	if source==original:
		_cleanup_slot_backups(path)
		return true
	if IdentityCheckpoint.blocked(selected["data"]): return false
	var keep_combat:=int(selected["data"].get("earned_world_upgrade_v1",0))<1
	# The source has already passed JSON/schema and container validation.
	# Restore its exact bytes, without serializing an entire parsed world again.
	selected.clear()
	var digest:=FileAccess.get_sha256(source)
	if digest.is_empty(): return false
	if FileAccess.file_exists(original) and not _checkpoint_readable(original):
		var damaged:=original+".corrupt."+str(Time.get_ticks_usec())
		if not _copy_verified(original,damaged,FileAccess.get_sha256(original)): return false
	if DirAccess.rename_absolute(source,original)!=OK: return false
	SlotArtifacts.remove_backups(original,keep_combat)
	_verified_primary_digests[original]=digest
	_retire_imported_pending(original)
	if _stream_checkpoint_cache.get("path","")==original: _stream_checkpoint_cache={}
	_slot_summary_cache.erase(path)
	_record_save_result(path,true)
	print("SAVE RECOVERY: slot ",slot," restored")
	return true
