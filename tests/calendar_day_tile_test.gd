extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var DayTile: Variant = load("res://scripts/calendar_day_tile.gd")
	assert(DayTile!=null and DayTile.can_instantiate())
	var grid := GridContainer.new()
	grid.columns=7
	grid.custom_minimum_size.x=700
	root.add_child(grid)
	var group := ButtonGroup.new()
	var received: Array[int]=[]
	var callback := func(day: int): received.append(day)
	var row := {"day":5,"number":5,"weekday":4,"date":"Пт · 5.12","short":"Пт","events":PackedStringArray(["FACEIT × 3","AIM × 2","18:00 · Club","DM · 20 мин"]),"draft":true}
	var current: Button=DayTile.build(grid,row,5,5,true,false,true,callback,group)
	assert(current.name=="CalendarMonthDay5" and current.button_pressed and not current.disabled)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style: StyleBoxFlat=current.get_theme_stylebox(state)
		assert(style.border_width_top==3 and style.get_minimum_size()==Vector2.ZERO)
	assert(not current.get_theme_stylebox("focus").draw_center)
	assert((current.find_child("CalendarDayStatus5",true,false) as Label).text=="Сегодня")
	assert((current.find_child("CalendarDayOverflow5",true,false) as Label).text=="* +2")
	assert(current.tooltip_text.contains("18:00 · Club") and current.tooltip_text.contains("Несохранённый план"))
	var past_row := row.duplicate()
	past_row["day"]=4
	past_row["number"]=4
	var past: Button=DayTile.build(grid,past_row,5,5,true,false,true,callback,group)
	assert(past.disabled and not past.button_pressed)
	var weekend_row := row.duplicate()
	weekend_row["day"]=6
	weekend_row["number"]=6
	weekend_row["weekday"]=5
	weekend_row["short"]="Sat"
	weekend_row["events"]=PackedStringArray()
	weekend_row["draft"]=false
	var weekend: Button=DayTile.build(grid,weekend_row,5,5,false,false,false,callback,group)
	assert(not weekend.disabled and weekend.get_theme_stylebox("normal").border_width_left==2)
	assert(weekend.get_theme_stylebox("hover").border_width_left==2)
	assert(weekend.find_child("CalendarDayOverflow6",true,false)==null)
	var busy: Button=DayTile.build(grid,row,5,5,false,true,false,callback,ButtonGroup.new())
	assert(busy.disabled and busy.button_pressed)
	assert(busy.get_theme_stylebox("disabled").border_width_top==3)
	assert((busy.find_child("CalendarDayStatus5",true,false) as Label).text=="Today")
	await process_frame
	assert(current.size.y>=73.0 and weekend.size.y>=88.0)
	for tile in [current,busy]:
		var status := tile.find_child("CalendarDayStatus5",true,false) as Label
		var measured := status.get_theme_font("font").get_string_size(status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,status.get_theme_font_size("font_size")).x
		assert(status.size.x>=measured)
	current.grab_focus()
	assert(current.has_focus())
	current.pressed.emit()
	assert(received==[5])
	assert(DayTile.event_color("18:00 · Club")==DayTile.GOLD)
	assert(DayTile.event_color("AIM × 2")==DayTile.VIOLET)
	assert(DayTile.event_color("FACEIT × 3")==DayTile.CYAN)
	# A full month has a bounded shared theme, while all buttons remain
	# distinct and each keeps its correct hover, pressed and disabled styles.
	var ids := {}
	var month_group := ButtonGroup.new()
	for day: int in range(1,32):
		var model := {"day":day,"number":day,"weekday":posmod(day-1,7),"date":str(day),"short":"Пт","events":PackedStringArray()}
		var tile: Button=DayTile.build(grid,model,5,5,true,false,true,callback,month_group)
		for state: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			var style := tile.get_theme_stylebox(state) as StyleBoxFlat
			ids[style.get_instance_id()]=true
			var selected: bool = state in ["pressed","hover_pressed"] or (state=="disabled" and day==5)
			var hovered: bool = state in ["hover","hover_pressed"]
			var fresh: StyleBoxFlat = DayTile.focus_skin() if state=="focus" else DayTile.skin(day<5,int(model["weekday"])>=5,day==5,selected,hovered,state=="disabled")
			if _skin_reading(style)!=_skin_reading(fresh):
				printerr("FAIL: resource reuse altered the date ",day," style ",state)
				quit(1)
				return
	if ids.size()!=21:
		printerr("FAIL: full month should use 20 immutable state skins plus one focus style, found ",ids.size())
		quit(1)
		return
	grid.queue_free()
	print("PASS: calendar today, selected, focused, busy, past, weekend, event overflow, bilingual labels and callback")
	print("PASS: 31 buttons use 21 style resources instead of 186 with equivalent appearance and hit areas")
	quit()


func _skin_reading(skin: StyleBoxFlat) -> Array:
	return [skin.bg_color,skin.border_color,skin.draw_center,skin.border_width_left,skin.border_width_top,
		skin.border_width_right,skin.border_width_bottom,skin.corner_radius_bottom_left,
		skin.corner_radius_bottom_right,skin.corner_radius_top_left,skin.corner_radius_top_right,skin.get_minimum_size()]
