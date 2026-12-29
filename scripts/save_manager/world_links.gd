extends RefCounted

# Both live writers replace an entire edge. Only the two endpoint directories
# are mutable. A snapshot can reuse a validated immutable row, never a caller's
# writable row or a read-only container with mutable descendants.
const BONDS:="social_bonds"
const CHEMISTRY:="team_chemistry"
const CONTACTS:="faceit_ranked_contacts_v1"
const GRAPH_FIELDS:=[CHEMISTRY,CONTACTS]
const MAX_CONTACT_ROWS:=4096
const COUNTERS:=["trust","tension","games","wins","conflicts","last_day","cooldown","since"]

static func _bond(row: Dictionary) -> bool:
	if row.size()!=9 or not row.get("status") is String: return false
	for key in COUNTERS:
		if not row.get(key) is int: return false
	return true

static func contact(row: Dictionary) -> bool:
	if row.size()!=7 or not row.get("status") is String: return false
	for key in ["trust","tension","games","wins","last_day","cooldown"]:
		var x: Variant=row.get(key)
		if not (x is int or x is float): return false
	return true

# Many first encounters have identical results. Share only byte-identical
# scalar records. Never merge accounts, adjacency lists or unlike directions.
static func _compact_contacts(graph: Dictionary) -> void:
	var seen: Dictionary={}
	for peers in graph.values():
		if not peers is Dictionary or peers.is_read_only(): continue
		for id in peers:
			var row: Variant=peers[id]
			if not row is Dictionary or not contact(row): continue
			row.make_read_only()
			var key:=var_to_bytes(row)
			if seen.has(key): peers[id]=seen[key]
			elif seen.size()<MAX_CONTACT_ROWS: seen[key]=row

static func _stats(row: Array) -> bool:
	if row.size()!=7 or not row[6] is float: return false
	for i in 6:
		if not row[i] is int: return false
	return true

# Called after migration, only by the owner of the privately restored world.
# Compare both directions, including field order. No reference into this
# roster survives the call. Missing, retired and custom records stay separate.
static func compact_owned(career: Dictionary,parallel: bool=false,bonds_compacted: bool=false) -> void:
	var players: Array=career.get("faceit_players",[])
	var contacts: Variant=career.get(CONTACTS)
	var chemistry: Dictionary=career.get(CHEMISTRY,{})
	# Detached JSON gives each graph its own containers. Pass only the
	# relevant branch and join both tasks before publishing the career.
	var concurrent:=parallel and players.size()>=128 and not OS.has_feature("web") and OS.get_processor_count()>=6 and WorkerThreadPool.get_caller_task_id()==-1
	var contacts_task:=-1
	var chemistry_task:=-1
	if concurrent:
		if contacts is Dictionary and not contacts.is_empty():
			contacts_task=WorkerThreadPool.add_task(_compact_contacts.bind(contacts),false,"Restore ranked contacts")
		if not chemistry.is_empty():
			chemistry_task=WorkerThreadPool.add_task(_compact_chemistry.bind(chemistry),false,"Restore chemistry pairs")
	if contacts_task<0 and contacts is Dictionary: _compact_contacts(contacts)
	if not bonds_compacted: _compact_bonds(players)
	if chemistry_task<0: _compact_chemistry(chemistry)
	if contacts_task>=0: WorkerThreadPool.wait_for_task_completion(contacts_task)
	if chemistry_task>=0: WorkerThreadPool.wait_for_task_completion(chemistry_task)

static func _compact_bonds(players: Array) -> void:
	var by_id: Dictionary={}
	for p in players:
		if not p.get("id") is String: continue
		var links: Variant=p.career_life.get(BONDS)
		if links is Dictionary and not links.is_read_only(): by_id[p.id]=links
	for a in by_id:
		var links: Dictionary=by_id[a]
		for b in links:
			if not b is String or a>=b or not by_id.has(b): continue
			var row: Variant=links[b]
			var other: Variant=by_id[b].get(a)
			if not row is Dictionary or not other is Dictionary or not _bond(row) or not _bond(other): continue
			if row!=other or row.keys()!=other.keys(): continue
			row.make_read_only()
			by_id[b][a]=row

static func _compact_chemistry(graph: Dictionary) -> void:
	# Both the validated native projection and Chemistry.normalize return
	# symmetric numeric pairs with string keys, in separate writable arrays.
	for a in graph:
		var peers: Dictionary=graph[a]
		for b in peers:
			if a>=b or not graph.has(b): continue
			var row: Variant=peers[b]
			var other: Variant=graph[b].get(a)
			if not row is Array or not other is Array or not _stats(row) or not _stats(other) or row!=other: continue
			row.make_read_only()
			graph[b][a]=row

static func copy_bonds(links: Dictionary) -> Dictionary:
	var owned:=links.duplicate()
	for peer in links:
		var row: Variant=links[peer]
		if row is Dictionary and row.is_read_only() and _bond(row): continue
		if row is Dictionary or row is Array: owned[peer]=row.duplicate(true)
	return owned

static func copy_graph(graph: Dictionary) -> Dictionary:
	var owned:=graph.duplicate()
	for a in graph:
		var peers: Variant=graph[a]
		if not peers is Dictionary:
			if peers is Array: owned[a]=peers.duplicate(true)
			continue
		var copy: Dictionary=peers.duplicate()
		for b in peers:
			var row: Variant=peers[b]
			if row is Array and row.is_read_only() and _stats(row): continue
			if row is Dictionary and row.is_read_only() and contact(row): continue
			if row is Array or row is Dictionary: copy[b]=row.duplicate(true)
		owned[a]=copy
	return owned
