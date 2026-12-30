## Stand-alone kitchen. Public station protocol kept narrow so that walking,
## prompts, input, camera pitch and audio still belong to the same player.
extends Node3D
const Patina=preload("res://apartment_preview/kitchen/patina.gd")
const Paper=preload("res://apartment_preview/kitchen/paper.gd")
const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Fizz=preload("res://apartment_preview/kitchen/effervescence.gd")
const Fridge=preload("res://apartment_preview/kitchen/fridge.gd")
const DoorMotion=preload("res://apartment_preview/kitchen/door_motion.gd")
const FridgeFoley=preload("res://apartment_preview/kitchen/fridge_foley.gd")
const Liquid=preload("res://apartment_preview/kitchen/liquid.gd")
const Returns=preload("res://apartment_preview/kitchen/returns.gd")
const HeldResponse=preload("res://apartment_preview/kitchen/held_response.gd")
const Hand=preload("res://apartment_preview/player/hand.gd")
const Wares=preload("res://apartment_preview/kitchen/wares.gd")
const Counters=preload("res://apartment_preview/kitchen/counters.gd")
const Breakfast=preload("res://apartment_preview/kitchen/table.gd")
const Blackout=preload("res://apartment_preview/kitchen/blackout.gd")
const WindowDressing=preload("res://apartment_preview/kitchen/window.gd")
const Art=preload("res://apartment_preview/art/materials.gd")
const DURATIONS:={"open":DoorMotion.OPEN_DURATION,"close":DoorMotion.CLOSE_DURATION,"garage":5.85,"flash":5.85,"ultra":5.85}
# The aluminium wall and the paper-wrapped glass have different radii.
# Include the compressed pads of the fingers when the palm wraps over
# the far side. Hand.gd measures its cylindrical axis 15 mm below rest.
const CAN_GRIP:=.0337
const BOTTLE_GRIP:=.0345
# Measurements taken in wrist space on the actual skin. The bottle crown
# is gripped between two pads; the tin is braced on its rim by the thumb
# while the index pad lifts the ring. Distances are in metres.
const CROWN_CENTER:=Vector3(.038524,-.029172,-.130876)
const RING_RIM:=Vector3(-.001522,.000768,-.016834)
const RING_RIM_LIFTED:=Vector3(-.001665,.000033,-.017297)
const LEFT_ARM_SUPPORTS:=[Vector2(1.104,.094),Vector2(.867,.082),Vector2(.615,.076)]

var fridge:=Fridge.new()
var recycling:=Returns.new()
var _door_foley:=FridgeFoley.new()
var blackout:Blackout
var lemonade:=Liquid.new()
var right:Hand
var left:Hand
var _camera:Camera3D
var _opened:=false
var _probe_open:=false
var _task:=""
var _elapsed:=0.
var _carry_space:RefCounted
var _carrying:=false
var _carry_at:=0.
var _carry_frame:=Basis.IDENTITY
var _response:=HeldResponse.new()
var _door_sweep:StaticBody3D
var _hold_query:=PhysicsShapeQueryParameters3D.new()
var _stock:={"garage":2,"flash":2,"ultra":2}
var _shelf_pose:Transform3D

func _ready():
	var c:=Craft.new()
	for key in ["birch","oak","pine","cherry","paint","enamel_mint","cotton","curtain","tile"]:
		c.materials[key]=Art.get_mat(key)
	c.swatch("wire","bec4c3",.24,.57)
	c.swatch("rubber","2e3031",.64)
	Patina.prepare(c)
	Paper.bake(c)
	var demo:=not get_parent().has_meta("pc_setup")
	if not demo: _stock.clear()
	fridge.build(self,c,demo)
	_door_foley.name="CabinetAudio"
	fridge.base.add_child(_door_foley)
	# Conservative sweep of the whole opening door, including trays and
	# handle. Enabled only for the spring-return interval while walking;
	# a thin moving collider could otherwise push through the capsule.
	_door_sweep=c.collider(self,Vector3(5.905,.876,2.),Vector3(.61,1.53,.70),"DoorSweep")
	_door_sweep.collision_mask=0
	# Cover the protruding pull as well as the gasket and liner.
	c.collider(fridge.base,Vector3(-.175,1.184,.3735),Vector3(.058,.310,.085),"PolarPull")
	var envelope:=SphereShape3D.new()
	envelope.radius=.098
	_hold_query.shape=envelope
	_hold_query.collision_mask=1
	_door_sweep.collision_layer=0
	_furnish(c)
	recycling.build(self,c)
	var curtains:=_window_dressing()
	curtains.build(self,c)
	# Level 1 remains the original lace alone; level 2 adds an actual
	# blind and the independent interaction. There is no shop or save.
	if ProjectSettings.get_setting("apartment/curtain_level",2)!=1:
		blackout=Blackout.new()
		add_child(blackout)
		blackout.build(c)
	Patina.finish(c)
	c.bake()
	if blackout:
		blackout.finish()
	curtains.finish()
	if demo:
		recycling.prepare(fridge.stock)
		lemonade.setup(fridge.stock.garage)
	# Held props should follow the same camera mask as the forearms. Cache
	# the parts now, so a change of state never scans the kitchen hierarchy.
	for item:Dictionary in fridge.stock.values():
		item.meshes=item.root.find_children("*","MeshInstance3D",true,false)
		item.carried=false
	right=Hand.new(true)
	left=Hand.new(false,true)
	right.name="RightSleeve"
	left.name="LeftSleeve"
	add_child(right)
	add_child(left)
	right.visible=false
	left.visible=false
	add_to_group("apt_station")
	set_process(false)

