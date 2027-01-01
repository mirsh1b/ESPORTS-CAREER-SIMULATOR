extends Node3D
## Architectural decoration only. Working bed, desk, PC, kitchen and
## windows are attached by the canonical scene adapters, never duplicated.
const Meshes:=preload("res://apartment_preview/tiers/middle/dress.gd")
const Palette:=preload("res://apartment_preview/tiers/middle/middle_palette.gd")
const WallFixtures := preload("res://apartment_preview/art/wall_fixtures.gd")
var palette:Palette=Palette.new()
var builder:Meshes=Meshes.new()

func _ready() -> void:
	builder.authored_sconce=WallFixtures.mount_sconce(self,"middle_reading_sconce",Vector3(1.655,1.31,4.105),palette.get_surface("bulb"))
	builder.assemble(self,palette,"MiddleFurnishings",20170924)
	var wc:=preload("res://apartment_preview/tiers/middle/sanitary_wc.gd").new()
	wc.name="MiddleSanitaryWC"
	wc.position=Vector3(4.51,.44,3.855)
	add_child(wc)
	_add_mixer()
	preload("res://apartment_preview/shell/mirror.gd").mount(self,Vector3(4.939,1.544,2.605),Vector2(.556,.526))
	set_sconce(false)

func set_sconce(enabled:bool) -> void:
	palette.get_surface("bulb").emission_energy_multiplier=1.36 if enabled else 0.


func _add_mixer()->void:
	const PATH:="res://apartment_preview/assets/photoreal/fixtures/middle_thermostatic_mixer.glb"
	if not ResourceLoader.exists(PATH,"PackedScene"):return
	var scene:=ResourceLoader.load(PATH,"PackedScene") as PackedScene
	if scene==null:return
	var visual:=scene.instantiate() as Node3D
	if visual==null:return
	if visual.find_child("MiddleMixerBody",true,false)==null:
		visual.free()
		return
	visual.name="MiddleThermostaticMixer"
	visual.position=Vector3(5.568,.992,3.691)
	add_child(visual)
