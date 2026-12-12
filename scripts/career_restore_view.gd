extends Control

# Native restore overlay. The controller still owns every label, data sample,
# stage and error path. Static geometry is redrawn only on a stage transition.
const CANVAS := Vector2(2133,1200)
const INK := Color("#f3f6fe")
const SOFT := Color("#acbbd0")
const EDGE := Color("#30415a")
const HOT := Color("#ff8444")
const MINT := Color("#7ee1b3")
const GOLD := Color("#ffcf85")
var route: Array = []
var completed := -1
var transfer: ProgressBar
var stage_label: Label
var face: Font
var strong: FontVariation
var display: FontVariation

func mount(menu, rows: Array) -> void:
	name="CareerRestoreView"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	route=rows
	var overlay: ColorRect=menu.loading_overlay
	var old: Control=menu.loading_bar.get_parent()
	while old.get_parent()!=overlay: old=old.get_parent()
	old.hide()
	overlay.color=Color("#090f1a")
	overlay.add_child(self)
	size=CANVAS
	overlay.resized.connect(_fit)
	_fit()
	face=get_theme_default_font()
	strong=FontVariation.new()
	strong.base_font=face
	strong.variation_embolden=0.78
	display=FontVariation.new()
	display.base_font=face
	display.variation_embolden=1.18
	display.variation_transform=Transform2D(Vector2(0.94,0.12),Vector2(0,1),Vector2.ZERO)
	_bind(menu.loading_stage,Vector2(145,611),Vector2(1030,104),39,INK,true)
	_bind(menu.loading_counts,Vector2(147,720),Vector2(1045,77),24,SOFT)
	_bind(menu.loading_elapsed,Vector2(147,934),Vector2(458,68),30,INK,true)
	menu.loading_phase_elapsed=Label.new()
	_bind(menu.loading_phase_elapsed,Vector2(674,934),Vector2(528,68),30,INK,true)
	_bind(menu.loading_percent,Vector2(1722,139),Vector2(225,74),32,HOT,true)
	menu.loading_percent.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	stage_label=Label.new()
	_bind(stage_label,Vector2(160,545),Vector2(455,53),21,Color("#08101b"),true)
	_mount_bar(menu.loading_bar,Vector2(1347,235),Vector2(600,7),MINT)
	transfer=ProgressBar.new()
	transfer.name="VerifiedByteProgress"
	transfer.visible=false
	_mount_bar(transfer,Vector2(148,818),Vector2(1023,12),HOT)
	menu.restore_bytes_progress.connect(_set_bytes)
	old.queue_free()

func _fit() -> void:
	var area: Vector2=get_parent_control().size
	var ratio:=minf(area.x/CANVAS.x,area.y/CANVAS.y)
	scale=Vector2.ONE*ratio
	position=(area-CANVAS*ratio)*0.5

func _bind(label: Label,at: Vector2,box: Vector2,px: int,ink: Color,bold: bool=false) -> void:
	var caption:=label.text
	label.text=""
	if label.get_parent()!=null: label.reparent(self,false)
	else: add_child(label)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",strong if bold else face)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size=Vector2.ZERO
	label.position=at
	label.size=box
	label.text=caption
	label.set_deferred("size",box)

func _mount_bar(bar: ProgressBar,at: Vector2,box: Vector2,ink: Color) -> void:
	if bar.get_parent()!=null: bar.reparent(self,false)
	else: add_child(bar)
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size=Vector2.ZERO
	bar.show_percentage=false
	bar.step=0
	bar.min_value=0
	bar.max_value=100
	var back:=StyleBoxFlat.new()
	back.bg_color=Color("#28394e")
	var front:=StyleBoxFlat.new()
	front.bg_color=ink
	bar.add_theme_stylebox_override("background",back)
	bar.add_theme_stylebox_override("fill",front)
	bar.position=at
	bar.size=box

func _set_bytes(done: int,total: int) -> void:
	transfer.visible=total>0
	if total>0: transfer.value=clampf(float(done)*100.0/float(total),0,100)

func set_stage(index: int) -> void:
	if completed==index: return
	completed=clampi(index,0,route.size())
	stage_label.text="ГОТОВО" if completed==route.size() else "ЭТАП  %02d"%[completed+1]
	if completed==route.size(): transfer.hide()
	queue_redraw()

func _line(a: Vector2,b: Vector2,c: Color,width: float=1.0) -> void:
	draw_line(a,b,c,width,true)

func _quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,left: Color,right: Color) -> void:
	draw_polygon(PackedVector2Array([a,b,c,d]),PackedColorArray([left,right,right,left]))

func _label_at(text: String,at: Vector2,px: int,col: Color,font: Font) -> void:
	draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _stripes(x: float,y: float,ink: Color) -> void:
	for i in range(3):
		var origin:=Vector2(x+i*15,y)
		draw_colored_polygon(PackedVector2Array([origin,origin+Vector2(9,0),origin+Vector2(1,21),origin+Vector2(-8,21)]),ink)

