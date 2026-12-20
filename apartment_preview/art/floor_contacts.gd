extends RefCounted
## Compact local ambient contact, not a directional drop shadow.
## Twelve pads sit at the real table/stool feet. All six islands share one
## static surface and one luminance/alpha atlas; no control runs per frame.
const RES := 64
const PAD := 8
const PITCH := RES + 2 * PAD
const COLUMNS := 3
const W := COLUMNS * PITCH
const H := 2 * PITCH
# This sheet is the exact layer generated for the canonical kitchen. Avoid
# doing ~24,000 interpreted mask samples each time the apartment opens.
# Off-position furnishing modules keep the physically matched builder.
const PREBAKED := preload("res://apartment_preview/art/maps/kitchen_contact_atlas.res")

static func _floor(pos: Vector3) -> Vector2:
	return Vector2(pos.x,pos.z)

static func _feet(table: Transform3D, x: float, z: float, yaw: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rot := Basis(Vector3.UP,yaw)
	for sx: float in [-1.,1.]:
		for sz: float in [-1.,1.]:
			pts.append(_floor(table * (Vector3(x,.0,z) + rot * Vector3(sx*.121,.0,sz*.121))))
	return pts

static func _island(at: Vector2, width: Vector2, fade: float, strength: float, foot: PackedVector2Array = PackedVector2Array(), pad: float = .0, lift: float = .0019) -> Dictionary:
	return {"at":at,"half_size":.5*width,"fade":fade,"alpha":strength,"feet":foot,"pad":pad,"lift":lift}

static func _texture_of(islands: Array[Dictionary]) -> Image:
	# Two channels: a white base multiplied by the material's fixed tint
	# and the contact value. Empty gutters are white with zero alpha, so
	# neither RGB seams nor alpha from another island survive minification.
	var samples := PackedByteArray()
	samples.resize(2*W*H)
	for i: int in range(0,samples.size(),2):
		samples[i] = 255
	for k: int in islands.size():
		var tile: Dictionary = islands[k]
		var at: Vector2 = tile.at
		var foot: Vector2 = tile.half_size
		var radius: float = tile.fade
		var rect := 2. * (foot+Vector2.ONE*radius)
		var origin := Vector2i((k%COLUMNS)*PITCH+PAD,(1 if k>=COLUMNS else 0)*PITCH+PAD)
		for y: int in RES:
			for x: int in RES:
				var p := ((Vector2(x,y)+Vector2(.5,.5))/float(RES)-Vector2(.5,.5))*rect
				var distance := p.abs() - foot
				var d := distance.max(Vector2.ZERO).length() + minf(maxf(distance.x,distance.y),.0)
				var alpha: float = tile.alpha*(1.-smoothstep(-radius*.34,radius,d))
				for landing: Vector2 in tile.feet:
					var f := 1.-smoothstep(tile.pad*.63,tile.pad+.044,(at+p-landing).length())
					# Ambient terms combine without double-darkening overlaps.
					alpha += (.305*f)*(1.-alpha)
				var offset := 2*((origin.y+y)*W+origin.x+x)+1
				samples[offset] = clampi(roundi(alpha*255.),0,255)
	var page := Image.create_from_data(W,H,false,Image.FORMAT_LA8,samples)
	page.generate_mipmaps()
	return page

static func build(parent: Node3D, breakfast: Node3D) -> void:
	# The live furnishing transform is read once after Kitchen._ready.
	# D and E use the same foot offsets; room movement needs no new atlas.
	var planned := Transform3D(Basis(Vector3.UP,PI*.5),Vector3(4.01,.0,.92))
	var table := (parent.global_transform.affine_inverse() * breakfast.global_transform if is_instance_valid(breakfast)
		else planned)
	var standard := table.is_equal_approx(planned)
	var table_feet := PackedVector2Array()
	for x: float in [-.421,.421]:
		for z: float in [.08,.478]:
			table_feet.append(_floor(table*Vector3(x,.0,z)))
	var patches: Array[Dictionary] = [
		_island(Vector2(6.47,1.96),Vector2(.64,.62),.095,.409,PackedVector2Array(),.0,.0016),
		_island(Vector2(6.50,.84),Vector2(.58,1.52),.118,.363,PackedVector2Array(),.0,.0018),
		_island(_floor(table*Vector3(.0,.0,.277)),Vector2(.516,.96),.167,.078,table_feet,.027,.0020),
		_island(_floor(table*Vector3(-.412,.0,.296)),Vector2(.330,.330),.080,.072,_feet(table,-.412,.296,-.143),.0145,.0022),
		_island(_floor(table*Vector3(.399,.0,.319)),Vector2(.330,.330),.080,.072,_feet(table,.399,.319,.115),.0145,.0024),
		_island(Vector2(5.395,2.299),Vector2(.378,.193),.047,.376,PackedVector2Array(),.0,.0019)
	]
	var vertices := PackedVector3Array()
	var texcoords := PackedVector2Array()
	var normals := PackedVector3Array()
	var faces := PackedInt32Array()
	const CORNERS := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	for k: int in patches.size():
		var tile := patches[k]
		var extent: Vector2 = 2.*(tile.half_size+Vector2.ONE*tile.fade)
		var uv0 := Vector2((k%COLUMNS)*PITCH+PAD,(1 if k>=COLUMNS else 0)*PITCH+PAD)
		var first := vertices.size()
		for coord: Vector2 in CORNERS:
			var p: Vector2 = tile.at + (coord-Vector2(.5,.5))*extent
			vertices.append(Vector3(p.x,tile.lift,p.y))
			normals.append(Vector3.UP)
			texcoords.append((uv0+coord*float(RES))/Vector2(W,H))
		faces.append_array(PackedInt32Array([first,first+1,first+2,first,first+2,first+3]))
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_TEX_UV] = texcoords
	surface[Mesh.ARRAY_INDEX] = faces
	var batch := ArrayMesh.new()
	batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	var finish := StandardMaterial3D.new()
	finish.resource_name = "lamp/Kitchen contact atlas"
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Composite black at fractional alpha: only attenuate existing light.
	# A dark brown emissive/unshaded source can *raise* pixel values when
	# the floor behind it is dimmer (the old halo under north light).
	finish.albedo_color = Color(0.,0.,0.,1.)
	finish.albedo_texture = PREBAKED if standard else ImageTexture.create_from_image(_texture_of(patches))
	finish.texture_repeat = false
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	finish.render_priority = -7
	finish.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var object := MeshInstance3D.new()
	object.name = "KitchenContactFloor"
	object.mesh = batch
	object.material_override = finish
	object.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(object)
