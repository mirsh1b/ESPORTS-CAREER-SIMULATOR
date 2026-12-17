extends RefCounted

const Staff = preload("res://scripts/club_staff.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")

# Separate from the table so sorting, search, pagination and player actions
# never count or re-order a staff member. Also usable in fixed HLTV cards.
static func bar(parent: Control,tag: String,compact: bool=false) -> HBoxContainer:
	var strip:=HBoxContainer.new()
	strip.name="ClubStaff_"+tag
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	strip.add_theme_constant_override("separation",8)
	parent.add_child(strip)
	for slot in Staff.slots(tag):
		var scout:=Staff.Scouts.is_scout(slot.id)
		var tint:=K.GREEN if scout else K.SKY
		var cell:=PanelContainer.new()
		cell.name="ClubScout" if scout else "ClubCoach"
		cell.set_meta("staff_id",slot.id)
		cell.mouse_filter=Control.MOUSE_FILTER_PASS
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var skin:=K.skin(Color(tint,0.07),Color(tint,0.2),6)
		skin.content_margin_left=10
		skin.content_margin_right=10
		cell.add_theme_stylebox_override("panel",skin)
		cell.tooltip_text=slot.job+" · "+slot.name
		cell.accessibility_name=cell.tooltip_text
		strip.add_child(cell)
		var row:=HBoxContainer.new()
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation",9)
		cell.add_child(row)
		for heading in [true,false]:
			var label:=Label.new()
			label.text=slot.job if heading else slot.name
			label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			label.add_theme_font_override("font",K.BOLD if heading else K.REG)
			label.add_theme_font_size_override("font_size",15 if compact else 16)
			label.add_theme_color_override("font_color",tint if heading else K.WHITE)
			label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			label.custom_minimum_size.y=26 if compact else 34
			if not heading:
				label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
				label.clip_text=true
				label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			row.add_child(label)
	return strip