func _window_dressing() -> WindowDressing:
	return WindowDressing.new()

func _furnish(c:Craft):
	Wares.set_palette(c)
	Counters.new().build(self,c)
	Breakfast.new().build(self,c)

func get_apt_station() -> Dictionary:
	return {
		"id":"fridge","bin":to_global(Returns.CENTER+Vector3.UP*.29),"approach":to_global(Vector3(5.16,0,1.79)),
		"eye":to_global(Vector3(5.35,1.56,1.82)),"lean":Vector3(.18,-.045,0),"focus":to_global(Vector3(6.30,1.145,1.95)),
		"target":to_global(Vector3(6.09,1.184,1.785)),"radius":1.75
	}

func apt_available(action:String) -> bool:
	if not _task.is_empty():
		return false
	match action:
		"open":
			return not _opened
		"close":
			return _opened
		"garage","flash","ultra":
			return _opened and _stock.get(action,0)>0
	return false

## Player suppresses the older time-only door cues on this cabinet.
func apt_has_door_foley()->bool:
	return _door_foley.available()

func _pin_up()->bool:
	return fridge.plunger.position.z>=.273

## Return seconds of uninterrupted choreography (or zero if not eligible).
func apt_action(action:String,camera:Camera3D,external:bool=false) -> float:
	if not is_instance_valid(camera) or not camera.is_inside_tree() or not apt_available(action):
		return 0.
	_camera=camera
	_task=action
	_elapsed=0.
	if _stock.has(_task):
		_prepare_item(_task)
	else:
		_door_foley.begin(_task,fridge.opening,_pin_up())
	_evaluate(0.)
	set_process(not external)
	return DURATIONS[_task]

## Transfer only a fully lifted can, before the return to the crate.
## No repeated interaction or sound of a bottle landing in the crate.
func apt_carry(space:RefCounted=null) -> bool:
	if _carrying or _task not in ["flash","ultra"] or not _opened:
		return false
	if _elapsed<1.55 or _elapsed>4.66 or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return false
	_carry_at=_elapsed
	_carry_frame=_camera.global_basis.inverse()*_level()
	_response.start(_camera.global_transform)
	_carry_space=space
	_carrying=true
	_door_foley.begin("spring",fridge.opening,_pin_up())
	_door_sweep.collision_layer=1
	# The shelf can now become invisible without hiding the held mesh.
	var can:Node3D=fridge.stock[_task].root
	can.reparent(self,true)
	recycling.current=null
	return true

## Send the lighting service one stable state when the door settles.
## The carry spring can finish several seconds before the drink does.
func _reflect_latch(opened:bool,interrupted:bool=false):
	if _probe_open==opened and not interrupted:
		return
	_probe_open=opened
	var lighting:=get_node_or_null("../Lighting")
	if lighting and lighting.has_method("refresh_lighting"):
		lighting.call("refresh_lighting","kitchen")

func _retire_carry():
	_carry_space=null
	_carrying=false
	_opened=false
	_door_sweep.collision_layer=0
	fridge.set_open(0.)
	_restock()
	_reflect_latch(false)
	_door_foley.end_motion()

func _prepare_item(key:String):
	var item:Dictionary=fridge.stock[key]
	var drink:Node3D=item.root
	var spare:Node3D=fridge.rear[key]
	_reset_item(key)
	if _stock[key]==1:
		drink.transform=spare.transform
		spare.visible=false
	_shelf_pose=drink.global_transform
	recycling.start(key,_stock[key])
	right.set_grip_radius(CAN_GRIP if item.has("seal") else BOTTLE_GRIP)

func _reset_item(key:String):
	var item:Dictionary=fridge.stock[key]
	_set_carried(item,false)
	if item.root.get_parent()!=fridge.chamber:
		item.root.reparent(fridge.chamber,false)
	item.root.transform=item.home
	item.root.visible=true
	item.cap.transform=item.cap_home
	item.cap.visible=true
	if item.has("seal"):
		item.seal.rotation.x=0.
		item.brew.disc.visible=false
	if item.has("liquid"):
		lemonade.reset()

