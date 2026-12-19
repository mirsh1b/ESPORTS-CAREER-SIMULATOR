extends BaseButton

const Result = preload("res://scripts/match_round_outcome.gd")
const CHART_FONT_SIZE := preload("res://scripts/ui_text_readability.gd").CHART_TEXT
const NUMBER = preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const AXIS := 24
const ROW := 26
const HEIGHT := AXIS + ROW * 2
const ORANGE := Color("#ff792d")
const SEAM := Color("#494949")

var number: int
var divider: bool
var alternate: bool
var current := false
var upcoming := false
var pinned := false
var result: Dictionary
var summary := ""

func setup(index: int, half: int) -> void:
	number = index+1
	name = "Round%d"%number
	var extra := index-half*2
	divider = index==half or (extra>=0 and extra%3==0)
	alternate = index>=half if extra<0 else extra%6>=3
	custom_minimum_size = Vector2(38,HEIGHT)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	set_pending(false)

func set_pending(active: bool, waiting := false) -> void:
	current = active
	upcoming = active and waiting
	result = {}
	disabled = true
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_ARROW
	tooltip_text = "Раунд %d · %s"%[number,"Следующий" if upcoming else ("Текущий" if active else "Не сыгран")]
	accessibility_name = tooltip_text
	queue_redraw()

func record(data: Dictionary, description: String) -> void:
	current = false
	result = data
	summary = description
	disabled = false
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = summary+"\nОткрыть события раунда"
	accessibility_name = tooltip_text
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var highlight := pinned or has_focus() or (is_hovered() and not disabled)
	var bg := Color("#242424") if alternate else Color("#202020")
	if current: bg = Color("#402b20")
	elif highlight: bg = Color("#353535")
	draw_rect(Rect2(0,AXIS,w,ROW*2),bg)
	draw_rect(Rect2(0,AXIS,w,1),SEAM)
	draw_rect(Rect2(0,AXIS+ROW,w,1),SEAM)
	draw_rect(Rect2(0,HEIGHT-1,w,1),SEAM)
	if divider: draw_rect(Rect2(0,2,2,HEIGHT-2),Color("#757575"))
	var ink := Color("#b5b5b5") if not result.is_empty() else Color("#808080")
	if highlight: ink = Color.WHITE
	if current:
		draw_rect(Rect2(0,0,w,AXIS),ORANGE)
		ink = Color("#171717")
		draw_rect(Rect2(0,AXIS,w,ROW*2),ORANGE,false,1)
		draw_circle(Vector2(w*0.5,AXIS+ROW),6,Color("#402b20"),true,-1,true)
		draw_circle(Vector2(w*0.5,AXIS+ROW),4,ORANGE,not upcoming,1.8 if upcoming else -1.0,true)
	elif highlight:
		draw_rect(Rect2(1,1,w-2,HEIGHT-2),ORANGE if pinned else Color("#b3b3b3"),false,2)
	draw_string(NUMBER,Vector2(0,AXIS*0.5+6),str(number),HORIZONTAL_ALIGNMENT_CENTER,w,CHART_FONT_SIZE,ink)
	if result.is_empty():
		for y in [AXIS+ROW*0.5,AXIS+ROW*1.5]:
			draw_circle(Vector2(w*0.5,y),2.2,Color("#555555") if not current else ORANGE,true,-1,true)
		return
	var team := int(result.team)
	var center := Vector2(w*0.5,AXIS+ROW*(team+0.5 if team>=0 else 1.0))
	if team<0: draw_circle(center,12,bg)
	Result.draw(self,result.reason,center,24,result.tint,bg)
