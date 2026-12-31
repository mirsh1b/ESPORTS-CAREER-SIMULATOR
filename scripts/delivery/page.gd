extends Control

const DecisionUI = preload("res://scripts/decision_ui.gd")

const K = preload("res://scripts/career_home_kit.gd")
const Art = preload("res://scripts/delivery/art.gd")
const Orders = preload("res://scripts/delivery/orders.gd")
const Places = Orders.PLACES
const Items = Orders.ITEMS
const TABS := ["Витрина","Карта","Быстрый заказ"]
const PINS := [Vector2(.20,.39),Vector2(.52,.22),Vector2(.875,.39),Vector2(.17,.79),Vector2(.48,.85),Vector2(.70,.65)]
const INK := Color("0d1421")
const SURFACE := Color("151f30")
const ORANGE := Color("ffac60")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const HEIGHT := 850

var game: Control
var mode := 0
var shop := 0
var baskets := {}
var pending := false
var quote := 0
var day := 0
var note := ""
var last_state := []
var last_width := 0
var timer := Timer.new()
var confirm := ConfirmationDialog.new()
var canvas: Control
var status: Label
var show_eta := false

func _ready() -> void:
	name="DeliveryPage"
	size_flags_horizontal=SIZE_EXPAND_FILL
	mode=clampi(game.get_meta("delivery_layout",0),0,2)
	add_child(confirm)
	confirm.title="Подтверждение заказа"
	confirm.ok_button_text="Оплатить"
	confirm.cancel_button_text="Отмена"
	confirm.confirmed.connect(_pay)
	confirm.canceled.connect(_cancel)
	add_child(timer)
	timer.wait_time=0.5
	timer.timeout.connect(_refresh)
	timer.start()
	resized.connect(_refresh)
	_refresh()

func _refresh(force := false) -> void:
	if not is_inside_tree() or size.x<300 or game.active_page!="DELIVERY": return
	var c: Dictionary=game.career
	var state := [Orders.Housing.balance(c),Orders.remaining(c)>0,Orders.pending(c),c.get("delivery_order",{}).get("parked",false),Orders.Age.years(c,int(c.get("day",1))),game.browser_shell._busy()]
	if not force and int(size.x)==last_width and last_state==state:
		_update_time(c)
		return
	last_state=state
	last_width=int(size.x)
	var focus := get_viewport().gui_get_focus_owner()
	var focus_name := ""
	if is_instance_valid(canvas):
		if focus!=null and canvas.is_ancestor_of(focus): focus_name=focus.name
		remove_child(canvas)
		canvas.queue_free()
	canvas=Control.new()
	canvas.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(canvas)
	var w := maxf(480,size.x-64 if size.x>=1000 else size.x-24)
	var narrow := w<1390
	var head := 145 if w<1050 else 96
	var side := w if narrow else clampf(w*.29,470,610)
	var main := w if narrow else w-side-26
	var left_h := float(HEIGHT)
	if mode==0 and main<870: left_h=6*310+144
	if mode==2 and main<1180: left_h=6*266+5*17
	custom_minimum_size.y=head+left_h+24+(HEIGHT+24 if narrow else 0)
	K.place(canvas,(size.x-w)/2,0,w,custom_minimum_size.y)
	_header(w,head)
	var area := Control.new()
	canvas.add_child(area)
	K.place(area,0,head,main,left_h)
	match mode:
		0: _gallery(area,main)
		1: _map(area,main)
		2: _quick(area,main)
	_receipt(0 if narrow else main+26,head+left_h+24 if narrow else head,side)
	if not focus_name.is_empty():
		var target := canvas.find_child(focus_name,true,false) as Button
		if target!=null and not target.disabled: target.grab_focus.call_deferred()

