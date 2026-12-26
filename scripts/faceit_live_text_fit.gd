extends RefCounted

# One broadcast owns a bounded presentation-only cache. The key captures the
# exact shaping inputs; there is no width bucketing, clipping approximation or
# change in redraw cadence. Resource/theme changes invalidate the whole cache.
const LIMIT := 512
const MAX_CACHED_TEXT := 512
var _entries: Dictionary={}
var _order: Array=[]
var _next:=0

func clear() -> void:
	_entries.clear()
	_order.clear()
	_next=0

static func measure(font: Font, caption: String, px: int, width: float, prefer_chart: bool, chart_size: int) -> Array:
	if prefer_chart and px<chart_size and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,chart_size).x<=width:
		px=chart_size
	var display:=caption
	var letters:=caption.length()
	while letters>0 and font.get_string_size(display,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width+1:
		letters-=1
		display=caption.left(letters)+"…"
	# Store the same font metric term, not a rounded absolute position.
	return [display,px,(font.get_ascent(px)-font.get_descent(px))*0.5]

func fit(font: Font, caption: String, px: int, width: float, prefer_chart: bool, chart_size: int) -> Array:
	if caption.length()>MAX_CACHED_TEXT or not is_finite(width):
		return measure(font,caption,px,width,prefer_chart,chart_size)
	var key: Array=[font.get_instance_id(),caption,px,width,prefer_chart,chart_size]
	if _entries.has(key): return _entries[key]
	var value:=measure(font,caption,px,width,prefer_chart,chart_size)
	if _entries.size()>=LIMIT:
		_entries.erase(_order[_next])
		_order[_next]=key
		_next=(_next+1)%LIMIT
	else:
		_order.append(key)
	_entries[key]=value
	return value
