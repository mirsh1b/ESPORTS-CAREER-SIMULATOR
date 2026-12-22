extends SceneTree

const Store=preload("res://scripts/pc_store.gd")
const Housing=preload("res://scripts/housing.gd")

func _initialize() -> void:
	var saves:=preload("res://scripts/save_manager.gd").new()
	saves.save_path="user://pc-test-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var stage:=saves.stage_career
	var c:={"player_name":"Player","day":42,"elo":1670,"pro_career":Housing.Contract.fresh()}
	c.pro_career.balance=10000
	var before:=c.duplicate(true)
	assert(Store.equipment(c).is_empty())
	assert(Store.equipment({"pc_setup":{"cpu":-1,"gpu":5,"pc":2,"ram":2.0,"other":3}})=={"ram":2})
	assert(not Store.purchase(c,"monitor",3,720,func(_c):return false))
	assert(not Store.purchase(c,"monitor",3,0,stage))
	assert(not Store.purchase(c,"unknown",1,1,stage))
	assert(not Store.purchase(c,"pc",4,1,stage))
	assert(c==before)
	var single:=c.duplicate(true)
	assert(Store.purchase(single,"secondary",1,95,func(_c):return true))
	assert(single.pc_setup=={"secondary":1} and Store.price(single.pc_setup,"secondary",3)==270)
	assert(Store.price(single.pc_setup,"monitor",3)==720)
	var quote:=Store.price({},"pc",1)
	assert(Store.purchase(c,"gpu",3,1250,stage))
	assert(not Store.purchase(c,"pc",1,quote,stage))
	assert(Store.purchase(c,"pc",1,quote-190,stage))
	assert(Store.level(c.pc_setup,"pc")==1 and c.pc_setup.gpu==3)
	for id in Store.DEVICES:
		for t in range(Store.level(c.pc_setup,id)+1,4):
			var cost:=Store.price(c.pc_setup,id,t)
			assert(Store.purchase(c,id,t,cost,stage))
			assert(not Store.purchase(c,id,t,cost,stage))
			assert(Store.level(c.pc_setup,id)==t)
	assert(Housing.balance(c)==10000-5640)
	assert(c.pc_setup.size()==14)
	assert(Housing.move_in(c,"middle","rent",stage))
	assert(saves.save_career(c))
	var restored:Dictionary=saves._read(saves.save_path)
	assert(Housing.current(restored)=="middle" and Store.equipment(restored)==c.pc_setup)
	assert(Housing.move_in(restored,"starter","move",stage))
	assert(Store.equipment(restored)==c.pc_setup)
	c.erase("pc_setup")
	c.pro_career.balance=144
	assert(not Store.purchase(c,"mouse",3,145,stage))
	assert(Housing.balance(c)==144 and not c.has("pc_setup"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	saves.free()
	print("PC Store OK")
	quit()
