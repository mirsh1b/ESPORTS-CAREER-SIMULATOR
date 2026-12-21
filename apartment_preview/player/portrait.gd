extends Node3D
## Only the reflected camera sees the face. The sweater, hands and feet
## are shared with the eye camera, so gestures always match.
const MODEL = preload("res://apartment_preview/player/portrait.glb")
const LAYER := 1 << 17
var head:Node3D
var neck:=MeshInstance3D.new()
var eyes:Array[MeshInstance3D]=[]
var turn:=0.0
var pitch:=0.0
var first:=true

func _ready() -> void:
	head=MODEL.instantiate()
	add_child(head)
	for part:MeshInstance3D in head.find_children("*","MeshInstance3D",true,false):
		part.layers=LAYER
		if part.name.begins_with("Eye"): eyes.append(part)
	var skin:=StandardMaterial3D.new()
	skin.albedo_color=Color("c68a6e")
	skin.roughness=.68
	var tube:=CylinderMesh.new()
	tube.top_radius=.051
	tube.bottom_radius=.064
	tube.height=1.
	tube.material=skin
	neck.mesh=tube
	neck.layers=LAYER
	add_child(neck)

func follow(collar:Vector3, eye:Vector3, angles:Vector3, time:float, delta:float) -> void:
	# Eyes lead a turn. Damp the skull independently of the view so the
	# player's input stays immediate even at low frame rates.
	var weight:=1. if first else 1.-exp(-18.*maxf(0.,delta))
	first=false
	turn=lerp_angle(turn,angles.y,weight)
	pitch=lerpf(pitch,clampf(angles.x*.76,-.85,.78),weight)
	var orientation:=Basis.from_euler(Vector3(pitch,turn,angles.z))
	var origin:=eye+orientation.z*.078-Vector3.UP*.009
	head.transform=Transform3D(orientation*Basis(Vector3.UP,PI)*1.17,origin)
	var base:=collar+Vector3.UP*.012
	var top:=origin+orientation*Vector3(0,-.045,.017)
	var axis:=top-base
	var right:=axis.cross(orientation.z).normalized()
	if right.length_squared()>.5:
		neck.transform=Transform3D(Basis(right,axis,right.cross(axis).normalized()),(top+base)*.5)
	var phase:=fposmod(time,7.3)
	var blink:=minf(absf(phase-3.1),absf(phase-6.94))
	for part in eyes:
		part.scale.y=lerpf(.04,1.,smoothstep(.012,.098,blink))