func _emblem() -> void:
	# Hand-built faceted league crest. No texture loads or game RNG.
	var center:=Vector2(988,342)
	for i in range(3):
		var radius:=174.0+25.0*i
		draw_arc(center,radius,-2.75,1.65,72,Color("#344862",0.75-0.18*i),1.2,true)
	for j in range(25):
		var axis:=Vector2.from_angle(-2.70+float(j)*0.175)
		_line(center+axis*184,center+axis*(197 if j%4==0 else 189),Color("#657f9d",0.6),1.6)
	for s in [-1,1]:
		var side:=float(s)
		var upper:=center+Vector2(0,-153)
		var shoulder:=center+Vector2(135*side,-98)
		var hip:=center+Vector2(106*side,52)
		var base:=center+Vector2(0,151)
		var a:=Color("#fff2bd") if s<0 else Color("#ffbe6e")
		var b:=Color("#ed8742") if s<0 else Color("#b95826")
		for i in range(3):
			var wing:=center+Vector2((140-i*7)*side,-59+i*39)
			_quad(wing,wing+Vector2((76-i*14)*side,-27),wing+Vector2((58-i*14)*side,1),wing+Vector2(-4*side,23),b,Color(HOT,0.07))
		_quad(upper,shoulder,hip,base,Color("#2b3c57"),Color("#0d1728"))
		var border:=PackedVector2Array([upper,shoulder,hip,base])
		for j in range(3):
			var p:=border[j]
			var q:=border[j+1]
			_quad(p,q,center.lerp(q,0.93),center.lerp(p,0.93),a if j%2==0 else b,b if j%2==0 else a)
			_line(center.lerp(p,0.84),center.lerp(q,0.84),Color(a,0.55),1.5)
		var top:=center+Vector2(0,-96)
		var valley:=center+Vector2(23*side,-62)
		var peak:=center+Vector2(56*side,-76)
		var rim:=center+Vector2(40*side,-37)
		draw_colored_polygon(PackedVector2Array([center+Vector2(0,-37),top,valley,peak,rim]),a)
		draw_colored_polygon(PackedVector2Array([center+Vector2(0,-37),valley,peak,rim]),b)
		_line(center+Vector2(0,-29),center+Vector2(40*side,-29),GOLD,4.0)
		_line(center+Vector2(0,80),center+Vector2(41*side,47),HOT,5.0)
		_line(center+Vector2(0,97),center+Vector2(32*side,70),Color("#ab6731"),3.0)
	var monogram:="FTL"
	_label_at(monogram,center+Vector2(-display.get_string_size(monogram,HORIZONTAL_ALIGNMENT_LEFT,-1,68).x*0.5,35),68,INK,display)

func _draw() -> void:
	if completed<0: return
	_quad(Vector2.ZERO,Vector2(2133,0),CANVAS,Vector2(0,1200),Color("#090f1a"),Color("#142237"))
	for i in range(8):
		var x:=830.0+float(i)*119.0
		_quad(Vector2(x,0),Vector2(x+83,0),Vector2(x-212,574),Vector2(x-303,574),Color("#3a577b",0.01),Color("#45688a",0.055))
	for i in range(10):
		var x:=1260.0+i*19.0
		_line(Vector2(x,0),Vector2(x-512,1200),Color("#3c5876",0.085))
	for i in range(6):
		var corner:=Vector2(1115,421+i*11)
		_line(Vector2(560,550+i*7),corner,Color("#43627f",0.13))
		_line(corner,Vector2(1320,295+i*17),Color("#5a7790",0.13))
	_stripes(154,90,HOT)
	_label_at("FROM FACEIT TO LEGEND",Vector2(215,109),23,INK,strong)
	_line(Vector2(560,101),Vector2(1192,101),EDGE)
	_label_at("ЗАГРУЗКА",Vector2(136,324),115,INK,display)
	_label_at("КАРЬЕРЫ",Vector2(136,440),115,HOT,display)
	_emblem()
	var accent:=MINT if completed==route.size() else HOT
	_quad(Vector2(147,547),Vector2(311,547),Vector2(295,597),Vector2(147,597),accent,accent)
	_line(Vector2(334,571),Vector2(1171,571),EDGE)
	_line(Vector2(147,872),Vector2(1171,872),EDGE)
	_label_at("ОБЩЕЕ ВРЕМЯ",Vector2(147,930),18,SOFT,strong)
	_label_at("ТЕКУЩАЯ ОПЕРАЦИЯ",Vector2(674,930),18,SOFT,strong)
	_line(Vector2(613,905),Vector2(613,995),EDGE)
	_line(Vector2(147,1090),Vector2(1171,1090),EDGE)
	draw_circle(Vector2(154,1136),6,MINT,true,-1,true)
	_label_at("Локальная карьера",Vector2(178,1143),21,SOFT,face)
	_stripes(1124,1125,Color("#334963"))
	draw_rect(Rect2(1268,95,749,1013),Color("#0c1523"))
	draw_rect(Rect2(1268,95,749,1013),Color("#2c4059"),false,1.5)
	draw_rect(Rect2(1268,95,115,4),HOT)
	_label_at("ЗАВЕРШЕНО ЭТАПОВ",Vector2(1347,187),27,INK,strong)
	for i in range(route.size()):
		var y:=301.0+i*56.1
		var active:=i==completed
		var col:=MINT if i<completed else (HOT if active else SOFT)
		if active:
			_quad(Vector2(1310,y-26),Vector2(1976,y-26),Vector2(1976,y+26),Vector2(1310,y+26),Color("#4b3027"),Color("#251f24"))
			draw_rect(Rect2(1310,y-26,5,52),HOT)
			draw_colored_polygon(PackedVector2Array([Vector2(1930,y-7),Vector2(1940,y),Vector2(1930,y+7)]),HOT)
		if i<completed:
			_line(Vector2(1348,y),Vector2(1356,y+7),MINT,3)
			_line(Vector2(1356,y+7),Vector2(1370,y-9),MINT,3)
		else:
			_label_at("%02d"%[i+1],Vector2(1347,y+8),20,col,strong)
		_label_at(str(route[i]),Vector2(1411,y+9),24,INK if active else col,strong if active else face)
