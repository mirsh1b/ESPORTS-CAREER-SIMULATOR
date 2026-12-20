## Independent indoor roller shade between the white net curtains and the sill.
## The two beads-and-cord runs oppose each other; the leading edge falls under
## its own weight and never reaches the plants or the window lock.
extends Node3D
const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const ID:="curtain_kitchen"
const DURATION:=2.24
const MIDDLE:=5.30
const TOP:=2.217
const OPEN:=2.144
const CLOSED:=.855
const Z:=.034
const WIDTH:=1.622
const STRIPS:=12
const STRIP_H:=(TOP-CLOSED)/STRIPS
const BEAD:=.017
const PULL:=16.*BEAD
const GUIDE_X:=5.994
const GUIDE_Z:=.318
const GUIDE_Y:=2.291
const LINKS:=8
const RUNS:=8
const RUN_HEIGHT:=LINKS*BEAD
const TARGET:=Vector3(5.30,1.56,.19)
const CHAIN:=Vector3(GUIDE_X,1.354,GUIDE_Z)
const APPROACH:=Vector3(5.54,0,.84)
const CX:=Vector3(1.,0.,0.)
const CY:=Vector3(0.,1.,0.)
const CZ:=Vector3(0.,0.,1.)

var moving:=false
var closed:=false
var amount:=0.
var _time:=0.
var _roller:Node3D
var _weight:Node3D
var _strips:Array[Node3D]
var _cord_form:Node3D
var _strand:MultiMesh
var _loops:Array[MeshInstance3D]
var _light:Node

func build(c:Craft):
	name="CurtainKitchen"
	set_physics_process(false)
	add_to_group("apt_station")
	_surface(c)
	_head(c)
	_fabric(c)
	_chain(c)

func finish():
	# The white lace is non-casting, whereas this woven blackout is opaque.
	for strip in _strips:
		for part in strip.get_children():
			if part is MeshInstance3D:
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				# Unlike the wall materials, this warp is UV mapped. Follow the
				# actual yarn direction instead of Godot's fallback tangents.
				(part.mesh as ArrayMesh).regen_normal_maps()
	_finish_chain()
	_positions(0.)

func _surface(c:Craft):
	var yarn:StandardMaterial3D=c.materials["cotton"].duplicate()
	yarn.resource_name="kitchen/blackout"
	yarn.uv1_world_triplanar=false
	yarn.uv1_triplanar=false
	yarn.uv1_scale=Vector3.ONE
	yarn.albedo_color=Color("bcc1a8")
	yarn.cull_mode=BaseMaterial3D.CULL_DISABLED
	yarn.roughness=.92
	yarn.normal_scale=.59
	yarn.metallic_specular=.18
	c.materials["roller_twill"]=yarn
	var tape:StandardMaterial3D=yarn.duplicate()
	tape.resource_name="kitchen/edgebinding"
	tape.albedo_color=Color("68776a")
	tape.uv1_triplanar=true
	tape.uv1_scale=Vector3.ONE*4.
	c.materials["roller_edge"]=tape
	var back:=c.swatch("back_coating","252f2c",.92)
	back.cull_mode=BaseMaterial3D.CULL_DISABLED
	c.swatch("roller_seam","b19b6c",.86)
	c.swatch("beads","ba9b69",.68,.04)

func _head(c:Craft):
	# A tube on two screwed brackets. Extra cloth remains on the spindle
	# even when the lower edge is resting against the sill.
	var roller_center:=Vector3(MIDDLE,TOP,.079)
	_roller=c.part(self,"Spool",roller_center)
	var axis:=Basis(CZ,-PI*.5)
	c.cyl(_roller,Vector3.ZERO,.046,WIDTH,"roller_edge",36,axis)
	for s in [-1,1]:
		var journal:Vector3=roller_center+CX*(.823*s)
		c.cyl(self,journal,.048,.019,"patina",20,axis)
		c.cyl(self,journal+CX*(.013*s),.026,.018,"brass",16,axis)
		c.box(self,journal+Vector3(.013*s,.033,-.034),Vector3(.011,.053,.104),"steel",.003)
		c.box(self,journal+Vector3(.013*s,.036,-.072),Vector3(.054,.092,.008),"patina",.003)
		# Upright channels almost hidden by the net curtain.
		c.box(self,Vector3(MIDDLE+.819*s,1.527,.034),Vector3(.012,1.368,.016),"join",.002)
	c.box(self,Vector3(MIDDLE,2.267,.091),Vector3(1.686,.012,.159),"oak",.003)
	# Guide support above the existing wooden rail, then down in front of it.
	c.rod(self,Vector3(GUIDE_X,2.367,0),Vector3(GUIDE_X,2.367,GUIDE_Z),.007,"patina",9)
	c.box(self,Vector3(GUIDE_X,2.327,GUIDE_Z),Vector3(.061,.086,.029),"patina",.008)
	c.cyl(self,Vector3(GUIDE_X,2.324,GUIDE_Z+.015),.024,.007,"brass",18,Basis(CX,PI*.5))
	c.cyl(self,Vector3(GUIDE_X,2.324,GUIDE_Z+.021),.006,.006,"iron",12,Basis(CX,PI*.5))

