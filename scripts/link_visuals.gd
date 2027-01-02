extends RefCounted

# Local, cached vector artwork. No new dependencies or network assets.
const PATHS := {
	"GUIDE": '<path d="M12 6Q7 3 2 5v14q5-2 10 1 5-3 10-1V5q-5-2-10 1v14"/>',
	"AWARDS": '<path d="M7 3h10v6a5 5 0 0 1-10 0V3ZM7 5H3v2q0 5 5 5m9-7h4v2q0 5-5 5M12 14v6m-5 1h10"/>',
	"EVENTS": '<rect x="3" y="5" width="18" height="16" rx="3"/><path d="M8 3v4m8-4v4M3 11h18m-14 5h4"/>',
	"MUTE": '<path d="M3 9h4l5-4v14l-5-4H3zM16 9l6 6M16 15l6-6"/>',
	"UNMUTE": '<path d="M3 9h4l5-4v14l-5-4H3zM16 8q4 4 0 8M19 5q6 7 0 14"/>',
	"REMOVE_FRIEND": '<circle cx="9" cy="7" r="4"/><path d="M2 21v-2a7 6 0 0 1 14 0v2M16 10h6"/>',
	"BOOKMARK": '<path d="M6 4a1 1 0 0 1 1-1h10a1 1 0 0 1 1 1v17l-6-4-6 4Z"/>',
	"BACK": '<path d="M4 12h16M4 12l7 7M4 12l7-7"/>',
	"LINK": '<path d="M10 13.5l4-4M7.5 15.5l-1 1a3.5 3.5 0 0 1-5-5l4-4a3.5 3.5 0 0 1 5 0M16.5 8.5l1-1a3.5 3.5 0 0 1 5 5l-4 4a3.5 3.5 0 0 1-5 0" transform="translate(0 1)"/>',
	"MESSAGES": '<path d="M4 4h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9l-5 3v-3H4a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z"/><path d="M7 10h10M7 14h6"/>',
	"GROUPS": '<circle cx="8" cy="7" r="3"/><circle cx="17" cy="8" r="3"/><path d="M2 21v-3a6 6 0 0 1 12 0v3M16 14a5 5 0 0 1 6 4v3"/>',
	"FRIENDS": '<circle cx="9" cy="7" r="3"/><path d="M3 20v-3a5 5 0 0 1 5-5h2a5 5 0 0 1 5 5v3M16 4a3 3 0 0 1 0 6M18 13a5 5 0 0 1 3 4v3"/>',
	"INCOMING": '<circle cx="9" cy="7" r="3"/><path d="M3 20v-3a5 5 0 0 1 5-5h2a5 5 0 0 1 5 5v3M19 6v8M15 10h8"/>',
	"OUTGOING": '<path d="M4 7h12M12 3l4 4-4 4M20 17H8m4-4-4 4 4 4"/>',
	"INVITES": '<rect x="3" y="4" width="18" height="16" rx="3"/><path d="m4 7 8 6 8-6"/>',
	"FILTERS": '<circle cx="12" cy="12" r="9"/><path d="m6 6 12 12"/>',
	"COMMUNITY": '<path d="M10 3 6 21M18 3l-4 18M3 9h18M2 15h18"/>',
	"PARTNERS": '<path d="M12 2 3 6v6c0 5 4 8 9 10 5-2 9-5 9-10V6Z"/><path d="m8 12 3 3 5-6"/>',
	"RIVALS": '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/><path d="M12 1v5M12 18v5M1 12h5M18 12h5"/>',
	"LFG": '<circle cx="10" cy="10" r="6"/><path d="m15 15 6 6"/>',
	"LINK_PROFILE": '<circle cx="12" cy="7" r="4"/><path d="M4 22v-3a8 8 0 0 1 16 0v3"/>',
	"SEND": '<path d="m3 3 19 9-19 9 4-9Z"/><path d="M7 12h15"/>',
	"PLUS": '<path d="M12 5v14M5 12h14"/>',
	"FACEIT": '<path d="M3 18h18V6L3 18Z"/>',
	"TEAM": '<path d="M4 5h16v15H4zM8 5V2m8 3V2M4 10h16"/>',
	"DARKNET": '<path d="M12 2 2 8l10 6 10-6Z M2 8v8l10 6 10-6V8M12 14v8"/>',
	"ARROW": '<path d="M7 17 17 7M7 7h10v10"/>',
}
static var _icons: Dictionary = {}
static var _avatar_shader: Shader

