extends Node3D
## Only the reflected camera sees the face. The sweater, hands and feet
## are shared with the eye camera, so gestures always match.
const MODEL = preload("res://apartment_preview/player/portrait.glb")
const LAYER := 1 << 17
var head:Node3D
var face:MeshInstance3D
var headset:MeshInstance3D
var desk_frame := Transform3D.IDENTITY
var hanger := false
var rest := Transform3D.IDENTITY
var hold := 0.
var grip := Transform3D.IDENTITY
var neck:MeshInstance3D
var eyes:Array[MeshInstance3D]=[]

var turn:=0.0
var pitch:=0.0
var first:=true

func _ready() -> void:
	head=MODEL.instantiate()
	add_child(head)
	for part:MeshInstance3D in head.find_children("*","MeshInstance3D",true,false):
		part.layers=LAYER
		if part.name=="Neck":
			neck=part
			neck.top_level=true
			if RenderingServer.get_current_rendering_method()=="forward_plus":
				var throat := part.get_active_material(0).duplicate() as StandardMaterial3D
				throat.albedo_color=Color("f8e6db")
				neck.material_override=throat
		if part.name=="Face":
			face=part
			if RenderingServer.get_current_rendering_method()=="forward_plus":
				var skin_mat := part.get_active_material(0).duplicate() as StandardMaterial3D
				skin_mat.albedo_color=Color("e5c4b0")
				face.material_override=skin_mat
		if part.name=="Headset":
			headset=part
			preload("res://apartment_preview/room/accessory_remodel.gd").headset(headset)
			headset.top_level=true
			headset.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part.name.begins_with("Eye") or part.name.begins_with("Iris"):
			eyes.append(part)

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
	var origin:=collar+spine*.085+orientation.y*.049-orientation.z*.030
	origin=origin.lerp(collar+Vector3.UP*.078+Basis(Vector3.UP,body_yaw).z*.107,recline)
	head.transform=Transform3D(orientation*Basis(Vector3.UP,PI)*1.17,origin)
	var base:=collar-spine*.024
	var top:=origin+orientation*Vector3(0,-.039,.017)
	var axis:=top-base
	var right:=axis.cross(orientation.z).normalized()
	if right.length_squared()>.5:
		# The neck mesh spans 10 cm in bind space.
		neck.global_transform=global_transform*Transform3D(Basis(right,axis*10.,right.cross(axis).normalized()),(top+base)*.5)
	var phase:=fposmod(time,7.3)
	var blink:=minf(absf(phase-3.1),absf(phase-6.94))
	var openness:=smoothstep(.012,.098,blink)*(1.-smoothstep(.86,1.,recline))
	face.set_blend_shape_value(0,1.-openness)
	# Hold a fixation between short glances. Keep the pupils behind the lids.
	var glance:=.00085*(smoothstep(1.48,1.56,phase)-smoothstep(2.18,2.25,phase))
	glance-=.00068*(smoothstep(4.66,4.74,phase)-smoothstep(5.23,5.30,phase))
	var dx:=clampf(.012*wrapf(angles.y-turn,-PI,PI)+glance,-.00125,.00125)
	var dy:=clampf(.009*(angles.x-pitch),-.00061,.00061)
	for part in eyes:
		part.visible=openness>.13
		# Rotate the white and iris together around the centre of each eye.
		# The eyelid morph supplies the blink without flattening the eyeball.
		var side := -1. if part.name.ends_with("Left") else 1.
		var pivot := Vector3(.02795*side,-.00020,.05180)
		var gaze := Basis.from_euler(Vector3(-dy,dx,0.)/.014)
		part.transform=Transform3D(gaze,pivot-gaze*pivot)

# Play the same contact path in reverse when sitting down. The cups
# clear the hair before the band rotates flat against the desktop.
func accessories(seated:bool, phase:String, progress:float) -> void:
	var t := 0. if seated else 1.
	if phase=="headset_off": t=progress
	if phase=="headset_on": t=1.-progress
	var worn := head.global_transform
	var facing := Basis(Vector3.UP,PI*.5)
	if hanger:
		rest = desk_frame*preload("res://apartment_preview/room/headset_mount.gd").hanging_pose()
	else:
		rest = desk_frame*Transform3D(facing*Basis(Vector3.RIGHT,-PI*.5)*1.17,Vector3(.595,.803,.537))
	var lift := smoothstep(.225,.43,t)
	var travel := smoothstep(.36,.79,t)
	var raised := worn.origin + desk_frame.basis*Vector3(-.052,.172,-.028)*lift
	var pose := worn.interpolate_with(rest,travel)
	var reach := -.125 if hanger else -.33
	pose.origin = raised.bezier_interpolate(raised+desk_frame.basis*Vector3(reach,.012,-.19),rest.origin+desk_frame.basis*Vector3(.038,.19,.015),rest.origin,travel)
	headset.global_transform=pose
	headset.layers=LAYER if t<.46 else 1<<18
	hold=smoothstep(.0,.225,t)*(1.-smoothstep(.79,1.,t))
	var palm := Basis(Vector3.BACK,Vector3.LEFT,Vector3.DOWN)
	grip=Transform3D(pose.basis.orthonormalized()*palm,pose*Vector3(-.124,-.089,.009))
