extends Node3D
## Street furniture, seasonal planting and light on pavement. No extra light
## passes or shadow maps. Locations are relative to the imported kerbs.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const Spruce := preload("res://apartment_preview/streets/common/spruce.gd")
const FLAT := Basis(Vector3.RIGHT,-PI*.5)
const UP := Vector3.UP
var _craft := Craft.new()
var _light: Node3D
var _puddles: Array[ShaderMaterial] = []
var _ground: float
var _sites: Array[Vector3] = []
const Pedestrian := preload("res://apartment_preview/streets/common/pedestrian.gd")

func build(id: StringName, road_y: float) -> void:
	_ground = road_y
	_craft.swatch("iron","253341",.42,.52)
	_craft.swatch("brass","c0844c",.39,.49)
	_craft.swatch("opal","ffda8b",.31,.0,4.7)
	_light = _craft.part(self,"ReflectedLight")
	for key in ["wash","glint","aureole"]:
		var material := ShaderMaterial.new()
		material.shader = preload("res://apartment_preview/streets/common/lamplight.gdshader")
		material.set_shader_parameter("wet",key=="glint")
		material.set_shader_parameter("intensity",{"wash":.34,"glint":.62,"aureole":.52}[key])
		_craft.materials[key] = material
	match id:
		&"starter": _courtyard()
		&"middle": _gardens()
		&"high": _avenue()
	match id:
		&"starter": _meltwater(Vector2(0,-13.85),76.,6.62,2)
		&"middle": _meltwater(Vector2(0,-31.58),74.,6.38,2)
		&"high":
			_meltwater(Vector2(0,-59.08),170.,16.53,4)
			_meltwater(Vector2(-10.61,-33.5),34.45,10.56,3,true)
			_meltwater(Vector2(-10.61,-114.),93.,10.56,2,true)
	_forest_floor(id)
	var firs := Spruce.new()
	firs.name = "NorwaySpruce"
	firs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	firs.plant(_sites,road_y,id != &"starter")
	add_child(firs)
	# Attach small bulbs to actual branch tips. Only the trees beside a
	# public path are dressed, and every bulb shares the same draw call.
	var fairy := ShaderMaterial.new()
	fairy.shader = preload("res://apartment_preview/streets/common/lamplight.gdshader")
	fairy.set_shader_parameter("bulb",true)
	_craft.materials["fairy"] = fairy
	for i in range(1,_sites.size(),3):
		var tree := firs.multimesh.get_instance_transform(i)
		for tip in firs.tips:
			var p := tree*tip
			if p.z < tree.origin.z: continue
			var extent := clampf(-p.z*.014,.35,.84)
			_craft.card(_light,p+Vector3.BACK*.048,Vector2.ONE*extent,"fairy")
	_craft.bake()

func _meltwater(center: Vector2, length: float, width: float, lanes: int, cross := false) -> void:
	var coat := ShaderMaterial.new()
	coat.shader = preload("res://apartment_preview/streets/common/meltwater.gdshader")
	coat.set_shader_parameter("frontage",preload("res://apartment_preview/streets/textures/brick.png"))
	coat.set_shader_parameter("road_width",width)
	coat.set_shader_parameter("road_length",length)
	coat.set_shader_parameter("lane_width",width/lanes)
	coat.set_shader_parameter("cross_street",cross)
	coat.render_priority = -5
	var key := "thaw"+str(_puddles.size())
	_craft.materials[key] = coat
	_puddles.append(coat)
	var size := Vector2(width,length) if cross else Vector2(length,width)
	_craft.card(self,Vector3(center.x,_ground+.032,center.y),size,key,FLAT)

func set_evening(evening: bool, fade: float) -> void:
	for mat in _puddles:
		mat.set_shader_parameter("dusk",fade)
	_light.visible = evening
	_craft.materials.opal.emission_enabled = evening

