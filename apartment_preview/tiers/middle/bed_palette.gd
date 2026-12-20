extends "res://apartment_preview/tiers/middle/workstation_materials.gd"
## Replace the checked starter duvet and ticking with the new quilt.
## The surface IDs remain the same for the canonical eight-pressure rig.
func get_surface(id:String) -> StandardMaterial3D:
	match id:
		"plaid": return own_palette.get_surface("quilt")
		"linen": return own_palette.get_surface("linen")
		"cotton": return own_palette.get_surface("cloth")
	return super.get_surface(id)
