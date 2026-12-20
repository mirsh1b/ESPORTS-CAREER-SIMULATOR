extends RefCounted
const NativeIcons = preload("res://scripts/ui_native_icons.gd")
const Finish = preload("res://scripts/ui_finish_v2.gd")

# Paint the native controls without changing their layout metrics. A theme can
# be rebuilt for another workspace, so never mutate the inherited StyleBoxes.
static func paint(theme: Theme, kind: String, key: String, fill: Color, edge: Color, radius: int = 4) -> StyleBoxFlat:
	var inherited: StyleBox = theme.get_stylebox(key,kind) if theme.has_stylebox(key,kind) else ThemeDB.get_default_theme().get_stylebox(key,kind)
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		skin.set_content_margin(side,inherited.get_margin(side))
	theme.set_stylebox(key,kind,skin)
	return skin

static func polish(theme: Theme, bg: Color, raised: Color, edge: Color, accent: Color, text: Color, muted: Color) -> void:
	var soft := raised.lerp(accent,0.12)
	var selected := raised.lerp(accent,0.20)
	for kind in ["Tree","ItemList"]:
		paint(theme,kind,"hovered",soft,edge.lerp(accent,0.30),3)
		paint(theme,kind,"hovered_selected",selected,accent.darkened(0.35),3)
		paint(theme,kind,"hovered_selected_focus",selected,accent,3)
		var cursor := paint(theme,kind,"cursor",Color.TRANSPARENT,accent,3)
		cursor.draw_center = false
		var unfocused := paint(theme,kind,"cursor_unfocused",Color.TRANSPARENT,edge.lerp(accent,0.4),3)
		unfocused.draw_center = false
		theme.set_color("font_hovered_selected_color",kind,text)
		theme.set_color("font_hovered_color",kind,text)
		theme.set_color("guide_color",kind,edge.lerp(bg,0.35))
	for key in ["title_button_normal","title_button_hover","title_button_pressed"]:
		var header := paint(theme,"Tree",key,raised if key=="title_button_normal" else soft,edge,2)
		header.border_width_bottom = 2
		header.border_color = edge.lerp(accent,0.4) if key=="title_button_normal" else accent
	theme.set_color("title_button_color","Tree",text)
	theme.set_color("font_hovered_dimmed_color","Tree",muted)
	paint(theme,"Tree","hovered_dimmed",bg.lerp(raised,0.4),edge,3)
	paint(theme,"Tree","button_hover",soft,accent,3)
	paint(theme,"Tree","button_pressed",selected,accent,3)
	for kind in ["LineEdit","TextEdit"]:
		paint(theme,kind,"read_only",bg.lerp(raised,0.35),edge,4)
	theme.set_color("font_uneditable_color","LineEdit",muted)
	theme.set_color("font_readonly_color","TextEdit",muted)
	theme.set_color("clear_button_color","LineEdit",muted)
	theme.set_color("clear_button_color_pressed","LineEdit",accent)
	theme.set_color("font_separator_color","PopupMenu",muted)
	theme.set_color("font_accelerator_color","PopupMenu",muted)
	theme.set_color("font_hover_color","PopupMenu",text)
	var separator := StyleBoxLine.new()
	separator.color = edge
	separator.thickness = 1
	for key in ["separator","labeled_separator_left","labeled_separator_right"]:
		theme.set_stylebox(key,"PopupMenu",separator)
	for kind in ["HSlider","VSlider"]:
		paint(theme,kind,"slider",bg,edge,4)
		paint(theme,kind,"grabber_area",accent.darkened(0.22),accent.darkened(0.22),4)
		paint(theme,kind,"grabber_area_highlight",accent,accent,4)
	var tip := paint(theme,"TooltipPanel","panel",bg.lerp(raised,0.55),edge.lerp(accent,0.68),8)
	tip.content_margin_left = 12
	tip.content_margin_right = 12
	tip.content_margin_top = 9
	tip.content_margin_bottom = 9
	theme.set_color("font_color","TooltipLabel",text.lightened(0.08))
	# Cohesive tactile controls across career, FACEIT, AIM and browser themes.
	# Inherit existing content margins to avoid changing compact layout geometry.
	for kind in ["Button","OptionButton"]:
		var normal := paint(theme,kind,"normal",raised,edge.lerp(raised,0.22),6)
		normal.border_width_bottom=2
		var hover := paint(theme,kind,"hover",raised.lerp(accent,0.11),edge.lerp(accent,0.70),6)
		hover.border_width_bottom=2
		var down := paint(theme,kind,"pressed",raised.lerp(accent,0.23),accent.darkened(0.18),6)
		down.border_width_bottom=2
		paint(theme,kind,"hover_pressed",down.bg_color,accent,6).border_width_bottom=2
		paint(theme,kind,"disabled",bg.lerp(raised,0.45),edge.lerp(bg,0.45),6)
		var focus := paint(theme,kind,"focus",Color.TRANSPARENT,accent.lightened(0.12),6)
		focus.set_border_width_all(2)
		focus.draw_center=false
		theme.set_color("font_color",kind,text)
		theme.set_color("font_hover_color",kind,text)
		theme.set_color("font_pressed_color",kind,text)
		theme.set_color("font_disabled_color",kind,muted.lerp(bg,0.25))
	for kind in ["LineEdit","TextEdit"]:
		paint(theme,kind,"normal",bg.lerp(raised,0.15),edge,6)
		var input_focus := paint(theme,kind,"focus",Color.TRANSPARENT,accent,6)
		input_focus.draw_center=false
		input_focus.set_border_width_all(2)
	for kind in ["TabBar","TabContainer"]:
		var tab := paint(theme,kind,"tab_selected",raised.lerp(accent,0.10),accent,2)
		tab.set_border_width_all(0)
		tab.border_width_bottom=3
		var idle := paint(theme,kind,"tab_unselected",bg,edge,2)
		idle.set_border_width_all(0)
		idle.border_width_bottom=0
		var over := paint(theme,kind,"tab_hovered",raised.lerp(accent,0.06),edge.lerp(accent,0.55),5)
		over.set_border_width_all(0)
		over.border_width_bottom=2
	paint(theme,"ProgressBar","background",bg,edge.lerp(bg,0.5),4)
	paint(theme,"ProgressBar","fill",accent,accent.lightened(0.08),4)
	var popup := paint(theme,"PopupMenu","panel",raised,edge.lerp(accent,0.28),7)
	popup.shadow_color=Color(0,0,0,0.32)
	popup.shadow_size=5
	popup.shadow_offset=Vector2(0,3)
	paint(theme,"PopupMenu","hover",raised.lerp(accent,0.16),edge.lerp(accent,0.45),4)
	# Preserve the workspace's tactile button, popup and progress styles above.
	# Extend the finish to the remaining native controls and list selections.
	Finish.extras(theme,bg,raised,edge,accent,text,muted)
	NativeIcons.apply(theme,bg,raised,edge,accent,text,muted)
