extends Control

# Native restore overlay. The controller still owns every label, data sample,
# stage and error path. Static geometry is redrawn only on a stage transition.
const CANVAS := Vector2(2133,1200)
const INK := Color("#f3f6fe")
const SOFT := Color("#acbbd0")
const EDGE := Color("#30415a")
const HOT := Color("#56f5c5")
const MINT := Color("#8dc0ff")
const GOLD := Color("#74a8ff")
var route: Array = []
var completed := -1
var _rows: Array[Node2D]=[]
var transfer: ProgressBar
var _target := 0.0
var _total := 0
var stage_label: Label
var face: Font
var strong: FontVariation
var display: FontVariation

# Retain the same font variations from the title screen through restore.
# A temporary canvas item lets the text server populate glyph caches without
# attaching another control, viewport or input handler to the visible menu.
class Typefaces:
	var face: Font
	var strong: FontVariation
	var display: FontVariation

	func _init(base: Font) -> void:
		face=base
		strong=FontVariation.new()
		strong.base_font=face
		strong.variation_embolden=0.78
		display=FontVariation.new()
		display.base_font=face
		display.variation_embolden=1.18
		display.variation_transform=Transform2D(Vector2(0.94,0.12),Vector2(0,1),Vector2.ZERO)

	func prepare(font: Font, text: String, px: int) -> void:
		var item:=RenderingServer.canvas_item_create()
		font.draw_string(item,Vector2.ZERO,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
		RenderingServer.free_rid(item)

func mount(menu, rows: Array, fonts: Typefaces=null) -> void:
	name="CareerRestoreView"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	route=rows
	var overlay: ColorRect=menu.loading_overlay
	overlay.color=Color("#090e19")
	overlay.add_child(self)
	size=CANVAS
	var mark := preload("res://scripts/game_brand.gd").view(Vector2(248,248))
	add_child(mark)
	mark.position=Vector2(864,218)
	overlay.resized.connect(_fit)
	_fit()
	if fonts==null: fonts=Typefaces.new(get_theme_default_font())
	face=fonts.face
	strong=fonts.strong
	display=fonts.display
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
	set_process(false)
	menu.restore_bytes_progress.connect(_set_bytes)
	# Retain the drawing commands per row. Changing the current stage
	# normally invalidates only the old and new highlights.
	for i in route.size():
		var layer:=Node2D.new()
		layer.draw.connect(_draw_row.bind(layer,i))
		_rows.append(layer)
		add_child(layer)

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
	var next := clampf(float(done)*100.0/float(total),0,100) if total>0 else 0.0
	# Snap on restart, recovery or completion. Between samples the bar may
	# approach the last verified byte, never predict the next read.
	if total!=_total or next<_target or next==100.0: transfer.value=next
	_total=total
	_target=next
	set_process(transfer.value<_target)

func _process(delta: float) -> void:
	var gap:=_target-transfer.value
	transfer.value=_target if gap<0.02 else lerpf(transfer.value,_target,1.0-exp(-22.0*delta))
	if transfer.value>=_target: set_process(false)

func set_stage(index: int) -> void:
	var previous:=completed
	completed=clampi(index,0,route.size())
	if previous==completed: return
	stage_label.text="ГОТОВО" if completed==route.size() else "ЭТАП  %02d"%[completed+1]
	if completed==route.size(): transfer.hide()
	# The static panel only changes colour when entering/leaving "ready".
	if previous<0 or completed==route.size() or previous==route.size(): queue_redraw()
	var first:=maxi(0,mini(previous,completed))
	var end:=route.size() if previous<0 else mini(route.size(),maxi(previous,completed)+1)
	for i in range(first,end): _rows[i].queue_redraw()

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

func _draw() -> void:
	if completed<0: return
	_quad(Vector2.ZERO,Vector2(2133,0),CANVAS,Vector2(0,1200),Color("#090e19"),Color("#132039"))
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
	_label_at("ESPORTS CAREER SIMULATOR",Vector2(215,109),23,INK,strong)
	_line(Vector2(610,101),Vector2(1192,101),EDGE)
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

func _draw_row(layer: Node2D,i: int) -> void:
	if completed<0: return
	var y:=301.0+i*56.1
	var active:=i==completed
	var col:=MINT if i<completed else (HOT if active else SOFT)
	if active:
		var left:=Color("#12463f")
		var right:=Color("#102638")
		layer.draw_polygon(PackedVector2Array([Vector2(1310,y-26),Vector2(1976,y-26),Vector2(1976,y+26),Vector2(1310,y+26)]),PackedColorArray([left,right,right,left]))
		layer.draw_rect(Rect2(1310,y-26,5,52),HOT)
		layer.draw_colored_polygon(PackedVector2Array([Vector2(1930,y-7),Vector2(1940,y),Vector2(1930,y+7)]),HOT)
	if i<completed:
		layer.draw_line(Vector2(1348,y),Vector2(1356,y+7),MINT,3,true)
		layer.draw_line(Vector2(1356,y+7),Vector2(1370,y-9),MINT,3,true)
	else:
		layer.draw_string(strong,Vector2(1347,y+8),"%02d"%[i+1],HORIZONTAL_ALIGNMENT_LEFT,-1,20,col)
	layer.draw_string(strong if active else face,Vector2(1411,y+9),str(route[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,24,INK if active else col)