func _label(parent: Control, text: String, x: float, y: float, w: float, h: float, pt: int, color := K.INK, bold := true, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := K.label(parent,text,pt,color,bold,align)
	K.fit(label,w,pt,15)
	K.place(label,x,y,w,h)
	return label

func _button(parent: Control, id: String, tip: String, x: float, y: float, w: float, h: float, action: Callable, accent: Color, selected := false) -> Button:
	var btn := K.button(parent,tip,SURFACE.lerp(accent,.11) if selected else SURFACE,accent if selected else K.EDGE,accent,12)
	btn.name=id
	btn.pressed.connect(action)
	K.place(btn,x,y,w,h)
	return btn

func _header(w: float, head: int) -> void:
	var compact := head>100
	Art.icon(canvas,"bag",ORANGE,0,18,46)
	_label(canvas,"Доставка еды",58,8,minf(355,w-215),62,39)
	var balance := Orders.Housing.balance(game.career)
	_label(canvas,"Баланс",w-180,9,180,25,17,K.MUTED,false,RIGHT)
	_label(canvas,"$%d"%balance,w-180,32,180,40,29,K.ACCENT,true,RIGHT)
	var span := minf(634,w if compact else w-545)
	var x := 0.0 if compact else (w-span)/2
	var y := 79 if compact else 14
	for i in 3:
		var width: float = span*[.31,.26,.43][i]
		var b := _button(canvas,"Layout%d"%i,TABS[i],x,y,width-8,53,_switch.bind(i),ORANGE,mode==i)
		var tint := ORANGE if mode==i else K.MUTED
		Art.icon(b,["grid","map","list"][i],tint,16,15,23)
		_label(b,TABS[i],46,0,width-67,53,21,tint,true,CENTER)
		x+=width

func _switch(index: int) -> void:
	mode=index
	game.set_meta("delivery_layout",index)
	_refresh(true)

func _select(index: int) -> void:
	if pending: return
	shop=index
	note=""
	_refresh(true)
	if size.x<1454: game.page_scroll.set_deferred("scroll_vertical",int(custom_minimum_size.y-HEIGHT-24))

func _gallery(area: Control, w: float) -> void:
	var cols := 3 if w>=870 else 1
	var width := (w-18*(cols-1))/cols
	var h := 352 if cols==3 else 292
	for group in 2:
		var y := group*(438 if cols==3 else 1002)
		var heading := "Рестораны" if group==0 else "Магазины"
		var extent := 200 if group==0 else 178
		_label(area,heading,0,y,extent,47,32)
		K.place(K.panel(area,K.EDGE),extent+12,y+25,w-extent-12,1)
		for j in 3:
			var index := group*3+j
			var place: Dictionary=Places[index]
			var accent := Color(place.accent)
			var b := _button(area,"Shop%d"%index,place.title+" · "+place.category,(j%cols)*(width+18),y+60+(j/cols)*(h+18),width,h,_select.bind(index),accent,index==shop)
			var pic := Art.photo(b,place.items[0],4,4,width-8,h-12)
			Art.shade(pic,Color("101724"),true)
			var badge := K.panel(b,Color("0c1222eb"),Color(accent,.6),10)
			K.place(badge,19,19,52,52)
			Art.icon(badge,index,accent,9,9,34)
			var time := K.panel(b,Color("090e19eb"),K.CLEAR,18)
			K.place(time,width-139,19,120,38)
			Art.icon(time,"time",K.INK,12,9,20)
			_label(time,"%d мин"%place.minutes,40,0,78,38,19)
			_label(b,place.title,22,h-96,width-109,46,34)
			var desc: String=place.category+("   ·   18+" if place.get("adult",false) else "")
			_label(b,desc,22,h-51,width-98,36,21,accent)
			if index==shop:
				var active := K.panel(b,accent,K.CLEAR,21)
				K.place(active,width-64,h-68,42,42)
				Art.icon(active,"check",INK,9,9,24)
			else:
				K.place(K.texture(b,K.icon("open",K.INK)),width-57,h-65,30,30)

func _map(area: Control,w: float) -> void:
	var city := Art.photo(area,"city",0,0,w,HEIGHT)
	city.stretch_mode=TextureRect.STRETCH_SCALE
	city.modulate=Color(.68,.72,.82)
	var pw := minf(w*.31,315)
	for i in 6:
		var place: Dictionary=Places[i]
		var accent := Color(place.accent)
		var pos: Vector2=PINS[i]*Vector2(w,HEIGHT)
		var marker := K.panel(area,accent,INK,10)
		K.place(marker,pos.x-10,pos.y-10,20,20)
		K.place(K.panel(area,accent),pos.x-1,pos.y-30,2,23)
		var b := _button(area,"Shop%d"%i,place.title+" · "+place.category,clampf(pos.x-pw/2,4,w-pw-4),pos.y-113,pw,84,_select.bind(i),accent,shop==i)
		Art.photo(b,place.items[0],6,6,72,72)
		_label(b,place.title,91,7,pw-104,37,24,accent)
		_label(b,"%d мин   ·   $%d"%[place.minutes,place.fee],91,42,pw-104,31,18,K.INK,false)
	var home := K.panel(area,K.ACCENT,K.CLEAR,22)
	K.place(home,w*.41-71,HEIGHT*.465,142,48)
	Art.icon(home,"pin",INK,14,10,27)
	_label(home,"Мой дом",49,0,86,48,18,INK)

func _quick(area: Control,w: float) -> void:
	var cols := 2 if w>=1180 else 1
	var width := (w-(cols-1)*18)/cols
	var cell := (width-34)*.5
	for index in Places.size():
		var place: Dictionary=Places[index]
		var accent := Color(place.accent)
		var block := K.panel(area,SURFACE,accent if index==shop else K.EDGE)
		K.place(block,(index/3)*(width+18) if cols==2 else 0,(index%3 if cols==2 else index)*283,width,266)
		Art.icon(block,index,accent,18,14,32)
		_label(block,place.title+("   18+" if place.get("adult",false) else ""),63,6,width-205,47,25,accent)
		_label(block,"%d мин  ·  $%d"%[place.minutes,place.fee],width-152,8,134,42,19,K.MUTED,false,RIGHT)
		var amounts: Array=baskets.get(index,Orders.empty_basket(index))
		var locked := Orders.restricted(game.career,place)
		for i: int in place.items.size():
			var id: String=place.items[i]
			var item: Dictionary=Items[id]
			var tip: String="Добавить в заказ · "+item.title+"\n"+item.detail
			var row := _button(block,"Quick_"+id,tip,12+(i%2)*(cell+10),60+(i/2)*99,cell,92,_change.bind(index,i,1),accent,amounts[i]>0)
			var thumb := 80 if cell>=300 else 62
			Art.photo(row,id,6,(92-thumb)/2,thumb,thumb)
			var x := thumb+18
			var title_w := cell-x-10
			var title := K.label(row,item.title,19 if cell>=300 else 17,K.INK,true)
			title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			title.max_lines_visible=2
			K.place(title,x,2,title_w,54)
			_label(row,"$%d"%item.price,x,53,60,30,20,accent)
			if amounts[i]>0:
				_label(row,"× %d"%amounts[i],cell-103,53,48,30,19,K.INK,true,RIGHT)
			if locked or amounts[i]>=9:
				row.disabled=true
				row.tooltip_text="Доступно с 18 лет" if locked else "В заказе уже 9 шт."
				K.place(K.texture(row,K.icon("lock",K.FAINT)),cell-36,57,22,22)
			else:
				_label(row,"+",cell-46,45,38,42,29,accent,true,CENTER)

func _change(index: int, slot: int, step: int) -> void:
	if pending or Orders.restricted(game.career,Places[index]): return
	var amounts: Array=baskets.get(index,Orders.empty_basket(index))
	amounts[slot]=clampi(amounts[slot]+step,0,9)
	baskets[index]=amounts
	shop=index
	note=""
	_refresh(true)

func _update_time(c: Dictionary) -> void:
	var left := Orders.remaining(c)
	if left>0:
		status.text="%s  ·  В пути ещё %d мин"%[c.delivery_order.place,left]
	elif show_eta:
		status.text="Прибытие к "+Orders.Calendar.clock_text((Orders.stamp(c)+Places[shop].minutes)%1440)

func _receipt(x: float, y: float, w: float) -> void:
	var place: Dictionary=Places[shop]
	var accent := Color(place.accent)
	var box := K.panel(canvas,SURFACE,K.EDGE,16)
	K.place(box,x,y,w,HEIGHT)
	var banner := Art.photo(box,place.items[0]+"_front",5,5,w-10,122)
	Art.shade(banner,INK,false)
	var logo := K.panel(box,INK,accent,16)
	K.place(logo,w-84,12,56,56)
	Art.icon(logo,shop,accent,9,9,38)
	_label(box,place.title,w*.34,68,w*.66-28,51,33,K.INK,true,RIGHT)
	var c: Dictionary=game.career
	var restricted := Orders.restricted(c,place)
	var amounts: Array=baskets.get(shop,Orders.empty_basket(shop))
	var total := Orders.total(shop,amounts)
	var count := 0
	_label(box,"Меню" if shop<3 else "Товары   ·   18+",24,134,w-200,45,25)
	Art.icon(box,"time",accent,w-146,145,22)
	_label(box,"%d мин"%place.minutes,w-120,133,95,46,22,accent,true,RIGHT)
	for i: int in place.items.size():
		var id: String=place.items[i]
		var item: Dictionary=Items[id]
		var top := 186+i*99
		count+=amounts[i]
		Art.photo(box,id,22,top,86,86)
		_label(box,item.title,124,top,w-215,40,22)
		_label(box,item.detail,124,top+42,w-295,39,17,K.MUTED,false)
		_label(box,"$%d"%item.price,w-87,top,63,38,22,accent,true,RIGHT)
		for step in [-1,1]:
			var minus: bool=step<0
			var action: String=("Убрать" if minus else "Добавить")+" · "+item.title
			var b := _button(box,("Minus_" if minus else "Plus_")+id,action,w-(151 if minus else 63),top+42,40,40,_change.bind(shop,i,step),accent)
			b.disabled=restricted or (amounts[i]<=0 if minus else amounts[i]>=9)
			if b.disabled:
				b.tooltip_text="Доступно с 18 лет" if restricted else ("В заказе нет этой позиции" if minus else "В заказе уже 9 шт.")
			_label(b,"−" if minus else "+",0,0,40,38,25,K.FAINT if b.disabled else accent,true,CENTER)
		_label(box,str(amounts[i]),w-111,top+42,48,40,20,K.INK,true,CENTER)
	K.place(K.panel(box,K.EDGE),24,585,w-48,1)
	var home: String=Orders.Housing.HOMES[Orders.Housing.current(c)].title
	_label(box,"Товары  ×  %d"%count,24,598,w-158,35,21,K.MUTED,false)
	_label(box,"$%d"%maxi(0,total-place.fee),w-132,598,108,35,22,K.INK,true,RIGHT)
	_label(box,"Доставка  ·  "+home,24,638,w-158,35,21,K.MUTED,false)
	_label(box,"$%d"%place.fee,w-132,638,108,35,22,K.INK,true,RIGHT)
	var left := Orders.remaining(c)
	var reason := ""
	if left>0: reason="Дождись текущего заказа"
	elif Orders.pending(c): reason="Распакуй текущий заказ"
	elif restricted: reason="Доступно персонажам с 18 лет"
	elif game.browser_shell._busy(): reason="Заверши текущую активность"
	elif total>Orders.Housing.balance(c): reason="Не хватает $%d"%(total-Orders.Housing.balance(c))
	elif count==0: reason="Добавь товары кнопкой «+»"
	var message := reason
	if left==0 and Orders.pending(c):
		if c.delivery_order.get("parked",false): message="Пакет у холодильника · F6 в квартиру"
		else: message="Пакет в руке · открой холодильник" if Orders.carrying(c) else "Пакет у входной двери · F6 в квартиру"
	elif left==0 and not note.is_empty(): message=note
	elif left==0 and c.has("delivery_order") and count==0 and not restricted:
		message="Доставлено  ·  %s  ·  $%d"%[c.delivery_order.place,c.delivery_order.paid]
	show_eta=message.is_empty()
	status = _label(box,message,24,680,w-48,55,20,K.ACCENT if left>0 or message.begins_with("Доставлено") else K.MUTED,true,CENTER)
	_update_time(c)
	if c.has("delivery_order"):
		var lines := PackedStringArray()
		for id in c.delivery_order.contents:
			lines.append("%s × %d"%[Orders.receipt_title(c.delivery_order,id),c.delivery_order.contents[id]])
		status.tooltip_text="Последний заказ\n"+"\n".join(lines)
		status.mouse_filter=MOUSE_FILTER_STOP
	var order := K.button(box,"Оформить заказ" if reason.is_empty() else reason,accent,K.CLEAR,accent,12,true)
	order.name="Checkout"
	K.place(order,24,749,w-48,74)
	order.pressed.connect(_ask)
	order.disabled=not reason.is_empty() or pending
	order.add_theme_stylebox_override("disabled",K.skin(K.EDGE,K.CLEAR,12))
	var tint := K.MUTED if order.disabled else INK
	Art.icon(order,"bag",tint,25,22,28)
	_label(order,"Оплачено" if Orders.pending(c) else "Заказать",68,0,w-245,74,25,tint)
	_label(order,"$%d"%(c.delivery_order.paid if Orders.pending(c) else total),w-192,0,117,74,29,tint,true,RIGHT)

func _cancel() -> void:
	pending=false
	_refresh(true)

func _available() -> bool:
	return is_inside_tree() and game.active_page=="DELIVERY" and not game.browser_shell._busy() and not game.closing_career and not game.close_requested

func _ask() -> void:
	if pending or not _available() or not baskets.has(shop): return
	pending=true
	game._pause_clock(false)
	if not await game._await_player_boundary() or not _available():
		_cancel()
		return
	var amounts: Array=baskets[shop]
	quote=Orders.total(shop,amounts)
	day=game.career.day
	var place: Dictionary=Places[shop]
	if quote<=0 or quote>Orders.Housing.balance(game.career) or Orders.pending(game.career) or Orders.restricted(game.career,place):
		_cancel()
		return
	var lines := PackedStringArray([place.title])
	for i in amounts.size():
		if amounts[i]>0: lines.append("%s × %d"%[Items[place.items[i]].title,amounts[i]])
	lines.append("Доставка за %d мин · $%d"%[place.minutes,place.fee])
	lines.append("К оплате $%d. Останется $%d."%[quote,Orders.Housing.balance(game.career)-quote])
	confirm.dialog_text="\n".join(lines)
	DecisionUI.ask(confirm,"ДОСТАВКА ЕДЫ",DecisionUI.GOLD,"Оплатить",504)

func _pay() -> void:
	if not pending: return
	pending=false
	if not _available():
		_refresh(true)
		return
	if game.clock_step_active or day!=game.career.day or not Orders.purchase(game.career,shop,baskets[shop],quote,get_node("/root/SaveManager").stage_career):
		note="Заказ не прошёл. Деньги не списаны."
	else:
		baskets.erase(shop)
		note=""
		game.browser_shell.refresh_status()
	_refresh(true)