func _forest_floor(id: StringName) -> void:
	var shadow := GradientTexture2D.new()
	shadow.width = 64
	shadow.height = 64
	shadow.fill = GradientTexture2D.FILL_RADIAL
	shadow.fill_from = Vector2(.5,.5)
	shadow.fill_to = Vector2(1.,.5)
	shadow.gradient = Gradient.new()
	shadow.gradient.colors = PackedColorArray([Color("09132acf"),Color("07102000")])
	var contact := _craft.texture("contact",shadow)
	contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_craft.swatch("drift","bfcedb",.95)
	for p in _sites:
		var r := p.y*.19
		var root := Vector3(p.x,_ground+.13,p.z)
		if id == &"middle" and absf(p.x)<18.6: root.y += .17
		_craft.egg(self,root,Vector3(r,.25,r*.78),"drift",11,5)
		_craft.egg(self,root+Vector3(r*.73,0.,.26),Vector3(r*.6,.19,r*.42),"drift",8,4)
		_craft.card(self,root+UP*.26,Vector2(3.2*r,2.4*r),"contact",FLAT)

func _pool(p: Vector3, size: Vector2) -> void:
	_craft.card(_light,p,size,"wash",FLAT)

func _lantern(x: float,z: float,height: float) -> Vector3:
	var root := Vector3(x,_ground,z)
	var top := root+UP*height
	_craft.rod(self,root,top,.079,"iron",8,.043)
	_craft.cyl(self,root+UP*.44,.153,.87,"iron",8,Basis.IDENTITY,.11)
	_craft.cyl(self,top,.18,.11,"brass",8)
	_craft.cyl(self,top+UP*.28,.154,.47,"opal",8,Basis.IDENTITY,.245)
	_craft.cyl(self,top+UP*.62,.34,.23,"iron",8,Basis.IDENTITY,.067)
	_craft.card(_light,top+UP*.28+Vector3.BACK*.25,Vector2.ONE*2.7,"aureole")
	_pool(root+UP*.17,Vector2(7.2,6.1))
	return top-UP*.23

func _festoons(a: Vector3,b: Vector3) -> void:
	var last := a
	var bulbs := ceili(a.distance_to(b)/.46)
	for i in range(1,bulbs+1):
		var t := float(i)/bulbs
		var point := a.lerp(b,t)-UP*(t*(1.-t)*3.2)
		_craft.rod(self,last,point,.016,"iron",4)
		var bulb := point-UP*(.073+.024*sin(i*1.1))
		_craft.cyl(self,bulb,.053,.106,"opal",5)
		_craft.card(_light,bulb+Vector3.BACK*.07,Vector2.ONE*.47,"aureole")
		last = point

func _courtyard() -> void:
	preload("res://apartment_preview/streets/common/rowan.gd").new().plant(self,_craft,_ground)
	_sites.assign([Vector3(-14.,9.2,-22.),Vector3(-6.3,10.6,-21.7),
		Vector3(-4.2,4.6,-22.3),Vector3(4.2,7.7,-21.9),Vector3(10.,11.,-22.),
		Vector3(13.4,6.5,-21.6),Vector3(17.,8.5,-22.5),Vector3(-18.,13.,-23.)])
	# Reuse the apartment's original walk cycle on the pavement between
	# the parked cars and the lamp columns, outside the player's physics.
	_footpath(-18.03,.067,"bd6341")
	var last := _lantern(-14.2,-18.96,4.37)
	for x: float in [-7.85,-.03,8.95,17.4]:
		var next := _lantern(x,-18.96,4.37)
		_festoons(last,next)
		last = next
	# Existing suspended road lights and the two apartment entrances.
	for x: float in [-15.6,-4.58,7.42,19.36]:
		_pool(Vector3(x,_ground+.051,-14.72),Vector2(11.,6.))
		_craft.card(_light,Vector3(x,_ground+.067,-13.6),Vector2(2.4,6.3),"glint",FLAT)
		_craft.card(_light,Vector3(x,3.32,-15.23),Vector2.ONE*1.76,"aureole")
	# A foreground light on the planted side, clear of the bench and footway.
	for x: float in [-3.78,3.47]:
		_lantern(x,-7.21,2.93)
	for x: float in [-9.42,1.58]:
		_pool(Vector3(x,_ground+.16,-27.),Vector2(5.,6.))
		_craft.card(_light,Vector3(x,-.30,-26.81),Vector2.ONE*2.1,"aureole")

