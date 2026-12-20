## Local view into a real scored aperture. The opaque walls hide the rest
## of the can, so a gently inclined meniscus is sufficient in this narrow
## well. The clear bottle still uses the separate full volume solver.
extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Liquid=preload("res://apartment_preview/kitchen/liquid.gd")
const RADIUS:=.0172
const WELL_CENTER:=Vector3(0,0,.0080)

static func build(c:Craft,n:Node3D,ultra:bool) -> Dictionary:
	if not c.materials.has("syrup"):
		c.swatch("syrup","754416",.235)
		c.swatch("gas_cell","d3a665",.21,.04)
	var disc:=c.part(n,"Meniscus")
	var collar:=c.part(disc,"Burst")
	disc.visible=false
	c.cyl(disc,Vector3.DOWN*.00062,RADIUS,.00124,"syrup",28)
	# Foam follows the inner edge. The individual cells remain in the
	# recessed cavity; no particles, physics bodies, timers, or emitter.
	var random:=RandomNumberGenerator.new()
	random.seed=1742 if ultra else 4631
	for i in 17:
		var az:=.32+TAU*i/17.+random.randf_range(-.083,.083)
		var d:=.785+.208*sin(az*3.1)
		var p:=Vector3(.0076*d*sin(az),0,.003+.0058*d*cos(az))
		var r:=random.randf_range(.00024,.00066)
		c.egg(collar,p,Vector3(r,r*.75,r),"gas_cell",7,4)
	return {"disc":disc,"collar":collar}

static func sample(brew:Dictionary,flange:Basis,world:Basis,t:float):
	var top:Node3D=brew.disc
	top.visible=t>2.155 and t<4.272
	if not top.visible:
		return
	var arm:=smoothstep(2.85,3.33,t)
	var crack:=smoothstep(2.18,2.328,t)*(1.-smoothstep(2.328,2.825,t))
	var last:=smoothstep(4.034,4.27,t)
	var rise:=.1501+.00315*crack+.00514*arm+.00045*Liquid.swallow(t)-.0124*last
	# The near-lip meniscus pins to the walls when tipped. Bound the
	# inclination so its outer edge can never protrude through the lid.
	var up:Vector3=(world*flange).inverse()*Vector3.UP
	var tilt:=Vector3(up.x,0,up.z).limit_length(lerpf(.221,.081,arm))
	tilt.y=sqrt(1.-tilt.length_squared())
	top.transform=Transform3D(flange*Basis(Quaternion(Vector3.UP,tilt)),
		flange*(WELL_CENTER+Vector3.UP*rise))
	var collar:Node3D=brew.collar
	collar.visible=crack>.11
	if collar.visible:
		collar.position.y=lerpf(-.00057,.00016,crack)
		collar.rotation.y=-.065+.124*crack
