extends SceneTree
# Throwaway middle room navigation clearance on actual physics colliders.
# No player input, career, save or simulation. Body matches native capsule.
const Assembly=preload("res://apartment_preview/tiers/common/apartment_assembly.gd")
const Movement=preload("res://apartment_preview/player/movement.gd")
const STEP:=.025
const MIN_X:=3.40
const MIN_Z:=2.88
const NX:=61
const NZ:=49
var checked:=0
var clear_cells:Dictionary={}
func _initialize():call_deferred("_run")
func to_world(cell:Vector2i)->Vector3:return Vector3(MIN_X+float(cell.x)*STEP,Movement.FOOT_CLEARANCE+.86,MIN_Z+float(cell.y)*STEP)
func nearest(p:Vector2)->Vector2i:return Vector2i(roundi((p.x-MIN_X)/STEP),roundi((p.y-MIN_Z)/STEP))
func export_path(end:Vector2i,prev:Dictionary,start:Vector2i)->Array:
	var path:Array=[]
	var cell:=end
	while prev.has(cell):
		var pos:=to_world(cell)
		path.push_front([pos.x,pos.z])
		if cell==start:break
		cell=prev[cell]
	return path
func _run():
	var args:=OS.get_cmdline_user_args()
	var apt:=Assembly.create(&"middle")
	apt.set_meta("pc_setup",{})
	for label in ["Player","Work"]:
		var x:=apt.get_node_or_null(label)
		if x!=null:apt.remove_child(x);x.free()
	root.add_child(apt)
	await physics_frame
	await physics_frame
	var space:=apt.get_world_3d().direct_space_state
	var capsule:=CapsuleShape3D.new();capsule.radius=Movement.BODY_RADIUS;capsule.height=1.72
	var query:=PhysicsShapeQueryParameters3D.new();query.shape=capsule;query.collision_mask=1;query.collide_with_areas=false;query.collide_with_bodies=true;query.margin=.002
	for x in NX:
		for z in NZ:
			var cell:=Vector2i(x,z)
			query.transform=Transform3D(Basis.IDENTITY,to_world(cell))
			if space.intersect_shape(query,1).is_empty():clear_cells[cell]=true
			checked+=1
	var start:=nearest(Vector2(3.65,3.37))
	var targets:Dictionary={"bath_entry":nearest(Vector2(4.44,3.38)),"vanity_approach":nearest(Vector2(4.50,3.28)),"shower_approach":nearest(Vector2(4.55,3.43)),"toilet_approach":nearest(Vector2(4.51,3.43))}
	var prev:Dictionary={}
	if clear_cells.has(start):
		var queue:Array[Vector2i]=[start];prev[start]=start
		var ix:=0
		while ix<queue.size():
			var cell:=queue[ix];ix+=1
			for dir:Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var next:=cell+dir
				if clear_cells.has(next) and not prev.has(next):prev[next]=cell;queue.append(next)
	var report:Dictionary={"grid":checked,"clear_cells":clear_cells.size(),"reachable_cells":prev.size(),"capsule_radius":Movement.BODY_RADIUS,"wc_installed":apt.find_child("MiddleWCBody",true,false)!=null,"clear_start":clear_cells.has(start),"targets":{}}
	var reach:Array=[]
	for cell:Vector2i in prev:reach.append([cell.x,cell.y])
	report["reachable_grid"]=reach
	var fail:bool=not clear_cells.has(start) or not bool(report.wc_installed)
	for label:String in targets:
		var end:Vector2i=targets[label]
		var reachable:bool=prev.has(end)
		report.targets[label]={"reachable":reachable,"target":Vector2(to_world(end).x,to_world(end).z),"path":export_path(end,prev,start)}
		if not reachable:fail=true
		print("MIDDLE CLEARANCE ",label," reachable=",reachable)
	if not args.is_empty():
		var f:=FileAccess.open(args[0],FileAccess.WRITE);f.store_string(JSON.stringify(report,"\t"));f.close()
	print("MIDDLE CLEARANCE ",report.wc_installed," ",checked," cells, ",prev.size()," reachable, fail=",fail)
	root.remove_child(apt);apt.free()
	await process_frame;await process_frame
	await create_timer(.55).timeout
	quit(1 if fail else 0)
