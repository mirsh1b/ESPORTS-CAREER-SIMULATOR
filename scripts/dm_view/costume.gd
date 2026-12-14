extends "res://scripts/aim_arena/cosmetic.gd"

# Inventory keys, presentation family, lacquer colour, enamel, graphic edition.
# Same projected UV shell as the duel view. No catalogue images, purchases or
# implicit inventory selection: a future caller must provide an owned material.
const LOOK := {
	"AK-47":["RIFLE",0x82482aff,0xd19352ff,0],
	"M4A1-S":["RIFLE",0x43575aff,0x93bdb8ff,1],
	"M4A4":["RIFLE",0x485039ff,0xb2ba82ff,2],
	"AWP":["AWP",0x566540ff,0xc0ad68ff,3],
	"Desert Eagle":["PISTOL",0xb4b6b9ff,0x52575dff,4],
	"USP-S":["PISTOL",0x383c46ff,0xc3b692ff,5],
	"Glock-18":["PISTOL",0x695949ff,0x927c66ff,6]
}
var weapon_id := ""
var _inlay: MeshInstance3D
var _editions := {}
var _inlay_meshes := {}

# Same lifetime as this DM space; keep nodes, finish overrides and ownership local.
func share_meshes(pool: Dictionary) -> void:
	if not pool.has(&"cosmetic_shapes"):
		pool[&"cosmetic_shapes"] = {}
	if not pool.has(&"cosmetic_inlays"):
		pool[&"cosmetic_inlays"] = {}
	_shapes_by_class = pool[&"cosmetic_shapes"]
	_inlay_meshes = pool[&"cosmetic_inlays"]

func dress(weapon: String, accent: Color) -> void:
	if weapon_id == weapon: return
	weapon_id = weapon
	var look: Array = LOOK.get(weapon,["RIFLE",0x51616aff,0xa4a8aaff,7])
	_selection.clear()
	if mode == look[0]:
		_apply_finish()
	else:
		show_class(look[0],accent) # Already applies our finish on a class change.
	if _inlay: _inlay.visible = false
	var edition := int(look[3])
	if not _editions.has(weapon) and _inlay_meshes.has(edition):
		_editions[weapon] = _piece_from_mesh(_inlay_meshes[edition])
	if not _editions.has(weapon):
		var g := Geo.new()
		var size := 0.49 if mode == "PISTOL" else 1.0
		var accent_color := Color.hex(int(look[2]))
		for side in [-1,1]:
			var icon := Vector3(-0.038*size,0.054,side*0.032)
			for j in 2+edition%3:
				var p := icon+Vector3(j*0.014*size,0,0)
				g.box(p,Vector3(0.007*size,0.026,0.004),accent_color,Basis(Vector3.BACK,-0.39))
			var band := Vector3(0.072*size,0.052,side*0.032)
			g.box(band,Vector3(0.075*size,0.011,0.004),accent_color.darkened(0.42))
			g.box(band+Vector3.UP*0.018,Vector3(0.068*size,0.004,0.004),accent_color)
			for i in 3:
				g.box(band+Vector3(0.014*i*size,0.003,side*0.002),Vector3(0.003,0.011,0.002),Color("#282d32"))
		_editions[weapon] = g.attach(self,"chrome")
		_inlay_meshes[edition] = _editions[weapon].mesh
	_inlay = _editions[weapon]
	_inlay.visible = true

func apply_costume(selected_id: String, owned_ids: Array, wraps: Dictionary) -> bool:
	return select_owned(weapon_id,selected_id,owned_ids,wraps)

func _apply_finish() -> void:
	super._apply_finish()
	if not _selection.has(mode) and LOOK.has(weapon_id):
		var lacquer := shell.get_surface_override_material(0) as StandardMaterial3D
		lacquer.albedo_color = Color.hex(int(LOOK[weapon_id][1]))
		lacquer.roughness = 0.34
		lacquer.metallic = 0.26
