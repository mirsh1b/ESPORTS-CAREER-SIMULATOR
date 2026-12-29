extends Node3D
## Only the reflected camera sees the face. The sweater, hands and feet
## are shared with the eye camera, so gestures always match.
const MODEL = preload("res://apartment_preview/player/portrait.glb")
const LAYER := 1 << 17
var head:Node3D
var neck:MeshInstance3D
var eyes:Array[MeshInstance3D]=[]
var irises:Array[MeshInstance3D]=[]
var turn:=0.0
var pitch:=0.0
var first:=true

func _ready() -> void:
	head=MODEL.instantiate()
	add_child(head)
	for part:MeshInstance3D in head.find_children("*","MeshInstance3D",true,false):
		part.layers=LAYER
		if part.name.begins_with("Eye"): eyes.append(part)
		if part.name.begins_with("Iris"):
			eyes.append(part)
			irises.append(part)
	var skin:=StandardMaterial3D.new()
	skin.albedo_color=Color("c68a6e")
	skin.roughness=.68
	var tube:=CylinderMesh.new()
	tube.top_radius=.051
	tube.bottom_radius=.064
	tube.height=1.
	tube.material=skin
	neck=MeshInstance3D.new()
	neck.mesh=tube
	neck.layers=LAYER
	add_child(neck)

func follow(collar:Vector3, spine:Vector3, angles:Vector3, time:float, delta:float, recline:float=0., body_yaw:float=0.) -> void:
	# Eyes lead a turn. Damp the skull independently of the view so the
	# player's input stays immediate even at low frame rates.
	var weight:=1. if first else 1.-exp(-18.*maxf(0.,delta))
	first=false
	turn=lerp_angle(turn,angles.y,weight)
	pitch=lerpf(pitch,clampf(angles.x*.76,-.85,.78),weight)
	var yaw:=body_yaw+clampf(wrapf(turn-body_yaw,-PI,PI),-1.10,1.10)
	var orientation:=Basis.from_euler(Vector3(pitch,yaw,angles.z))
	# When lying down, the skull rests on the pillow even when the
	# player looks down their body. Keep the throat attached to the chest.
	var head_yaw:=body_yaw+.24*wrapf(turn-body_yaw,-PI,PI)
	var supported:=Basis.from_euler(Vector3(1.27+angles.x*.12,head_yaw,angles.z))
	orientation=orientation.slerp(supported,recline)
	# Anchor the skull to the spine instead of stretching the neck to
	# follow the first-person camera during a deep forward lean.
	var origin:=collar+spine*.095+orientation.y*.056-orientation.z*.023
	origin=origin.lerp(collar+Vector3.UP*.096+Basis(Vector3.UP,body_yaw).z*.163,recline)
	head.transform=Transform3D(orientation*Basis(Vector3.UP,PI)*1.17,origin)
	var base:=collar-spine*.016
	var top:=origin+orientation*Vector3(0,-.045,.017)
	var axis:=top-base
	var right:=axis.cross(orientation.z).normalized()
	if right.length_squared()>.5:
		neck.transform=Transform3D(Basis(right,axis,right.cross(axis).normalized()),(top+base)*.5)
	var phase:=fposmod(time,7.3)
	var blink:=minf(absf(phase-3.1),absf(phase-6.94))
	var openness:=smoothstep(.012,.098,blink)
	var glance:=.0009*sin(time*1.72)+.00045*sin(time*3.13)
	var dx:=clampf(.012*wrapf(angles.y-turn,-PI,PI)+glance,-.003,.003)
	var dy:=clampf(.009*(angles.x-pitch),-.0017,.0017)
	for part in eyes:
		part.scale.y=lerpf(.04,1.,openness)
	for iris in irises:
		iris.position=Vector3(dx,dy*openness,.0)
