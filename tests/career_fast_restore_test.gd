extends SceneTree
# Fixed storage data only. Compare the private slot reader with the portable
# reader and the original normalization path, including insertion order.
const Save=preload("res://scripts/save_manager.gd")
const Schema=preload("res://scripts/save_schema.gd")
const Native=preload("res://scripts/career_native_archive_read.gd")

func _initialize() -> void:
	_run.call_deferred()

class FallingBudget extends Save.Codec.LoadBudget:
	var samples:=0
	var probes:=0

	func remaining() -> int:
		samples+=1
		return RESERVE*8 if samples<12 else RESERVE-1

	func probe_window() -> bool:
		probes+=1
		return false

class GrowingBudget extends Save.Codec.LoadBudget:
	var free:=RESERVE*2
	var grows:=true

	func remaining() -> int:
		return free

	func probe_window() -> bool:
		if grows: free=RESERVE*2
		return true

func _worker_budget() -> void:
	var queue:=Save.Codec.TableQueue.new()
	var mib:=1024*1024
	queue.background=true
	var memory:={"available":64000*mib,"free":12000*mib}
	queue.set_budget(memory,12)
	assert(queue.limit==10 and queue.field_limit==9)
	# A large archive may still be decoding when the roster begins.
	# Keep one row slot free all the way down to the physical reserve.
	memory.free=6144*mib
	queue.set_budget(memory,12)
	assert(queue.limit==10 and queue.field_limit==9)
	memory.free=6144*mib-1
	queue.set_budget(memory,12)
	assert(queue.limit==10 and queue.field_limit==3)
	memory.free=3072*mib
	queue.set_budget(memory,12)
	assert(queue.limit==10 and queue.field_limit==2)
	memory.free-=1
	queue.set_budget(memory,12)
	assert(queue.limit==6 and queue.field_limit==2)
	memory.free=1200*mib
	assert(queue.set_budget(memory,12)==1200*mib)
	assert(queue.limit==3 and queue.field_limit==2)
	# Reclaiming memory can widen the next batch without changing its order.
	assert(queue.set_budget({"available":10000*mib},6)==10000*mib)
	assert(queue.limit==4 and queue.field_limit<queue.limit)
	queue.set_budget({},4)
	assert(queue.limit==2)
	queue.budget=Save.Codec.LoadBudget.new()
	if OS.get_name()=="Windows" and ClassDB.class_exists(Native.CORE):
		assert(queue.budget.supported and queue.budget.remaining()>=0)
		assert(ClassDB.class_has_method(Native.CORE,queue.budget.PROBE))
	queue.budget.commit_free=2048*mib
	assert(queue.set_budget({"free":12000*mib,"available":64000*mib},12)==2048*mib)
	assert(queue.limit==3 and queue.field_limit==2)
	queue.budget.commit_free=-1
	assert(queue.set_budget({"free":12000*mib},12)==12000*mib)
	var growing:=GrowingBudget.new()
	assert(growing.check())
	for i in 2:
		growing.free=900*mib
		assert(growing.check() and growing.commit_free==2048*mib)
	growing.free=900*mib
	assert(not growing.check() and growing.exhausted and growing.probes_left==0)
	var unchanged:=GrowingBudget.new()
	unchanged.grows=false
	assert(unchanged.check())
	unchanged.free=900*mib
	assert(not unchanged.check() and unchanged.exhausted)
	print("PASS restore queue follows physical memory and processor limits")

func _fragments() -> void:
	var fixture: Array=[]
	for i in 1024:
		fixture.append({"имя":"Игрок 🎮\t\"\\\n", "values":[i, -i, i/13.7, -0.0, 0.00000000012345678, 9007199254740991, true, false, null, {}, []]})
	var bytes:=JSON.stringify({"rows":fixture},"",true,true).to_utf8_buffer()
	var stock:=Save.Codec._parse_fragment(bytes)
	assert(not stock.is_empty() and bytes.size()>32768)
	assert(var_to_bytes(Save.Codec._parse_owned(bytes))==var_to_bytes(stock))
	if ClassDB.class_exists(Native.CORE) and ClassDB.class_has_method(Native.CORE,Native.JSON_METHOD):
		assert(var_to_bytes(Native.try_json(bytes))==var_to_bytes(stock))
		# Distinct spellings, collisions and signed zero must all retain
		# the exact bits produced by this version of the engine.
		var values:=PackedStringArray()
		for i in 4096:
			values.append("%d.123456789012345,0.125,-0.00,1.25e-1,0.00"%i)
		var decimals:=('{"n":['+",".join(values)+']}').to_utf8_buffer()
		assert(var_to_bytes(Native.try_json(decimals))==var_to_bytes(Save.Codec._parse_fragment(decimals)))
		var invalid:=bytes.slice(0,bytes.size()-1)
		assert(Native.try_json(invalid).is_empty())
		for bad in ['{"k":true,"k":null}', '{"k":[1,]}', '{"k":01}', '{"k":1.}', '{"k":"\\uD83C\\uDFAE"}', '{"k":1}x']:
			assert(ClassDB.class_call_static(Native.CORE,Native.JSON_METHOD,bad.to_utf8_buffer()).is_empty())
	# Unicode escapes are legal JSON outside the direct reader's subset.
	var escaped:=('{"x":"\\uD83C\\uDFAE","long":"'+"a".repeat(33000)+'"}').to_utf8_buffer()
	assert(Save.Codec._parse_owned(escaped).x=="🎮")
	print("PASS career JSON fragments")

