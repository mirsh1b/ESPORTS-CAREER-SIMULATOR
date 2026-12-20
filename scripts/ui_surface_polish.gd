extends RefCounted
const NeutralPalette = preload("res://scripts/ui_neutral_palette.gd")

# Shared visual language. Duplicate resources; preserve margins and hit areas.
static func card(source: StyleBoxFlat, accent: Color, featured: bool = false) -> StyleBoxFlat:
	var skin := source.duplicate() as StyleBoxFlat
	skin.set_corner_radius_all(4)
	skin.bg_color = NeutralPalette.surface(source.bg_color).lerp(accent,0.035 if featured else 0.015)
	skin.border_color = NeutralPalette.surface(source.border_color).lerp(accent,0.43 if featured else 0.13)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		skin.set_content_margin(side,source.get_margin(side))
		skin.set_border_width(side,maxi(1,source.get_border_width(side)))
	skin.border_width_top = maxi(skin.border_width_top,2 if featured else 1)
	skin.shadow_color = Color(0.0,0.0,0.0,0.20)
	skin.shadow_size = 0
	skin.shadow_offset = Vector2(0,1)
	return skin

static func metric(source: StyleBoxFlat, accent: Color) -> StyleBoxFlat:
	var skin := card(source,accent,true)
	skin.bg_color = NeutralPalette.surface(source.bg_color).lerp(accent,0.065)
	skin.border_color = NeutralPalette.surface(source.border_color).lerp(accent,0.48)
	skin.border_width_top = 1
	skin.border_width_left = 3
	skin.shadow_size = 0
	return skin

static func tab(source: StyleBoxFlat, accent: Color, active: bool, hover: bool = false) -> StyleBoxFlat:
	var skin := source.duplicate() as StyleBoxFlat
	skin.bg_color=NeutralPalette.surface(source.bg_color)
	skin.border_color=NeutralPalette.surface(source.border_color)
	skin.set_corner_radius_all(2)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		skin.set_content_margin(side,source.get_margin(side))
	skin.set_border_width_all(0)
	skin.border_width_bottom = 3 if active else 0
	if active:
		skin.bg_color = NeutralPalette.surface(source.bg_color).lerp(accent,0.11)
		skin.border_color = accent
	elif hover:
		skin.bg_color = NeutralPalette.surface(source.bg_color).lerp(accent,0.07)
		skin.border_color = NeutralPalette.surface(source.border_color).lerp(accent,0.35)
	return skin

# Keep existing semantic foreground/background colors and disabled states.
# No extra signals, animation timers or mouse-catching overlays.
static func button(control: Button) -> void:
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		if not control.has_theme_stylebox_override(state): continue
		var original := control.get_theme_stylebox(state) as StyleBoxFlat
		if original==null: continue
		var skin := original.duplicate() as StyleBoxFlat
		skin.bg_color=NeutralPalette.surface(original.bg_color)
		skin.border_color=NeutralPalette.surface(original.border_color)
		skin.set_corner_radius_all(6)
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			skin.set_content_margin(side,original.get_margin(side))
		skin.border_width_bottom = maxi(skin.border_width_bottom,2 if state in ["normal","hover"] else 1)
		control.add_theme_stylebox_override(state,skin)
