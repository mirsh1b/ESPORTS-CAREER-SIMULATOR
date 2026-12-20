extends MeshInstance3D
## A very fine fall seen only through the two panes. The two sheets contain
## actual 3D flecks at different distances. All motion is a rigid, periodic
## translation: no particle emitters, transparent overdraw, RNG per frame,
## physics objects, or capture-only replacement. A wrapped row has the exact
## same position and phase as the one which leaves the volume below it.
const Y:=Vector3.UP
const X:=Vector3.RIGHT
const REPEAT:=9.0
const SIDE:=.716
var rate:=.67
var elapsed:=0.
var band:=0
var offset:=.0

func make(layer:int,material:StandardMaterial3D) -> void:
	band=layer
	rate=.584 if layer==0 else .844
	offset=.073 if layer==0 else .321
	name="Light drifts "+str(layer+1)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	material_override=material
	var rng:=RandomNumberGenerator.new()
	rng.seed=12315018+layer
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	for j in (114 if layer==0 else 252):
		var z:float=rng.randf_range(-4.55,-1.31) if layer==0 else rng.randf_range(-15.,-4.81)
		var half_width:=4.85-z*.685
		var p:=Vector3(3.2+rng.randf_range(-half_width,half_width),rng.randf_range(.0,REPEAT),z)
		var radius:=rng.randf_range(.0029,.0086)*(.58-.088*z)
		var a:=X*radius
		var b:=(Y-X*rng.randf_range(.045,.296))*radius*rng.randf_range(1.13,1.58)
		var tint:=Color("8da5b8").lerp(Color("d3e2e8"),rng.randf()*.75)
		for k in range(-1,4):
			# Repeat with the slight sideways push already in the row above.
			var origin:=p+(Y*REPEAT-X*SIDE)*k
			var mark:=vertices.size()
			vertices.append_array(PackedVector3Array([origin-b,origin+a,origin+b,origin-a]))
			for i in 4:
				normals.append(Vector3.BACK)
				colors.append(tint.lerp(Color("88a4bb"),.44 if i==2 else .0))
			indices.append_array(PackedInt32Array([mark,mark+2,mark+1,mark,mark+3,mark+2]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_INDEX]=indices
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	# A local jump at wrap only cycles the identical tiling. It must not be
	# blended by a parent which enables interpolation on the first person rig.
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pose(.0)

func _process(delta:float) -> void:
	elapsed+=delta
	_pose(elapsed)

func _pose(secs:float) -> void:
	var phase:=fposmod(offset+secs*rate/REPEAT,1.)
	var drift:=.091*sin(secs*1.14+.59*band)+.047*cos(secs*1.78+.21*band)
	position=Vector3(phase*SIDE+drift,-phase*REPEAT,.046*sin(secs*.84+.90*band))
