extends Control
## The 2D screen reuses the physical LCD artwork. One hidden Control, no
## polling, external files, callbacks into a game, or render-to-texture pass.
## All desk contents below belong to the fictional machine, not the host PC.
signal return_requested

const TITLES := ["Компьютер","Документы","Сеть","Музыка","Старые демо","Корзина"]
const CHECKS := ["Разобрать пару старых записей","Проверить микрофон","Оставить место на диске"]
const DETAILS := [
	["NORTH   •   Micro ATX N76-M","Dual Core  2,80 ГГц     /     2 ГБ DDR2 · 800 МГц","G84   •   512 МБ     /     PCI Express","Тайга   •   SATA, 320 ГБ     /     DVD-RW","Меридиан Линия 17   •   1280 × 1024"],
	[],
	["Подключение по локальной сети","Кабель не подключён.","","","Автономный режим"],
	["Папка «Музыка»","","Здесь пока нет записей.","","0 файлов"],
	["Заметки к записям","01    Вчера слишком поздно дал инфу.","02    На выходе не проверил угол.","03    Пересмотреть последние два раунда.","3 заметки"],
	["Корзина пуста.","","","","0 объектов"]
]
const CLOSED := -1
const RETURN := 20
const MENU := 21
const CLOSE := 22
const CLEAR := 23
const FIRST_TASK := 30
var hosted_message:="Открываем главное меню FTL…"
var hosted_transition:=false
var glass_aspect:=1.25
var _screen: Texture2D
var _open := CLOSED
var _menu := false
var _checked := 0
var _blend := .0
var _font: Font
var _hot := CLOSED
var _targets: Array[Dictionary] = []

func attach(texture:Texture2D) -> void:
	_screen=texture
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	clip_contents=true
	_font=get_theme_default_font()
	mouse_exited.connect(_clear_hot)

func cover(amount:float) -> void:
	_blend=clampf(amount,0.,1.)
	modulate.a=smoothstep(.0,.68,_blend)
	queue_redraw()

func dismiss() -> void:
	_menu=false
	_open=CLOSED
	_clear_hot()
	queue_redraw()

func _clear_hot() -> void:
	_hot=CLOSED
	mouse_default_cursor_shape=Control.CURSOR_ARROW
	queue_redraw()

func _hit(point: Vector2) -> int:
	for i in range(_targets.size()-1,-1,-1):
		if _targets[i].rect.has_point(point): return _targets[i].action
	return CLOSED

func _gui_input(event:InputEvent) -> void:
	if hosted_transition or _blend<.999: return
	if event is InputEventMouseMotion:
		var action:=_hit(event.position)
		if _hot!=action:
			_hot=action
			mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if _hot>=0 else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		accept_event()
		_activate(_hit(event.position))

func _activate(action:int) -> void:
	if action==RETURN:
		return_requested.emit()
		return
	if action==MENU:
		_menu=not _menu
	else:
		_menu=false
		if action>=0 and action<TITLES.size():
			_open=action
		elif action==CLOSE:
			_open=CLOSED
		elif action>=FIRST_TASK and action<FIRST_TASK+CHECKS.size():
			_checked^=1<<(action-FIRST_TASK)
	_clear_hot()

func _zone(r:Rect2,action:int) -> void:
	_targets.append({"rect":r,"action":action})

func _text(at:Vector2,label:String,px:float,ink:Color,width:float=-1.) -> void:
	draw_string(_font,at.round(),label,HORIZONTAL_ALIGNMENT_LEFT,width,maxi(8,roundi(px)),ink)

