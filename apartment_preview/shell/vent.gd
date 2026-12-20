extends Node3D
## A small, top-hung outward vent on a geared lever. The lever stays indoors
## on the lower transom, so the same fitting is reachable in both positions.
## Only the rotating light and the two links move; trim is static, and the
## lower casement, sill and wall remain solid even with the vent fully open.
const WinterGlass:=preload("res://apartment_preview/shell/glazing.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const DURATION:=1.38
const GRIP_RADIUS:=.058
const MAX_ANGLE:=1.016
const FLOOR_GUARD:=.42
const TOP:=2.17
const BASE:=1.858
const AXIS_Z:=-.207
const GRIP_Y:=1.826
# Keep the pivot plate on the transom, with enough stand-off for
# fingertips to roll under the knob when the arm crosses the rebate.
const PLATE_Z:=.004
const GRIP_Z:=PLATE_Z+.008
const Batch:=preload("res://apartment_preview/shell/batch.gd")
var zone: String
var open:=false
var moving:=false
var fraction:=.0
var _width:=.0
var _lever_pivot:=Vector3.ZERO
var _left:=.0
var _right:=.0
var _handle:Node3D
var _leaf:Node3D
var _fixture:AnimatableBody3D
var _clock:=.0
var _light:Node
var _owner:Node
var _approach:=Vector3.ZERO
var _links:Array[Node3D]=[]
var _pivot:=Vector3.ZERO

func configure(key:String,lo:float,hi:float,finishes:Dictionary,adapt_anchor:=false,approach_override:=Vector3.INF) -> void:
	zone=key
	name="RoomVent" if key=="room" else "KitchenVent"
	_left=lo+.019
	_right=hi-.013
	_width=_right-_left
	_pivot=Vector3((_right+_left)*.5,TOP,AXIS_Z)
	_lever_pivot=Vector3(2.427 if key=="room" else 5.634,GRIP_Y,GRIP_Z)
	_approach=Vector3(2.26 if key=="room" else 5.466,.0,.512)
	if adapt_anchor:
		_lever_pivot.x=lerpf(_left,_right,.46 if key=="room" else .42)
		_approach.x=_lever_pivot.x-.139
		_approach.z=.63 if key=="room" else .67
	if approach_override!=Vector3.INF:_approach=approach_override
	_build(finishes)

func _ready() -> void:
	add_to_group("apt_station")
	set_physics_process(false)
	_pose(.0)
	_owner=get_parent().get_parent()

func _is_covered(player:Node) -> bool:
	# Use the actual actor whenever possible. Station data may be in the
	# process of being rebuilt on the very frame a curtain completes.
	if is_instance_valid(_owner):
		if zone=="room":
			var room:=_owner.get_node_or_null("Room")
			if room and room.has_method("is_curtain_moving") and room.has_method("get_curtain_fraction"):
				return bool(room.call("is_curtain_moving")) or float(room.call("get_curtain_fraction"))>.001
		else:
			var shade:=_owner.get_node_or_null("Kitchen/CurtainKitchen")
			if shade:
				return bool(shade.get("moving")) or bool(shade.get("closed")) or float(shade.get("amount"))>.001
	if is_instance_valid(player) and player.has_method("station"):
		var curtain:Dictionary=player.call("station","curtain_"+zone)
		return curtain.get("moving",false) or curtain.get("closed",false)
	return false

func window_block_reason(player:Node) -> String:
	if moving: return "Дождись остановки форточки"
	if _is_covered(player):
		return "Сначала раздвинь шторы" if zone=="room" else "Сначала подними штору"
	return ""

func get_apt_station() -> Dictionary:
	var player:=get_tree().get_first_node_in_group("apt_player")
	var reason:=window_block_reason(player)
	return {
		"id":"window_"+zone,"kind":"window","open":open,"moving":moving,
		"fraction":fraction,"target":to_global(_lever_pivot+_handle.basis.x*GRIP_RADIUS),
		"approach":to_global(_approach),"radius":1.53,"duration":DURATION,
		"blocked":not reason.is_empty(),"reason":reason,
		"label":"Закрыть форточку" if open else "Открыть форточку"
	}

func _lever_time(seconds:float,opening:bool) -> float:
	return smoothstep(.0,.34,seconds) if opening else 1.-smoothstep(1.04,DURATION,seconds)

func window_grip(seconds:float,opening:bool) -> Vector3:
	var angle:float=-PI*.5*_lever_time(seconds,opening)
	return to_global(_lever_pivot+(X*cos(angle)+Y*sin(angle))*GRIP_RADIUS)

func apt_interact(player:Node3D) -> bool:
	if not is_instance_valid(player): return false
	var reason:=window_block_reason(player)
	if reason.is_empty() and to_local(player.global_position).z<FLOOR_GUARD:
		reason="Сделай шаг от окна"
	if not reason.is_empty():
		if player.has_method("notice"): player.call("notice",reason)
		return false
	moving=true
	open=not open
	_clock=.0
	if player.has_method("sound_effect"):
		player.call("sound_effect","window_open" if open else "window_close",to_global(_lever_pivot))
	_light=_owner.get_node_or_null("Lighting")
	set_physics_process(true)
	return true

func _physics_process(delta:float) -> void:
	_clock=minf(_clock+delta,DURATION)
	var pose:=smoothstep(.26,1.34,_clock) if open else 1.-smoothstep(.04,1.12,_clock)
	_handle.rotation.z=-PI*.5*_lever_time(_clock,open)
	if not is_equal_approx(pose,fraction) or _clock>=DURATION:
		fraction=pose
		_pose(fraction)
		if is_instance_valid(_light) and _light.has_method("set_window"):
			_light.call("set_window",zone,fraction)
	if _clock>=DURATION:
		moving=false
		set_physics_process(false)

const ELBOW:=.175
const REBATE:=.003

func _pose(amount:float) -> void:
	_leaf.rotation.x=amount*MAX_ANGLE
	for i in 2:
		var rail:=X*(.5*_width-.021)*(-1. if i==0 else 1.)
		var p:=_pivot+rail+Vector3(.0,BASE-TOP+.004,.087)
		var q:=_leaf.transform*(rail+Vector3(.0,-.209,.033))
		var cross:=X.cross(q-p).normalized()
		var elbow:=(p+q)*.5+cross*sqrt(maxf(.0,ELBOW*ELBOW-.25*p.distance_squared_to(q)))
		var lower:=_links[i*2]
		var upper:=_links[i*2+1]
		lower.transform=Transform3D(Basis(X,atan2(elbow.z-p.z,elbow.y-p.y)),p)
		upper.transform=Transform3D(Basis(X,atan2(q.z-elbow.z,q.y-elbow.y)),elbow)

func _build(finishes:Dictionary) -> void:
	_handle=Node3D.new()
	_handle.name="Lever"
	_handle.position=_lever_pivot
	add_child(_handle)
	_fixture=AnimatableBody3D.new()
	_fixture.name="HingedSash"
	_fixture.sync_to_physics=false
	_fixture.position=_pivot
	add_child(_fixture)
	_leaf=_fixture
	var body:=CollisionShape3D.new()
	body.name="MovingGlass"
	var shape:=BoxShape3D.new()
	shape.size=Vector3(_width-2.*REBATE,TOP-BASE-2.*REBATE,.03)
	body.shape=shape
	body.position=Vector3(0.,-.5*(TOP-BASE),.019)
	_fixture.add_child(body)
	var pane:=Batch.new(_leaf,finishes.duplicate())
	pane.begin("Sash")
	_sash(pane)
	pane.flush()
	var fixed:=Batch.new(self,finishes.duplicate())
	fixed.begin("Transom")
	_reveal(fixed)
	fixed.flush()
	var handle:=Batch.new(_handle,finishes.duplicate())
	handle.begin("Bakelite")
	_crank(handle)
	handle.flush()
	for i in 4:
		var joint:=Node3D.new()
		joint.name="Scissor%d"%i
		add_child(joint)
		_links.append(joint)
		var bar:=Batch.new(joint,finishes.duplicate())
		bar.begin("Stay")
		var loc:=Vector3(.0029 if i%2==0 else -.0029,0.,0.)
		bar.rounded_box(loc+Y*ELBOW*.5,Vector3(.0046,ELBOW+.012,.013),.002,"brass_worn",Basis.IDENTITY,2)
		if i%2==0:
			bar.tube(loc-X*.012+Y*ELBOW,loc+X*.008+Y*ELBOW,.0088,"brass",10)
			bar.tube(loc-X*.012,loc+X*.009,.0088,"brass",10)
		else:
			bar.tube(loc-X*.009+Y*ELBOW,loc+X*.011+Y*ELBOW,.0078,"brass",10)
		bar.flush()

func _sash(g:Batch) -> void:
	var half:=(_width-2.*REBATE)*.5
	var high:=TOP-BASE-2.*REBATE
	var mid:=Vector3(0.,-.5*(TOP-BASE),.019)
	for signum:float in [-1.,1.]:
		var stile:=mid+X*signum*(half-.018)
		var rail:=mid+Y*signum*(high*.5-.017)
		g.rounded_box(stile,Vector3(.036,high,.03),.0014,"door_paint",Basis.IDENTITY,2)
		g.box(rail,Vector3(half*2.-.072,.034,.030),"door_paint")
		g.box(stile-X*signum*.020,Vector3(.007,high-.068,.025),"jamb_dark")
		g.box(rail-Y*signum*.019,Vector3(half*2.-.084,.008,.025),"jamb_dark")
		g.tube(stile+Z*.015-X*.014*signum-Y*(high*.5-.032),
			stile+Z*.015-X*.014*signum+Y*(high*.5-.032),.0027,"ivory",8)
		g.tube(rail+Z*.015-Y*.014*signum-X*(half-.036),
			rail+Z*.015-Y*.014*signum+X*(half-.036),.0027,"ivory",8)
		g.rounded_box(X*signum*(half-.018)-Y*.209+Z*.036,
			Vector3(.019,.032,.009),.003,"steel_old")
	var x:=X*(half-.038)
	var y:=Y*(high*.5-.035)
	WinterGlass.add(g,mid-x-y,mid+x+y,roundi(_pivot.x*1000.))

func _reveal(g:Batch) -> void:
	var x:=_pivot.x
	var cy:=(BASE+TOP)*.5
	var h:=TOP-BASE
	for s:float in [-1.,1.]:
		var ox:=x+(_width*.5+.006)*s
		g.box(Vector3(ox,cy,-.116),Vector3(.012,h,.168),"ivory")
		g.box(Vector3(ox,cy,-.031),Vector3(.013,h,.014),"door_paint")
		g.box(Vector3(x,cy+(h*.5+.006)*s,-.120),Vector3(_width+.023,.012,.16),"jamb_dark")
		g.box(Vector3(x,cy+(h*.5+.008)*s,-.032),Vector3(_width+.023,.016,.026),"door_paint")
		# Rubber weather strip just inside the outward opening.
		var seal:=Vector3(x+(_width*.5-.004)*s,cy,-.169)
		g.box(seal,Vector3(.010,h,.005),"rubber")
		g.box(Vector3(x,cy+(h*.5-.005)*s,-.169),Vector3(_width-.011,.010,.005),"rubber")
		# Hinge knuckles and cradle for the folding stay.
		var hinge:=_pivot+X*s*(_width*.5-.086)
		g.tube(hinge-X*.033,hinge+X*.033,.008,"brass_worn",10)
		g.box(hinge+Vector3(0.,.009,.014),Vector3(.058,.018,.022),"ivory")
		var base:=Vector3(x+(_width*.5-.021)*s,BASE+.004,-.120)
		g.box(base-Y*.005,Vector3(.027,.019,.027),"steel_old")
		g.tube(base-X*.011,base+X*.011,.009,"steel",10)
	var lock:=Vector3(_lever_pivot.x,_lever_pivot.y,PLATE_Z)
	g.rounded_box(lock-Z*.029,Vector3(.103,.057,.016),.005,"brass_worn")
	g.tube(lock-Z*.027,lock-Z*.012,.016,"brass",16)
	g.tube(lock-Z*.0135,_lever_pivot+Z*.003,.011,"steel",12)
	for s:float in [-1.,1.]:
		var screw:=lock+X*.039*s-Z*.021
		g.tube(screw,screw+Z*.0016,.004,"steel",10)
		g.box(screw+Z*.002,Vector3(.006,.001,.001),"iron",Basis(Z,.28*s))

func _crank(g:Batch) -> void:
	# Cream bakelite grip keeps the usable fitting legible against the
	# darker steel spindle, even at dusk. The slot turns with the spindle.
	g.tube(-Z*.015,Z*.008,.013,"brass",20)
	g.tube(Z*.008,Z*.009,.0083,"brass_worn",16)
	g.tube(Z*.009,Z*.010,.0062,"steel_old",16)
	g.box(Z*.0101,Vector3(.009,.0013,.0005),"iron",Basis(Z,.43))
	g.tube(X*.009,X*.047,.0085,"brass",16,.0064)
	g.tube(X*.032,X*.043,.0085,"brass",16,.0121)
	g.tube(X*.042,X*.044,.0123,"brass_worn",16)
	g.oval(X*.058,Vector3(.043,.024,.024),"ivory",20)
	g.tube(X*.044,X*.046,.0112,"brass",20,.010)
	for stop in [.047,.0495]:
		g.tube(X*stop,X*(stop+.0009),.0113,"enamel",18)


func restore_stop(value:bool) -> void:
	open=value
	moving=false
	_clock=DURATION
	fraction=1. if value else 0.
	_handle.rotation.z=-PI*.5 if value else 0.
	_pose(fraction)
	_light=_owner.get_node_or_null("Lighting")
	if is_instance_valid(_light) and _light.has_method("set_window"):
		_light.call("set_window",zone,fraction)
	set_physics_process(false)