# A nested member can happen to start with the same bytes as a top-level
# field. The speculative section fails, then the serial reader must replay
# all bytes with fresh digests. Both complete tables must still be restored.
func _ambiguous_boundary(manager: Node,path: String) -> void:
	var pieces:=PackedStringArray(['{','"a":{"value":"'+"x".repeat(1200000)+'"',',\t"b":42}',
		',\t"elo":900',',\t"faceit_players":[[{"id":"npc_1"},{}]]',
		',\t"identity_knowledge_v1":{}',',\t"player_name":"Проба"',',\t"z":"'])
	for i in 16: pieces.append("y".repeat(1024*1024))
	pieces.append('"')
	pieces.append('}')
	var ctx:=HashingContext.new()
	assert(Save.Codec.start_digest(ctx,true))
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_buffer(Save.Codec.TABLE_MAGIC.to_ascii_buffer())
	var padding:=PackedByteArray()
	padding.resize(Save.Codec.HEADER_BYTES-4)
	file.store_buffer(padding)
	var total:=0
	for piece in pieces:
		var raw:=piece.to_utf8_buffer()
		total+=raw.size()
		assert(ctx.update(raw)==OK)
		file.store_32(raw.size())
		file.store_32(0)
		file.store_buffer(raw)
	file.seek(4)
	file.store_64(total)
	file.store_buffer(ctx.finish().hex_encode().to_ascii_buffer())
	file.close()
	# Exhaust commit while a large read is underway. No speculative replay,
	# ordinary JSON fallback or switch to an older, readable slot is allowed.
	var before:=FileAccess.get_sha256(path)
	var backup:=FileAccess.open(path+".bak",FileAccess.WRITE)
	backup.store_string('{"player_name":"Старая копия","elo":801}')
	backup.close()
	var older:=FileAccess.get_sha256(path+".bak")
	var budget:=FallingBudget.new()
	var declined: Dictionary=manager._prepare_primary_load(path,true,true,budget)
	assert(declined.is_empty() and budget.exhausted and budget.samples==12 and budget.probes==1)
	assert(manager.load_progress().stage=="low_memory")
	assert(before==FileAccess.get_sha256(path) and older==FileAccess.get_sha256(path+".bak"))
	DirAccess.remove_absolute(path+".bak")
	print("PASS low commit stops the reader, preserves both files and allows retry")
	var got: Dictionary=manager._prepare_primary_load(path,true)
	assert(got.get("digest")==FileAccess.get_sha256(path))
	assert(got.data.a.b==42 and got.data.z.length()==16*1024*1024 and got.data.faceit_players[0].id=="npc_1")
	print("PASS nested field boundary replay")

func _slot_worker(manager: Node,base: String) -> void:
	var path:=base.get_base_dir().path_join("career_"+str(Time.get_ticks_usec())+".json")
	var summary:=path+".launcher-profile.json"
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string('{"player_name":"Parallel","elo":850,"day":12,"combat_history_recovery_v1":1,"earned_world_upgrade_v1":1,"padding":"')
	file.store_string("p".repeat(8*1024*1024))
	file.store_string('"}')
	file.close()
	var hash:=FileAccess.get_sha256(path)
	var thread:=Thread.new()
	var error:=thread.start(manager._prepare_scene_slot.bind(path,"res://scenes/main.tscn"))
	assert(error==OK)
	var checked: Dictionary=thread.wait_to_finish()
	assert(checked.normalized and checked.digest==hash and checked.data.elo==850)
	assert(checked.data.padding.length()==8*1024*1024)
	var info: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(summary))
	assert(info.name=="Parallel" and info.day==12 and info.bytes==FileAccess.get_size(path))
	# Identical summaries require no temp file or atomic replacement.
	var temp:=FileAccess.open(summary+".tmp",FileAccess.WRITE)
	temp.store_string("sentinel")
	temp.close()
	manager._write_launcher_profile(path,checked.data,true)
	assert(FileAccess.get_file_as_string(summary+".tmp")=="sentinel")
	DirAccess.remove_absolute(summary+".tmp")
	var before:=FileAccess.get_sha256(summary)
	DirAccess.remove_absolute(path)
	file=FileAccess.open(path+".bak",FileAccess.WRITE)
	file.store_string('{"player_name":"Backup","elo":770}')
	file.close()
	var backup: Dictionary=manager._prepare_scene_slot(path,"res://scenes/main.tscn")
	assert(backup.path==path+".bak" and backup.data.elo==770)
	assert(FileAccess.get_sha256(summary)==before)
	DirAccess.remove_absolute(summary)
	DirAccess.remove_absolute(path+".bak")
	print("PASS worker verifies primary while normalizing, reuses profile and leaves backup metadata alone")

