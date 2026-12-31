extends SceneTree

const Chair:=preload("res://apartment_preview/room/chair.gd")
const Finish:=preload("res://apartment_preview/tiers/high/pc/finish.gd")
const BEDS:=[preload("res://apartment_preview/room/bed.gd"),
	preload("res://apartment_preview/tiers/middle/bed_style.gd"),
	preload("res://apartment_preview/tiers/high/bed_art.gd")]

# Capture the actual upholstery grids before batching. Local Z increases
# towards the back of the chair. Interpolate across the harness openings
# too, so no pillow is allowed to protrude through a port.
class ChairProbe extends Chair:
	const WIDTH:=SportSeat.COLS+1
	const ROWS:=SportSeat.ROWS
	var front:=PackedVector3Array()
	var covers:Array=[]

	func drape(points:PackedVector3Array,cols:int,id:String,tint:=WHITE,uv:=FULL,
			wrap:=false,colors:=PackedColorArray(),holes:Array[Rect2i]=[]) -> void:
		if cols==WIDTH and points.size()==WIDTH*(ROWS+1) and front.is_empty():
			front=_place*points
		if (cols==49 and points.size()==49*33) or (cols==65 and points.size()==65*41):
			covers.append([root,_place*points])
		super.drape(points,cols,id,tint,uv,wrap,colors,holes)

	func _sample_row(row:int,x:float) -> Vector3:
		var first:=row*WIDTH
		var last:=first+WIDTH-1
		while last-first>1:
			var mid:=(first+last)>>1
			if front[mid].x<x:first=mid
			else:last=mid
		var a:=front[first]
		var b:=front[last]
		return a.lerp(b,clampf(inverse_lerp(a.x,b.x,x),0.,1.))

	func check_pads(tier:int) -> void:
		assert(not front.is_empty() and covers.size()==(1 if tier==3 else 2))
		var low:=front[WIDTH>>1].y
		var high:=front[ROWS*WIDTH+(WIDTH>>1)].y
		for cover in covers:
			var frame:Transform3D=_swivel.global_transform.affine_inverse()*cover[0].global_transform
			var distance:=INF
			for p:Vector3 in frame*cover[1]:
				var row:=clampi(floori(remap(p.y,low,high,0.,ROWS)),0,ROWS-1)
				var a:=_sample_row(row,p.x)
				var b:=_sample_row(row+1,p.x)
				var z:=lerpf(a.z,b.z,clampf(inverse_lerp(a.y,b.y,p.y),0.,1.))
				distance=minf(distance,z-p.z)
			assert(distance>=0. and distance<.012,"T%d cushion clearance %.4f m"%[tier,distance])

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(30.).timeout.connect(func():quit(1))
	var host:=Node3D.new()
	root.add_child(host)
	var finish:=Finish.new()
	for tier in range(1,5):
		host.set_meta("pc_setup",{"chair":tier})
		var chair:=ChairProbe.new()
		chair.assemble(host,finish,"Chair",9917)
		for load_weight:float in [0.,.75,1.]:
			chair.pose(load_weight)
			chair.check_pads(tier)
		chair.root.free()
		print("PASS: neck and lumbar clearance T",tier)
	for i in BEDS.size():
		var bed=BEDS[i].new()
		bed.assemble(host,finish,"Bed",2716)
		var cover:MeshInstance3D=bed.root.get_node("Fabric/Pillowcase_Solid")
		var bounds:=cover.mesh.get_aabb()
		var rear:float=[5.30,5.269,5.251][i]
		assert(bounds.end.z<rear and bounds.position.y>=.472)
		if i==2:
			assert(bounds.position.x>.358 and bounds.end.x<.962)
		var rig:=cover.get_parent() as Skeleton3D
		bed.fabric.head(1.)
		assert(is_equal_approx(rig.get_bone_pose_position(rig.find_bone("Head")).y,-.024))
		bed.fabric.head(0.)
		assert(rig.get_bone_pose_position(rig.find_bone("Head")).is_zero_approx())
		bed.root.free()
		print("PASS: pillow bounds and head pressure ",i)
	host.free()
	quit()
