extends RefCounted
## Physical contracts for the three private mock apartments. A tier's floor
## is its local y=0; the exterior, not the player or motion data, shifts up
## nine/fifteen storeys. Nothing here changes production career progression.
const STARTER:=&"starter"
const MIDDLE:=&"middle"
const HIGH:=&"high"
const ORDER:=[STARTER,MIDDLE,HIGH]
const R:=Vector3.RIGHT
const U:=Vector3.UP
const SOUTH:=Vector3.BACK
const CLEARANCE:=.218
const TIER_ROOMS:=["Shell","Room","Kitchen","Lighting","Player","Work","TierDoor"]

static func valid(id:StringName) -> bool:
	return id in ORDER

static func _mid() -> Dictionary:
	return {
		"id":MIDDLE,"label":"Средняя · 9-й этаж","floor":9,
		"footprint":Vector2(5.72,4.30),"shape":"rectangle","ceiling":2.64,
		"outside_ground":-24.0,"area_cap":25.,
		"room":Rect2(.0,.0,3.03,4.30),"kitchen":Rect2(3.03,.0,2.69,2.45),
		"hall":Rect2(3.03,2.45,1.11,1.85),"bath":Rect2(4.14,2.52,1.58,1.78),
		"front":Vector3(3.60,1.12,4.274),"front_approach":Vector3(3.60,0,3.585),
		"links":{
			"room_hall":{"axis":"x","at":3.03,"from":3.04,"to":3.98},
			"hall_kitchen":{"axis":"z","at":2.45,"from":3.08,"to":4.05},
			"hall_bath":{"axis":"x","at":4.14,"from":2.96,"to":3.80}
		},
		"windows":{
			"room":{"from":1.62,"to":2.89,"sill":.82,"lintel":2.23,"z":0.},
			"kitchen":{"from":3.42,"to":5.02,"sill":.82,"lintel":2.23,"z":0.}
		},
		"frames":{
			"desk":Transform3D(Basis(U,-PI*.5),Vector3(2.18,0,.133)),
			"bed":Transform3D(Basis.IDENTITY,Vector3(.10,0,-1.10)),
			"fridge":Transform3D(Basis.IDENTITY,Vector3(-1.08,0,0))
		},
		"surfaces":["parquet","linoleum","linoleum","tiles"]
	}

static func _high() -> Dictionary:
	return {
		"id":HIGH,"label":"Высокая · 15-й этаж","floor":15,
		"footprint":Vector2(6.00,4.10),"shape":"rectangle","ceiling":2.64,
		"outside_ground":-42.0,"area_cap":25.,
		"room":Rect2(.0,.0,3.19,4.10),"kitchen":Rect2(3.19,.0,2.81,2.45),
		"hall":Rect2(3.19,2.45,1.17,1.65),"bath":Rect2(4.36,2.50,1.64,1.60),
		"front":Vector3(3.76,1.12,4.074),"front_approach":Vector3(3.76,0,3.365),
		"links":{
			"room_hall":{"axis":"x","at":3.19,"from":2.52,"to":4.08},
			"hall_kitchen":{"axis":"z","at":2.45,"from":3.24,"to":4.29},
			"hall_bath":{"axis":"x","at":4.36,"from":2.82,"to":3.68}
		},
		"windows":{
			"room":{"from":1.10,"to":2.80,"sill":.82,"lintel":2.23,"z":0.},
			"kitchen":{"from":3.70,"to":5.30,"sill":.82,"lintel":2.23,"z":0.}
		},
		"frames":{
			"desk":Transform3D(Basis.IDENTITY,Vector3(.04,0,-.10)),
			"bed":Transform3D(Basis.IDENTITY,Vector3(.14,0,-1.27)),
			"fridge":Transform3D(Basis.IDENTITY,Vector3(-.80,0,0))
		},
		"surfaces":["parquet","parquet","parquet","tiles"]
	}

static func _starter() -> Dictionary:
	return {
		"id":STARTER,"label":"Первая · хрущёвка","floor":3,
		"footprint":Vector2(6.80,5.50),"shape":"starter_unchanged","ceiling":2.50,
		"outside_ground":-6.05,"area_cap":INF,
		"room":Rect2(.0,.0,3.90,5.50),"kitchen":Rect2(4.0,.0,2.80,2.45),
		"hall":Rect2(4.0,2.52,1.18,2.98),"bath":Rect2(5.28,3.24,1.52,2.26),
		"front":Vector3(4.59,1.12,5.392),"front_approach":Vector3(4.59,0,4.741),
		"links":{
			"room_hall":{"axis":"x","at":3.90,"from":3.35,"to":4.30},
			"hall_kitchen":{"axis":"z","at":2.45,"from":4.16,"to":5.15},
			"hall_bath":{"axis":"x","at":5.18,"from":3.48,"to":4.30}
		},
		"windows":{
			"room":{"from":1.10,"to":2.80,"sill":.82,"lintel":2.23,"z":0.},
			"kitchen":{"from":4.50,"to":6.10,"sill":.82,"lintel":2.23,"z":0.}
		},
		"frames":{"desk":Transform3D.IDENTITY,"bed":Transform3D.IDENTITY,"fridge":Transform3D.IDENTITY},
		"surfaces":["parquet","linoleum","linoleum","tiles"]
	}

static func get_spec(id:StringName) -> Dictionary:
	match id:
		MIDDLE:return _mid()
		HIGH:return _high()
		_:return _starter()

static func frame(id:StringName,fixture:String) -> Transform3D:
	return get_spec(id).frames.get(fixture,Transform3D.IDENTITY)

static func area_upper_bound(id:StringName) -> float:
	var footprint:Vector2=get_spec(id).footprint
	return footprint.x*footprint.y

static func floors_are_private() -> bool:
	return area_upper_bound(MIDDLE)<=25. and area_upper_bound(HIGH)<=25.
