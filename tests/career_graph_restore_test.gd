extends SceneTree
# Detached save data only. Compare the full result with the serial migration,
# including relationship iteration order and independence of both endpoints.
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

func _initialize() -> void:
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
