extends RefCounted
## Low whitewashed ceilings. The joints follow the long-span precast panels,
## not a repeated grid texture. Slightly uneven lime fills the old grooves.
const Batch := preload("res://apartment_preview/shell/batch.gd")
const R := Vector3.RIGHT
const U := Vector3.UP
const D := Vector3.BACK
var g: Batch

func build(batch: Batch) -> void:
	g = batch
	g.begin("Plasterwork")
	_joint(1.307,.028,5.472,12.)
	_joint(2.608,.028,5.472,1.3)
	_joint(5.154,.028,2.426,3.8)
	_joint(6.357,3.266,5.472,7.1)
	_junction_box(Vector3(3.90,2.262,3.155),-R)
	_junction_box(Vector3(5.37,2.265,2.45),-D)
	_pin_stars()
	g.flush()

func _joint(x: float, z0: float, z1: float, phase: float) -> void:
	var surface := g.surface("occlusion")
	var count := ceili((z1-z0)/.096)
	var previous: PackedVector3Array
	var old_tint: Array[Color]
	for i in count+1:
		var t := float(i)/count
		var z := lerpf(z0,z1,t)
		var drift := .0011*sin(z*17.+phase) + .0021*cos(4.2*z-phase)
		var half := .0027+.0008*sin(9.*z+phase*.6)
		var aged := clampf(.053+.040*sin(z*4.+phase)+.023*sin(z*7.9+phase*.81),.014,.091)
		var center := Vector3(x+drift,2.4985,z)
		var next := PackedVector3Array([center-R*.039,center-R*half,
			center,center+R*(half*.92),center+R*.014,center+R*.052])
		var color: Array[Color] = [
			Color(.28,.21,.17,0.), Color(.34,.27,.25,aged*.42),
			Color(.12,.08,.04,aged*1.72),Color(.25,.22,.21,aged*.55),
			Color(.89,.81,.72,aged*.21),Color(.89,.81,.72,0.)]
		if i:
			for j in next.size()-1:
				var pos := surface.colors.size()
				surface.quad(previous[j],previous[j+1],next[j+1],next[j],-U)
				surface.colors[pos] = old_tint[j]
				surface.colors[pos+1] = old_tint[j+1]
				surface.colors[pos+2] = color[j+1]
				surface.colors[pos+3] = color[j]
		previous = next
		old_tint = color

func _junction_box(c: Vector3, n: Vector3) -> void:
	var tangent := n.cross(U)
	g.tube(c,c+n*.004,.047,"jamb_dark",24)
	g.tube(c+n*.003,c+n*.009,.0465,"door_paint",24,.044)
	g.tube(c+n*.009,c+n*.010,.039,"paint",24)
	for side: float in [-1.,1.]:
		var p := c+n*.010+tangent*.032*side+U*.004*side
		g.tube(p,p+n*.0014,.0028,"steel_old",8)
		g.bar(p-U*.002+n*.0016,p+U*.002+n*.0016,.00055,.00055,"iron")
	g.spot(c+n*.001-U*.007,tangent*.077,U*.066,.20)

func _pin_stars() -> void:
	# A handful of small faded stickers above the pillow. The low emission
	# remains legible after the room's real lights and curtains are closed.
	var sticker := StandardMaterial3D.new()
	sticker.resource_name = "finish/phosphor"
	sticker.albedo_color = Color.html("cfdaac")
	sticker.roughness = .77
	sticker.metallic_specular = .20
	sticker.emission_enabled = true
	sticker.emission = Color.html("9cc68d")
	sticker.emission_energy_multiplier = .078
	g.materials["phosphor"] = sticker
	var surface := g.surface("phosphor")
	var stars := [Vector4(.303,4.087,.018,.07),Vector4(.489,4.167,.013,.32),
		Vector4(.686,4.174,.014,-.23),Vector4(.863,4.075,.018,.56),
		Vector4(.999,4.222,.015,-.16),Vector4(1.234,4.121,.018,.37),
		Vector4(1.127,3.897,.021,-.08)]
	for star: Vector4 in stars:
		var c := Vector3(star.x,2.4979,star.y)
		var pts := PackedVector3Array()
		for j in 10:
			var a := PI*.2*j+star.w
			var r := star.z*(.51 if j%2 else 1.16)
			var corner := c+(R*cos(a)+D*sin(a))*r
			if j == 4 and star.z > .017:
				corner -= U*.002
			pts.append(corner)
		for j in 5:
			var a := pts[2*j]
			var b := pts[(2*j+1)%10]
			var d := pts[(2*j+9)%10]
			surface.quad(c,d,a,b,-U)
		g.spot(c+U*.001,R*star.z*1.3,D*star.z*1.3,.145,10)