func _symbol(index:int,at:Vector2,u:float) -> void:
	# Pixel-snapped redraw of the same six old desktop glyphs. At 720p the
	# original tiny lettering on the physical LCD is no longer legible.
	draw_set_transform(at.round(),.0,Vector2.ONE*u)
	var edge:=Color("cbe4f3")
	var shade:=Color(.03,.095,.17,.48)
	match index:
		0:
			draw_rect(Rect2(-18,-14,36,27),shade)
			draw_rect(Rect2(-17,-15,34,25),Color("b1c8da"))
			draw_rect(Rect2(-14,-12,28,19),Color("3975a0"))
			draw_line(Vector2(-12,5),Vector2(-1,-10),Color("5086ab"),2.0)
			draw_rect(Rect2(-4,10,8,4),Color("93adbe"))
			draw_rect(Rect2(-12,14,24,3),edge)
		2:
			draw_circle(Vector2(0,1),16.,shade)
			draw_circle(Vector2.ZERO,15.,Color("4e92b7"))
			draw_arc(Vector2.ZERO,15.,0.,TAU,32,edge,1.,true)
			for i in [-1,0,1]:
				var w:=14.8 if i==0 else 12.5
				draw_line(Vector2(-w,8*i),Vector2(w,8*i),edge,1.,true)
			draw_set_transform(at.round(),.0,Vector2(.49,1.)*u)
			draw_arc(Vector2.ZERO,15.,0.,TAU,32,edge,1.15,true)
		5:
			draw_rect(Rect2(-12,-11,25,29),shade)
			draw_rect(Rect2(-12,-11,24,28),Color("bcd3de"))
			draw_rect(Rect2(-15,-15,30,4),edge)
			for i in [-1,0,1]: draw_line(Vector2(i*6,-8),Vector2(i*5,13),Color("637f97"),1.25)
		_:
			draw_rect(Rect2(-18,-10,36,25),shade)
			draw_rect(Rect2(-18,-14,15,7),Color("bc9557"))
			draw_rect(Rect2(-18,-11,36,24),Color("c29a59"))
			draw_rect(Rect2(-14,-8,28,7),Color("f5e5c4"))
			draw_colored_polygon(PackedVector2Array([Vector2(-18,-4),Vector2(20,-4),Vector2(17,14),Vector2(-18,14)]),Color("e0bc79"))
			draw_line(Vector2(-18,-4),Vector2(19,-4),Color("f3d89e"),1.)
			var mark:=Color("54402e")
			if index==3:
				draw_circle(Vector2(-4,8),2.6,mark)
				draw_line(Vector2(-2,8),Vector2(-2,-2),mark,1.7)
				draw_line(Vector2(-2,-1),Vector2(4,1),mark,2.)
			elif index==4:
				draw_colored_polygon(PackedVector2Array([Vector2(-4,-1),Vector2(6,5),Vector2(-4,11)]),mark)
	draw_set_transform(Vector2.ZERO)

func _slice(r:Rect2,crop:Rect2) -> void:
	if r.has_area(): draw_texture_rect_region(_screen,r,crop)

func _draw() -> void:
	_targets.clear()
	if (not hosted_transition and not _screen) or size.x<1. or size.y<1.: return
	# Start at the exact projected dimensions of the 5:4 LCD. The shell
	# stays visible through the brief expansion. Keep the toolbar, desktop
	# icons and their hit boxes pixel-aligned once the desktop fills the view.
	var glass_h:=minf(size.y/1.085,size.x/(glass_aspect*1.076))
	var glass:=Vector2(glass_aspect,1.)*glass_h
	var p:=smoothstep(.0,1.,_blend)
	var frame:=Rect2(.5*(size-glass)*(1.-p),glass.lerp(size,p))
	if hosted_transition:
		draw_rect(frame,Color("101c2a"))
		if _blend>.8:
			var px := maxf(24.,size.y*.042)
			_text(Vector2(size.x*.10,size.y*.53),hosted_message,px,Color("e5f1fc"),size.x*.82)
			_text(Vector2(size.x*.10,size.y*.61),"Локальный тест · отдельный профиль",px*.55,Color("a7c3d5"),size.x*.82)
		return
	var tl:=frame.position
	var w:=frame.size.x
	var h:=frame.size.y
	var initial:=glass_h/1024.
	var u:=lerpf(initial,minf(size.y/720.,size.x/645.),p)
	var bar:=lerpf(34.*initial,39.*u,p)
	var sky:=h-bar
	var bar_y:=tl.y+sky
	draw_rect(frame,Color("26394f"))
	# Fill from the artwork area only, without stretching birds, roofs or
	# cables on a wide screen. The disk still contains just the one bitmap.
	var uniform:=maxf(w/1180.,sky/989.)
	var crop:=Vector2(w,sky)/uniform
	var margin:=Vector2(1180.,989.)-crop
	var area:=Rect2(Vector2(100.,0.)+margin*Vector2(.46,.555),crop)
	_slice(Rect2(tl,Vector2(w,sky)),area)
	var leaf:=bar/34.
	_slice(Rect2(tl.x,bar_y,202.*leaf,bar),Rect2(0,990,202,34))
	_slice(Rect2(tl.x+202.*leaf,bar_y,w-342.*leaf,bar),Rect2(230,990,809,34))
	_slice(Rect2(tl.x+w-140.*leaf,bar_y,140.*leaf,bar),Rect2(1140,990,140,34))
	var ink:=Color("d9edf9")
	var accent:=Color("335c80")
	for i in TITLES.size():
		var box:=Rect2(tl+Vector2(5.,9.+86.*i)*u,Vector2(108.,78.)*u)
		_zone(box,i)
		if _hot==i:
			draw_rect(box,Color(.73,.88,.99,.14))
			draw_rect(box,Color(.68,.87,1.,.51),false,1.)
		var center:=box.position+Vector2(54.,27.)*u
		_symbol(i,center,u)
		var font_px:=maxi(8,roundi(13.*u))
		var label:String=TITLES[i]
		var tw:=_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1.,font_px).x
		var text_at:=center+Vector2(-.5*tw,36.*u)
		draw_string_outline(_font,text_at.round(),label,HORIZONTAL_ALIGNMENT_LEFT,-1.,font_px,maxi(2,roundi(2.*u)),Color(.015,.048,.095,.68))
		_text(text_at,label,float(font_px),Color("f0f7fc"))
	_zone(Rect2(tl.x,bar_y,98.*leaf,bar),MENU)
	for i in 3:
		_zone(Rect2(tl.x+(99.+i*32.)*leaf,bar_y,32.*leaf,bar),[1,0,2][i])
	var back:=Rect2(tl.x+w-140.*leaf-151.*u,bar_y+4.*u,146.*u,bar-8.*u)
	draw_rect(back,Color("507da1") if _hot==RETURN else accent)
	draw_rect(back,Color("6385a7"),false,1.)
	_text(back.position+Vector2(13,21)*u,"F    К креслу",15.*u,ink)
	_zone(back,RETURN)
	if _open!=CLOSED:
		_dialog(frame,u)
	if _menu:
		var menu:=Rect2(tl.x+4.*u,bar_y-248.*u,239.*u,248.*u)
		draw_rect(menu.grow(2.*u),Color("284867"))
		draw_rect(menu,Color("f4f6f7"))
		_zone(menu,CLEAR)
		for i in 7:
			var id:=i if i<6 else RETURN
			var row:=Rect2(menu.position+Vector2(3,5+34*i)*u,Vector2(233,33)*u)
			if _hot==id: draw_rect(row,Color("cbe4f3"))
			_text(row.position+Vector2(14,22)*u,TITLES[i] if i<6 else "F    Вернуться в кресло",15.*u,Color("142b40"))
			_zone(row,id)
	# Shrink the last open window smoothly back to the same physical LCD,
	# never popping its content off as soon as the user requests a return.
	if p<1.:
		draw_texture_rect(_screen,frame,false,Color(1.,1.,1.,1.-p))

