extends Container
## Native reflowing knockout grid. The graph is decoration behind real controls.
## Parents are explicit receipt/slot IDs. No guessed pairings for old group draws.
var column_gap:=35.0
var row_gap:=12.0
const MIN_COL:=358.0
var max_column:=685.0
const STAGE_GAP:=17.0
const WIRE:=Color("#47627d")
var heads:Array[Control]=[]
var cards:Array=[]
var keys:Array=[]
var edges:Dictionary={}
var rects:Dictionary={}
var wires:Array[PackedVector2Array]=[]
var _height:=0.0

func _init()->void:
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	child_order_changed.connect(queue_sort)
	resized.connect(queue_sort)

func stage(header:Control)->int:
	header.reparent(self,false)
	heads.append(header);cards.append([]);keys.append([])
	queue_sort()
	return heads.size()-1

func game(stage_index:int,control:Control,id:String,source:Array=[])->void:
	if control.get_parent()!=self:control.reparent(self,false)
	cards[stage_index].append(control);keys[stage_index].append(id)
	edges[id]=source.duplicate()
	queue_sort()

func _get_minimum_size()->Vector2:return Vector2(0,_height)

func _notification(what:int)->void:
	if what==NOTIFICATION_SORT_CHILDREN and not heads.is_empty():_arrange()

func _arrange()->void:
	var n:=heads.size()
	var width:=maxf(1,size.x)
	var stacked:=width<MIN_COL*n+column_gap*(n-1)
	var col:=width if stacked else minf(max_column,(width-column_gap*(n-1))/n)
	var x0:=0.0 if stacked else (width-col*n-column_gap*(n-1))*.5
	var top:=0.0
	var header_h:=0.0
	var content_h:=0.0
	for i in n:
		header_h=maxf(header_h,heads[i].get_combined_minimum_size().y)
		var tallest:=0.0
		for c:Control in cards[i]:tallest=maxf(tallest,c.get_combined_minimum_size().y)
		content_h=maxf(content_h,(tallest+row_gap)*cards[i].size()-row_gap)
	rects.clear();wires.clear()
	for i in n:
		var x:=x0+(0.0 if stacked else i*(col+column_gap))
		var h:=heads[i].get_combined_minimum_size().y if stacked else header_h
		fit_child_in_rect(heads[i],Rect2(x,top,col,h))
		var y:=top+h+9
		var items:Array=cards[i]
		for j in items.size():
			var c:=items[j] as Control
			var ch:=c.get_combined_minimum_size().y
			var r:=Rect2(x,y,col,ch)
			if not stacked:r.position.y=y+(j+.5)*(content_h+row_gap)/items.size()-(ch+row_gap)*.5
			r.position=r.position.round();r.size=r.size.round()
			fit_child_in_rect(c,r)
			rects[str(keys[i][j])]=r
			if stacked:y+=ch+row_gap
		if stacked:top=y+STAGE_GAP
	if not stacked:
		top=header_h+9+content_h
		for dest in edges:
			if not rects.has(dest):continue
			var to:Rect2=rects[dest]
			for source in edges[dest]:
				if not rects.has(str(source)):continue
				var frm:Rect2=rects[str(source)]
				var a:=Vector2(frm.end.x,frm.get_center().y)
				var b:=Vector2(to.position.x,to.get_center().y)
				if b.x<=a.x:continue
				var mid:float=roundf((a.x+b.x)*.5)
				wires.append(PackedVector2Array([a,Vector2(mid,a.y),Vector2(mid,b.y),b]))
	var needed:=maxf(1,ceilf(top))
	if not is_equal_approx(needed,_height):
		_height=needed
		update_minimum_size()
	queue_redraw()

func _draw()->void:
	for wire in wires:
		if column_gap>=100.0:
			draw_polyline(wire,Color("#5279a4"),3.0,true)
			draw_circle(wire[2],6.0,Color("#9ad1ff"))
		else:
			draw_polyline(wire,WIRE,2.0,true)
			draw_circle(wire[0],2.0,WIRE)
