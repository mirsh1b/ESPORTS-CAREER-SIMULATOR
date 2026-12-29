extends "res://apartment_preview/kitchen/table.gd"
## A small transverse two-person breakfast perch. Only furniture and
## dishes: the calibrated fridge/held objects and drink buttons stay shared.
const MID_FINISH:=preload("res://apartment_preview/tiers/middle/middle_palette.gd")
var surfaces:=MID_FINISH.new()

func build(parent:Node3D,craft:Craft) -> void:
	c=craft
	_shared_materials()
	n=c.part(parent,"MiddleBreakfast",Vector3(4.160,0,.958),PI*.5)
	var ash:=surfaces.get_surface("oak").duplicate() as StandardMaterial3D
	ash.vertex_color_use_as_albedo=false
	ash.albedo_color=Color("bbaa93")
	c.materials["middle_breakfast_ash"]=ash
	c.swatch("middle_perch","6c8079",.72,.12)
	c.swatch("middle_perch_leg","586662",.62,.45)
	c.swatch("middle_perch_ceramic","ccd2c2",.41,.03)
	c.swatch("middle_table_inner","989e8c",.75,.045)
	c.swatch("middle_place_mat","909e8d",.86,.02)
	colliderless_rail()
	for s in [-1,1]:
		var f:=float(s)
		c.box(n,Vector3(.350*f,.351,.354),Vector3(.033,.681,.035),"middle_perch_leg",.0039)
		c.box(n,Vector3(.350*f,.019,.354),Vector3(.041,.031,.046),"rubber",.0045)
	c.box(n,Vector3(0,.722,.203),Vector3(.848,.048,.464),"middle_breakfast_ash",.02)
	c.box(n,Vector3(0,.726,.419),Vector3(.810,.019,.012),"middle_breakfast_ash",.0032)
	c.collider(n,Vector3(0,.373,.205),Vector3(.807,.746,.441),"MiddlePerch")
	var hook:=Vector3(.185,.021,.476)
	var seat:=c.part(n,"Stool",hook,-.12)
	c.box(seat,Vector3(0,.434,0),Vector3(.327,.041,.33),"middle_perch",.0123)
	for x in [-.123,.123]:
		for z in [-.123,.123]:
			c.rod(seat,Vector3(x,.424,z),Vector3(x*1.10,.009,z*1.10),.0118,"middle_perch_leg",10)
	c.collider(seat,Vector3(0,.229,0),Vector3(.326,.459,.325),"MiddleStool")
	# Craft meshes are baked later. Build the matching perch inside the table footprint.
	var second:=c.part(n,"WindowStool",Vector3(-.185,.021,.473),.03)
	c.box(second,Vector3(0,.434,0),Vector3(.327,.041,.33),"middle_perch",.014)
	for x in [-.123,.123]:
		for z in [-.123,.123]:
			c.rod(second,Vector3(x,.424,z),Vector3(x*1.1,.009,z*1.1),.018,"middle_breakfast_ash",10)
	var setpos:=Vector3(-.171,.748,.208)
	c.box(n,setpos-Vector3.UP*.00063,Vector3(.242,.0028,.172),"middle_place_mat",.0105)
	c.cyl(n,setpos+Vector3(0,.011,0),.078,.011,"middle_perch_ceramic",26)
	c.turned(n,setpos,[Vector2(.052,.009),Vector2(.088,.064),Vector2(.084,.066),Vector2(.057,.014)],"middle_perch_ceramic",36)
	c.swatch("oat","ce9a64",.78)
	c.swatch("berry","392d57",.52)
	c.cyl(n,setpos+Vector3.UP*.052,.079,.011,"oat",32)
	for i in 21:
		var r:=.059*sqrt(i/21.)
		c.egg(n,setpos+Vector3(sin(i*2.4)*r,.061+.003*cos(i),cos(i*2.4)*r),Vector3.ONE*.011,"berry" if i%3 else "cherry",9,6)
	c.cyl(n,Vector3(.099,.792,.161),.033,.085,"middle_perch_ceramic",25)
	c.cyl(n,Vector3(.099,.833,.161),.027,.0015,"middle_table_inner",24)
	c.rod(n,Vector3(.133,.802,.158),Vector3(.153,.796,.158),.0042,"middle_perch_ceramic",7)
	c.rod(n,Vector3(.153,.796,.158),Vector3(.147,.773,.158),.0042,"middle_perch_ceramic",7)

func _shared_materials() -> void:
	# The old breakfast used to register palette keys for the later recycle
	# props and the final kitchen PBR pass. Keep those contracts when skipping
	# that geometry; no writes to the shared starter resources.
	var swatches:={"toast":["be853e",.81],"pulp":["e5c886",.84],"cream_cheese":["ddba59",.62],
		"sagechair":["63775c",.58],"oak_dark":["62584c",.68],"thread":["c8c0ac",.86],
		"checker":["909e8d",.77]}
	for key:String in swatches:
		if not c.materials.has(key):
			var sample:Array=swatches[key]
			c.swatch(key,sample[0],sample[1])

func colliderless_rail() -> void:
	c.box(n,Vector3(0,.652,.029),Vector3(.781,.089,.025),"middle_breakfast_ash",.0045)
	c.box(n,Vector3(0,.171,.383),Vector3(.681,.022,.021),"middle_perch_leg",.003)