func _set_carried(item:Dictionary,carried:bool):
	if carried==item.carried:
		return
	item.carried=carried
	for part:MeshInstance3D in item.meshes:
		part.layers=Hand.FIRST_PERSON_LAYER if carried else 1

func _process(delta:float):
	apt_seek(_elapsed+delta)

## Player may drive this from its own physics clock after placing the view.
func apt_seek(seconds:float):
	if _task=="":
		return
	if not is_instance_valid(_camera) or not _camera.is_inside_tree() or not is_finite(seconds):
		# Losing the viewpoint cancels the table-top scene gracefully.
		_abort()
		return
	_elapsed=maxf(0.,seconds)
	_evaluate(minf(_elapsed,DURATIONS[_task]))
	if _elapsed+.00001>=DURATIONS[_task]:
		_finish()

func _evaluate(t:float):
	match _task:
		"open","close":
			_latch(t)
		"garage","flash","ultra":
			_drink(t)

func _abort():
	_door_foley.cancel()
	var interrupted:=_task=="open" and fridge.opening>.00001
	_carry_space=null
	_carrying=false
	_door_sweep.collision_layer=0
	_opened=false
	_task=""
	_camera=null
	recycling.current=null
	right.visible=false
	left.visible=false
	fridge.set_open(0.)
	_restock()
	_reflect_latch(false,interrupted)
	set_process(false)

func _restock():
	# For this isolated, replayable demonstration only. Never touches a save.
	for key:String in _stock:
		_stock[key]=2
		fridge.rear[key].visible=true
		_reset_item(key)

func _finish():
	if _task in ["open","close"]:
		_door_foley.end_motion()
	match _task:
		"open":
			_opened=true
			fridge.set_open(1.)
			_reflect_latch(true)
		"close":
			_opened=false
			fridge.set_open(0.)
			_restock()
			_reflect_latch(false)
		"garage","flash","ultra":
			_stock[_task]-=1
			fridge.stock[_task].root.visible=false
			if _carrying:
				_retire_carry()
			else:
				recycling.place()
	right.visible=false
	left.visible=false
	_task=""
	_camera=null
	set_process(false)

func _level() -> Basis:
	var z:=_camera.global_basis.z
	z.y=0.
	z=z.normalized()
	return Basis(Vector3.UP.cross(z),Vector3.UP,z)

func _p(x:float,y:float,z:float) -> Vector3:
	return _camera.to_global(Vector3(x,y,z))

static func _swing(first:float,last:float,t:float) -> float:
	var u:=clampf((t-first)/(last-first),0.,1.)
	# Minimum jerk: zero velocity AND zero acceleration at the stops.
	return u*u*u*(10.+u*(6.*u-15.))


## Integral of a cubic velocity ramp with asymmetric pull / coast / brake.
## Velocity and acceleration vanish at both end stops. A small crown in
## the cruise phase keeps a human pull from moving like a conveyor belt.
static func _glide(first:float,last:float,t:float,inertia:float=.29,damping:float=.36)->float:
	var x:=clampf((t-first)/(last-first),0.,1.)
	if x<=0. or x>=1.:
		return x
	var speed:=1./(1.-.5*(inertia+damping))
	var travel:float
	if x<inertia:
		var u:=x/inertia
		travel=inertia*speed*u*u*u*(1.-.5*u)
	elif x>1.-damping:
		var u:=(1.-x)/damping
		travel=1.-damping*speed*u*u*u*(1.-.5*u)
	else:
		travel=speed*(x-.5*inertia)
	return clampf(travel-.018*sin(TAU*travel)*travel*(1.-travel),0.,1.)