static func icon(key: String) -> Texture2D:
	if not _icons.has(key):
		var image := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 24 24"><g fill="none" stroke="white" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % str(PATHS.get(key,PATHS["LINK"]))
		if image.load_svg_from_string(svg)!=OK: return null
		_icons[key]=ImageTexture.create_from_image(image)
	return _icons[key]

static func decorate(button: Button, key: String, tint: Color, size: int=20) -> void:
	button.icon=icon(key)
	button.add_theme_constant_override("icon_max_width",size)
	button.add_theme_constant_override("h_separation",9)
	button.add_theme_color_override("icon_normal_color",tint)
	button.add_theme_color_override("icon_hover_color",Color.WHITE)
	button.add_theme_color_override("icon_pressed_color",Color.WHITE)
	button.add_theme_color_override("icon_disabled_color",Color("#647083"))

static func avatar(texture: Texture2D, extent: int, presence: Color=Color.TRANSPARENT, circle: bool=false) -> Control:
	var frame := Control.new()
	frame.custom_minimum_size=Vector2(extent,extent)
	frame.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var photo := TextureRect.new()
	photo.texture=texture
	if texture!=null and texture.has_meta(&"portrait_mips"):
		photo.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _avatar_shader==null:
		_avatar_shader=Shader.new()
		_avatar_shader.code="shader_type canvas_item; uniform float radius=0.14; void fragment(){ vec2 p=abs(UV-vec2(0.5))-vec2(0.5-radius); float d=length(max(p,vec2(0.0)))+min(max(p.x,p.y),0.0)-radius; COLOR.a*=1.0-smoothstep(-0.012,0.008,d); }"
	var material := ShaderMaterial.new()
	material.shader=_avatar_shader
	if circle: material.set_shader_parameter("radius",0.5)
	photo.material=material
	if presence.a>0.0:
		var dot := Panel.new()
		dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var skin := StyleBoxFlat.new()
		skin.bg_color=presence
		skin.border_color=Color("#12141e")
		skin.set_border_width_all(2)
		skin.set_corner_radius_all(8)
		dot.add_theme_stylebox_override("panel",skin)
		frame.add_child(dot)
		dot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		dot.offset_left=-13
		dot.offset_top=-13
		dot.offset_right=0
		dot.offset_bottom=0
	return frame

static func flat(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=bg
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	return style

static func contact_style(button: Button, selected: bool) -> void:
	button.add_theme_stylebox_override("normal",flat(Color("#292342") if selected else Color("#171a25"),Color("#8b72db") if selected else Color("#242a37")))
	button.add_theme_stylebox_override("hover",flat(Color("#302942"),Color("#7f70bb")))
	var pressed := flat(Color("#3d3158"),Color("#9b83ef"))
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("hover_pressed",pressed)
	button.add_theme_stylebox_override("disabled",flat(Color("#181a24"),Color("#292d3b")))
	button.add_theme_stylebox_override("focus",flat(Color.TRANSPARENT,Color("#b69eff")))

static func contact_label(value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text=true
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

static func contact_card(parent: Control, texture: Texture2D, title: String, preview: String, detail: String, status: Color, selected: bool, compact: bool=false, trailing: Control=null, detail_tint: Color=Color.TRANSPARENT) -> Button:
	var button := Button.new()
	button.custom_minimum_size=Vector2(0,74 if compact else 84)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	contact_style(button,selected)
	if compact:
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.add_theme_stylebox_override("normal",flat(Color("#3a304f"),Color("#8266ae")) if selected else flat(Color.TRANSPARENT,Color.TRANSPARENT))
	parent.add_child(button)
	var margin := MarginContainer.new()
	margin.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,5 if compact and side in ["top","bottom"] else 8)
	var row := HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",10)
	margin.add_child(row)
	row.add_child(avatar(texture,42,status))
	var text := VBoxContainer.new()
	text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation",1 if compact else 2)
	row.add_child(text)
	var nickname:=contact_label(title,17 if compact else 16,Color("#f0eef9"))
	nickname.name="ContactNickname"
	text.add_child(nickname)
	var blurb:=contact_label(preview,15 if compact else 13,Color("#aeb7ca"))
	if compact: blurb.name="ContactPreview"
	text.add_child(blurb)
	var current:=contact_label(detail,14 if compact else 11,detail_tint if detail_tint.a>0.0 else status)
	current.name="ContactStatus"
	text.add_child(current)
	if trailing!=null: row.add_child(trailing)
	# Button children do not contribute to its intrinsic minimum size.
	# Account for actual font metrics and margins, including UI scaling.
	button.custom_minimum_size.y=maxf(button.custom_minimum_size.y,margin.get_combined_minimum_size().y)
	return button
