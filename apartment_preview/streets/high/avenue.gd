extends Node3D
## Visual lane traffic driven by the existing StreetTraffic clock and visibility gate.
## The inner eastbound lane is reserved for the animated bus and hatchback.
const Craft:=preload("res://apartment_preview/kitchen/craft.gd")
const CYCLE:=36.
const GREEN:=350./24.
const LANES:=[-53.04,-61.03,-65.02]
const PAINT:=["f4ad24","f2f1e7","546f8b","9a4140","283142","b6c4ce"]
const COUNT:=5
var fleets:Array[MultiMesh]=[]

var lamps:Array[StandardMaterial3D]=[]

func _ready() -> void:
	for i in PAINT.size():
		var c:=Craft.new()
		c.swatch("body",PAINT[i],.29,.24)
		c.swatch("glass","1c3040",.17,.23)
		c.swatch("rubber","12151a")
		lamps.append(c.swatch("light","fff0cc",.25,.1,3.))
		c.swatch("tail","ff321b",.3,.1,1.45)
		var car:=Node3D.new()
		var wagon:=i%3==1
		var h:=1.52 if wagon else 1.33
		c.box(car,Vector3(0,.554,0),Vector3(4.41,.7,1.82),"body",.167)
		c.box(car,Vector3(-.26,1.,0),Vector3(3.14 if wagon else 2.67,.61,1.63),"glass",.215)
		c.box(car,Vector3(-.35,h-.175,0),Vector3(2.42 if wagon else 1.91,.355,1.49),"body",.157)
		if i==0:c.box(car,Vector3(.1,h+.069,0),Vector3(.23,.15,.65),"light",.05)
		for s:float in [-1.,1.]:
			c.box(car,Vector3(2.202,.65,.56*s),Vector3(.064,.17,.48),"light",.029)
			c.box(car,Vector3(-2.202,.68,.59*s),Vector3(.064,.185,.47),"tail",.029)
			for axle:float in [-1.4,1.4]:
				c.cyl(car,Vector3(axle,.339,.84*s),.339,.194,"rubber",12,Basis(Vector3.RIGHT,PI*.5))
		c.bake()
		var fleet:=MultiMesh.new()
		fleet.transform_format=MultiMesh.TRANSFORM_3D
		fleet.mesh=car.get_child(0).mesh
		car.free()
		fleet.instance_count=COUNT
		var renderer:=MultiMeshInstance3D.new()
		renderer.multimesh=fleet
		renderer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(renderer)
		fleets.append(fleet)
	update_positions(0.)

func set_evening(evening:bool) -> void:
	for lamp in lamps:lamp.emission_energy_multiplier=3. if evening else .38

# Integral of linear acceleration up to cruising speed. Time reversal gives
# the approach to a stop, with zero speed at the same end of the curve.
func _distance(seconds:float,speed:float) -> float:
	var t:=maxf(0.,seconds)
	return speed*(t*t/7. if t<3.5 else t-1.75)

func update_positions(seconds:float) -> void:
	for lane in LANES.size():
		var direction:=1. if lane==0 else -1.
		var speed:=11.8-lane*.92
		var yaw:=Basis(Vector3.UP,0. if lane==0 else PI)
		var stop:=-21.45 if lane==0 else 3.8
		for i in COUNT*2:
			var index:=lane*COUNT*2+i
			var paint:=index%PAINT.size()
			var x:float
			if i<COUNT:
				var arrival:=2.45+i*1.72+lane*.48
				var release:=GREEN+.36+i*.86+lane*.27
				var t:=fposmod(seconds-arrival+12.,CYCLE)-12.+arrival
				x=stop+direction*(_distance(t-release,speed)-_distance(arrival-t,speed)-i*7.1)
			else:
				# The second wave reaches the zebra while vehicles have green.
				var crossing:=26.8+1.53*(i-COUNT)+lane*.31
				var t:=fposmod(seconds-crossing+CYCLE*.5,CYCLE)-CYCLE*.5
				x=-8.82+direction*speed*t
			# The road descends under the decks before the local mesh ends.
			var drop:=smoothstep(94.,103.,absf(x))
			var at:=Vector3(x,-42.825-5.*drop,LANES[lane])
			if absf(x)>103.:at.y=-800.
			fleets[paint].set_instance_transform(index/PAINT.size(),Transform3D(yaw,at))