func _latch(t:float):
	var is_opening:=_task=="open"
	var s:=DoorMotion.aperture(is_opening,t)
	var act:=DoorMotion.gesture(is_opening,t)
	var reach:=act.x
	var grip:=act.y
	var oppose:=act.z
	fridge.set_open(s)
	_door_foley.tick(t,s,_pin_up(),reach>.974 and grip>.936,fridge)
	right.visible=reach>.001
	if not right.visible:
		return
	const HANDLE_GRIP:=.0192
	right.set_grip_radius(HANDLE_GRIP)
	var face:=fridge.panel.global_basis
	# Rotate gradually about the round shaft as the hinge opens. The
	# loaded palm always uses the same physical centre and grip radius.
	var nearer:=lerpf(-.418,-.137,act.w)
	var farther:=lerpf(-1.41,-1.373,act.w)
	var twist:=lerpf(nearer,farther,smoothstep(.338,.942,s))
	var grip_frame:=face*Basis(Vector3.UP,twist)*Basis(Vector3.BACK,-PI*.5)
	var at:=fridge.handle_global()-grip_frame*Vector3(0,-.015-HANDLE_GRIP,-.076)
	# Roll the fingers around the shaft from the open side. On release,
	# the hand leaves outward before dropping back below the frame.
	# Do not translate a closed grip away from its shaft. The clearance
	# exists only while fingers have room to roll round it. Pulling on
	# a separate time curve would draw the pad through the hard phenolic.
	var clearance:=(1.-smoothstep(.145,.906,grip))*(1.-s)
	var exit_side:=.014 if not is_opening and t>.99 else .008
	at+=(face.z*.046+face.x*exit_side)*clearance
	var low:=_p(.081+.350*s,-.405-.026*s,-.466+.259*s)
	var bow:=(face.x*(.031-.083*s)+face.z*(.083 if is_opening else lerpf(.038,.083,s)))*sin(PI*reach)
	var spot:=low.lerp(at,reach)+bow
	var rest_frame:=_camera.global_basis*Basis(Vector3.UP,.055)*Basis(Vector3.RIGHT,-.285)*Basis(Vector3.BACK,-1.016)
	var wrist:=rest_frame.slerp(grip_frame,DoorMotion.span(.100,.668,reach))
	right.global_transform=Transform3D(wrist,spot)
	right.grasp(grip,lerpf(.39+.61*s,.202,oppose))
	var rest_elbow:=_p(.254+.117*s,-.333,-.107-.012*s)
	# Guide the elbow rather than simulating a sleeve hinged off a fixed
	# point in front of the camera. It crosses the torso as the wrist turns.
	var elbow_direction:=spot.direction_to(rest_elbow)
	var bend:=wrist.z.angle_to(elbow_direction)
	const MAX_BEND:=.890
	if bend>MAX_BEND:
		elbow_direction=wrist.z.slerp(elbow_direction,MAX_BEND/bend)
	var length:=clampf(spot.distance_to(rest_elbow),.260,.353)
	right.set_elbow(spot+elbow_direction*length)

## Keep the can and fingertips on the near side of a wall. The player's
## own collision still determines the route. Sweep the full radius ahead
## of the grip; do not resize the object or detach its lip during a sip.
func _tuck(pos:Vector3,age:float)->Vector3:
	var eye:=_camera.global_position
	var gap:=pos-eye
	var amount:=DoorMotion.glide(.0,.214,age,.184,.396)
	var state:=get_world_3d().direct_space_state
	if not state or amount<=0.:
		return pos
	_hold_query.transform=Transform3D(Basis.IDENTITY,eye)
	_hold_query.motion=gap
	var hit:=state.cast_motion(_hold_query)
	var fit:=hit[0] if not hit.is_empty() else 1.
	# During the first fraction of the swing the eye can be inside
	# the broadphase envelope. Draw inward before crossing that arc.
	if age<.60:
		fit=minf(fit,lerpf(.72,1.,_swing(.345,.60,age)))
	return eye+gap*lerpf(1.,_response.reach(fit,age),amount)

