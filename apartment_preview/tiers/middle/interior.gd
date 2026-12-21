extends Node3D
## Architectural decoration only. Working bed, desk, PC, kitchen and
## windows are attached by the canonical scene adapters, never duplicated.
const Meshes:=preload("res://apartment_preview/tiers/middle/dress.gd")
const Palette:=preload("res://apartment_preview/tiers/middle/middle_palette.gd")
var palette:Palette=Palette.new()
var builder:Meshes=Meshes.new()

func _ready() -> void:
	builder.assemble(self,palette,"MiddleFurnishings",20170924)
	preload("res://apartment_preview/shell/mirror.gd").mount(self,Vector3(4.939,1.544,2.605),Vector2(.556,.526))
	set_sconce(false)

func set_sconce(enabled:bool) -> void:
	palette.get_surface("bulb").emission_energy_multiplier=1.36 if enabled else 0.
