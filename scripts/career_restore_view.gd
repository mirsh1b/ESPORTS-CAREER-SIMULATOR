extends Control

# Native restore overlay. The controller still owns every label, data sample,
# stage and error path. Static geometry is redrawn only on a stage transition.
const CANVAS := Vector2(2133,1200)
const INK := Color("#f3f6fe")
const SOFT := Color("#acbbd0")
const HOT := Color("#63efc4")
const Kit = preload("res://scripts/career_home_kit.gd")
const Manrope = preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const Stage = preload("res://scripts/title_arena/boot_art.gd").STAGE
var _art: Texture2D
var _previous: Label
var _current: Label
var _next: Label
var route: Array = []
var completed := -1
var _rows: Array[Node2D]=[]
var transfer: ProgressBar
var _target := 0.0
var _total := 0
var stage_label: Label
var face: Font
var strong: Font
var display: FontVariation

# Retain the same font variations from the title screen through restore.
# A temporary canvas item lets the text server populate glyph caches without
# attaching another control, viewport or input handler to the visible menu.
class Typefaces:
	var face: Font
	var strong: Font
	var display: FontVariation

	func _init(base: Font) -> void:
		face=Kit.FONT if Kit.FONT!=null else base
		strong=Kit.BOLD
		display=FontVariation.new()
		display.base_font=Manrope
		display.spacing_glyph=-3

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
	# Reuse the title texture only for the lifetime of the overlay.
	if DisplayServer.get_name()!="headless" and ResourceLoader.exists(Stage):
		_art=load(Stage) as Texture2D
	var mark:=Kit.texture(self,Kit.crest())
	mark.size=Vector2(76,76)
	mark.position=Vector2(127,91)
	overlay.resized.connect(_fit)
	_fit()
	if fonts==null: fonts=Typefaces.new(get_theme_default_font())
	face=fonts.face
	strong=fonts.strong
	display=fonts.display
	_bind(menu.loading_stage,Vector2(248,615),Vector2(1550,131),36,INK,true)
	menu.loading_stage.add_theme_font_override("font",Manrope)
	_bind(menu.loading_counts,Vector2(127,717),Vector2(1630,60),26,SOFT)
	_bind(menu.loading_elapsed,Vector2(1450,905),Vector2(269,56),19,SOFT)
	menu.loading_elapsed.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	menu.loading_phase_elapsed=Label.new()
	_bind(menu.loading_phase_elapsed,Vector2(1720,905),Vector2(243,56),19,SOFT)
	menu.loading_phase_elapsed.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_bind(menu.loading_percent,Vector2(416,905),Vector2(230,56),24,HOT,true)
	stage_label=Label.new()
	_bind(stage_label,Vector2(127,661),Vector2(104,40),18,HOT,true)
	stage_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_previous=Label.new()
	_current=Label.new()
	_next=Label.new()
	_bind(_previous,Vector2(170,1003),Vector2(570,54),22,SOFT)
	_bind(_current,Vector2(744,1003),Vector2(645,54),23,HOT,true)
	_bind(_next,Vector2(1390,1003),Vector2(573,54),21,SOFT)
	_current.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_next.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	# Keep progress accessible as a single native control. Each step draws
	# its own fill, since the current step is distinct from completed work.
	_mount_bar(menu.loading_bar,Vector2(170,977),Vector2(1793,11),Color.TRANSPARENT)
	menu.loading_bar.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	transfer=ProgressBar.new()
	transfer.name="VerifiedByteProgress"
	transfer.visible=false
	_mount_bar(transfer,Vector2(127,819),Vector2(1000,7),HOT)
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
	_previous.text=("✓    "+str(route[completed-1])) if completed>0 else ""
	_current.text="Карьера готова" if completed==route.size() else "%02d    %s"%[completed+1,route[completed]]
	_next.text=("Далее    /    "+str(route[completed+1])) if completed+1<route.size() else ""
	# The static panel only changes colour when entering/leaving "ready".
	if previous<0 or completed==route.size() or previous==route.size(): queue_redraw()
	var first:=maxi(0,mini(previous,completed))
	var end:=route.size() if previous<0 else mini(route.size(),maxi(previous,completed)+1)
	for i in range(first,end): _rows[i].queue_redraw()

func _draw() -> void:
	if completed<0: return
	var area:=get_parent_control().size/scale
	var origin:=(CANVAS-area)*0.5
	if _art!=null:
		var ratio:=maxf(area.x/_art.get_width(),area.y/_art.get_height())
		var extent:=_art.get_size()*ratio
		draw_texture_rect(_art,Rect2((CANVAS-extent)*0.5,extent),false)
	var a:=origin
	var b:=origin+Vector2(area.x,0)
	var c:=origin+area
	var d:=origin+Vector2(0,area.y)
	var points:=PackedVector2Array([a,b,c,d])
	var bottom:=Color("#060e1a")
	var clear:=Color("#060e1a",0)
	draw_polygon(PackedVector2Array([a.lerp(d,0.45),b.lerp(c,0.45),c,d]),PackedColorArray([clear,clear,bottom,bottom]))
	var left:=Color("#060e1afa")
	var right:=Color("#08162956")
	draw_polygon(points,PackedColorArray([left,right,right,left]))
	draw_string(Manrope,Vector2(220,139),"ESPORTS CAREER SIMULATOR",HORIZONTAL_ALIGNMENT_LEFT,-1,26,INK)
	draw_string(strong,Vector2(127,345),"ЛОКАЛЬНАЯ КАРЬЕРА",HORIZONTAL_ALIGNMENT_LEFT,-1,18,HOT)
	draw_string(display,Vector2(125,475),"Загрузка",HORIZONTAL_ALIGNMENT_LEFT,-1,110,INK)
	draw_string(display,Vector2(125,590),"карьеры",HORIZONTAL_ALIGNMENT_LEFT,-1,110,HOT)
	draw_style_box(Kit.skin(Color("#143130"),Color.TRANSPARENT,8),Rect2(127,661,104,40))
	draw_style_box(Kit.skin(Color("#0b1524e8"),Color("#293a50"),16),Rect2(127,882,1879,203))
	draw_string(strong,Vector2(170,942),"Завершено этапов",HORIZONTAL_ALIGNMENT_LEFT,-1,23,INK)

func _draw_row(layer: Node2D,i: int) -> void:
	if completed<0: return
	var width:=(1793.0+8.0)/route.size()
	var fill:=HOT if i<completed else (Color("#43857e") if i==completed else Color("#304158"))
	layer.draw_style_box(Kit.skin(fill,Color.TRANSPARENT,3),Rect2(170.0+i*width,977,width-8,11))