func _drink(t:float):
	var item:Dictionary=fridge.stock[_task]
	_set_carried(item,_carrying or (t>=.55 and t<Returns.RELEASE))
	var drink:Node3D=item.root
	var can:=item.has("seal")
	var grip_height:float=item.grip
	var at_start:Vector3=_shelf_pose*Vector3(0,grip_height,0)
	var level:=_level()
	var camera_basis:=_camera.global_basis
	var away:=maxf(0.,t-_carry_at)
	if _carrying:
		# Player eases the lens out of the cabinet before the spring
		# returns the door. On the way out only the camera owns the drink.
		level=camera_basis*_carry_frame
		fridge.set_open(DoorMotion.spring(away))
		_door_foley.tick(away,fridge.opening,_pin_up(),false,fridge)
		if away>=DoorMotion.SPRING_STOP and _door_sweep.collision_layer:
			_door_sweep.collision_layer=0
			_reflect_latch(false)
	var lift:=smoothstep(.55,.79,t)
	var take:=smoothstep(.68,1.57,t)
	# Complete the last submillimetre before control can pass to WASD.
	take=lerpf(take,1.,smoothstep(1.34,1.55,t))
	var closing:=smoothstep(.395,.531,t)
	# Oppose the thumb a little after the fingers finish curling.
	var spread:=lerpf(1.,.132 if can else .125,smoothstep(.525,.603,t))
	var opening:=smoothstep(1.53,2.13,t)
	var pulse:=smoothstep(2.16,2.23,t)*(1.-smoothstep(2.23,2.49,t))
	var settle:=smoothstep(2.40,2.88,t)
	# Begin lifting the can as the free hand leaves it, rather than
	# waiting for the sleeve to vanish. Still use the same timed gulps.
	var raise:=DoorMotion.glide(2.674,3.220,t,.261,.412) if can else smoothstep(2.84,3.30,t)
	var lower:=smoothstep(4.44,5.21,t)
	var sip:=raise*(1.-lower)
	var swallow:=Liquid.swallow(t)
	var drop:=0. if _carrying else smoothstep(4.684,Returns.RELEASE,t)
	var pocket:=smoothstep(4.69,5.51,t) if _carrying else 0.
	var breathing:=.0032*sin(3.05*t)*take
	var inspection:=opening*(1.-settle)
	var move_up:=(-.020 if not can else -.006)*inspection-.018*pulse
	var hand_height:float=-.038 if can else -.065
	var draw_in:=.118*DoorMotion.glide(.0,.222,away,.235,.386) if _carrying else 0.
	var lag:=_response.sample(_camera.global_transform,away) if _carrying else Vector3.ZERO
	var eye_held:=_p(.103-.068*inspection,hand_height+breathing+move_up,-.381-.031*inspection+draw_in)
	if _carrying and sip<1. and pocket<1.:
		eye_held=_tuck(eye_held+camera_basis*lag,away)
	# Clear the shelf before bringing the label into view.
	var reach_out:=at_start+Vector3.UP*.028*lift+level.z*.213*smoothstep(.68,1.04,t)
	var grip_at:=reach_out.lerp(eye_held,take)
	grip_at+=level.x*.038*sin(PI*take)
	grip_at+=Vector3.UP*.039*sin(PI*take)
	# The rightmost slot is next to the high egg rack. Carry the can
	# over its retaining wire before bringing it towards the torso.
	if _task=="ultra":
		grip_at+=Vector3.UP*.036*smoothstep(.67,.817,t)*(1.-smoothstep(.85,1.27,t))
	elif _task=="garage" and _stock[_task]==1:
		# The reserve bottle starts 151 mm deeper. Draw the crown past
		# the underside of the freezer before raising it to eye level.
		grip_at-=Vector3.UP*.033*smoothstep(.70,.927,t)*(1.-smoothstep(.944,1.36,t))
	var tilt_toward:float=-.125 if not can else .147
	var held_basis:=level*Basis(Vector3.UP,-.27+.18*inspection)*Basis(Vector3.RIGHT,tilt_toward*inspection)*Basis(Vector3.BACK,-.046-.10*pulse+.035*sin(4.1*t))
	# During the spring return the can has to move towards the torso.
	# Rotate both hands around the same point, providing forearm space
	# beside the lens without weakening the two contacts on the tab.
	if _carrying:
		held_basis=Basis(camera_basis.y,-.302*inspection*DoorMotion.glide(.0,.231,away,.264,.410))*held_basis
		held_basis=Basis(camera_basis.z,-1.23*lag.x)*Basis(camera_basis.x,1.07*lag.z)*held_basis
	var orientation:=_shelf_pose.basis.slerp(held_basis,take)
	if sip>0.:
		var lip_local:=Vector3(0,float(item.lip)-grip_height,.011 if can else 0.)
		if can:
			lip_local=item.flange*lip_local
		# The mouth remains the pivot until the last of the three gulps.
		# Keep the bottle tipped as the level falls, instead of emptying an
		# upright bottle whose liquid cannot actually reach its lip.
		var nod:=smoothstep(3.30,4.27,t)
		var tilt:=1.708+(.301 if can else .422)*nod+.052*swallow
		var target:=camera_basis*Basis(Vector3.UP,-.34)*Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,-.045+.012*swallow)
		var lip_world:=grip_at+orientation*lip_local
		var mouth:=_p(.015+.0007*swallow,-.074-.0026*swallow,-.099-.0016*swallow)
		orientation=orientation.slerp(target,sip)
		grip_at=lip_world.lerp(mouth,sip)-orientation*lip_local
	if pocket>0.:
		# Lower this empty below the frame, never send a world-space
		# prop through the wall to the return crate in another room.
		grip_at=grip_at.lerp(_p(.202,-.517,-.157),pocket)
	if drop>0.:
		var bin:=recycling.target()
		grip_at=grip_at.lerp(bin.origin+Vector3.UP*(Returns.FREE_FALL+grip_height),drop)
		# Clear the inside door trays before turning toward the wooden
		# return crate around the front left corner of the open fridge.
		var arc:=sin(PI*drop)
		grip_at.x-=.115*arc
		grip_at.z-=.124*arc
		orientation=orientation.slerp(bin.basis,drop)
	drink.global_transform=Transform3D(orientation,grip_at-orientation.y*grip_height)
	if can:
		Fizz.sample(item.brew,item.flange,orientation,t)
	else:
		lemonade.evaluate(t,orientation)
	if _carrying:
		drink.visible=pocket<.995
	else:
		recycling.lower(drink,t)
	_open_cap(t,item,can)
	# Align a rigged, anatomically sized hand to the same instantaneous
	# contact frame as the bottle, including the tilt around the lip.
	var hand_reach:=smoothstep(.02,.418,t)
	var grasp:=orientation*Basis(Vector3.UP,.034+.705*take-.23*inspection-.52*sip)*Basis(Vector3.BACK,-PI*.5)
	var radius:=CAN_GRIP if can else BOTTLE_GRIP
	var hand_at:=grip_at-grasp*Vector3(0,-.015-radius,-.076)
	var wrist:=_p(.163,-.48,-.205).lerp(hand_at,hand_reach)
	wrist+=(level.x*.042+Vector3.UP*.113)*sin(PI*hand_reach)
	# Follow the lane from in front of the shelf, rather than sweeping
	# across its neighbours as the fingers straighten to take a container.
	var clear_lane:=.056 if _task!="ultra" else .019
	if _stock[_task]==1:
		clear_lane+=.031 if _task!="ultra" else .008
	var align:=smoothstep(.132,.299,t)*(1.-smoothstep(.297,.392,t))
	wrist+=orientation.x*(.044*smoothstep(.15,.295,t)*(1.-smoothstep(.293,.436,t))-clear_lane*align)
	# Curl past the inside edge of the open door, in door coordinates.
	# Release that guide before lifting; do not move a gripped object.
	if t<.418:
		var q:=fridge.panel.to_local(wrist)
		var clip:=smoothstep(.015,.141,t)*(1.-smoothstep(.28,.418,t))
		q.z=lerpf(q.z,_glance(q.z,.079),clip)
		wrist=fridge.panel.to_global(q)
	right.visible=hand_reach>.001 and drop<.999 and pocket<.995
	right.global_transform=Transform3D(grasp,wrist)
	right.grasp(closing,spread)
	# Hand off to the walking pose a fraction ahead of the closing seal.
	var clearance:=1.-smoothstep(0.,.132,away) if _carrying else 1.
	var rest_elbow:=_p(.253+.072*sip,-.318+.116*sip,-.112-.038*(1.-take))
	_place_elbow(wrist,rest_elbow,drop,clearance,t)

