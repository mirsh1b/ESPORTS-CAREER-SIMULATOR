extends Node3D
## Middle architecture is native and owns no career state or other tier.
const P := preload("res://apartment_preview/tiers/middle/plan.gd")
const Palette := preload("res://apartment_preview/tiers/middle/middle_palette.gd")
const Architecture := preload("res://apartment_preview/tiers/middle/architecture.gd")
@export var preview_window_fixtures := false
var palette: Palette = Palette.new()
var builder: Architecture = Architecture.new()

func _ready() -> void:
	set_meta("floor",9)
	set_meta("footprint_m2",P.area_upper_bound())
	set_meta("facade_inward",Vector3.BACK)
	builder.install_preview_windows=preview_window_fixtures
	builder.assemble(self,palette,"MiddleBase",50502026)

func get_window_descriptors() -> Dictionary:
	return P.windows()

func get_floor_area_bound() -> float:
	return P.area_upper_bound()
