extends "res://apartment_preview/room/bed.gd"
## Reuses the actual physical blanket pressure lattice and exact pillow
## top. The upholstered shell and bedside shelf are different models.
const ASH := Color("c5a67f")
const BASE := Color("8b826c")
const LINEN_EDGE := Color("718a82")
const GRAY := Color("515b53")

const BedMaterials:=preload("res://apartment_preview/tiers/middle/bed_palette.gd")

func populate() -> void:
	mats=BedMaterials.new()
	super.populate()

func _sew(label:String,pillow:bool) -> void:
	if not pillow and _batches.has("plaid"):
		var cloth:Batch=_batches.plaid
		for i in cloth.points.size():
			var p:=cloth.points[i]
			var edge:=absf(p.z-3.77+.025*sin(9.*p.x))
			if edge<.242:
				var rib:=.87+.13*cos(p.z*266.+sin(13.*p.x))
				cloth.colors[i]*=Color("607641")*rib if edge<.223 else Color("94a069")
				cloth.points[i].y+=.012+.006*sin(55.*p.z+sin(11.*p.x))
	super._sew(label,pillow)

func _frame() -> void:
	# Foam over a silent low joinery platform. Rounded legs, screw-free
	# outside, and a high padded headboard in low-key blue-green linen.
	for x in [-.546,.546]:
		for z in [3.355,5.265]:
			box(Vector3(x,.119,z),Vector3(.068,.206,.078),"middle_shaft",GRAY,.0056)
			box(Vector3(x,.015,z),Vector3(.074,.029,.080),"rubber",Color("4b5249"),.0045)
			shade(Vector3(x,.00141,z),.165,.162,.49,true)
	for x in [-.573,.573]:
		box(Vector3(x,.263,4.315),Vector3(.056,.172,2.019),"middle_wood",ASH,.0076,1.13)
		box(Vector3(x,.348,4.315),Vector3(.061,.036,2.022),"middle_wood",Color("ccae88"),.0051)
	box(Vector3(0,.279,4.321),Vector3(1.156,.064,1.956),"middle_wood",BASE,.006)
	box(Vector3(0,.273,3.319),Vector3(1.209,.181,.045),"middle_wood",ASH,.0076)
	box(Vector3(0,.275,5.291),Vector3(1.209,.169,.054),"middle_wood",ASH,.0076)
	# Place the upholstered face just behind the mattress, inside the wall.
	box(Vector3(0,.684,5.357),Vector3(1.238,.805,.059),"middle_wood",ASH,.014)
	box(Vector3(0,.715,5.304),Vector3(1.194,.671,.066),"middle_cloth",LINEN_EDGE,.026)
	# Straight channels in upholstery rather than the old carved slats.
	for i in 4:
		var x:=-.358+.238*float(i)
		tube([Vector3(x,.405,5.270),Vector3(x,.715,5.270),Vector3(x,1.022,5.270)],
			.00134,"middle_cloth",Color("889c95"),6)
	shade(Vector3(0,.00134,4.309),1.476,2.276,.407)
	collider("Bed",Vector3(0,.246,4.321),Vector3(1.209,.492,2.083))
	collider("Headboard",Vector3(0,.684,5.329),Vector3(1.21,.805,.116))
	marker("Pillow",Vector3(0,.61,4.99))

func _nightstand() -> void:
	# Narrow shelf above clear foot space. It does not duplicate the
	# independent wall sconce or push into the body approach.
	var p:=Vector3(1.734,.590,5.127)
	box(p,Vector3(.334,.042,.301),"middle_wood",ASH,.0051)
	box(p+Vector3(.0,-.091,.111),Vector3(.290,.167,.031),"middle_wood",BASE,.0056)
	var cup:=p+Vector3(.102,.023,-.026)
	lathe(cup,[Vector2(.001,.0),Vector2(.029,.0),Vector2(.041,.023),Vector2(.037,.068),
		Vector2(.031,.084),Vector2(.026,.079),Vector2(.025,.027),Vector2(0,.021)],"ceramic",
		Color("c1c6b6"),23)
	box(p+Vector3(-.052,.032,-.041),Vector3(.117,.017,.155),"paper",Color("c4baa5"),.0016)
	box(p+Vector3(-.052,.043,-.043),Vector3(.120,.005,.158),"middle_cloth",LINEN_EDGE,.0017)
	collider("NightShelf",p,Vector3(.331,.048,.297))