func _warp(u:float) -> float:
	# Two-millimetre bows catch grazing light. No vertical gaps between bands.
	return .00143*sin(2.*TAU*u+.12)+.00056*sin(17.*TAU*u)

func _fabric(c:Craft):
	# Independent bands stay at actual textile scale while passing over the
	# spindle. Only the band at the overlap changes height during the stroke.
	for i in STRIPS:
		var strip:=c.part(self,"Bolt%02d"%i)
		_strips.append(strip)
		# Coated backing, aligned with the strips including the partial one at
		# the throat. Prevents the directional sun catching the textile edges.
		c.card(strip,Vector3(0,STRIP_H*.5,-.0031),Vector2(WIDTH,STRIP_H+.0003),"back_coating",Basis(CY,PI))
		for j in 40:
			var u:=float(j)/40.
			var v:=float(j+1)/40.
			var a:=Vector3((u-.5)*WIDTH,0,_warp(u))
			var b:=Vector3((v-.5)*WIDTH,0,_warp(v))
			var uv:=Rect2(u*WIDTH/.316,-(i+1)*STRIP_H/.292,(v-u)*WIDTH/.316,STRIP_H/.292)
			c.quad(strip,a,b,b+CY*STRIP_H,a+CY*STRIP_H,"roller_twill",uv)
	_weight=c.part(self,"WeightedHem")
	# Flat, stitched pocket with a slightly dulled brass channel inside.
	c.box(_weight,Vector3(0,.018,.0027),Vector3(WIDTH+.002,.034,.006),"roller_edge",.002)
	c.box(_weight,Vector3(0,.004,.002),Vector3(WIDTH+.009,.012,.013),"patina",.004)
	c.box(_weight,Vector3(0,.025,.006),Vector3(WIDTH,.002,.0012),"roller_seam")
	for i in 83:
		c.box(_weight,Vector3(-.801+.0195*i,.014,.0061),Vector3(.010,.0014,.0008),"roller_seam")
	for s in [-1,1]:
		c.box(_weight,Vector3(.813*s,.008,.003),Vector3(.017,.018,.015),"brass",.002)

func _chain(c:Craft):
	# All sixteen sections are identical; bake the two materials once.
	_cord_form=c.part(self,"LinkPattern")
	c.cyl(_cord_form,Vector3(0,-RUN_HEIGHT*.5,0),.00112,RUN_HEIGHT+.001,"thread_cord",6)
	for j in LINKS:
		c.egg(_cord_form,Vector3(0,-BEAD*(j+.5),0),Vector3.ONE*.00331,"beads",7,5)
	var end:=Vector3(GUIDE_X,GUIDE_Y-RUNS*RUN_HEIGHT,GUIDE_Z)
	c.box(self,end,Vector3(.043,.047,.015),"oak",.006)
	c.box(self,end+CY*.014,Vector3(.046,.008,.017),"brass",.002)
	c.egg(self,end-CY*.031,Vector3(.015,.021,.010),"cherry",12,7)
	c.cyl(self,end-CY*.048,.011,.006,"brass",12)

func _finish_chain():
	var pattern:Mesh=(_cord_form.get_child(0) as MeshInstance3D).mesh
	_cord_form.free()
	_cord_form=null
	if DisplayServer.get_name()=="headless":
		# The dummy rendering server discards MultiMesh transforms. Keep
		# exactly the same geometry and poses readable in a headless replay.
		for i in 2*RUNS:
			var link:=MeshInstance3D.new()
			link.name="Loop%02d"%i
			link.mesh=pattern
			add_child(link)
			_loops.append(link)
	else:
		_strand=MultiMesh.new()
		_strand.transform_format=MultiMesh.TRANSFORM_3D
		_strand.mesh=pattern
		_strand.instance_count=2*RUNS
		_strand.custom_aabb=AABB(Vector3(GUIDE_X-.025,GUIDE_Y-RUN_HEIGHT*RUNS-.013,GUIDE_Z-.011),Vector3(.050,RUN_HEIGHT*RUNS+.026,.041))
		var chain:=MultiMeshInstance3D.new()
		chain.name="BeadChain"
		chain.multimesh=_strand
		add_child(chain)

