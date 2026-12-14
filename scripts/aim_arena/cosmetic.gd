extends Node3D
## Decorative game silhouettes, not physical objects. Only the coloured
## shell receives inventory artwork. Never retrieve a remote catalog image
## or equip a skin just because it happens to be in somebody's inventory.
const Geo = preload("res://scripts/aim_arena/geometry.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")

const MODES := ["PISTOL", "RIFLE", "AWP"]

# Profiles are graphic outlines in a common 2D design plane. The two sides
# of the relief share UV space for a single artist-authored wrap.
const PROFILE := {
	"PISTOL": [-42,9, -38,24, -23,27, -18,34, 69,34, 73,29, 73,13, 61,10, 58,6, 8,6, -6,-8, -13,-42, -50,-40, -48,-30, -37,2],
	"RIFLE": [-149,26, -137,24, -98,31, -68,26, -55,28, -48,35, 29,35, 34,29, 49,30, 55,25, 115,24, 126,20, 167,20, 167,10, 119,10, 107,5, 65,4, 57,0, 29,0, 39,-32, 54,-46, 28,-57, 14,-42, 4,-6, -17,-7, -29,-35, -48,-29, -39,0, -89,4, -138,-18, -150,-17],
	"AWP": [-146,31, -68,30, -44,24, -26,26, -21,41, -48,42, -48,60, -26,60, -20,55, 37,55, 53,65, 77,65, 77,38, 53,38, 38,44, 34,30, 89,30, 97,25, 196,25, 203,27, 216,27, 216,16, 200,15, 195,17, 107,17, 84,6, 41,1, 34,-20, 8,-21, 5,-3, -23,-7, -31,-31, -50,-26, -43,2, -74,1, -128,-16, -146,-16]
}
const WRAP := {
	"PISTOL": [-37,15, -29,30, 65,30, 70,16, 24,13, -31,13],
	"RIFLE": [-141,21, -98,27, -65,19, -46,29, 26,30, 54,21, 108,21, 104,10, 57,7, 28,10, 5,0, -44,8, -97,10, -141,-10],
	"AWP": [-140,26, -72,26, -40,18, 83,26, 94,20, 81,11, 34,6, -18,2, -46,9, -76,8, -140,-11]
}
const FINISH := {"PISTOL": Color("#535d63"), "RIFLE": Color("#835638"), "AWP": Color("#607049")}

var mode := ""
var shell: MeshInstance3D
var edge: MeshInstance3D
var flash := Vector3.ZERO
var _team := Color.WHITE
var _selection: Dictionary = {}
var _surfaces: Dictionary = {}
# Optional arena pool of immutable geometry only. Color is part of the mesh:
# vertex tints may not be shared between different uniforms.
var _shapes_by_class := {}

func _piece_from_mesh(shape: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


static func _design(coords: Array) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		outline.append(Vector2(coords[i], coords[i + 1]) * 0.0026)
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	return outline


func show_class(value: String, team: Color) -> void:
	var next := value if value in MODES else "RIFLE"
	if mode == next:
		return
	if edge:
		edge.visible = false
		shell.visible = false
	mode = next
	_team = team
	var variants: Dictionary = _shapes_by_class.get(mode, {})
	if not _surfaces.has(mode) and variants.has(team):
		var shapes: Array = variants[team]
		_surfaces[mode] = [_piece_from_mesh(shapes[0]), _piece_from_mesh(shapes[1]), shapes[2]]
	if not _surfaces.has(mode):
		var outline := _design(PROFILE[mode])
		var panel := _design(WRAP[mode])
		var bounds := Rect2(panel[0], Vector2.ZERO)
		for point in panel:
			bounds = bounds.expand(point)
		var base := Geo.new()
		base.relief(outline, 0.027, Color("#25282b"), bounds)
		var deco := Geo.new()
		deco.relief(panel, 0.029, Color.WHITE, bounds)
		for s in [-1, 1]:
			var z: float = s * 0.031
			var x := bounds.position.x
			var length := bounds.size.x
			var top := 0.068 if mode == "PISTOL" else 0.053
			base.box(Vector3(x + length * 0.51,top,z), Vector3(length * 0.89,0.004,0.002), Color("#9ea4a3"))
			if mode != "PISTOL":
				base.box(Vector3(x + length * 0.43,0.032,z), Vector3(length * 0.25,0.040,0.004), Color("#272a2a"))
				if mode == "AWP":
					base.box(Vector3(0.048,0.132,z), Vector3(0.087,0.022,0.004), Color("#454944"))
					base.box(Vector3(0.169,0.149,z), Vector3(0.046,0.007,0.004), Color("#757674"))
				else:
					for k in 6:
						base.box(Vector3(0.129+k*0.022,0.036,z), Vector3(0.011,0.013,0.004), Color("#252424"))
			for k in 4:
				base.box(Vector3(x + length * 0.14 + k * 0.009,top-0.017,z), Vector3(0.004,0.021,0.005), Color("#16181b"), Basis(Vector3.BACK,-0.23))
			base.box(Vector3(x + length * 0.68,top-0.017,z),Vector3(0.018,0.009,0.003), _team)
		_surfaces[mode] = [base.attach(self,"chrome"), deco.attach(self,"metal"), Vector3(0.19,0.055,0.0) if mode == "PISTOL" else Vector3(0.561,0.056,0.0) if mode == "AWP" else Vector3(0.434,0.037,0.0)]
		var parts: Array = _surfaces[mode]
		variants[team] = [parts[0].mesh, parts[1].mesh, parts[2]]
		_shapes_by_class[mode] = variants
	edge = _surfaces[mode][0]
	shell = _surfaces[mode][1]
	flash = _surfaces[mode][2]
	edge.visible = true
	shell.visible = true
	_apply_finish()


# Hook for an explicitly selected owned cosmetic. A local, approved UV
# texture must be registered for that id; a rarity colour is not a skin.
# No selection in legacy sessions, so both players keep the base finish.
func select_owned(weapon_id: String, selected_id: String, owned_ids: Array, wraps: Dictionary) -> bool:
	_selection.clear()
	if not selected_id.is_empty() and selected_id in owned_ids and wraps.get(selected_id) is Texture2D:
		for item: Dictionary in Catalog.ITEMS:
			if item.id != selected_id or item.weapon != weapon_id:
				continue
			var slot := str(item.kind).to_upper()
			if slot in MODES:
				_selection[slot] = wraps[selected_id]
			break
	if shell:
		_apply_finish()
	return not _selection.is_empty()


func _apply_finish() -> void:
	var finish := StandardMaterial3D.new()
	finish.roughness = 0.48
	finish.metallic = 0.22
	finish.metallic_specular = 0.37
	if _selection.has(mode):
		finish.albedo_texture = _selection[mode]
	else:
		finish.albedo_color = FINISH[mode]
	shell.set_surface_override_material(0, finish)
