extends RefCounted

# Called only from the career scene's final tree exit, after its children
# have exited and the last verified writer and audio worker have joined.
# Keep shallow row references so clearing the root does not destroy millions
# of nested records on one thread. Never clear a shared row or history.
const TABLES:=["faceit_players","identity_knowledge_v1","team_chemistry"]
const ARCHIVES:=["profile_match_archive","cybershoke","aim_hub","team_life"]
var _batches: Array[Array]=[]

func _hold(items: Variant,width: int) -> void:
	if not items is Dictionary and not items is Array: return
	var values: Array=items.values() if items is Dictionary else items
	for first in range(0,values.size(),width):
		_batches.append(values.slice(first,first+width))

func run(career: Dictionary) -> void:
	if OS.has_feature("web") or OS.get_processor_count()<4 or career.is_read_only(): return
	if not career.get("faceit_players") is Array or career.faceit_players.size()<128: return
	var started:=Time.get_ticks_msec()
	for key in TABLES: _hold(career.get(key),24)
	for key in ARCHIVES:
		var state: Variant=career.get(key)
		if state is Dictionary:
			for child in state.values(): _hold(child,64)
	for key in career:
		if key not in TABLES and key not in ARCHIVES and (career[key] is Array or career[key] is Dictionary):
			_batches.append([career[key]])
	career.clear()
	# Releasing the large decoded graph contends on the allocator. Bound
	# parallel teardown without skipping any destructor or save check.
	var processors:=OS.get_processor_count()
	var lane_limit:=4 if OS.get_name()=="Windows" and processors<=12 else 8
	var work:=WorkerThreadPool.add_group_task(_drop,_batches.size(),mini(lane_limit,processors-1),true,"Release saved career")
	if work>=0: WorkerThreadPool.wait_for_group_task_completion(work)
	_batches.clear()
	print("SAVE EXIT | release | ",Time.get_ticks_msec()-started," ms")

func _drop(i: int) -> void:
	_batches[i].clear()
