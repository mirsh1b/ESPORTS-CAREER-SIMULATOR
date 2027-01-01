extends "res://apartment_preview/room/bed.gd"
## Same mattress and pressure rigs as E; bespoke upholstered joinery.
# Dye the runner on the deformable duvet itself, including both hanging edges.
func _sew(label:String,pillow:bool) -> void:
	if not pillow and _batches.has("plaid"):
		var cloth:Batch=_batches.plaid
		for i in cloth.points.size():
			var d:=absf(cloth.points[i].z-3.994)
			if d<.335:
				var weave:=absf(sin(cloth.points[i].x*19.))*absf(sin(d*20.))
				var tuck:=smoothstep(.0,.21,weave)
				cloth.points[i].y+=.009*tuck
				cloth.colors[i]*=Color("83818b") if absf(d-.307)<.009 else Color("383d4b")*(.7+.3*tuck)
	super._sew(label,pillow)

func _pillow_half_width() -> float:
	# Leave both ends of the mattress for the upright pair.
	return .277

func _frame():
	var body:=Color("ad9f8c")
	var welt:=Color("746655")
	var face:=Color("c2b5a2")
	box(Vector3(0,.067,4.32),Vector3(1.055,.128,1.886),"walnut",Color("43352a"),.011)
	box(Vector3(0,.16,4.32),Vector3(1.201,.111,2.046),"linen",body,.014)
	if not _decorative_pillows():
		for side:float in [-1.,1.]:
			push(Vector3(.421*side,.662,5.156),Basis(RIGHT,.18))
			box(Vector3.ZERO,Vector3(.238,.382,.134),"cotton",Color("fff5df"),.063)
			box(Vector3(0,-.111,-.116),Vector3(.208,.204,.102),"linen",Color("37383e"),.048)
			tube([Vector3(-.061,-.111,-.167),Vector3(.061,-.111,-.167)],.002,"cotton",welt,8)
			pop()
	for x in [-.584,.584]:
		box(Vector3(x,.239,4.317),Vector3(.041,.276,1.996),"linen",body,.015)
		box(Vector3(x,.323,4.320),Vector3(.045,.009,1.951),"cotton",welt,.0025)
	box(Vector3(0,.271,4.318),Vector3(1.122,.087,1.981),"walnut",welt,.009)
	box(Vector3(0,.263,3.304),Vector3(1.207,.252,.049),"linen",face,.014)
	box(Vector3(0,.600,5.321),Vector3(1.206,.730,.058),"linen",body,.018)
	for lane in 8:
		var x:=-.522+.1485*lane
		box(Vector3(x,.660,5.283),Vector3(.147,.597,.049),"linen",face,.017)
		tube([Vector3(x-.069,.387,5.255),Vector3(x-.070,.919,5.254)],.0024,"cotton",welt,6)
	box(Vector3(0,.301,5.297),Vector3(1.208,.067,.067),"walnut",welt,.007)
	box(Vector3(0,.973,5.320),Vector3(1.178,.019,.063),"cotton",welt,.005)
	shade(Vector3(0,.0013,4.32),1.512,2.38,.54)
	collider("Bed",Vector3(0,.246,4.321),Vector3(1.209,.492,2.083))
	collider("Headboard",Vector3(0,.650,5.333),Vector3(1.21,.434,.062))
	marker("Pillow",Vector3(0,.61,4.99))

func _nightstand():
	push(Vector3(1.578,0,5.112),Basis(UP,PI))
	box(Vector3(0,.471,0),Vector3(.373,.156,.318),"walnut",Color("b19a79"),.016)
	box(Vector3(0,.454,.166),Vector3(.333,.117,.016),"walnut",Color("d6c3a9"),.008)
	box(Vector3(0,.482,.176),Vector3(.182,.007,.007),"metal",Color("a58661"),.002)
	box(Vector3(0,.551,0),Vector3(.375,.024,.321),"walnut",Color("e0c3a0"),.008)
	box(Vector3(-.061,.580,.073),Vector3(.134,.026,.097),"enamel",Color("5f6669"),.007)
	box(Vector3(-.061,.579,.126),Vector3(.115,.014,.006),"black_glass",Color("5f6669"),.004)
	for x in [-.087,-.055,-.023]:
		box(Vector3(x,.579,.131),Vector3(.018,.004,.002),"metal",Color("dacebc"),.001)
	collider("FloatingNightstand",Vector3(0,.47,0),Vector3(.368,.17,.323))
	pop()


# Only the four static decorative cushions are replaced. The deforming centre
# pillow / pressure skeleton, headboard, mattress and all interaction markers
# are untouched. The model was authored within the previous pillow envelopes.
func _decorative_pillows()->bool:
	const PATH:="res://apartment_preview/assets/photoreal/fixtures/high_decorative_pillows.glb"
	if not ResourceLoader.exists(PATH,"PackedScene"):return false
	var packed:=ResourceLoader.load(PATH,"PackedScene") as PackedScene
	if packed==null:return false
	var decor:=packed.instantiate() as Node3D
	if decor==null:return false
	if decor.find_child("CreamUprightLeft",true,false)==null or decor.find_child("GraphiteThrowRight",true,false)==null:
		decor.free()
		return false
	var cream:=StandardMaterial3D.new()
	cream.resource_name="High / natural linen cushions"
	cream.albedo_color=Color("e9d9c0")
	cream.roughness=.91
	cream.metallic_specular=.14
	Photo.bind(cream,"high/linen",.68,1.)
	cream.uv1_scale=Vector3(1.18,1.18,1.)
	var graphite:=StandardMaterial3D.new()
	graphite.resource_name="High / graphite velour throw cushions"
	graphite.albedo_color=Color("49494d")
	graphite.roughness=.90
	graphite.metallic_specular=.16
	graphite.rim_enabled=true
	graphite.rim=.19
	graphite.rim_tint=.35
	Photo.bind(graphite,"high/velvet",.53,1.)
	graphite.uv1_scale=Vector3(1.14,1.14,1.)
	var sew_light:=cream.duplicate() as StandardMaterial3D
	sew_light.albedo_color=Color("cebea6")
	var sew_dark:=graphite.duplicate() as StandardMaterial3D
	sew_dark.albedo_color=Color("343439")
	for item:MeshInstance3D in decor.find_children("*","MeshInstance3D",true,false):
		var dark:=String(item.name).begins_with("Graphite")
		var piping:=String(item.name).ends_with("Piping")
		item.material_override=sew_dark if dark and piping else graphite if dark else sew_light if piping else cream
	decor.name="BlenderDecorativePillows"
	decor.position=Vector3(BED_X,0.,0.)
	root.add_child(decor)
	return true
