extends Node3D
const Store:=preload("res://scripts/pc_store.gd")
func _ready():
	# Match the initial ApartmentWorld render budget used by career_room.gd.
	get_viewport().msaa_3d=Viewport.MSAA_2X
	var apt=preload("res://apartment_preview/main.tscn").instantiate()
	var gear={}
	for key in Store.PACKAGE_ITEMS:gear[key]=1
	apt.set_meta("pc_setup",gear)
	var fps:bool="--fps" in OS.get_cmdline_user_args()
	if fps:apt.get_node("Player").set_tier_spawn(Vector3(1.69,0,2.035),Vector3(.514,.909,1.02))
	else:
		apt.get_node("Player").free()
		apt.get_node("Work").free()
	add_child(apt)
	if "--day" in OS.get_cmdline_user_args() or "--chair" in OS.get_cmdline_user_args() or "--tower" in OS.get_cmdline_user_args():
		var street=apt.get_node_or_null("Lighting/Street")
		if street:street.set_clock_minute(720)
	var room=apt.get_node("Room/HighWorkstation")
	room.set_pc_power(true)
	room.advance_pc(3.)
	room.set_seated_weight(0.)
	if fps:return
	var cam:=Camera3D.new()
	add_child(cam)
	cam.fov=44
	cam.position=Vector3(1.935,1.635,2.35)
	cam.look_at(Vector3(.635,.835,1.003))
	if "--close" in OS.get_cmdline_user_args():
		cam.position=Vector3(1.59,1.383,1.475)
		cam.look_at(Vector3(.44,.974,1.063))
		cam.fov=40
	if "--chair" in OS.get_cmdline_user_args():
		cam.position=Vector3(1.95,1.31,1.78)
		cam.look_at(Vector3(1.176,.788,.584))
		cam.fov=36
	if "--tower" in OS.get_cmdline_user_args():
		cam.position=Vector3(1.37,1.387,1.247)
		cam.look_at(Vector3(.528,1.057,.487))
		cam.fov=33
	cam.make_current()
