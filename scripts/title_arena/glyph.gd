extends Control
## Pictograms use the same 24-unit grid for every control.
var kind := ""
var tint := Color.WHITE:
	set(new_color):
		tint = new_color
		queue_redraw()

func _init(symbol:String="",col:Color=Color.WHITE,side:int=26) -> void:
	kind = symbol
	tint = col
	custom_minimum_size = Vector2(side,side)
	size_flags_vertical = SIZE_SHRINK_CENTER
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE

func path(a:Array,w:float=1.65) -> void:
	var p := PackedVector2Array()
	for i in range(0,a.size(),2):
		p.append(Vector2(a[i],a[i+1]))
	draw_polyline(p,tint,w,true)

func fill(a:Array) -> void:
	var p := PackedVector2Array()
	for i in range(0,a.size(),2):
		p.append(Vector2(a[i],a[i+1]))
	draw_colored_polygon(p,tint)

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,size/24)
	match kind:
		"play": fill([5,2,21,12,5,22])
		"pause":
			fill([5,3,10,3,10,21,5,21])
			fill([14,3,19,3,19,21,14,21])
		"next":
			fill([3,4,16,12,3,20])
			fill([17,4,20,4,20,20,17,20])
		"prev":
			fill([21,4,8,12,21,20])
			fill([4,4,7,4,7,20,4,20])
		"save":
			path([3,20,3,4,15,4,21,10,21,20,3,20])
			path([7,20,7,13,17,13,17,20])
			path([8,5,8,9,14,9,14,5])
		"gear":
			for x in [6,12,18]:
				var k := 7 if x==12 else 15
				path([x,3,x,k-2])
				path([x,k+2,x,21])
				draw_circle(Vector2(x,k),2.6,tint,false,1.5,true)
		"plus":
			path([3,12,21,12],2)
			path([12,3,12,21],2)
		"info":
			draw_circle(Vector2(12,12),9,tint,false,1.7,true)
			draw_circle(Vector2(12,8),1.25,tint,true,-1,true)
			path([12,11,12,17],2)
		"exit":
			path([11,3,4,3,4,21,11,21])
			path([9,12,21,12])
			path([16,6.5,21.5,12,16,17.5])
		"log":
			path([7,5,3,5,3,19,21,19,21,5,17,5])
			path([12,2,12,14,7,9])
			path([12,14,17,9])
		"arrow":
			path([2,12,21,12],2.2)
			path([14,5,21,12,14,19],2.2)
		"right": path([9,5,16,12,9,19],1.9)
		"back":
			path([2,12,22,12],2)
			path([10,4,2,12,10,20],2)
		"monitor":
			path([2,3.5,22,3.5,22,17,2,17,2,3.5])
			path([12,17,12,21])
			path([7,21,17,21])
		"sound":
			path([2,9,6,9,12,4,12,20,6,15,2,15,2,9])
			draw_arc(Vector2(12,12),5,-.88,.88,20,tint,1.65,true)
			draw_arc(Vector2(12,12),9.2,-.89,.89,20,tint,1.65,true)
		"music":
			path([8,17,8,5,20,3,20,15])
			path([8,9,20,7])
			draw_circle(Vector2(5,17),3.1,tint,false,1.65,true)
			draw_circle(Vector2(17,15),3.1,tint,false,1.65,true)
		"check": path([3,12,9,18,21,5],2.25)
		"reset":
			draw_arc(Vector2(12,12),8.6,-2.61,2.4,32,tint,1.8,true)
			path([4,2.5,4,8.5,10,8.5],1.85)
		"layers":
			path([2,8,12,3,22,8,12,13,2,8])
			path([2,12,12,17,22,12])
			path([2,16,12,21,22,16])
		"eq":
			for i in 5:
				var h:float = [3,7,10,5,7][i]
				path([2+i*5,12-h,2+i*5,12+h],2.1)
		"flag":
			for x in [0,7,14]: fill([x,20,x+6,4,x+11,4,x+5,20])
		"crown":
			fill([1,6,7,10,12,3,17,10,23,6,20,17,4,17])
			path([5,20,19,20],2.1)
		"dot": draw_circle(Vector2(12,12),5,tint,true,-1,true)
