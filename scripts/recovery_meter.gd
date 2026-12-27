extends RefCounted
# Compact reusable readiness widget. The reading is real game state, not a second model.
const Form = preload("res://scripts/player_form.gd")

static func tint(value: float) -> Color:
	if value>=45.0: return Color("#f27c83")
	if value>=30.0: return Color("#ffb76e")
	if value>=15.0: return Color("#82b9ff")
	return Color("#75ddbd")

static func status(value: float,ru: bool) -> String:
	if value>=45.0: return "Критическое" if ru else "Critical"
	if value>=30.0: return "Высокое" if ru else "High"
	if value>=15.0: return "Умеренное" if ru else "Moderate"
	return "Низкое" if ru else "Low"

static func _skin(color: Color,edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=color
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(0)
	return s

static func make_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value=0.0
	bar.max_value=Form.STRAIN_MAX
	bar.show_percentage=false
	bar.custom_minimum_size.y=7
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("background",_skin(Color("#101e30"),Color("#34485f")))
	bar.mouse_filter=Control.MOUSE_FILTER_PASS
	paint_bar(bar,0.0)
	return bar

static func paint_bar(bar: ProgressBar,value: float) -> void:
	var color := tint(value)
	bar.value=clampf(value,0.0,Form.STRAIN_MAX)
	var previous := bar.get_theme_stylebox("fill") as StyleBoxFlat
	if previous==null or previous.bg_color!=color:
		bar.add_theme_stylebox_override("fill",_skin(color,color.lightened(0.15)))

static func build(ui,parent: Control,condition: Dictionary,compact: bool=false,brief: bool=false) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",3)
	box.mouse_filter=Control.MOUSE_FILTER_PASS
	if brief: box.set_meta("brief",true)
	parent.add_child(box)
	var label: Label=ui._label("",12 if compact else 14,Color("#dce8f7"),true)
	label.name="StrainReading"
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_PASS
	if brief:
		var row := HBoxContainer.new()
		row.name="Brief"
		var caption: Label=ui._label("Переутомление",14,Color("#b3b3b3"),false)
		caption.name="StrainCaption"
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		row.add_child(caption)
		label.autowrap_mode=TextServer.AUTOWRAP_OFF
		row.add_child(label)
		box.add_child(row)
	else:
		box.add_child(label)
	var bar := make_bar()
	bar.name="StrainBar"
	box.add_child(bar)
	if not compact:
		var note: Label=ui._label("",12,Color("#a8bed7"),false)
		note.name="StrainDetail"
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		note.mouse_filter=Control.MOUSE_FILTER_PASS
		box.add_child(note)
	refresh(ui,box,condition)
	return box

static func refresh(ui,box: VBoxContainer,condition: Dictionary) -> void:
	var value := Form.strain(condition)
	var ru: bool=ui.ui_language=="ru"
	if box.has_meta("strain_reading") and float(box.get_meta("strain_reading"))==value and bool(box.get_meta("strain_ru",false))==ru:
		return
	box.set_meta("strain_reading",value)
	box.set_meta("strain_ru",ru)
	var label := box.get_node("Brief/StrainReading" if box.has_meta("brief") else "StrainReading") as Label
	var bar := box.get_node("StrainBar") as ProgressBar
	var color := tint(value)
	label.text=("Переутомление %.1f/60 · %s" if ru else "Overload %.1f/60 · %s")%[value,status(value,ru)]
	if box.has_meta("brief"):
		label.text=("%.1f / 60"%value).replace(".",",")
	label.add_theme_color_override("font_color",color)
	paint_bar(bar,value)
	var detail := ("Штраф к OVR: −%.1f · минимум усталости: %.1f%%" if ru else "OVR penalty: −%.1f · fatigue floor: %.1f%%")%[value*0.10,Form.minimum_fatigue(value)]
	var recovery := "Час отдыха: −1,6 · 8 часов сна: −12. Матчи и тренировки накапливают нагрузку." if ru else "One hour of rest: −1.6 · 8 hours of sleep: −12. Matches and training build load."
	var tip := detail+"\n"+recovery
	if box.has_meta("brief"): tip=status(value,ru)+"\n"+tip
	box.tooltip_text=tip
	label.tooltip_text=tip
	bar.tooltip_text=tip
	var note := box.get_node_or_null("StrainDetail") as Label
	if note!=null:
		note.text=detail
		note.tooltip_text=tip