func _check_scene_handover(manager: Node,path: String) -> void:
	var current:={"player_name":"Scene","elo":850,"combat_history_recovery_v1":1,"earned_world_upgrade_v1":1,
		"faceit_players":[{"id":"npc_1","elo":391},{"id":"npc_1","elo":710}]}
	var old:={"data":{"player_name":"Old","elo":850}}
	assert(not manager._normalize_scene_slot(old,Schema).has("normalized"))
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(current))
	file.close()
	var checked: Dictionary=manager._prepare_primary_load(path,true)
	var expected:=Schema.normalize(checked.data.duplicate(true),true,true,true)
	var early: Dictionary=manager._normalize_scene_slot(checked,Schema)
	assert(early.normalized and not early.has("chemistry"))
	assert(var_to_bytes(expected)==var_to_bytes(early.data))
	assert(FileAccess.get_sha256(path)==early.digest)
	var stale:=early.duplicate()
	var selected: Dictionary=manager._prepare_owned_restore(path,1,early,true)
	assert(selected.normalized and var_to_bytes(selected.parsed)==var_to_bytes(expected))
	# Force a matching metadata signature so this specifically exercises the
	# physical hash check, independent of filesystem timestamp precision.
	current.elo=910
	file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(current))
	file.close()
	stale.signature=manager._slot_signature(path)
	var replaced: Dictionary=manager._prepare_owned_restore(path,1,stale,true)
	assert(not replaced.normalized and replaced.parsed.elo==910 and replaced.parsed.faceit_players.size()==2)
	print("PASS scene handover, old migration and replaced primary")

func _run() -> void:
	_worker_budget()
	_fragments()
	var c:={"player_name":"Проверка","elo":850,"day":120,"faceit_players":[],"identity_knowledge_v1":{},"team_chemistry":{}}
	for i in 384:
		var id:="npc_%04d"%i
		var other:="npc_%04d"%(i^1)
		var life:={"relations":{id:7,other:15},"social_bonds":{other:{"games":i,"wins":i+1,"trust":110,"status":"FRIEND","extra":[i]},"retired":{"last_day":i},"bad":null}}
		c.faceit_players.append({"id":id,"career_life":life,"note":"тест".repeat(800)})
		c.team_chemistry[id]={other:[7,3,1,1,2,7,49.55]}
		var sample:={"day":1,"event":"a","kind":"COOPERATIVE"}
		var same:={"day":1,"event":"b","kind":"PASSIVE"}
		var local:={"_ranked_reply_baseline":{
			"one":{"events":{"a":sample},"days":{"1":sample},"last_day":1},
			"two":{"events":{"b":same},"days":{"1":same.duplicate()},"last_day":1,"future":true},
			"three":{"events":{"a":sample},"days":{"1":same},"last_day":1}},"note":"ж".repeat(2500)}
		c.identity_knowledge_v1[id]=local
	var path:=ProjectSettings.globalize_path("user://fast-restore-%d.json"%Time.get_ticks_usec())
	var receipt:=Save.StreamCheckpoint.new().write_checkpoint(path,c)
	assert(not receipt.is_empty() and Save.Codec.verify_digest(path,receipt.digest))
	var reference:=Save.Codec.read_dictionary(path,false,Callable(),Save.DerivedData.relink_knowledge)
	var manager:=Save.new()
	root.add_child(manager)
	var actual:=manager._prepare_primary_load(path,true)
	assert(actual.get("digest")==FileAccess.get_sha256(path))
	var loaded: Dictionary=actual.data
	assert(var_to_bytes(reference)==var_to_bytes(loaded))
	for local in loaded.identity_knowledge_v1.values():
		var ledger: Dictionary=local._ranked_reply_baseline
		assert(is_same(ledger.one.days["1"],ledger.one.events.a))
		assert(is_same(ledger.two.days["1"],ledger.two.events.b))
		assert(not is_same(ledger.three.days["1"],ledger.three.events.a))
	var expected:=Schema.normalize(reference,true,false)
	var restored:=Schema.normalize(loaded,true,true,true,actual.chemistry)
	assert(var_to_bytes(expected)==var_to_bytes(restored))
	assert(not is_same(restored.faceit_players[0].career_life.social_bonds.npc_0001.extra,restored.faceit_players[1].career_life.social_bonds.npc_0000.extra))
	print("PASS ordered restore and normalization")
	assert(DirAccess.copy_absolute(path,path+".bak")==OK)
	var file:=FileAccess.open(path,FileAccess.READ_WRITE)
	file.seek(12)
	file.store_8(120)
	file.close()
	var recovery:=manager._prepare_primary_load(path,true)
	assert(recovery.get("path")==path+".bak" and recovery.get("digest")==actual.digest)
	DirAccess.remove_absolute(path+".bak")
	_ambiguous_boundary(manager,path)
	_check_scene_handover(manager,path)
	_slot_worker(manager,path)
	manager.free()
	DirAccess.remove_absolute(path)
	print("PASS career restore recovery")
	quit()
