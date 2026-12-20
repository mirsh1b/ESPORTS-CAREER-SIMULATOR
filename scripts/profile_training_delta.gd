extends RefCounted

# Only call with a job's own detached before image, never a live profile.
# Growth replaces entire daily rows, form appends events. Give the worker
# separate arrays while reusing their read-only rows inside this one job.
# All mutable fields and legacy migration paths still get full copies.
static func working_copy(before: Dictionary) -> Dictionary:
	var development: Variant=before.get("development")
	var condition: Variant=before.get("condition")
	if not development is Dictionary or development.get("history_version")!=1 or not development.get("history_v1") is Array:
		return before.duplicate(true)
	if not condition is Dictionary or condition.get("history_schema_version")!=1 or not condition.get("history") is Array:
		return before.duplicate(true)
	var source:=before.duplicate()
	var growth: Dictionary=development.duplicate()
	var state: Dictionary=condition.duplicate()
	growth["history_v1"]=[]
	state["history"]=[]
	source["development"]=growth
	source["condition"]=state
	var owned:=source.duplicate(true)
	owned["development"]["history_v1"]=development["history_v1"].duplicate()
	owned["condition"]["history"]=condition["history"].duplicate()
	return owned

# Detached profile deltas shared by individual and team training.
# Neither function may inspect or modify global career state.
# Calculate the exact same recursive change set on the worker, not when
# the render thread settles the result. Unchanged history is never in the
# patch. Keep the full before image as the existing conflict guard.
static func build(before: Dictionary,after: Dictionary) -> Array:
	var ops: Array=[]
	for key in before:
		if not after.has(key): ops.append([0,key])
	for key in after:
		if before.has(key) and before[key]==after[key]: continue
		var next: Variant=after[key]
		if next is Dictionary and before.get(key) is Dictionary:
			ops.append([2,key,next,build(before[key],next)])
		else:
			ops.append([1,key,next])
	return ops

# Preserve dictionary identity and the original erase/assignment order.
# If an earlier change replaced a nested dictionary, use the same value
# fallback as the original recursive patch rather than recursing into stale data.
static func commit(live: Dictionary,ops: Array) -> void:
	for op in ops:
		var key: Variant=op[1]
		match int(op[0]):
			0: live.erase(key)
			1: live[key]=op[2]
			2:
				var previous: Variant=live.get(key)
				if previous is Dictionary: commit(previous,op[3])
				else: live[key]=op[2]

