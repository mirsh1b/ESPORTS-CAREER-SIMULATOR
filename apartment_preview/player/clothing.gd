## Fitted pieces for the visible first-person body. One loft for each cloth
## panel, indexed rings and continuous seam UVs. Reused for both sides.
extends RefCounted

const Art = preload("res://apartment_preview/art/materials.gd")
const FIRST_PERSON_LAYER := 1 << 18
const TONES := {
	"pullover":Color("#233048"), "arm":Color("#233048"),
	"thigh":Color("#444f65"), "calf":Color("#444f65"), "sock":Color("#505868")
}
# Length fraction, half-width and depth (mm), lightness, crease intensity.
# The knits have a folded hem, bunched material at the joints and gentle
# irregularity from wear. The socks get a contrasting double toe stripe.
const SHAPES := {
	"pullover":[
		[-.11,4,5,.59,0],[-.10,143,98,.85,.1],[-.097,153,109,.87,.1],
		[-.074,153,108,1.,.1],[-.041,155,111,.87,.1],[-.032,151,108,.70,.2],
		[-.015,159,115,.97,.4],[.056,172,119,1.05,.8],[.127,173,120,.99,.7],
		[.196,165,115,.87,.7],[.276,161,113,.94,.8],[.358,167,119,1.03,.96],
		[.429,163,113,.85,1.],[.470,159,111,.95,.9],[.537,168,113,1.03,.54],
		[.679,177,116,1.,.56],[.790,187,115,.96,.53],[.890,200,112,.98,.46],
		[.967,203,104,1.,.48],[1.025,179,93,.93,.35],[1.071,118,77,.79,.19],
		[1.074,105,78,1.,.1],[1.087,98,76,1.,.1],[1.097,94,75,.94,.13],
		[1.131,88,72,1.,.12],[1.135,86,71,1.,.09],[1.138,80,68,.65,.08],
		[1.046,74,56,.42,.04],[1.018,2,2,.36,0]],
	"arm":[
		[-.139,1,1,.75,0],[-.10,54,55,.86,.28],[-.024,66,66,.89,.45],
		[.041,68,67,1.,.57],[.12,66,65,.92,.6],[.21,65,66,.84,.83],
		[.28,66,67,.99,.98],[.34,68,71,1.04,.98],[.41,66,68,.93,.72],
		[.46,65,68,.89,.8],[.56,68,71,.98,.74],[.71,78,79,1.,.52],
		[.84,80,81,1.,.55],[.97,76,77,.96,.47],[1.09,61,65,.91,.35],
		[1.184,38,47,.80,.13],[1.226,2,2,.71,0]],
	"thigh":[
		# The panel rolls over the kneecap. Its return is ~69 mm from
		# the hinge; the shin panel slides underneath it in a deep bend.
		[-.16829,1,1,1.,0],[-.166,11.3,11.3,1.,0],[-.158,23.7,23.7,1.,0],
		[-.146,34.3,34.3,1.,0],[-.129,44.3,44.3,1.,0],[-.108,52.9,52.9,1.,0],
		[-.084,59.8,59.8,1.,0],[-.058,64.8,64.8,1.,0],[-.029,68.,68.,1.,0],
		[.0,69.,69.,1.,0],[.030,69.,69.,1.,.04],[.059,69.,69.4,.99,.14],
		[.102,69,72,.92,.6],[.167,66,69,.87,.69],
		[.236,68,69,1.,.98],[.298,68,69,.95,.94],[.343,67,67,.90,.9],
		[.41,72,72,1.02,.84],[.56,78,79,1.,.62],[.74,86,87,1.,.5],
		[.86,90,90,.98,.52],[1.,92,90,.89,.46],[1.1,83,79,.78,.28],
		[1.15,61,62,.74,.15],[1.16,2,3,.6,0]],
	"calf":[
		[-.044,3,3,.76,0],[-.038,42,45,.8,.08],[-.02,47,50,.92,.1],
		[.044,48,50,.98,.12],[.074,47,49,.86,.2],[.087,49,53,.81,.62],
		[.117,56,60,1.08,.93],[.163,56,59,1.,.98],[.21,52,55,.94,.96],
		[.29,53,56,.81,1.],[.34,56,59,1.06,1.],[.421,60,61,.96,.8],
		[.586,66,69,1.,.66],[.698,66,70,.97,.72],[.815,62,68,1.,.69],
		[.875,62,68,.87,.72],[.9,66,69,1.01,.71],[.935,66.4,67,.96,.44],
		[.954,67.9,68.1,.99,.12],[.973,68.2,68.2,1.,.03],[1.,68.4,68.4,1.,0],
		[1.026,67.3,67.3,1.,0],[1.051,64.2,64.2,1.,0],[1.074,59.2,59.2,1.,0],
		[1.095,52.3,52.3,1.,0],[1.113,43.9,43.9,1.,0],[1.128,33.9,33.9,1.,0],
		[1.139,22.8,22.8,1.,0],[1.1455,11.1,11.1,1.,0],[1.1474,1.,1.,1.,0]],
	"sock":[
		[-.05,2,2,.72,0],[-.022,27,26,.76,.08],[.023,36,37,.84,.12],
		[.08,39,42,.86,.20],[.18,41,46,.99,.2],[.26,43,43,1.,.22],
		[.38,44,37,.96,.16],[.49,47,32,.93,.17],[.57,50,31,.95,.10],
		[.655,51,30,.98,.1],[.662,51,30,.99,.09],[.683,51,29,1.,.09],
		[.69,51,29,1.,.09],[.710,51,29,1.,.1],[.717,51,29,.97,.12],
		[.749,51,29,.99,.1],[.756,51,29,1.,.09],[.83,50,26,1.,.1],
		[.895,46,24,.93,.09],[.973,34,19,.87,.08],[1.,17,12,.84,.06],[1.02,2,2,.74,0]]
}

