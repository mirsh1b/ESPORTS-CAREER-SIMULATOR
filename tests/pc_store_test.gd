extends SceneTree

const Store=preload("res://scripts/pc_store.gd")
const Housing=preload("res://scripts/housing.gd")

func _check_mono_keyboard() -> void:
	var mono=preload("res://apartment_preview/room/mono_setup.gd")
	var rows=preload("res://apartment_preview/room/keymap.gd").KEYS
	var keys:Array=mono._layout(rows)
	assert(keys.size()==68)
	var switches:=[]
	for row:Array in keys:
		var point:=Vector2(row[0],row[1])
		assert(not switches.has(point))
		assert(absf(point.x+3.35)+row[2]*.5<=8.01 and absf(point.y-.76)<=2.01)
		switches.append(point)
	for key in [Vector2(-8.35,-.24),Vector2(-9.10,.76),Vector2(-8.10,.76),Vector2(-7.10,.76)]:
		assert(switches.has(key))

func _initialize() -> void:
	_check_mono_keyboard()
	var saves:=preload("res://scripts/save_manager.gd").new()
	saves.save_path="user://pc-test-%d-%d.json"%[OS.get_process_id(),Time.get_ticks_usec()]
	var stage:=saves.stage_career
	var c:={"player_name":"Player","day":42,"elo":1670,"pro_career":Housing.Contract.fresh()}
	c.pro_career.balance=10000
	var before:=c.duplicate(true)
	assert(Store.equipment(c).is_empty())
	assert(Store.equipment({"pc_setup":{"cpu":-1,"gpu":5,"pc":2,"ram":2.0,"other":3}})=={"ram":3})
	assert(not Store.purchase(c,"monitor",4,720,func(_c):return false))
	assert(not Store.purchase(c,"monitor",4,0,stage))
	assert(not Store.purchase(c,"unknown",1,1,stage))
	assert(not Store.purchase(c,"pc",5,1,stage))
	assert(c==before)
	var single:=c.duplicate(true)
	assert(Store.purchase(single,"secondary",1,95,func(_c):return true))
	assert(single.pc_setup=={"secondary":1} and Store.price(single.pc_setup,"secondary",4)==270)
	assert(Store.price(single.pc_setup,"monitor",4)==720)
	var reject:=func(_c):return false
	var accept:=func(_c):return true
	assert(not Store.toggle_secondary(single,reject))
	assert(Store.installed(single)=={"secondary":1})
	assert(Store.toggle_secondary(single,accept))
	assert(Store.installed(single).is_empty() and Store.equipment(single).secondary==1)
	assert(not Store.purchase(single,"secondary",4,270,reject))
	assert(Store.installed(single).is_empty())
	assert(Store.purchase(single,"secondary",4,270,accept))
	assert(Store.installed(single).secondary==4)
	assert(Store.price({},"tournament",3)==2320)
	assert(Store.price({},"tournament",2)==0)
	var legacy:=c.duplicate(true)
	legacy.pc_setup={"desk":1,"chair":2,"gpu":3,"secondary":2}
	legacy.secondary_stored=true
	var snapshot:=legacy.duplicate(true)
	assert(Store.equipment(legacy)=={"desk":1,"chair":3,"gpu":4,"secondary":3})
	assert(not Store.installed(legacy).has("secondary"))
	assert(not Store.purchase(legacy,"mouse",2,45,reject) and legacy==snapshot)
	assert(Store.purchase(legacy,"mouse",2,45,accept))
	assert(Store.equipment(legacy)==legacy.pc_setup and legacy.pc_setup.chair==3)
	assert(legacy.pc_setup.gpu==4 and legacy.pc_setup.mouse==2 and legacy.secondary_stored)
	var mono:=c.duplicate(true)
	assert(Store.price({},"mono",2)==1576)
	assert(Store.purchase(mono,"mono",2,1576,stage))
	assert(saves.save_career(mono))
	var reopened:Dictionary=saves._read(saves.save_path)
	assert(Store.equipment(reopened)==mono.pc_setup and reopened.pc_setup.size()==13)
	assert(Store.price(Store.equipment(reopened),"tournament",3)==2320-1576)
	assert(Store.purchase(reopened,"pro",4,5640-365-1576,stage))
	assert(Store.level(Store.equipment(reopened),"pc")==4)
	assert(Store.price(Store.equipment(reopened),"mono",2)==0)
	assert(not Store.equipment(reopened).has("secondary"))
	var starter:=c.duplicate(true)
	var full:=Store.price({},"starter",1)
	assert(full==941 and Store.price({},"starter",2)==0)
	var fresh:=c.duplicate(true)
	fresh.pro_career.balance=full-1
	assert(not Store.purchase(fresh,"starter",1,full,accept))
	assert(not fresh.has("pc_setup") and fresh.pro_career.balance==full-1)
	fresh.pro_career.balance=full
	assert(Store.purchase(fresh,"starter",1,full,accept))
	assert(fresh.pro_career.balance==0 and not fresh.pc_setup.has("secondary"))
	for part in Store.PACKAGE_ITEMS:assert(fresh.pc_setup[part]==1)
	assert(Store.price(fresh.pc_setup,"tournament",3)==2320-full)
	assert(Store.price(fresh.pc_setup,"mono",2)==635)
	for tier in range(1,Store.MAX_TIER+1):
		var package:String=Store.PACKAGES[tier]
		assert(ResourceLoader.exists("res://assets/pc_store/rig-%d.webp"%tier))
		if tier==2:continue
		var old:=1 if tier==1 else tier-1
		var previous:={"pc_setup":{}}
		for part in Store.PACKAGE_ITEMS:previous.pc_setup[part]=old
		var owned:=Store.equipment(previous)
		assert(Store.price(owned,package,tier)==0 and Store.level(owned,"pc")==tier)
	# Buying the set in stages must also preserve the hidden second monitor on disk.
	var mixed:=c.duplicate(true)
	assert(Store.purchase(mixed,"secondary",3,195,stage))
	assert(Store.toggle_secondary(mixed,stage))
	assert(Store.purchase(mixed,"chair",1,100,stage))
	assert(Store.purchase(mixed,"keyboard",3,115,stage))
	var remainder:=Store.price(mixed.pc_setup,"starter",1)
	assert(remainder==full-100-45)
	assert(Store.purchase(mixed,"starter",1,remainder,stage))
	assert(saves.save_career(mixed))
	var loaded:Dictionary=saves._read(saves.save_path)
	assert(Store.equipment(loaded)==mixed.pc_setup and loaded.pc_setup.keyboard==3)
	assert(not Store.installed(loaded).has("secondary") and loaded.pc_setup.secondary==3)
	assert(Housing.balance(loaded)==10000-195-100-115-remainder)
	assert(Store.toggle_secondary(loaded,stage) and Store.installed(loaded).secondary==3)
	assert(Store.price(loaded.pc_setup,"starter",1)==0)
	assert(Store.price(loaded.pc_setup,"tournament",3)==2320-full-(115-45))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	assert(Store.purchase(starter,"monitor",4,720,accept))
	var partial:=full-125
	var prior:=starter.duplicate(true)
	assert(not Store.purchase(starter,"starter",1,full,accept))
	assert(not Store.purchase(starter,"starter",1,partial,reject) and starter==prior)
	assert(Store.purchase(starter,"starter",1,partial,accept))
	assert(starter.pro_career.balance==prior.pro_career.balance-partial)
	assert(starter.pc_setup.monitor==4 and not starter.pc_setup.has("secondary"))
	assert(Store.level(starter.pc_setup,"pc")==1 and starter.pc_setup.size()==13)
	assert(Store.price(starter.pc_setup,"starter",1)==0)
	assert(Store.price(starter.pc_setup,"tournament",3)==2320-320-partial)
	assert(Store.purchase(single,"gpu",4,1250,accept))
	var discount:=Store.price(Store.equipment(single),"tournament",3)
	assert(discount==2320-490)
	var initial:=single.duplicate(true)
	assert(not Store.purchase(single,"tournament",3,discount,reject) and single==initial)
	assert(Store.purchase(single,"tournament",3,discount,accept))
	assert(single.pc_setup.gpu==4 and single.pc_setup.secondary==4)
	assert(single.pc_setup.size()==14 and Store.price(single.pc_setup,"tournament",3)==0)
	assert(single.pro_career.balance==initial.pro_career.balance-discount)
	var quote:=Store.price({},"pc",1)
	assert(Store.purchase(c,"gpu",4,1250,stage))
	assert(not Store.purchase(c,"pc",1,quote,stage))
	assert(Store.purchase(c,"pc",1,quote-190,stage))
	assert(Store.level(c.pc_setup,"pc")==1 and c.pc_setup.gpu==4)
	for id in Store.DEVICES:
		for t in range(Store.level(c.pc_setup,id)+1,5):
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
	assert(not Store.purchase(c,"mouse",4,145,stage))
	assert(Housing.balance(c)==144 and not c.has("pc_setup"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	saves.free()
	print("PC Store OK")
	quit()
