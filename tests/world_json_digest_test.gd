extends SceneTree

const Digest=preload("res://tests/world_json_digest.gd")

func _initialize() -> void:
	var people: Array[Dictionary]=[]
	for i in 48:
		people.append({"id":"npc_%04d"%i,"name":"Женя 🎯 球","points":i/7.0,"history":[{"день":i,"данные":null}]})
	var worlds: Array[Dictionary]=[
		{},
		{"z":true,"":["\n\t\"\\",false,{},[]],"β":{"Я":"кириллица","a":0.12345678901234567}},
		{"faceit_players":people,"match_archive":{"maps":{"map2":[1.25,2],"map1":{}}},"ids":PackedInt32Array([3,5])},
		{"slots":{12:"число",2:"ещё"},"named":{&"ключ":[false,null]},"nested":{"a":{"b":{"c":people}}}},
		{&"world_seed":"seed","faceit_players":people,&"выход":{},"z":2},
		{3:{"данные":people},1:[]},
	]
	for i in worlds.size():
		var before:=var_to_bytes(worlds[i])
		var expected:=JSON.stringify(worlds[i],"",true,true).sha256_text()
		if Digest.calculate(worlds[i])!=expected or var_to_bytes(worlds[i])!=before:
			push_error("WORLD_DIGEST mismatch at case %d"%i)
			quit(1)
			return
	print("PASS WORLD_DIGEST cases=",worlds.size()," profiles=",people.size())
	quit(0)