var _meshes:Dictionary = {}

func piece(kind:String) -> MeshInstance3D:
	if not _meshes.has(kind):
		_meshes[kind] = _tailor(kind)
	var part := MeshInstance3D.new()
	part.name = kind.capitalize()
	part.mesh = _meshes[kind]
	part.layers = FIRST_PERSON_LAYER
	return part

## The authored Z axis runs from a to b. Right and up depend on the pose,
## rather than the camera, so looking down does not spin the avatar's body.
static func attach(part:MeshInstance3D,a:Vector3,b:Vector3,right:Vector3) -> void:
	var axis := b-a
	if axis.length_squared() < .00004:
		part.hide()
		return
	part.show()
	var z := axis.normalized()
	var y := z.cross(right).normalized()
	if y.length_squared() < .01:
		y = z.cross(Vector3.UP).normalized()
	var x := y.cross(z)
	part.global_transform = Transform3D(Basis(x,y,axis),a)

func _tailor(kind:String) -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var texcoords := PackedVector2Array()
	var indices := PackedInt32Array()
	var loops:Array = SHAPES[kind]
	var count := 36 if kind in ["thigh","calf"] else (72 if kind == "pullover" else 24)
	var radius_uv := 2.45 if kind == "pullover" else 1.53
	var rows := loops.size()
	var tint:Color = TONES[kind]
	for j in rows:
		var row:Array = loops[j]
		var along:float = row[0]
		var wrinkle:float = row[4]
		for k in count+1:
			var u := float(k)/count
			var a := TAU*u
			var rib := 1.45*sin(5.*a+along*6.2) + .93*cos(9.*a-3.1*along) + .66*cos(3.*a+along*22.)
			var ripple := (.019*sin(2.*a-along*6.)+.014*cos(3.*a+along*2.7))*wrinkle
			var radial := rib*wrinkle
			var x := cos(a)*(float(row[1])+radial)
			var y := sin(a)*(float(row[2])+radial*.88)
			# Smoother calf and heel behind the ankle; flattened sole.
			if kind == "sock":
				if y > 0.:
					y *= .77
				if y <= 0. and along < .4:
					y -= 14.*sin(clampf(along/.4,0.,1.)*PI)
				y += 10.*smoothstep(.15,.83,along)
			points.append(Vector3(x*.001,y*.001,along+ripple))
			var base_color := tint
			# Knit the contrasting collar, raglan panels and cuff bands into
			# the mesh so they follow the same deformation as the cotton.
			if kind=="pullover":
				var shoulder:=smoothstep(.79,.98,along+.09*absf(cos(a)))
				base_color=tint.lerp(Color("355b69"),shoulder)
				# Separate shoulder yoke, centre zip and two woven chevrons.
				var front:=sin(a)>0.
				if j in [17,18]: base_color=Color("43847e")
				if front and j>=7 and j<=18 and k==count/4:
					base_color=Color("111725")
				elif front and j in [15,16,17] and k-(1 if j==16 else 0) in [22,24]:
					base_color=Color("cbecdc")
				if j in [23,24]: base_color=Color("4a8687")
				elif j>18 or j<5: base_color=Color("192333")
			elif kind=="arm":
				base_color=tint.lerp(Color("355b69"),smoothstep(.7,.95,along))
				if j in [4,5]: base_color=Color("60c6b7")
				elif j==7: base_color=Color("abcac9")
			elif kind=="sock" and j in [10,11,14,15]:
				base_color=Color("abcac9")
			var brightness := float(row[3])+.015*radial
			var pants := kind=="thigh" or kind=="calf"
			# Worn thread on either side loses relief over the rolling crease.
			var seam := 1.
			if kind=="thigh":
				seam = smoothstep(.032,.15,along)
			elif kind=="calf":
				seam = 1.-smoothstep(.87,.968,along)
			if k == 0 or k == count or k == count/2:
				brightness *= 1.-.12*seam
			elif pants and absf(sin(a))<.2:
				brightness *= 1.+.036*seam
			colors.append(Color(base_color.r*brightness,base_color.g*brightness,base_color.b*brightness))
			texcoords.append(Vector2(u*radius_uv,along*1.6))
			if j < rows-1 and k < count:
				var p := j*(count+1)+k
				var q := p+count+1
				indices.append_array(PackedInt32Array([p,q,p+1,p+1,q,q+1]))
	# Compute frame normals from the final rippled surface, not a cylinder.
	for j in rows:
		for k in count+1:
			var center := j*(count+1)
			var next := points[center+(k+1)%count]
			var prev := points[center+(k+count-1)%count]
			var before := points[maxi(0,j-1)*(count+1)+k]
			var after := points[mini(rows-1,j+1)*(count+1)+k]
			var tangent := (next-prev).normalized()
			normals.append(tangent.cross(after-before).normalized())
			tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1.]))
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = texcoords
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .96
	mat.metallic_specular = .16
	var cotton := Art.get_mat("cotton")
	mat.albedo_texture = cotton.albedo_texture
	mat.normal_texture = cotton.normal_texture
	mat.normal_enabled = mat.normal_texture != null
	mat.normal_scale = .31
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mesh.surface_set_material(0,mat)
	return mesh
