extends Control
## A single row for the full-width directories, statistics and legacy body pages.
## Lives under the browser clock, never adds a second site header or sidebar.
const K = preload("res://scripts/hltv_teams/kit.gd")
const TABS := [["CLUBS","Рейтинг",119],["PRO_STATS","Статистика",157],["TOURNAMENTS","Турниры",130],["RESULTS","Результаты",155],["NEWS","Новости",122],["GENERATIONS","Поколения",148]]
const PERSONAL := [["ROSTER","Мой состав","team",168],["CAREER","Контракты","paper",158],["MARKET","Рынок клубов","market",199]]

var selected: String
var route: Callable

func setup(key: String,callback: Callable) -> void:
	selected=key
	route=callback
	name="HLTVFixedNav"
	custom_minimum_size.y=85
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	if size.x<100: return
	K.wipe(self)
	var width:=K.content_width(size.x)
	draw_nav(self,(size.x-width)/2.0,width,selected,route)

static func draw_nav(parent: Control,pad: float,width: float,current: String,callback: Callable) -> void:
	if current in ["TOURNAMENTS","RESULTS"]:
		_overview_nav(parent,pad,width,current,callback)
		return
	K.block(parent,0,0,parent.size.x,85,K.CARD)
	K.block(parent,0,84,parent.size.x,1,K.LINE)
	var x:=pad
	# Keep every section reachable on narrow career pages, including the
	# personal links which otherwise overlap Results, News and Generations.
	if width<1550:
		var logo:=112.0 if width>=1050 else 0.0
		if logo>0: K.txt(parent,"HLTV",x,4,logo,72,37,K.WHITE,true).add_theme_font_override("font",K.DISPLAY)
		x+=logo
		var scale:=(width-logo-32.0)/1356.0
		for item in TABS+PERSONAL:
			var w:=floorf(float(item.back())*scale)
			var active: bool=item[0]==current
			var button:=_item(parent,item,x,w,active,callback)
			K.txt(button,item[1],0,0,w,58,16 if scale>=0.74 else 14,K.BG if active else K.INK,true,K.MID)
			x+=w+4
		return
	var large:=width>2340
	K.icon(parent,"brand",x,19 if large else 26,47 if large else 34,K.BLUE)
	K.txt(parent,"HLTV",x+(54 if large else 39),4,142,72,61 if large else 48,K.WHITE,true).add_theme_font_override("font",K.DISPLAY)
	x+=217 if large else 153
	K.block(parent,x,23,1,39,K.LINE)
	x+=22
	var compact:=width<1760
	var room:=clampf((width-1790.0)/10.0,0,55)
	for tab in TABS:
		var w:=float(tab[2])-(14.0 if compact else 0.0)+room
		var on:bool=tab[0]==current
		var b:=_item(parent,tab,x,w,on,callback)
		K.txt(b,str(tab[1]),0,0,w,58,18 if compact else (27 if large else 20),K.BG if on else K.INK,true,K.MID)
		x+=w+5
	x=pad+width-537-3*room
	K.block(parent,x-18,23,1,39,K.LINE)
	for item in PERSONAL:
		var w:=float(item[3])+room
		var on:bool=item[0]==current
		var b:=_item(parent,item,x,w,on,callback)
		K.icon(b,item[2],13,18,22,K.BG if on else K.SKY)
		K.txt(b,item[1],46,0,w-48,58,24 if large else 18,K.BG if on else K.INK,on)
		x+=w+6

static func _item(parent: Control,item: Array,x: float,w: float,on: bool,callback: Callable) -> Button:
	var b:=K.btn(parent,item[1],x,13,w,58,callback.bind(item[0]),K.SKY if on else K.CLEAR,K.CLEAR,7,Color("#a1d6ff") if on else K.HIGH)
	b.name="PageSection_GENERATIONS" if item[0]=="GENERATIONS" else "HLTVNav_"+str(item[0])
	b.accessibility_name=item[1]
	b.set_meta("hltv_nav_key",item[0])
	b.set_meta("hltv_nav_active",on)
	if on:
		b.add_theme_stylebox_override("pressed",K.skin(K.BLUE,K.SKY,7))
		b.add_theme_stylebox_override("focus",K.skin(K.CLEAR,K.WHITE,7,2))
		K.block(parent,x+13,81,w-26,4,K.BLUE,K.CLEAR,2)
	return b

static func _overview_nav(parent:Control,pad:float,width:float,current:String,callback:Callable)->void:
	K.block(parent,0,0,parent.size.x,85,K.DARK)
	K.block(parent,0,84,parent.size.x,1,K.LINE)
	K.icon(parent,"a_logo",pad,17,50,K.BLUE)
	K.txt(parent,"HLTV",pad+57,0,110,84,38,K.WHITE,true)
	var x:=pad+168
	var room:=minf(24,(width-1710)/10.0)
	for item in TABS+PERSONAL:
		var personal:bool=item.size()==4
		var active:bool=item[0]==current
		if item[0]=="ROSTER":x=maxf(x,pad+width-525-room*3)
		var w:=float(item.back())+room
		var b:=_item(parent,item,x,w,active,callback)
		b.add_theme_stylebox_override("normal",K.skin(K.CLEAR))
		b.add_theme_stylebox_override("hover",K.skin(K.HIGH,K.CLEAR,7))
		var inset:=24 if item[0]=="ROSTER" else 0
		if inset>0:K.icon(b,"a_team",8,18,21,K.MUTED)
		K.txt(b,item[1],inset,0,w-inset,58,18 if personal else 19,K.SKY if active else K.MUTED,active,K.MID)
		x+=w
