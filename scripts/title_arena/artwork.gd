extends Control
## Artwork for the in-menu music deck.
func _init() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	clip_contents=true

func _draw() -> void:
	var ink := Color("#090f22")
	draw_rect(Rect2(Vector2.ZERO,size),ink)
	var p:=PackedVector2Array([Vector2(0,0),Vector2(size.x,0),size,Vector2(0,size.y)])
	draw_polygon(p,PackedColorArray([Color("#132c55"),Color("#2149ab"),Color("#28b6b0"),Color("#4657b9")]))
	var sun := Vector2(size.x*.5,size.y*.415)
	var rd := size.x*.329
	for i in range(10,0,-1):
		draw_circle(sun,rd*(1.+i*.07),Color("#56f5c514"),true,-1,true)
	draw_circle(sun,rd,Color("#a1ffe3"),true,-1,true)
	for i in range(13):
		var y := (i-5)*rd/8.
		var dx := sqrt(rd*rd-y*y)
		draw_line(sun+Vector2(-dx,y),sun+Vector2(dx,y),Color("#1cafbe"),1.+.46*i)
	for i in range(28):
		var x := i*size.x/28
		var h := (0.65-absf(i-14)/90.-.12*absf(sin(i*20.)))*size.y
		var w := size.x/28+1
		draw_rect(Rect2(x,h,w,size.y-h),Color("#182a59"))
		if i%4==0: draw_line(Vector2(x,h),Vector2(x,h-14),Color("#182a59"),1.7)
	for i in range(16):
		var x := i*size.x/16
		var h :float= (0.71-absf(i-8)/42.-.1*absf(sin(i*8.13)))*size.y
		var w := size.x/16+1
		draw_rect(Rect2(x,h,w,size.y-h),ink)
		for j in 3:
			draw_rect(Rect2(x+2,h+4+j*5,w*.38,1.3),Color("#56f5c5"))
	var y0 := size.y*.715
	draw_rect(Rect2(0,y0,size.x,size.y-y0),Color("#0e1e3c"))
	draw_line(Vector2(0,y0),Vector2(size.x,y0),Color("#56f5c5"),2)
	for i in range(-10,11):
		draw_line(Vector2(size.x*.5+i*4,y0),Vector2(size.x*.5+i*37,size.y),Color("#4085cbc4"),1.1,true)
	for j in [1,4,10,20,34,52]:
		draw_line(Vector2(0,y0+j),Vector2(size.x,y0+j),Color("#3fa6bfdc"),1.2,true)
