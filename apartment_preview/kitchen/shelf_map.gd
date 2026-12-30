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

func _slot_rect(slot:int,shape:=Vector2i.ONE) -> Rect2:
	if Orders.on_door(slot):
		return Rect2(19+52*(slot-Orders.SHELF_CAPACITY),366,48,36)
	var level:=Orders.SHELVES.find(slot/6*6)
	return Rect2(19+86*(slot%3),86+94*level+33*(2-(slot/3)%2-shape.y),86*shape.x-4,33*shape.y-4)

func _receipt(factor:float):
	var order:Dictionary=courier.career.delivery_order
	var amounts:Dictionary=order.get("bag",order.contents)
	draw_set_transform(Vector2(22,58)*factor,0.,Vector2.ONE*factor)
	panel(Rect2(0,0,292,52+27*amounts.size()),Color("0e1821ef"),13,Color("47545d"))
	line(15,26,"В пакете",MINT,16)
	line(112,25,order.get("place","Доставка"),MUTED,13,165)
	draw_line(Vector2(15,36),Vector2(277,36),Color("354650"))
	var y:=58
	for id in amounts:
		line(15,y,Orders.receipt_title(order,id),LIGHT,14,226)
		line(248,y,"× %d"%int(amounts[id]),MINT,14,38)
		y+=27

func _draw():
	if not is_instance_valid(courier): return
	var factor:=minf(size.y/790.,size.x/1250.)
	if courier.carrying(): _receipt(factor)
	if courier.player.mode!="fridge": return
	var stock:Array=courier.career.get("cold_stock",[])
	var used:=Orders.occupied(stock)
	var cans:=used.filter(func(slot):return Orders.on_door(slot)).size()
	var bag:bool=courier.carrying() or courier.parked()
	var h:=454 if stock.is_empty() else 594
	if bag: h+=67 if courier.carrying() else 39
	draw_set_transform(Vector2(size.x-316*factor,(size.y-h*factor)*.46),0.,Vector2.ONE*factor)
	panel(Rect2(0,0,292,h),Color("0e1821f5"),16,Color("47545d"))
	line(19,34,"Холодильник",LIGHT,21)
	line(210,33,"%d / %d"%[used.size(),Orders.CAPACITY],MINT,16,65)
	for i in Orders.CAPACITY:
		panel(Rect2(19+11*i,48,9,4),MINT if i<used.size() else Color("34424d"),2)
	for level in Orders.SHELVES.size():
		var y:=78+level*94
		line(19,y,["Верхняя полка","Средняя полка","Нижняя полка"][level],MUTED,14)
	line(19,357,"Дверца · энергетики",MUTED,14)
	line(234,357,"%d / %d"%[cans,Orders.DOOR_CAPACITY],MINT,14,44)
	for slot in Orders.CAPACITY:
		if slot in used: continue
		var cell:=_slot_rect(slot)
		panel(cell,Color("1e2c36"),6)
		draw_circle(cell.get_center(),2,Color("425461"))
	for i in stock.size():
		var item:Dictionary=stock[i]
		var slot:=int(item.slot)
		var rect:=_slot_rect(slot,Orders.shape(item.id))
		var chosen:bool=i==courier.selection
		panel(rect,Color("225049") if chosen else Color("22313e"),6,MINT if chosen else Color("334451"))
		var icon_id:String={"ice":"energy","wine":"cherry"}.get(item.id,item.id)
		var path:="res://assets/delivery/"+icon_id+".webp"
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
	draw_line(Vector2(19,413),Vector2(273,413),Color("354650"))
	if stock.is_empty():
		line(19,439,"На полках есть место",MUTED,15)
	else:
		var item:Dictionary=stock[courier.selection]
		line(19,441,item.title,LIGHT,19)
		var detail:String=Orders.ITEMS.get(item.id,{}).get("detail","")
		var warning:=Orders.alcohol(item.id) and Orders.alcohol_level(courier.career)>=5
		if not Orders.use_label(item.id).is_empty(): detail=Orders.effect_hint(courier.career,item.id)
		line(19,461,detail,Color("ff917a") if warning else MUTED,13)
		var verb:=Orders.use_label(item.id)
		if not verb.is_empty():
			panel(Rect2(19,475,254,36),MINT,8)
			panel(Rect2(26,482,65,22),Color("195549"),5)
			line(33,498,"Пробел",LIGHT,13,54)
			line(103,499,verb,INK,16)
			if Orders.shape(item.id).x>1:
				line(217,499,"%d / 4"%Orders.portions(item),INK,14,49)
		else: line(19,499,"Только хранение",MUTED,14)
		if Orders.energy_drink(item.id):
			key(19,538,"R","Выбор",98)
			key(100,538,"T","Сдвиг",176)
			key(178,538,"B","На полку" if Orders.on_door(int(item.slot)) else "На дверцу",278)
		else:
			key(19,538,"R","Выбрать",128)
			key(137,538,"T","Переставить",276)
		key(19,568,"X ×2","Выбросить",167)
		key(172,568,"E","Закрыть",276)
	if courier.carrying():
		key(19,h-48,"F","Разложить из пакета",276)
		key(19,h-19,"Q","Оставить у холодильника",276)
	elif courier.parked():
		key(19,h-19,"Q","Поднять пакет",276)
