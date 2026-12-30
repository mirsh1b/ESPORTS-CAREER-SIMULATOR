extends Control

const Orders=preload("res://scripts/delivery/orders.gd")
const LIGHT:=Color("f7fafb")
const MUTED:=Color("a7bbc6")
const MINT:=Color("75e3c2")
const INK:=Color("0d1920")
var courier
var font:Font
# Canvas draw commands keep RIDs, not owning references.
var _icons:Dictionary={}

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	font=ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func panel(rect:Rect2,bg:Color,radius:int,outline:=Color.TRANSPARENT):
	var style:=StyleBoxFlat.new()
	style.bg_color=bg
	style.set_corner_radius_all(radius)
	if outline.a>0:
		style.set_border_width_all(1)
		style.border_color=outline
	draw_style_box(style,rect)

func line(x:float,y:float,copy:String,tint:=LIGHT,px:=16,width:=258.):
	while px>11 and font.get_string_size(copy,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		px-=1
	draw_string(font,Vector2(x,y),copy,HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)

func key(x:float,y:float,shortcut:String,copy:String,end:float):
	var width:=maxf(23.,font.get_string_size(shortcut,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+11.)
	panel(Rect2(x,y-15,width,21),Color("273944"),5,Color("425461"))
	draw_string(font,Vector2(x,y),shortcut,HORIZONTAL_ALIGNMENT_CENTER,width,12,LIGHT)
	line(x+width+6,y,copy,MUTED,13,end-x-width-6)

func _draw():
	if not is_instance_valid(courier): return
	var stock:Array=courier.career.get("cold_stock",[])
	var used:=Orders.occupied(stock)
	var factor:=minf(size.y/790.,size.x/1250.)
	var bag:bool=courier.carrying() or courier.parked()
	var h:=326 if stock.is_empty() else 466
	if bag: h+=67 if courier.carrying() else 39
	draw_set_transform(Vector2(size.x-316*factor,(size.y-h*factor)*.46),0.,Vector2.ONE*factor)
	panel(Rect2(0,0,292,h),Color("0e1821f5"),16,Color("47545d"))
	line(19,34,"Холодильник",LIGHT,21)
	line(215,33,"%d / 12"%used.size(),MINT,16,63)
	for i in 12:
		panel(Rect2(19+21.4*i,48,18.5,4),MINT if i<used.size() else Color("34424d"),2)
	for level in 2:
		var y:=78+level*111
		line(19,y,"Средняя полка" if level==0 else "Нижняя полка",MUTED,14)
		for j in 6:
			if level*6+j not in used:
				var pos:=Vector2(19+86*(j%3),y+9+39*(1-j/3))
				panel(Rect2(pos,Vector2(82,35)),Color("1e2c36"),6)
				draw_circle(pos+Vector2(41,17),2,Color("425461"))
	for i in stock.size():
		var item:Dictionary=stock[i]
		var slot:=int(item.slot)
		var shape:=Orders.shape(item.id)
		var rect:=Rect2(19+86*(slot%3),87+111*(slot/6)+39*(2-(slot/3)%2-shape.y),86*shape.x-4,39*shape.y-4)
		var chosen:bool=i==courier.selection
		panel(rect,Color("225049") if chosen else Color("22313e"),6,MINT if chosen else Color("334451"))
		var path:="res://assets/delivery/"+str(item.id)+".webp"
		if ResourceLoader.exists(path):
			if not _icons.has(path): _icons[path]=load(path)
			var tex:Texture2D=_icons[path]
			var box:=rect.grow(-3.)
			var dims:=tex.get_size()
			var scale_to_fit:=minf(box.size.x/dims.x,box.size.y/dims.y)
			var crop:=dims*.80
			var fit:=crop*scale_to_fit*1.25
			draw_texture_rect_region(tex,Rect2(rect.get_center()-fit*.5,fit),Rect2((dims-crop)*.5,crop))
		if chosen: draw_circle(rect.position+Vector2(8,8),3,MINT)
	draw_line(Vector2(19,285),Vector2(273,285),Color("354650"))
	if stock.is_empty():
		line(19,311,"На полках есть место",MUTED,15)
	else:
		var item:Dictionary=stock[courier.selection]
		line(19,313,item.title,LIGHT,19)
		var detail:String=Orders.ITEMS.get(item.id,{}).get("detail","")
		var warning:=Orders.alcohol(item.id) and Orders.alcohol_level(courier.career)>=5
		if not Orders.use_label(item.id).is_empty(): detail=Orders.effect_hint(courier.career,item.id)
		line(19,333,detail,Color("ff917a") if warning else MUTED,13)
		var verb:=Orders.use_label(item.id)
		if not verb.is_empty():
			panel(Rect2(19,347,254,36),MINT,8)
			panel(Rect2(26,354,65,22),Color("195549"),5)
			line(33,370,"Пробел",LIGHT,13,54)
			line(103,371,verb,INK,16)
			if Orders.shape(item.id).x>1:
				line(217,371,"%d / 4"%Orders.portions(item),INK,14,49)
		else: line(19,371,"Только хранение",MUTED,14)
		key(19,410,"R","Выбрать",128)
		key(137,410,"T","Переставить",276)
		key(19,440,"X ×2","Выбросить",167)
		key(172,440,"E","Закрыть",276)
	if courier.carrying():
		key(19,h-48,"F","Разложить из пакета",276)
		key(19,h-19,"Q","Оставить у холодильника",276)
	elif courier.parked():
		key(19,h-19,"Q","Поднять пакет",276)
