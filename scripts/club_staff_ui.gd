extends RefCounted

const Staff = preload("res://scripts/club_staff.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")

# Separate from the table so sorting, search, pagination and player actions
# never count or re-order a staff member. Also usable in fixed HLTV cards.
static func bar(parent: Control,tag: String,compact: bool=false,talk: Callable=Callable()) -> HBoxContainer:
	var strip:=HBoxContainer.new()
	strip.name="ClubStaff_"+tag
	strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	strip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	strip.add_theme_constant_override("separation",8)
	parent.add_child(strip)
	var slots:=Staff.slots(tag)
	if tag.is_empty():
		slots=[{"job":"Тренер","name":"Не назначен"},{"job":"Скаут","name":"Не назначен"}]
	for slot in slots:
		var scout:bool=Staff.Scouts.is_scout(slot.id) if slot.has("id") else slot.job=="Скаут"
		var tint:=K.GREEN if scout else K.SKY
		var cell:=PanelContainer.new()
		cell.name="ClubScout" if scout else "ClubCoach"
		if slot.has("id"): cell.set_meta("staff_id",slot.id)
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
		if slot.has("id"):
			var profile_id:=str(slot.get("profile",slot.id))
			var size:=24 if compact else 46
			var portrait:=TextureRect.new()
			portrait.texture=preload("res://scripts/visual_assets.gd").portrait(slot.id if profile_id.is_empty() else profile_id)
			portrait.custom_minimum_size=Vector2(size,size)
			portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
			row.add_child(portrait)
		elif not compact:
			var symbol:=K.icon(row,"search" if scout else "coach",0,0,25,tint)
			symbol.custom_minimum_size=Vector2(25,25)
		for heading in [true,false]:
			var label:=Label.new()
			label.text=slot.job if heading else slot.name
			label.mouse_filter=Control.MOUSE_FILTER_IGNORE
			label.add_theme_font_override("font",K.REG if heading else K.BOLD)
			label.add_theme_font_size_override("font_size",15 if compact else 21)
			label.add_theme_color_override("font_color",tint if heading else K.WHITE)
			label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			label.custom_minimum_size.y=26 if compact else 50
			if not heading:
				label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
				label.clip_text=true
				label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			row.add_child(label)
		if slot.has("id"):
			var button:=Button.new()
			button.name="StaffProfile"
			button.flat=true
			button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			button.add_theme_stylebox_override("hover",K.skin(Color(tint,0.12),tint,5))
			if talk.is_valid():
				button.name="SquadTalkScout" if scout else "SquadTalkCoach"
				button.tooltip_text=cell.tooltip_text+(" · Запросить отчёт" if scout else " · Поговорить")
				button.accessibility_name=button.tooltip_text
				button.add_theme_stylebox_override("focus",K.skin(Color.TRANSPARENT,tint,5,2))
				button.pressed.connect(talk.bind(slot))
				cell.add_child(button)
				continue
			button.tooltip_text=cell.tooltip_text+" · Открыть FACEIT"
			button.accessibility_name=button.tooltip_text
			var target:=str(slot.get("profile",slot.id))
			if target.is_empty():
				button.tooltip_text="Открыть отдел скаутинга в LINK"
				button.accessibility_name=button.tooltip_text
			elif Staff.Catalog.PEOPLE.has(target):
				button.tooltip_text+=" · "+str(Staff.Catalog.PEOPLE[target].full)
				if target=="npc_staff_9349": button.tooltip_text+=" · MOUZ NXT"
				button.accessibility_name=button.tooltip_text
			button.pressed.connect(_open.bind(button,slot.id,target))
			cell.add_child(button)
	return strip

static func _open(button:Button,id:String,target:String)->void:
	var host:Node=button.get_parent()
	while host!=null and not host.has_method("_open_profile"):
		host=host.get_parent()
	if host==null: return
	if target.is_empty():
		load("res://scripts/club_scout_profile.gd").open(host,id)
	else:
		host.call("_open_profile",target,"FACEIT")