# Delivered bottles and cans share the cabinet's calibrated opener.
func open_delivery(camera:Camera3D,item:Dictionary,time:float):
	var previous:=_camera
	_camera=camera
	_open_cap(time,item,item.has("seal"))
	_camera=previous

func _open_cap(t:float,item:Dictionary,can:bool):
	var drink:Node3D=item.root
	var cap:Node3D=item.cap
	var pop:=smoothstep(2.155,2.266,t)
	# Lead from below the lens, slowing as the hand becomes visible.
	# The contact frame and exact cap/metal timings are unchanged.
	var hand_blend:=1.-DoorMotion.span(.004,.205,t-_carry_at) if _carrying else 1.
	var lead:=.071*(1.-DoorMotion.span(1.513,1.851,t))*hand_blend if can else 0.
	var move:=smoothstep(1.49,1.949,t+lead)
	var off:=_glide(2.305,2.824,t,.305,.33) if can else smoothstep(2.345,2.832,t)
	var pinch:=smoothstep(1.643,1.895,t)
	var grip:Basis
	var target:Vector3
	var local_anchor:Vector3
	var transit:=move*(1.-off)
	left.visible=transit>.001
	if not left.visible:
		return
	if can:
		# The ring pivots about the rivet. Once the seal yields, the hand
		# releases it so that it can spring back independently.
		var pull:=smoothstep(2.037,2.256,t)
		var let_go:=smoothstep(2.30,2.56,t)
		# The rolled ring flexes less than a millimetre at release,
		# recoils once and stays attached to the rivet.
		var recoil:=_glide(2.405,2.455,t)-1.3*_glide(2.456,2.572,t)+.3*_glide(2.57,2.679,t)
		cap.rotation.x=1.09*pull-.89*_glide(2.28,2.447,t)-.048*recoil
		item.seal.rotation.x=1.31*pop
		var pads:=left.tab_pose(pinch*(1.-let_go),pull)
		var pin:Basis=drink.global_basis*item.flange
		# The contact follows the rear edge through the lift, not the
		# tab’s recoil. The index unfolds only after it has cleared.
		var lip:=RING_RIM.lerp(RING_RIM_LIFTED,pull)
		target=cap.global_position+pin*(Basis(Vector3.RIGHT,1.09*pull)*lip)+drink.global_basis.y*.064*let_go
		grip=pin*Basis(Vector3.RIGHT,lerpf(.00869,-.01756,pull))*Basis(Vector3.UP,-.45852+.24225*pull)
		grip*=Basis(Vector3.BACK,.01415-.14026*pull)*Basis(Vector3.RIGHT,-.25438+.15616*pull)
		local_anchor=pads.index
	else:
		var twist:=smoothstep(1.96,2.185,t)
		cap.position=item.cap_home.origin+Vector3(-.046*pop,.050*pop,.004*pop)
		cap.rotation=Vector3(.21*pop,.62*twist,-.16*pop)
		target=cap.global_position
		if off>0.:
			target=target.lerp(_p(-.361,-.395,-.194),off)
			target+=Vector3.UP*.009*sin(PI*off)
			cap.global_position=target
		cap.visible=off<.98
		grip=cap.global_basis*Basis(Vector3.UP,-1.26653)*Basis(Vector3.BACK,-.48398)*Basis(Vector3.RIGHT,-.36590)
		local_anchor=CROWN_CENTER
		pinch*=.442+.020*smoothstep(1.986,2.025,t)
	# Lift above the rim before settling onto it. A straight interpolation
	# would send the opening fingers through the neck or side of the can.
	var palm:=target-grip*local_anchor
	var rest:=_p(-.359,-.385,-.278) if can else _p(-.332,-.424,-.295)
	if can and _carrying:
		# Fold the retreating thumb toward the chest rather than
		# sending the released hand through a cupboard on a turn.
		rest=rest.lerp(_p(-.286,-.385,-.093),DoorMotion.glide(.0,.224,t-_carry_at,.261,.401))
	var wrist:=rest.lerp(palm,transit if can else move)
	wrist+=Vector3.UP*.189*sin(PI*move)
	if can:
		# Keep the approach slightly ahead of the optical plane as the
		# other arm retracts the drink. The guide vanishes before contact.
		var lens_room:=.047*4.*move*(1.-move)*(1.-DoorMotion.span(1.746,1.920,t))
		wrist-=_camera.global_basis.z*lens_room
		# Once the index is clear the wrist exits under and left of the
		# opening rather than pointing into the lens during the swallow.
		var arc:=sin(PI*off)
		wrist+=_camera.global_basis*Vector3(-.052,.043,-.021)*arc
		grip=Basis(_camera.global_basis.z,-.31*_swing(2.35,2.70,t))*grip
	wrist+=Vector3.UP*.046*move*(1.-smoothstep(1.825,2.02,t))
	if not can:
		# Approach on the far edge of the crimp and let the soft pads
		# close during the last millimetre of vertical travel.
		wrist+=cap.global_basis.z*.00078*smoothstep(1.952,1.98,t)*(1.-smoothstep(2.003,2.019,t))
	if can:
		# Follow the wrist with the forearm instead of holding the sleeve
		# in place while the tab rotates away from the lid.
		var rest_elbow:=_p(-.307,-.237,-.161)
		var bend:=grip.z.slerp(wrist.direction_to(rest_elbow),.665)
		var elbow:=rest_elbow.lerp(wrist+bend*.283,transit)
		if _carrying and _carry_space and off>0.:
			# After letting go there is room to fold the whole free arm
			# back across the jacket when passing a doorway sideways.
			var tip:=wrist-grip.z*.134
			var shift:Vector3=_carry_space.fit(tip,.071,tip.y-.076,tip.y+.076)-tip
			var cuff:=wrist+shift
			shift+=_carry_space.fit(cuff,.079,cuff.y-.085,cuff.y+.085)-cuff
			var end:=elbow+shift
			shift+=_carry_space.fit(end,.094,end.y-.094,end.y+.094)-end
			shift*=smoothstep(2.316,2.540,t)
			wrist+=shift
			elbow+=shift
		elbow=_clear_left_sleeve(wrist,elbow,grip.z)
		# Only after the ring is released may the whole arm fold across
		# the jacket. A fitted elbow alone can exceed the allowed shoulder
		# angle when sprinting into a corner, even though no pad is there.
		var shift:=_left_follow_clearance(wrist,elbow,t)
		left.global_transform=Transform3D(grip,wrist+shift)
		left.set_elbow(elbow+shift)
	else:
		left.global_transform=Transform3D(grip,wrist)
		left.pose(0.,pinch,0.)
		# Let the elbow lift with the wrist; leave the cap and neck clear
		# of the cuff as the crown breaks free.
		left.set_elbow(_p(-.307-.034*transit,-.191+.175*transit,-.137-.033*transit))