func get_apt_station() -> Dictionary:
	return {
		"id":ID,"kind":"curtain","approach":to_global(APPROACH),
		"target":to_global(TARGET),"targets":[to_global(TARGET),to_global(CHAIN)],"radius":1.55,
		"moving":moving,"closed":closed,"amount":amount,"duration":DURATION,
		"label":"Поднять блэкаут • Кухня" if closed else "Опустить блэкаут • Кухня"
	}

func apt_interact(player:Node,id:String=ID) -> bool:
	if id!=ID or moving:
		return false
	closed=not closed
	moving=true
	_time=0.
	if is_instance_valid(player) and player.has_method("sound_effect"):
		player.call("sound_effect","curtain",to_global(CHAIN),-1.,.73)
	set_physics_process(true)
	return true

func _u(t:float) -> float:
	return smoothstep(.13,.94,t) if t<1.10 else smoothstep(1.24,2.05,t)

func curtain_grip(t:float,lowering:bool) -> Vector3:
	var u:=_u(t)
	return to_global(Vector3(GUIDE_X+(-.017 if lowering else .017),1.585-PULL*u,GUIDE_Z+.018*sin(PI*u)))

func _physics_process(delta:float):
	if not moving:
		return
	_time=minf(_time+delta,DURATION)
	_positions(_time)
	if _time+.00001>=DURATION:
		moving=false
		set_physics_process(false)
	if not is_instance_valid(_light):
		_light=get_node_or_null("../../Lighting")
	if is_instance_valid(_light) and _light.has_method("set_curtain"):
		_light.call("set_curtain","kitchen",amount)

func _curve(y:float,handle:Vector3) -> float:
	if y>handle.y:
		return lerpf(handle.z,GUIDE_Z,smoothstep(handle.y,GUIDE_Y,y))
	return lerpf(GUIDE_Z,handle.z,smoothstep(GUIDE_Y-RUN_HEIGHT*RUNS,handle.y,y))

func _positions(t:float):
	# Two separate pulls with a re-grip in the middle; a little compliance
	# in the clutch is most visible at the end of the first pull.
	var progress:=.5*(smoothstep(.13,.94,t)+smoothstep(1.24,2.05,t))
	var settle:=smoothstep(.88,1.23,t)
	var end:=smoothstep(2.04,DURATION,t)
	var slip:=.0042*sin(TAU*settle)*(1.-settle)-.0018*sin(PI*end)
	var fraction:=clampf(progress+slip,0.,1.)
	amount=fraction if closed else 1.-fraction
	if not moving:
		amount=1. if closed else 0.
	var drop:=lerpf(OPEN,CLOSED,amount)
	var bow:=sin(PI*_u(t))
	_weight.position=Vector3(MIDDLE,drop,Z+.0019*bow)
	_roller.rotation.x=-(OPEN-drop)/.04033
	var radius:=sqrt(lerpf(.046*.046,.035*.035,amount))
	_roller.scale=Vector3(1.,radius/.046,radius/.046)
	for i in STRIPS:
		var strip:=_strips[i]
		var y:=drop+i*STRIP_H
		var length:=clampf(TOP-y,0.,STRIP_H)
		strip.visible=length>.00001
		strip.position=Vector3(MIDDLE,y,Z)
		strip.scale.y=maxf(.0001,length/STRIP_H)
	if not moving:
		progress=0.
	var grip:=to_local(curtain_grip(t,closed))
	var feed:=fposmod(progress*2.*PULL+.5*BEAD,BEAD)-.5*BEAD
	for s in 2:
		var active:=s==(0 if closed else 1)
		var xx:float=GUIDE_X+(.017 if s else -.017)
		for i in RUNS:
			var index:=s*RUNS+i
			var y:=GUIDE_Y-i*RUN_HEIGHT+(-feed if active else feed)
			var z:=_curve(y,grip) if active else GUIDE_Z
			var z_end:=_curve(y-RUN_HEIGHT,grip) if active else GUIDE_Z
			var frame:=Basis(CX,atan2(z-z_end,RUN_HEIGHT))
			frame.y*=Vector2(RUN_HEIGHT,z-z_end).length()/RUN_HEIGHT
			var pose:=Transform3D(frame,Vector3(xx,y,z))
			if _strand:
				_strand.set_instance_transform(index,pose)
			else:
				_loops[index].transform=pose


func restore_stop(value:bool) -> void:
	closed=value
	moving=false
	_time=DURATION
	_positions(_time)
	set_physics_process(false)
	_light=get_node_or_null("../../Lighting")
	if is_instance_valid(_light) and _light.has_method("set_curtain"):
		_light.call("set_curtain","kitchen",amount)
