## Compact contextual controls, rendered in the actual game viewport.
extends Control

var _chips: Array = []
var _aim := false
var _focused := false
var _tone := 0
var _help := ""
const IVORY := Color("#edf0ed")
const AMBER := Color("#e6bc7e")
const SOFT := Color("#cbd3d9")
const INK := Color(.045,.054,.072,.86)
const RIM := Color(.86,.90,.96,.20)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func update(action_row:Array,reticle:bool,focused:bool,hint:String="",tone:int=0) -> void:
	if _chips == action_row and _aim == reticle and _focused == focused and _tone == tone and _help == hint:
		return
	_chips = action_row
	_aim = reticle
	_focused = focused
	_tone = tone
	_help = hint
	queue_redraw()

func _panel(rect:Rect2,bg:Color,radius:int,outline:Color) -> void:
	var plate := StyleBoxFlat.new()
	plate.set_corner_radius_all(radius)
	plate.bg_color = bg
	plate.set_border_width_all(1)
	plate.border_color = outline
	draw_style_box(plate,rect)

## Split controls at action boundaries, not in Russian words or key labels.
## A desk already fits one row at 720p. Small resizable windows must not
## rasterise four hints at half-size just to squeeze them into one line.
func _rows(font:Font,fs:int,small:int,scale_factor:float,available:float) -> Array:
	var rows := []
	var keys := PackedFloat32Array()
	var texts := PackedFloat32Array()
	var gap := 21.*scale_factor
	var width := 0.
	var start := 0
	for i in _chips.size():
		var item:Array = _chips[i]
		var key := ceilf(maxf(22.*scale_factor,font.get_string_size(item[0],HORIZONTAL_ALIGNMENT_LEFT,-1,small).x+13.*scale_factor))
		var label := ceilf(font.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)
		var total := key+ceilf(8.*scale_factor)+label
		if i>start and width+gap+total>available:
			rows.append([start,width,keys,texts])
			start = i
			width = 0.
			keys = PackedFloat32Array()
			texts = PackedFloat32Array()
		keys.append(key)
		texts.append(label)
		width += total+(gap if i>start else 0.)
	if not keys.is_empty():
		rows.append([start,width,keys,texts])
	return rows

func _draw() -> void:
	if size.x<60. or size.y<44.:
		return
	var f := ThemeDB.fallback_font
	var scale_factor := clampf(minf(size.x/1440.,size.y/810.),.85,1.8)
	var fs := maxi(13,roundi(scale_factor*16.))
	var small := maxi(12,fs-2)
	var c := (size*.5).round()
	if _aim:
		var dot := 1.65*scale_factor
		draw_circle(c,dot+1.5,Color(0.,0.,0.,.32),true,-1.,true)
		draw_circle(c,dot,AMBER if _focused else Color(1.,1.,1.,.72),true,-1.,true)
		if _focused:
			draw_arc(c,6.*scale_factor,0.,TAU,32,Color(AMBER,.8),1.25*scale_factor,true)
	var y := floorf(size.y-28.*scale_factor)
	if not _chips.is_empty():
		var gap := 21.*scale_factor
		var text_gap := ceilf(8.*scale_factor)
		var h := ceilf(37.*scale_factor)
		var rows := _rows(f,fs,small,scale_factor,size.x-28.-22.*scale_factor)
		var block_height := (h+5.*scale_factor)*rows.size()
		var vertical_fit := clampf((y-12.)/block_height,.10,1.)
		for i in range(rows.size()-1,-1,-1):
			var row:Array = rows[i]
			var start:int = row[0]
			var w:float = row[1]
			var keys:PackedFloat32Array = row[2]
			var labels:PackedFloat32Array = row[3]
			var s := minf(vertical_fit,(size.x-26.)/(w+20.*scale_factor))
			draw_set_transform(Vector2(c.x,roundf(y)),0.,Vector2(s,s))
			var x := roundf(-w*.5)
			_panel(Rect2(x-10.*scale_factor,-h,w+20.*scale_factor,h),INK,roundi(8.*scale_factor),RIM)
			var key_h := ceilf(h-13.*scale_factor)
			for j in keys.size():
				var kw := keys[j]
				var key_rect := Rect2(roundf(x),roundf(-(h+key_h)*.5),kw,key_h)
				_panel(key_rect,Color(.76,.80,.85,.13),roundi(4.*scale_factor),Color(.82,.87,.91,.20))
				draw_string(f,Vector2(roundf(x),roundf((-h+f.get_ascent(small)-f.get_descent(small))*.5)),_chips[start+j][0],HORIZONTAL_ALIGNMENT_CENTER,kw,small,AMBER)
				x += kw+text_gap
				draw_string(f,Vector2(roundf(x),roundf((-h+f.get_ascent(fs)-f.get_descent(fs))*.5)),_chips[start+j][1],HORIZONTAL_ALIGNMENT_LEFT,-1,fs,IVORY)
				x += labels[j]+gap
			y -= (h+5.*scale_factor)*s
		draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	if not _help.is_empty() and y > 24.:
		var caption_size := mini(small,maxi(10,int(small*(size.x-42.)/maxf(1.,f.get_string_size(_help,HORIZONTAL_ALIGNMENT_LEFT,-1,small).x))))
		var caption_width := ceilf(f.get_string_size(_help,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size).x)
		var outline := Color(0.,0.,0.,.8)
		var shrink := minf(1.,(size.x-18.)/maxf(1.,caption_width))
		draw_set_transform(Vector2(c.x,roundf(y-8.*scale_factor)),0.,Vector2(shrink,shrink))
		var at := Vector2(floorf(-caption_width*.5),0.)
		draw_string_outline(f,at,_help,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size,3,outline)
		draw_string(f,at,_help,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size,AMBER if _tone==1 else SOFT)
		draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