## Match the precision rig's own angular limit before checking the fabric.
## Its sleeve extends just past the reference elbow. Fitting the unbounded
## elbow target alone is not a guarantee when a jamb is next to the wrist.
func _clear_left_sleeve(wrist:Vector3,wanted:Vector3,hand_axis:Vector3)->Vector3:
	if not _carrying or not _carry_space or not _carry_space.active():
		return wanted
	var span:=wrist.distance_to(wanted)
	if span<.001:
		return wanted
	var axis:=_fold_cone(hand_axis,wrist.direction_to(wanted))
	for _pass in 2:
		for shell:Vector2 in LEFT_ARM_SUPPORTS:
			var point:=wrist+axis*span*shell.x
			var allowed:Vector3=_carry_space.fit(point,shell.y,point.y-shell.y,point.y+shell.y)
			if point.distance_squared_to(allowed)>.00000001:
				axis=_fold_cone(hand_axis,wrist.direction_to(allowed))
	return wrist+axis*span

func _left_follow_clearance(wrist:Vector3,elbow:Vector3,t:float)->Vector3:
	if not _carrying or t<=2.453 or not _carry_space or not _carry_space.active():
		return Vector3.ZERO
	var shift:=Vector3.ZERO
	for shell:Vector2 in LEFT_ARM_SUPPORTS:
		var point:=wrist+(elbow-wrist)*shell.x+shift
		var allowed:Vector3=_carry_space.fit(point,shell.y,point.y-shell.y,point.y+shell.y)
		shift+=allowed-point
	return shift.limit_length(.126)*DoorMotion.span(2.453,2.627,t)

