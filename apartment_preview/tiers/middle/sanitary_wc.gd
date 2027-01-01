extends Node3D
## The compact middle bathroom formerly had a basin and shower, but no WC.
## Fit the new wall-hung visual fixture inside the unused rear alcove.
## The door and shower opening remain unchanged.
const PATH := "res://apartment_preview/assets/photoreal/fixtures/middle_wc.glb"
func _ready() -> void:
	if not ResourceLoader.exists(PATH,"PackedScene"):return
	var scene:=ResourceLoader.load(PATH,"PackedScene") as PackedScene
	if scene==null:return
	var visual:=scene.instantiate() as Node3D
	if visual==null:return
	if visual.find_child("WCCeramic",true,false)==null or visual.find_child("WCLid",true,false)==null:
		visual.free()
		return
	visual.name="CompactWCVisual"
	add_child(visual)
	var solid:=StaticBody3D.new()
	solid.name="MiddleWCBody"
	solid.position=Vector3(0,-.098,.058)
	var shape:=CollisionShape3D.new()
	var bounds:=BoxShape3D.new()
	bounds.size=Vector3(.357,.315,.478)
	shape.shape=bounds
	solid.add_child(shape)
	add_child(solid)
