extends SceneTree
# Fixed observations. The typed ledger is a literal control that only accepts
# dictionaries. Both observers see exactly the same samples in the same order.
const Memory=preload("res://scripts/identity_encounter_memory.gd")
const Pages=preload("res://scripts/career_encounter_pages.gd")
const Rows=preload("res://scripts/career_row_codec.gd")
const Stream=preload("res://scripts/career_checkpoint_stream.gd")
const Codec=preload("res://scripts/career_save_codec.gd")
const World=preload("res://tests/world_json_digest.gd")
const PEER:=Pages.PREFIX+"1234"

func _observe(local: Dictionary,event: int,day: int,rating: float=1.25,role: String="AWP") -> void:
	var account:={"team":0,"role":role,"rating":rating,"rating_model_version":2,"kills":20,"headshots":7}
	var view:={"accounts":{PEER:account},"own_team":0,"map":"NUKE"}
	Memory._compare_encounters({},"npc_7",str(event),[],day,{},local,view,{})

func _updates() -> bool:
	var ledger: Dictionary[String,Dictionary]={}
	var control:={Pages.BRANCH:ledger}
	var local: Dictionary={}
	var world:={Pages.FIELD:{"npc_7":local}}
	var expected:={Pages.FIELD:{"npc_7":control}}
	var original: Variant
	for i in 20:
		var day:=10+int(i/2)
		for target in [local,control]: _observe(target,i+1,day,0.7000000000000001)
		var book: Variant=local[Pages.BRANCH][PEER]
		if i==0: original=book
		if i<4: assert(book is Pages.LiveDiary)
		assert(Pages.expand(book)==ledger[PEER])
		assert(World.calculate(world)==JSON.stringify(expected,"",true,true).sha256_text())
		assert(Rows.encode(Rows.KNOWLEDGE,local)==Rows.encode(Rows.KNOWLEDGE,control))
	assert(local[Pages.BRANCH][PEER] is Dictionary)
	var first: Dictionary=Pages.expand(original)
	assert(first.events.size()==1 and is_same(first.days["10"],first.events["1"]))
	assert(first.last_day is int and first.events["1"].kills is int)
	assert(first.events["1"].rating==0.7000000000000001)
	print("PASS live encounter updates, historical snapshot, same-day and long diaries")
	return true

func _fallback() -> bool:
	for args in [[0.123456789,"AWP"],[1.25,"OTHER"]]:
		var local: Dictionary={}
		_observe(local,1,1)
		_observe(local,2,2,args[0],args[1])
		var literal: Dictionary=local[Pages.BRANCH][PEER]
		assert(literal.events["2"].rating==args[0] and literal.events["2"].role==args[1])
		assert(literal.events.has("1"))
	var imported:={Pages.BRANCH:{PEER:{"days":{},"events":{"old":{"extra":[7]}},"last_day":1.0}}}
	_observe(imported,2,2)
	assert(imported[Pages.BRANCH][PEER].events.old.extra==[7])
	print("PASS exact fallback for unsupported scores, roles and imported data")
	return true

func _dense_updates() -> bool:
	var ledger: Dictionary[String,Dictionary]={}
	var control:={Pages.BRANCH:ledger}
	var local:={Pages.BRANCH:{}}
	for i in Pages.DENSE_PEERS:
		var uid:=Pages.PREFIX+str(i)
		ledger[uid]={"custom":i}
		local[Pages.BRANCH][uid]=ledger[uid]
	var first: Variant
	for i in 4:
		for target in [local,control]: _observe(target,i+1,7+int(i/2))
		var current: Variant=local[Pages.BRANCH][PEER]
		if i==0:
			assert(current is Vector4i)
			first=current
		else: assert(current is PackedInt32Array)
		assert(Pages.expand(current)==ledger[PEER] and Pages.expand(current).last_day is int)
		assert(Rows.encode(Rows.KNOWLEDGE,local)==Rows.encode(Rows.KNOWLEDGE,control))
	assert(Pages.expand(first).events.size()==1)
	print("PASS large live ledger, integer types, same-day replacement, immutable snapshots")
	return true

func _checkpoint() -> bool:
	var local: Dictionary={}
	_observe(local,10,5)
	var ledger: Dictionary=local[Pages.BRANCH]
	var world:={"player_name":"Проверка","elo":850,"faceit_players":[],Pages.FIELD:{"npc_7":local}}
	assert(Stream.fallback_json(world)==JSON.stringify(Pages.portable(world),"",true,true))
	for i in 40:
		ledger[Pages.PREFIX+str(i)]=ledger[PEER]
	for i in 128: world.faceit_players.append({"id":"npc_%d"%i})
	var path:="user://ram_live_%d_%d.nrz"%[OS.get_process_id(),Time.get_ticks_usec()]
	var report:=Stream.new().write_checkpoint(path,world)
	assert(not report.is_empty() and Codec.verify_digest(path,report.digest))
	var restored:=Codec.read_dictionary(path)
	assert(restored==JSON.parse_string(Stream.fallback_json(world)))
	assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK)
	print("PASS portable JSON and compact checkpoint")
	return true

func _initialize() -> void:
	var ok:=_updates() and _dense_updates() and _fallback() and _checkpoint()
	quit(0 if ok else 1)
