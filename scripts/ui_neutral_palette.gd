extends RefCounted
# Presentation only. Dark neutral UI surfaces become navy; never recolor
# light text, rarity/rank accents, warm brand colors or translucent overlays.
static func surface(value: Color) -> Color:
	if value.a<0.95: return value
	var high := maxf(value.r,maxf(value.g,value.b))
	var low := minf(value.r,minf(value.g,value.b))
	if high>0.38 or high-low>0.028: return value
	var navy := Color("#090e19").lerp(Color("#2f4461"),clampf(high/0.38,0.0,1.0))
	navy.a=value.a
	return navy

# Recolor only explicit flat UI surfaces. Do not mutate shared engine styles.
static func recolored(source: StyleBoxFlat) -> StyleBoxFlat:
	var fill := surface(source.bg_color)
	var edge := surface(source.border_color)
	if fill==source.bg_color and edge==source.border_color: return source
	var copy := source.duplicate() as StyleBoxFlat
	copy.bg_color=fill
	copy.border_color=edge
	return copy

# Applied only at theme construction, never as a per-frame tree walk.
static func finish_theme(theme: Theme) -> void:
	for kind in theme.get_type_list():
		for key in theme.get_stylebox_list(kind):
			var source := theme.get_stylebox(key,kind) as StyleBoxFlat
			if source==null: continue
			var copy := recolored(source)
			if copy!=source: theme.set_stylebox(key,kind,copy)


# FACEIT is a separate site: do not run its graphite surfaces through the
# career navy conversion. Preserve warm, red, green and purple state accents.
const FACEIT_BG := Color("#121212")
const FACEIT_PANEL := Color("#1b1b1b")
const FACEIT_RAISED := Color("#252525")
const FACEIT_LINE := Color("#393939")
const FACEIT_ORANGE := Color("#ff5500")
const FACEIT_TEXT := Color("#f0f0f0")
const FACEIT_MUTED := Color("#a9a9a9")

static func faceit_surface(value: Color) -> Color:
	if value.a<0.95: return value
	var hi := maxf(value.r,maxf(value.g,value.b))
	var lo := minf(value.r,minf(value.g,value.b))
	# Only dark cool UI chrome. Saturated team/rarity accents remain intact.
	if hi>0.54 or hi-lo<0.025 or value.b<value.r+0.025 or value.b<value.g*0.88: return value
	if value.r>value.g+0.035: return value
	var v := clampf(value.get_luminance()*0.92+0.014,0.055,0.38)
	return Color(v,v,v,value.a)

static func faceit_ink(value: Color) -> Color:
	if value.a<0.95: return value
	var hi := maxf(value.r,maxf(value.g,value.b))
	var lo := minf(value.r,minf(value.g,value.b))
	if hi>=0.50 and hi-lo<=0.24 and value.b>=value.r+0.025 and value.b>=value.g:
		var v := value.get_luminance()
		return Color(v,v,v,value.a)
	return value

static func faceit_flat(source: StyleBoxFlat) -> StyleBoxFlat:
	var fill := faceit_surface(source.bg_color)
	var edge := faceit_surface(source.border_color)
	if fill==source.bg_color and edge==source.border_color: return source
	var copy := source.duplicate() as StyleBoxFlat
	copy.bg_color=fill
	copy.border_color=edge
	return copy

static func finish_faceit_theme(theme: Theme) -> void:
	for kind in theme.get_type_list():
		for key in theme.get_stylebox_list(kind):
			var source := theme.get_stylebox(key,kind) as StyleBoxFlat
			if source==null: continue
			var copy := faceit_flat(source)
			if copy!=source: theme.set_stylebox(key,kind,copy)
		for key in theme.get_color_list(kind):
			var old := theme.get_color(key,kind)
			var ink := faceit_ink(old)
			if old!=ink: theme.set_color(key,kind,ink)

# Godot 4.8 lists the built-in theme override names by native class.
# Cache names only, never actual styles, colors or control references.
# A script can contribute per-instance properties: inspect it independently.
static var _faceit_native_keys: Dictionary = {}

static func _faceit_override_keys(control: Control) -> Array:
	var native := control.get_script()==null
	var kind := control.get_class()
	if native and _faceit_native_keys.has(kind): return _faceit_native_keys[kind]
	var styles: Array[StringName] = []
	var colors: Array[StringName] = []
	for property in control.get_property_list():
		var key := str(property["name"])
		if key.begins_with("theme_override_styles/"):
			styles.append(StringName(key.get_slice("/",1)))
		elif key.begins_with("theme_override_colors/"):
			colors.append(StringName(key.get_slice("/",1)))
	var names := [styles,colors]
	if native: _faceit_native_keys[kind] = names
	return names

# Compatibility pass for legacy component-local overrides. Only invoked on
# FACEIT page construction or explicit dialog construction; no frame polling.
# Duplicate changed resources to avoid leaking the theme to other workspaces.
static func faceit_controls(node: Node) -> void:
	# Exact approved native designs own their scoped geometry and palette.
	if bool(node.get_meta(&"nr_exact_design",false)): return
	if node is Control:
		var control := node as Control
		var names := _faceit_override_keys(control)
		for item: StringName in names[0]:
			if not control.has_theme_stylebox_override(item): continue
			var style := control.get_theme_stylebox(item) as StyleBoxFlat
			if style==null or style.has_meta("lobby_surface"): continue
			var copy := faceit_flat(style)
			if copy!=style: control.add_theme_stylebox_override(item,copy)
		for item: StringName in names[1]:
			if not control.has_theme_color_override(item): continue
			var old := control.get_theme_color(item)
			var ink := faceit_ink(old)
			if ink!=old: control.add_theme_color_override(item,ink)
		if control is ColorRect:
			control.color=faceit_surface(control.color)
		if control.has_method("set_faceit_palette"): control.call("set_faceit_palette")
	for child in node.get_children(): faceit_controls(child)
