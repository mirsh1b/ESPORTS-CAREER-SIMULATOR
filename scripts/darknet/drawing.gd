extends Control

var mode: String
var col: Color
var data: Array

func _draw() -> void:
	var w:=size.x
	var h:=size.y
	match mode:
		"mark":
			# Rising, open A with a separate rank chevron.
			draw_set_transform(Vector2.ZERO,0.,size/64.)
			draw_colored_polygon(PackedVector2Array([Vector2(1,54),Vector2(31,8),Vector2(43,8),Vector2(62,54),Vector2(48,54),Vector2(35,23),Vector2(15,54)]),col)
			draw_colored_polygon(PackedVector2Array([Vector2(22,54),Vector2(35,34),Vector2(44,54),Vector2(34,48)]),Color("#c1a8ff"))
		"wave":
			for i in 48:
				var p:=PackedVector2Array()
				var t:=float(i)/47.0
				for j in 128:
					var f:=float(j)/127.
					var a:=.70+t*.92-.58*f+.19*sin(f*8.0+2.55*t)+.18*cos(f*6.8+1.5*t)
					p.append(Vector2(f*w,a*h))
				draw_polyline(p,Color(col,.05+pow(t,.52)*.49),1.2,true)
		"tile":
			draw_rect(Rect2(0,0,w,h),Color(col,.12))
			var st:=int(data[0]) if data.size() else 121
			for r in 5:
				for x in 3:
					if (st>>((r*3+x)%15))&1:
						for k in [x,4-x]:
							draw_rect(Rect2(w*(k+1)/7,h*(r+1)/7,w/7+0.12,h/7+.12),col)
		"trend":
			if data.size()<2: return
			var low:=float(data.min())-15
			var high:=float(data.max())+10
			for j in 4:
				draw_dashed_line(Vector2(0,h*j/3.),Vector2(w,h*j/3.),Color("#49465a"),1.,6.)
			var points:=PackedVector2Array()
			for i in data.size():
				var p:=Vector2(i*w/(data.size()-1),h*(1.0-(float(data[i])-low)/(high-low)))
				points.append(p)
			for i in points.size()-1:
				var a:=points[i]
				var b:=points[i+1]
				draw_polygon(PackedVector2Array([a,b,Vector2(b.x,h),Vector2(a.x,h)]),PackedColorArray([Color(col,.19),Color(col,.19),Color(col,.005),Color(col,.005)]))
			draw_polyline(points,col,4,true)
			for p in points:
				draw_circle(p,6,Color("#14141b"),true,-1,true)
				draw_circle(p,4,col,true,-1,true)
			draw_circle(points[-1],11,Color(col,.18),true,-1,true)
			draw_circle(points[-1],6,col,true,-1,true)
