extends RefCounted

## Shared club-only typography and rows. No career writes or hidden page builds.
const Sheet = preload("res://scripts/hltv_statistics/profile_sheet.gd")
const K = preload("res://scripts/hltv_teams/kit.gd")
const Calendar = preload("res://scripts/career_calendar.gd")

static func date(day: int) -> String:
	return Calendar.date_text(day) if day>0 else "—"

static func note(parent: Control,value: String,ink: Color=K.MUTED) -> Label:
	var label:=Sheet.text(parent,value,16,ink)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

static func badge(parent: Control,value: String,ink: Color,width: int=124) -> void:
	var panel:=PanelContainer.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size=Vector2(width,30)
	panel.add_theme_stylebox_override("panel",K.skin(Color(ink,0.10),Color(ink,0.22),7))
	parent.add_child(panel)
	Sheet.text(panel,value,15,ink,true,-1,K.MID)

static func pair(parent: Control,key: String,value: String,tint: Color=K.WHITE) -> void:
	var line:=Sheet.row(parent,8)
	Sheet.text(line,key,17,K.INK,false,-1)
	Sheet.text(line,value,18,tint,true)

static func empty(parent: Control,title: String,detail: String) -> void:
	var body:=Sheet.row(parent,5,false)
	Sheet.text(body,title,19,K.INK,true,-1)
	note(body,detail)

static func blocked(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running or ui.role_selecting or ui.room_open or ui.dm_waiting
