extends SceneTree
# Exercise real room adapters with no career, save or simulation.
const Room=preload("res://apartment_preview/room/room.gd")
const Adapter=preload("res://apartment_preview/tiers/common/room_adapter.gd")
const Store=preload("res://scripts/pc_store.gd")
var checks:=0
var failures:=0
func _initialize():call_deferred("_run")
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func _run():
	for tier in [&"starter",&"middle",&"high"]:
		for gear:Dictionary in [{},{"monitor":1,"keyboard":2,"mouse":3,"desk":2,"chair":4},{"case":1,"monitor":2,"keyboard":2,"mouse":1,"chair":3,"desk":1}]:
			var host:=Node3D.new()
			host.set_meta("pc_setup",gear.duplicate(true))
			host.set_meta("tier_id",tier)
			root.add_child(host)
			var room:Node3D=Room.new() if tier==&"starter" else Adapter.new()
			if tier!=&"starter":room.tier_id=tier
			host.add_child(room)
			var premium:bool=room.has_node("HighWorkstation")
			var workstation:Node=room.get_node("HighWorkstation") if premium else room
			var desk=workstation._desk
			var label:=str(tier)+" "+str(gear)
			ck(premium==Store.has_pc(gear),label+" tower purchase only")
			ck(desk.get_script()==Room.Desk,label+" same base builder")
			ck(desk.gear==gear,label+" exact gear")
			ck(host.get_meta("pc_setup")==gear,label+" no grant or reset")
			var anchor:Dictionary=workstation.get_monitor_anchor()
			ck(anchor.size.is_equal_approx(Room.Desk.Upgrades.SIZES[gear.monitor] if gear.has("monitor") else Vector2(.337,.2696)),label+" monitor size")
			ck(host.find_child("RealMonitor_*",true,false)!=null,label+" imported monitor")
			ck(host.find_child("KeyboardStatic_Photoreal_*",true,false)!=null,label+" imported keyboard")
			ck(host.find_child("DeskRealism",true,false)!=null,label+" imported desk")
			if not premium:
				ck(host.find_child("OldCasework",true,false)!=null,label+" original tower")
				ck(host.find_child("BlenderTowerVisuals",true,false)==null,label+" no free premium tower")
			else:
				ck(host.find_child("BlenderTowerVisuals",true,false)!=null,label+" purchased tower")
			ck(host.find_child("Blender_RunningGear" if not gear.has("chair") else "Remodeled_*",true,false)!=null,label+" owned chair")
			workstation.set_pc_power(true)
			workstation.advance_pc(3.)
			ck(workstation.get_pc_state()=="on",label+" boot")
			workstation.set_pc_power(false)
			ck(workstation.get_pc_state()=="off",label+" power off")
			host.free()
	print("UNIFIED BASE QA checks=",checks," failed=",failures)
	quit(1 if failures>0 else 0)