func _dialog(frame:Rect2,u:float) -> void:
	var span:=Vector2(478,274)*u
	var tl:=(frame.get_center()-.5*span).round()
	var win:=Rect2(tl,span)
	var ink:=Color("223648")
	var muted:=Color("53718b")
	_zone(win,CLEAR)
	draw_rect(Rect2(tl+Vector2(3,6)*u,span).grow(6.*u),Color(.035,.075,.11,.24))
	draw_rect(win.grow(4.*u),Color("31526f"))
	draw_rect(win.grow(2.*u),Color("6d8da9"),false,1.)
	draw_rect(win,Color("f7f8f6"))
	draw_rect(Rect2(tl,Vector2(478,36)*u),Color("31526f"))
	_text(tl+Vector2(13,23)*u,TITLES[_open],16.*u,Color("ffffff"))
	var x:=Rect2(tl+Vector2(433,3)*u,Vector2(42,27)*u)
	draw_rect(x,Color("b54339") if _hot==CLOSE else Color("8c4741"))
	var mid:=x.get_center()
	for sign_x in [-1,1]:
		var d:=Vector2(sign_x*5.,5.)*u
		draw_line(mid-d,mid+d,Color.WHITE,maxf(1.,1.5*u),true)
	_zone(x,CLOSE)
	draw_rect(Rect2(tl+Vector2(0,237)*u,Vector2(478,37)*u),Color("e3eaf0"))
	if _open==1:
		_text(tl+Vector2(21,74)*u,"На вечер.txt",18.*u,ink)
		var total:=0
		for i in CHECKS.size():
			var row:=Rect2(tl+Vector2(12,91+44*i)*u,Vector2(454,40)*u)
			_zone(row,FIRST_TASK+i)
			if _hot==FIRST_TASK+i: draw_rect(row,Color("deecf6"))
			var box:=Rect2(row.position+Vector2(10,11)*u,Vector2(18,18)*u)
			draw_rect(box,muted,false,maxf(1.,u))
			var done:=(_checked & (1<<i))!=0
			if done:
				total+=1
				var origin:=box.position
				draw_polyline(PackedVector2Array([origin+Vector2(4,8)*u,origin+Vector2(8,13)*u,origin+Vector2(15,4)*u]),Color("357768"),2.*u,true)
			_text(row.position+Vector2(42,26)*u,CHECKS[i],16.*u,muted if done else ink)
		_text(tl+Vector2(22,261)*u,"Готово: %d из %d"%[total,CHECKS.size()],14.*u,muted)
	else:
		var lines:Array=DETAILS[_open]
		for i in lines.size():
			var y:=int([76,119,162,205,261][i])
			_text(tl+Vector2(22,y)*u,lines[i],float([18,16,16,16,14][i])*u,muted if i==4 else ink)