static func _fold_cone(axis:Vector3,aim:Vector3)->Vector3:
	const LIMIT:=.540178
	var bend:=axis.angle_to(aim)
	return axis.slerp(aim,LIMIT/bend).normalized() if bend>LIMIT else aim

## At full reach, advance the elbow too. The cuff remains out of view
## rather than stretching one sleeve all the way across the screen.
func _place_elbow(wrist:Vector3,rest:Vector3,drop:float=0.,guard:float=0.,shelf_t:float=-1.):
	var w:=_camera.to_local(wrist)
	var z:=clampf(-w.z-.342,.166,.53)
	var bent:=_p(clampf(w.x+.143,.106,.363),-.725*z-.074,-z)
	var arm:=rest.lerp(bent,smoothstep(.35,.68,-w.z))
	# Advance the upper arm from below the field of view. Basing this
	# solely on depth caused a wrist kink on the first frame and a
	# sudden change of sleeve speed on the deeper reserve row.
	if shelf_t>=.0 and shelf_t<1.42:
		var depth:=.535 if _stock[_task]==1 else .449
		var forward:=_p(.154,-.444,-depth)
		var below:=_p(.155,-.464,.033)
		var advance:=below.lerp(forward,smoothstep(.038,.397,shelf_t))
		arm=advance.lerp(rest,smoothstep(.657,1.42,shelf_t))
		if _stock[_task]==1:
			# The second row is behind the chrome lip. Raise the elbow
			# too or the ribbed cuff scrapes the wire as the grip closes.
			arm.y+=.135*smoothstep(.15,.364,shelf_t)*(1.-smoothstep(.704,1.040,shelf_t))
	if drop>0.:
		# Follow the wrist down and in; stretching the cuff across the
		# handle would put the forearm through the door at the low point.
		var aim:=arm.lerp(to_global(Vector3(5.174,1.068,2.075)),smoothstep(.0,.52,drop))
		arm=wrist+wrist.direction_to(aim)*lerpf(wrist.distance_to(arm),.310,smoothstep(.0,.08,drop))
	if guard>0.:
		var q:=fridge.panel.to_local(arm)
		var a:=fridge.panel.to_local(wrist)
		# Tuck the elbow in front of the ribs during a deep reach. The
		# cuff is narrower than the fabric behind it, so computing this
		# from the wrist alone would still clip the eggs and trays.
		var deep:=smoothstep(-.095,.306,a.x)
		var cap:=lerpf(lerpf(.016,-.046,deep),.120,smoothstep(1.235,1.400,a.y))
		q.z=lerpf(q.z,_glance(q.z,cap),guard)
		arm=fridge.panel.to_global(q)
	if _carrying and _carry_space:
		# Keep a moving elbow off door jambs. Reuse the player’s contact
		# planes so the cuff follows real wall normals, not room coordinates.
		arm=_carry_space.fit(arm,.096,arm.y-.096,arm.y+.096)
	right.set_elbow(arm)

## Smooth contact over the last 14 mm instead of an abrupt min() stop.
static func _glance(value:float,limit:float)->float:
	var f:=maxf(0.,1.-absf(value-limit)/.014)
	return minf(value,limit)-.0035*f*f


func get_tier_snapshot() -> Dictionary:
	return {"open":_opened,"supplies":_stock.duplicate(),"curtain":is_instance_valid(blackout) and blackout.closed}

func restore_tier_snapshot(data:Dictionary) -> void:
	if data.is_empty():return
	# Different floor layout, same local doors/cameras. Restore only settled
	# facts, never partial held props or an AudioStreamPlayback from another.
	_opened=bool(data.get("open",false))
	_probe_open=_opened
	fridge.set_open(1. if _opened else 0.)
	var saved:Dictionary=data.get("supplies",{})
	for key:String in _stock:
		_stock[key]=clampi(int(saved.get(key,2)),0,2)
		# Removing the front drink exposes the rear stock, not an
		# item in the already emptied front socket.
		fridge.stock[key].root.visible=_stock[key]>1
		fridge.rear[key].visible=_stock[key]>0
	if is_instance_valid(blackout):blackout.restore_stop(bool(data.get("curtain",false)))
