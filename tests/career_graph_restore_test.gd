extends SceneTree
# Detached save data only. Compare the full result with the serial migration,
# including relationship iteration order and independence of both endpoints.
const Links=preload("res://scripts/save_manager/world_links.gd")
const Schema=preload("res://scripts/save_schema.gd")
const Preview=preload("res://scripts/career_chemistry_restore.gd")
const Chemistry=preload("res://scripts/team_chemistry.gd")

func _fixture() -> Dictionary:
	var source:=Schema.Data.fresh_career()
	source.player_name="Тест"
	source.day=241
	var people: Array=[]
	for i in 160:
		people.append({"id":"npc_"+str(i),"career_life":{"relations":{"retired":17},"social_bonds":{}}})
	for i in people.size():
		var own: Dictionary=people[i]
		var links: Dictionary=own.career_life.social_bonds
		links["retired"]={"trust":90,"note":"архив"}
		links[""]=null
		links[own.id]={}
		for d in range(1,13):
			var peer: Dictionary=people[(i+d)%people.size()]
			var row:={"status":["FRIEND","FORMER","CONTACT"][d%3],"trust":77,"games":d%4,"wins":5,
				"last_day":i%3,"since":1,"conflicts":0,"tension":0,"cooldown":0}
			links[peer.id]=row
			peer.career_life.social_bonds[own.id]=row.duplicate()
	source.faceit_players=people
	var stats:=[10,4,11,8,40,222,51.9]
	source[Chemistry.FIELD]={"a":{"b":stats,"c":[0]},"b":{"a":stats.duplicate()},"c":{"a":[0]}}
	source[Chemistry.BALANCE_KEY]=Chemistry.BALANCE_VERSION
	return JSON.parse_string(JSON.stringify(source,"",true,true))

func _check_projection() -> void:
	var raw: Dictionary={}
	for i in 160: raw["игрок_"+str(i)]={}
	var ids:=raw.keys()
	for i in ids.size():
		var a: String=ids[i]
		for j in range(1,8):
			var b: String=ids[(i+j)%ids.size()]
			var stats:=[10.0,4.0,11.0,8.0,40.0,222.0,(i%100)+0.05]
			raw[a][b]=stats
			raw[b][a]=stats.duplicate()
	var baseline:=var_to_bytes(raw)
	var expected:={Chemistry.FIELD:raw,Chemistry.BALANCE_KEY:Chemistry.BALANCE_VERSION}
	Chemistry.normalize(expected)
	var native:=ClassDB.class_exists(Preview.CORE) and ClassDB.class_has_method(Preview.CORE,Preview.PROJECT)
	if native:
		var result: Dictionary=ClassDB.class_call_static(Preview.CORE,Preview.PROJECT,raw)
		assert(not result.is_empty() and var_to_bytes(result)==var_to_bytes(expected[Chemistry.FIELD]))
		assert(not is_same(result[ids[0]][ids[1]],result[ids[1]][ids[0]]))
		assert(var_to_bytes(raw)==baseline)
		print("PASS native chemistry, record types, rounding and key order")
	for mode in ["valid","reverse","missing","invalid","fractional","loop","legacy"]:
		var graph:=raw.duplicate(true)
		var pair: Array=graph[ids[0]][ids[1]]
		match mode:
			"reverse": pair[0]=11.0
			"missing": graph[ids[0]].erase(ids[1])
			"invalid","fractional":
				pair[0]=0.0 if mode=="invalid" else 10.5
				graph[ids[1]][ids[0]]=pair.duplicate()
			"loop": graph[ids[0]][ids[0]]=pair.duplicate()
		if native and mode not in ["valid","legacy"]:
			var declined: Dictionary=ClassDB.class_call_static(Preview.CORE,Preview.PROJECT,graph)
			assert(declined.is_empty(),mode)
		var actual:={Chemistry.FIELD:graph,Chemistry.BALANCE_KEY:1 if mode=="legacy" else Chemistry.BALANCE_VERSION}
		var reference:=actual.duplicate(true)
		Chemistry.normalize(reference)
		var preview:=Preview.new()
		preview.build(graph)
		assert(preview.apply_if_current(actual)==(mode!="legacy"),mode)
		if mode=="legacy": Chemistry.normalize(actual)
		assert(var_to_bytes(actual)==var_to_bytes(reference),mode)
	print("PASS chemistry projection and fallback")

func _check_compaction() -> void:
	var serial:=Schema.normalize(_fixture(),true,true)
	var contact:={"trust":30,"tension":0,"games":1,"wins":0,"last_day":30,"cooldown":0,"status":"CONTACT"}
	serial[Links.CONTACTS]={"a":{"b":contact},"b":{"a":contact.duplicate()}}
	var parallel:=serial.duplicate(true)
	Links.compact_owned(serial)
	Links.compact_owned(parallel,true)
	assert(var_to_bytes(serial)==var_to_bytes(parallel))
	var forward: Dictionary=parallel.faceit_players[0].career_life.social_bonds.npc_1
	assert(forward.is_read_only() and is_same(forward,parallel.faceit_players[1].career_life.social_bonds.npc_0))
	assert(is_same(parallel[Links.CONTACTS].a.b,parallel[Links.CONTACTS].b.a))
	assert(is_same(parallel.team_chemistry.a.b,parallel.team_chemistry.b.a))
	print("PASS detached contact, bond and chemistry compaction matches serial restore")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_check_projection()
	_check_compaction()
	var row: Dictionary={"wins":12.5,"tension":INF,"games":3.8,"extra":[7],"trust":"broken","status":"?"}
	Schema._normalize_bond(row)
	assert(var_to_bytes(row)==var_to_bytes({"wins":3,"tension":0,"games":3,"extra":[7],"trust":40,"status":"CONTACT","conflicts":0,"last_day":0,"cooldown":0,"since":0}))
	var src:=_fixture()
	for mode in ["normal","asymmetric","missing","retired","slash","old","unprepared"]:
		var input:=src.duplicate(true)
		var other: Dictionary=input.faceit_players[1].career_life.social_bonds
		match mode:
			"asymmetric": other["npc_0"].merge({"trust":8,"last_day":100,"extra":[7]},true)
			"missing": other.erase("npc_0")
			"retired": input.faceit_players.pop_back()
			"slash": input.faceit_players[45].id="a/b"
			"old": input[Chemistry.BALANCE_KEY]=1
		var expected:=Schema.normalize(input.duplicate(true),true,true)
		var preview:=Preview.new()
		if mode!="unprepared": preview.build(input[Chemistry.FIELD])
		var actual:=Schema.normalize(input,true,true,true,preview)
		assert(expected==actual,mode)
		for i in expected.faceit_players.size():
			var a: Dictionary=expected.faceit_players[i].career_life.social_bonds
			var b: Dictionary=actual.faceit_players[i].career_life.social_bonds
			assert(a.keys()==b.keys(),mode)
		var one: Dictionary=actual.faceit_players[0].career_life.social_bonds["npc_1"]
		var two: Dictionary=actual.faceit_players[1].career_life.social_bonds["npc_0"]
		assert(not is_same(one,two) and one==two,mode)
		assert(not is_same(actual.team_chemistry.a.b,actual.team_chemistry.b.a))
		one.trust=-1
		assert(two.trust!=-1)
	var stale:=Preview.new()
	stale.build(src[Chemistry.FIELD].duplicate(true))
	assert(not stale.apply_if_current(src))
	print("PASS serial and concurrent restore, relationship order, legacy repair, retired identities and stale projection")
	quit()
