extends "../art/graphics.gd"

func _init() -> void:
	profile=&"high"

func _feed(x:float,zone:String) -> void:
	super._feed(x,zone)
	if zone=="room":
		var decor:=get_node_or_null("../Room/PanoramaFinishes")
		if decor:
			var bulbs:StandardMaterial3D=decor.get_meta("bulbs")
			bulbs.emission_energy_multiplier=.86*x

func _electric() -> void:
	super._electric()
	var room:Dictionary=circuits.room
	var group:Node3D=$CircuitRoom
	var shade:StandardMaterial3D=room.shade
	shade.emission=Color("ffb44d")
	_box(group,"CurtainPocket",Vector3(1.75,2.563,.182),Vector3(3.50,.154,.364),_surface(Color("d4c2aa"),.72))
	_box(group,"CurtainLED",Vector3(1.75,2.478,.344),Vector3(3.49,.017,.024),shade)
	_box(group,"Cove",Vector3(3.382,2.559,1.425),Vector3(.232,.162,2.12),_surface(Color("d4c2aa"),.72))
	_box(group,"CoveLED",Vector3(3.262,2.485,1.421),Vector3(.014,.019,2.12),shade)
	_box(group,"BedFootLED",Vector3(1.44,.098,1.71),Vector3(.015,.014,1.16),shade)
	for z in [1.14,2.28]:
		_box(group,"BedEdgeLED",Vector3(2.445,.098,z),Vector3(2.02,.014,.017),shade)
	for p:Vector3 in [Vector3(.52,2.38,.396),Vector3(2.68,2.38,.396),Vector3(3.134,2.23,1.71)]:
		var wash:=_omni(group,"WarmReturn",p,Color("ffb861"),.56,1.45,.56)
		wash.light_cull_mask=1
		room.power.append({"light":wash,"energy":wash.light_energy,"colour":wash.light_color})
	for p:Vector3 in [Vector3(1.425,.078,1.71),Vector3(2.07,.078,2.297),Vector3(2.922,.078,2.297),Vector3(2.35,.078,1.124)]:
		var glow:=_omni(group,"RecessedBase",p,Color("ffb338"),.48,.81,.39)
		glow.light_cull_mask=1
		room.power.append({"light":glow,"energy":glow.light_energy,"colour":glow.light_color})
