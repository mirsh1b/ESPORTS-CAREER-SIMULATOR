extends RefCounted
## Hand-turned ceiling fixtures. Profiles are specified from the ceiling downward
## as radius / drop in metres. The shade is geometry, not a billboard.
const Art := preload("res://apartment_preview/art/materials.gd")
const CeilingFixtures := preload("res://apartment_preview/art/ceiling_fixtures.gd")

var brass := _paint("Faded brass", "ad8956", .39, .63)
var dark := _paint("Burnished bronze", "63412c", .43, .58)
var phenolic := _paint("Brown bakelite", "352b27", .37)
var porcelain := _paint("Porcelain", "ddd5c1", .28)
var moulding := _paint("Yellowed plastic", "e8d9bb", .44)
var inner := _paint("Oxide", "615749", .77)
var steel := _paint("Steel screw", "acaba0", .33, .71)
var shade: StandardMaterial3D
var bulb: StandardMaterial3D
var locator: StandardMaterial3D
static var switch_patina: Dictionary = {}

static func _paint(label: String, rgb: String, rough: float, metal := 0.) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.resource_name = "lamp/" + label
	finish.albedo_color = Color.html(rgb)
	finish.roughness = rough
	finish.metallic = metal
	return finish

func _piece(parent: Node3D, label: String, mesh: Mesh, finish: Material, p: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.position = p
	part.mesh = mesh
	part.material_override = finish
	# Fixtures wrap their own bulbs. Let the beam through opal glass, but
	# the three principal switch faces are real, moving shadow casters.
	# Screw grooves and tiny finger ribs stay below the shadow texel size.
	if label in ["Bezel", "Socket", "Rocker"]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _disc(parent: Node3D, label: String, p: Vector3, radius: float, height: float,
		finish: Material, sides := 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 0
	return _piece(parent, label, mesh, finish, p)

func _slab(parent: Node3D, label: String, p: Vector3, size: Vector3, finish: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _piece(parent, label, mesh, finish, p)

func _bevel_plate(parent: Node3D, label: String, p: Vector3, size: Vector3,
		edge: float, radius: float, finish: Material) -> MeshInstance3D:
	# Positive Z is the face of a moulded switch. Four quarter-round corners
	# and a tangent bevel keep the highlight continuous in grazing light.
	const N := 5
	const STRIP := 4*(N+1)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var faces := PackedInt32Array()
	var xy := Vector2(size.x,size.y)*.5
	var rad := minf(radius,.96*minf(xy.x,xy.y))
	var chamfer := minf(edge,minf(size.z*.89,rad*.96))
	var offsets := [Vector2(1.,1.),Vector2(-1.,1.),Vector2(-1.,-1.),Vector2(1.,-1.)]
	for row in 4:
		var step := maxf(0.,row-1)*PI*.25
		var side := rad-chamfer*(1.-cos(step))
		var z := size.z*.5-chamfer*(1.-sin(step)) if row>0 else -.5*size.z
		for j in 4:
			var corner: Vector2 = offsets[j]*(xy-Vector2.ONE*rad)
			for k in range(N+1):
				var angle := .5*PI*(j+float(k)/N)
				var axis := Vector2(cos(angle),sin(angle))
				var a := corner+axis*side
				verts.append(Vector3(a.x,a.y,z))
				normals.append(Vector3(axis.x*cos(step),axis.y*cos(step),sin(step)))
	for i in STRIP:
		var v := (i+1)%STRIP
		for j in 3:
			var a := j*STRIP+i
			var b := j*STRIP+v
			faces.append_array(PackedInt32Array([a,a+STRIP,b, b,a+STRIP,b+STRIP]))
		faces.append_array(PackedInt32Array([4*STRIP,3*STRIP+v,3*STRIP+i,4*STRIP+1,i,v]))
	verts.append(Vector3.BACK*size.z*.5)
	verts.append(Vector3.FORWARD*size.z*.5)
	normals.append(Vector3.BACK)
	normals.append(Vector3.FORWARD)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	if finish == moulding:
		var coords := PackedVector2Array()
		for v: Vector3 in verts:
			coords.append(Vector2(.5+v.x/size.x,.5-v.y/size.y))
		arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = faces
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return _piece(parent,label,surface,finish,p)

func _glass_gradient(flutes: int, hot: bool) -> ImageTexture:
	# Light scatters out of the frosted envelope, strongest near its centre.
	# Bands follow the lathe UVs and are authored directly in the asset;
	# nothing is composited onto the camera.
	const W := 192
	const H := 56
	var image := Image.create(W,H,false,Image.FORMAT_RGB8)
	var slide := PackedFloat32Array()
	for u in W:
		var phase := TAU*(u+.5)/W
		slide.append(.923+.074*cos(phase*flutes)+.012*cos(phase*flutes*2.))
	for v in H:
		var t := (v+.5)/H
		var falloff := sin(PI*t)
		var strength := .30+.63*exp(-pow((t-.665)/.36,2.))
		if hot:
			strength = .62+.36*smoothstep(0.,.77,t)
		var etching := 1.
		if not hot:
			etching -= .12*exp(-pow((t-.82)/.023,2.))
			etching -= .055*exp(-pow((t-.75)/.025,2.))
		for u in W:
			var value := strength*etching*lerpf(1.,slide[u],falloff if not hot else .22*falloff)
			image.set_pixel(u,v,Color(value,value*.991,value*.949))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _soft_edge(parent: Node3D, plate: bool) -> void:
	const N := 64
	var image := Image.create(N,N,false,Image.FORMAT_RGBA8)
	for v in N:
		for u in N:
			var xy := (Vector2(u+.5,v+.5)/N-Vector2(.5,.5)).abs()
			var opacity := .34*(1.-smoothstep(.15,.43,xy.length()))
			if plate:
				var outer := (xy-Vector2(.238,.249)).max(Vector2.ZERO).length()
				opacity = .35*(1.-smoothstep(.014,.108,outer))+.068*(1.-smoothstep(.06,.232,outer))
			image.set_pixel(u,v,Color(.109,.076,.059,opacity))
	image.generate_mipmaps()
	var contact := StandardMaterial3D.new()
	contact.resource_name = "lamp/Contact veil"
	contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.albedo_texture = ImageTexture.create_from_image(image)
	contact.render_priority = -6
	contact.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mesh := QuadMesh.new()
	mesh.size = Vector2(.146,.148) if plate else Vector2(.385,.385)
	var location := Vector3(0,-.002,.00085) if plate else Vector3.DOWN*.0012
	var item := _piece(parent,"Contact",mesh,contact,location)
	if not plate:
		item.rotation.x = PI*.5

func _branch(parent: Node3D, a: Vector3, b: Vector3, radius: float, finish: Material) -> void:
	var rod := _disc(parent, "Arm", .5*(a+b), radius, a.distance_to(b), finish, 12)
	rod.basis = Basis(Quaternion(Vector3.UP, (b-a).normalized()))

func _turn(parent: Node3D, label: String, path: PackedVector2Array,
		finish: Material, grooves := 0, depth := 0.0, count := 36) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var faces := PackedInt32Array()
	var steps := path.size()
	var stride := count+1
	for j in steps:
		var point := path[j]
		for i in stride:
			var a := TAU*i/float(count)
			var radial := Vector3(cos(a),0,sin(a))
			var r := point.x
			# The emboss stops at the fitting and at the rim.
			if grooves:
				var falloff := sin(PI*j/float(steps-1))
				r += depth * cos(a*grooves) * falloff
			verts.append(r * radial + point.y*Vector3.DOWN)
			uvs.append(Vector2(float(i)/count,float(j)/(steps-1)))
	for j in steps:
		for i in stride:
			var left := stride*j + posmod(i-1,count)
			var right := stride*j + posmod(i+1,count)
			var north := stride*maxi(0,j-1)+i
			var south := stride*mini(steps-1,j+1)+i
			var ring := verts[right]-verts[left]
			var normal := ring.cross(verts[south]-verts[north]).normalized()
			normals.append(normal)
			if j+1 < steps and i<count:
				var a := stride*j+i
				var b := a+1
				faces.append_array(PackedInt32Array([a,a+stride,b, b,a+stride,b+stride]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = faces
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _piece(parent,label,surface,finish,Vector3.ZERO)

func _rose(parent: Node3D, enamel: Material) -> void:
	_disc(parent, "Ceiling shadow", Vector3(0,-.002,0), .075,.003,inner,32)
	_turn(parent, "Rose", PackedVector2Array([
		Vector2(.074,.003),Vector2(.074,.015),Vector2(.069,.019),
		Vector2(.065,.022),Vector2(.061,.036),Vector2(.042,.044),Vector2(.008,.045)
	]), enamel)
	_disc(parent, "Rose nut", Vector3(0,-.048,0), .018,.011,dark,8)

func _three_arm(parent: Node3D) -> void:
	_rose(parent,brass)
	_disc(parent,"Spindle",Vector3(0,-.115,0),.009,.143,brass,16)
	_disc(parent,"Spacer",Vector3(0,-.098,0),.018,.034,phenolic)
	_turn(parent,"Hub",PackedVector2Array([
		Vector2(.010,.146),Vector2(.036,.154),Vector2(.044,.160),Vector2(.044,.193),
		Vector2(.035,.202),Vector2(.025,.215),Vector2(.010,.219)
	]),dark)
	_disc(parent,"Band",Vector3(0,-.183,0),.045,.012,brass)
	_disc(parent,"Finial",Vector3(0,-.223,0),.012,.013,brass,12)
	for i in 3:
		var bearing := TAU*i/3.+.24
		var axis := Vector3(cos(bearing),0,sin(bearing))
		var joint := axis*.156-.132*Vector3.UP
		_branch(parent,axis*.035-.174*Vector3.UP,joint,.0075,brass)
		_branch(parent,joint,axis*.213-.143*Vector3.UP,.0075,brass)
		var petal := Node3D.new()
		petal.name = "Tulip%d" % (i+1)
		petal.position = axis*.215-Vector3.UP*.135
		petal.basis = Basis(Quaternion(Vector3.DOWN,(Vector3.DOWN+.15*axis).normalized()))
		parent.add_child(petal)
		_disc(petal,"Cup",Vector3(0,-.022,0),.023,.047,phenolic)
		_disc(petal,"Collar",Vector3(0,-.039,0),.029,.008,brass)
		_turn(petal,"Opal glass",PackedVector2Array([
			Vector2(.024,.043),Vector2(.030,.049),Vector2(.034,.059),
			Vector2(.051,.068),Vector2(.077,.086),Vector2(.089,.107),
			Vector2(.094,.134),Vector2(.090,.148),Vector2(.086,.155),
			Vector2(.081,.158)
		]),shade,16,.0037,64)
		_turn(petal,"Gilt lip",PackedVector2Array([
			Vector2(.0923,.148), Vector2(.091,.152), Vector2(.089,.155)
		]),brass,16,.0008,64)
		_turn(petal,"Diffuser",PackedVector2Array([
			Vector2(.082,.154),Vector2(.068,.162),Vector2(.043,.169),
			Vector2(.015,.173),Vector2(.0002,.174)
		]),bulb,0,0.,32)

func _pendant(parent: Node3D) -> void:
	_rose(parent,porcelain)
	_disc(parent,"Twisted cord",Vector3(0,-.137,0),.004,.18,phenolic,10)
	_disc(parent,"Nipple",Vector3(0,-.227,0),.013,.018,dark,8)
	_turn(parent,"Socket",PackedVector2Array([
		Vector2(.018,.229),Vector2(.024,.235),Vector2(.024,.269),Vector2(.030,.279)
	]),phenolic,10,.0011,30)
	_disc(parent,"Nut",Vector3(0,-.258,0),.026,.007,brass)
	var cap := Art.get_mat("enamel_mint").duplicate() as StandardMaterial3D
	cap.albedo_color = Color.html("739382")
	cap.roughness = .36
	cap.cull_mode = BaseMaterial3D.CULL_DISABLED
	_turn(parent,"Enamel bell",PackedVector2Array([
		Vector2(.025,.266),Vector2(.044,.269),Vector2(.049,.278),
		Vector2(.068,.284),Vector2(.091,.288),Vector2(.135,.302),
		Vector2(.166,.323),Vector2(.181,.349),Vector2(.188,.357)
	]),cap,0,0.,56)
	_disc(parent,"Rolled edge",Vector3(0,-.356,0),.188,.005,inner,56)
	_turn(parent,"Milkglass plate",PackedVector2Array([
		Vector2(.184,.358),Vector2(.158,.361),Vector2(.089,.366),Vector2(.039,.368)
	]),shade,0,0.,56)
	_turn(parent,"Bulb",PackedVector2Array([
		Vector2(.039,.364),Vector2(.046,.383),Vector2(.044,.402),
		Vector2(.037,.418),Vector2(.019,.431),Vector2(.0002,.435)
	]),bulb,0,0.,32)

func _bulkhead(parent: Node3D, bath: bool) -> void:
	var body := phenolic if bath else dark
	var rad := .115 if bath else .136
	_disc(parent,"Seal",Vector3(0,-.004,0),rad+.004,.007,inner,40)
	_disc(parent,"Base",Vector3(0,-.020,0),rad,.034,body,40)
	_disc(parent,"Rim",Vector3(0,-.038,0),rad+.003,.006,steel if bath else brass,40)
	_turn(parent,"Pressed glass",PackedVector2Array([
		Vector2(rad*.94,.039),Vector2(rad*.975,.052),
		Vector2(rad*.957,.069),Vector2(rad*.87,.092),Vector2(rad*.75,.107),
		Vector2(rad*.55,.116),Vector2(rad*.4,.119),Vector2(rad*.33,.117)
	]), shade,24 if bath else 12,.0024 if bath else .0047,96)
	_turn(parent,"Globe",PackedVector2Array([
		Vector2(rad*.34,.117),Vector2(rad*.3,.119),Vector2(rad*.22,.123),Vector2(.0002,.125)
	]),bulb)
	for i in 3:
		var at := Vector3(cos(TAU*i/3),0,sin(TAU*i/3))*rad
		_disc(parent,"Clip",at+Vector3.DOWN*.039,.005,.033,body,8)
		_disc(parent,"Bolt",at+Vector3.DOWN*.056,.004,.004,steel,8)

func build(parent: Node3D, id: String, warm: Color) -> Dictionary:
	shade = _paint("Opal", "e3dbbf", .31)
	bulb = _paint("Milkglass","e8e4d7",.25)
	shade.emission_enabled = true
	shade.emission = warm
	var ribs := 16 if id=="room" else (24 if id=="bath" else (12 if id=="hall" else 1))
	shade.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	shade.emission_texture = _glass_gradient(ribs,false)
	_soft_edge(parent,false)
	bulb.emission_enabled = true
	bulb.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	bulb.emission_texture = _glass_gradient(ribs,true)
	bulb.emission = warm.lerp(Color.WHITE,.40)
	shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	bulb.cull_mode = BaseMaterial3D.CULL_DISABLED
	if CeilingFixtures.mount(parent,"starter_"+id,Vector3.ZERO,shade,bulb):
		return {"shade":shade,"bulb":bulb}
	match id:
		"room": _three_arm(parent)
		"kitchen": _pendant(parent)
		_: _bulkhead(parent,id=="bath")
	return {"shade":shade,"bulb":bulb}

func _used_ivory() -> void:
	# Finger-polished centre and dirt retained on the shoulder of an old key.
	# Reuse this pair of tiny mipped textures across all four switches.
	const W := 96
	const H := 128
	if switch_patina.is_empty():
		var colour := Image.create(W,H,false,Image.FORMAT_RGB8)
		var gloss := Image.create(W,H,false,Image.FORMAT_R8)
		var random := RandomNumberGenerator.new()
		random.seed = 803283
		for v in H:
			for u in W:
				var x := (u+.5)/W
				var y := (v+.5)/H
				var rim := 1.-smoothstep(.0,.148,minf(minf(x,1.-x),minf(y,1.-y)))
				var rubbed := 1.-smoothstep(.12,.48,Vector2((x-.46)*.84,y-.56).length())
				var fleck := random.randf()
				var dust := rim*(.071+.073*fleck)+.035*fleck*(1.-rubbed)
				if fleck>.997 and rubbed<.77:
					dust += .22
				var buff := .973+.026*rubbed
				colour.set_pixel(u,v,Color(buff-.71*dust,buff-.92*dust,buff-1.11*dust))
				gloss.set_pixel(u,v,Color(.577+.09*fleck-.30*rubbed,.0,.0))
		colour.generate_mipmaps()
		gloss.generate_mipmaps()
		switch_patina["colour"] = ImageTexture.create_from_image(colour)
		switch_patina["gloss"] = ImageTexture.create_from_image(gloss)
	moulding.albedo_texture = switch_patina.colour
	moulding.roughness_texture = switch_patina.gloss
	moulding.texture_repeat = false
	moulding.roughness = 1.
	moulding.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

func wall_switch(parent: Node3D) -> Node3D:
	_used_ivory()
	_soft_edge(parent,true)
	_bevel_plate(parent,"Backing",Vector3(0,0,.005),Vector3(.081,.087,.009),.0014,.006,phenolic)
	_bevel_plate(parent,"Bezel",Vector3(0,0,.011),Vector3(.079,.085,.013),.0026,.0063,moulding)
	_bevel_plate(parent,"Bevel",Vector3(0,0,.018),Vector3(.075,.081,.005),.0018,.0057,porcelain)
	_bevel_plate(parent,"Socket",Vector3(0,0,.021),Vector3(.039,.058,.006),.0015,.0039,phenolic)
	var rocker := _bevel_plate(parent,"Rocker",Vector3(0,0,.024),Vector3(.032,.050,.011),.0019,.0026,moulding)
	# A recessed amber neon locator. Just the mica lens can be seen with
	# the circuit open. It is not a light and cannot illuminate the wallpaper.
	_bevel_plate(rocker,"Marker",Vector3(0,.015,.0056),Vector3(.0106,.0028,.0006),.00023,.0012,phenolic)
	locator = _paint("Neon mica","9f4b24",.244)
	locator.emission_enabled = true
	locator.emission = Color.html("ff8034")
	locator.emission_energy_multiplier = .0
	_bevel_plate(rocker,"Neon",Vector3(0,.015,.006),Vector3(.0076,.0017,.00057),.0002,.00077,locator)
	for row in 3:
		_bevel_plate(rocker,"Grip",Vector3(0,-.0155-.002*row,.0057),Vector3(.020,.0012,.0014),.00035,.00054,porcelain)
	for side: float in [-1.,1.]:
		var pin := _disc(parent,"Set screw",Vector3(side*.028,0,.021),.003,.002,steel,12)
		pin.rotation.x = PI/2.
		var slot := _slab(parent,"Notch",Vector3(side*.028,0,.0223),Vector3(.004,.00075,.0008),inner)
		slot.rotation.z = side*.32
	return rocker