func _footpath(z: float, height: float, paint: String) -> void:
	var path := _craft.part(self,"Pavement",Vector3(-3.7,_ground+6.011+height,z+19.58))
	var walker := Pedestrian.create(paint,"612c2a",z> -20.)
	path.add_child(walker)
	walker.set_process(true)

func _gardens() -> void:
	_footpath(-25.78,.114,"256471")
	for entry: Vector2 in [Vector2(-6.19,-43.66),Vector2(2.77,-37.49)]:
		var step := Vector3(entry.x,_ground,entry.y)
		_pool(step+Vector3(0,.19,1.12),Vector2(5.,4.7))
		_craft.card(_light,step+Vector3(0,2.44,1.31),Vector2.ONE*2.7,"aureole")
	# Three occupied balconies, distinct from the distant street lamps.
	for at: Vector3 in [Vector3(-17.98,7.86,-43.27),Vector3(-10.6,2.,-43.27),Vector3(2.07,5.,-37.1)]:
		var p := at
		p.y = lerpf(_ground,p.y,preload("res://apartment_preview/streets/common/skyline.gd").STOREY_RATIO)
		_festoons(p,p+Vector3.RIGHT*2.65)
	for side: int in [-1,1]:
		for i in 5:
			_sites.append(Vector3(side*(4.7+i*4.4) if side<0 else [4.8,7.6,13.7,16.3,20.][i],6.2+2.*sin(i*4.+side),-38.9 if side<0 else -35.95))
		for i in 3:
			_sites.append(Vector3(side*(9.6+i*5.4),12.+2.*sin(i),-23.))
		for i in 4:
			var x: float = [-6.68,-12.1,-18.4,-26.3][i] if side<0 else [3.84,9.12,18.4,26.3][i]
			_lantern(x,-35.13,4.2)
			_pool(Vector3(x,_ground+.053,-32.),Vector2(11.,6.))
			_craft.card(_light,Vector3(x,_ground+.071,-31.6),Vector2(2.3,6.),"glint",FLAT)

func _avenue() -> void:
	_sites.assign([Vector3(1.7,12.,-88.),Vector3(5.,8.,-85.2),Vector3(-.6,6.8,-84.4)])
	for x: float in [-66.,-22.14,4.5,70.]:
		var z := -73.45 if x==4.5 else -72.6
		_pool(Vector3(x,_ground+.193,z+.88),Vector2(12.,6.9))
		for sign: int in [-1,1]:
			_craft.card(_light,Vector3(x+sign*2.6,_ground+2.03,z+1.4),Vector2(5.1,3.8),"aureole",Basis.IDENTITY)
	for side: int in [-1,1]:
		var inner := -10.61+side*7.1
		var prev := Vector3.ZERO
		for i in 7:
			var x := inner+side*(.54+i*8.)
			var top := _lantern(x,-40.93,4.73)
			if i>0: _festoons(prev,top)
			prev = top
			_pool(Vector3(x,_ground+.121,-37.4),Vector2(8.61,4.4))
		for i in 4:
			_sites.append(Vector3(inner+side*(3.47+i*12.),9.3+1.9*sin(i+side),-32.49))
		for i in 6:
			var x := side*(21.+i*8.6)
			if (side<0 and (x> -25. or x< -52.)) or (side>0 and (x<24. or x>64.)):
				_sites.append(Vector3(x,7.+3.*sin(i*2.+side),-79.))
			_sites.append(Vector3(side*(21.+i*10.),8.+2.*cos(i),-43.4))
		for i in 8:
			var z := -78.-i*12.+side*2.4
			var x := -10.61+side*6.42
			_lantern(x,z,6.2)
			_pool(Vector3(x-side*3.,_ground+.065,z),Vector2(10.2,19.))
			if i%2==0:
				_sites.append(Vector3(x+side*3.86,8.,z-5.))
		for i in range(-4,5):
			var x := i*18.+(2. if side<0 else 5.)
			if i==-1: x=-19.5
			_craft.card(_light,Vector3(x,_ground+7.49,-59.08+side*6.99),Vector2.ONE*3.8,"aureole")
			_craft.card(_light,Vector3(x,_ground+.071,-59.08+side*4.9),Vector2(3.1,8.7),"glint",FLAT)
