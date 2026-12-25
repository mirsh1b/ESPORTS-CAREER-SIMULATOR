extends RefCounted
## Artwork coordinates are local to each flexible section, not a replacement for the game's UI scale.
const K=preload("res://scripts/hltv_teams/kit.gd")
const BODY=preload("res://assets/ui/title_arena/fonts/manrope/Manrope_400Regular.ttf")
const BOLD=preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const DISPLAY=preload("res://assets/hltv_heritage/fonts/cormorant/CormorantGaramond_700Bold.ttf")
const NUM=preload("res://assets/hltv_heritage/fonts/bodoni/BodoniModa_400Regular.ttf")
const BG:=Color("#0a111c")
const SIDE:=Color("#111d2d")
const INK:=Color("#e8eff8")
const SUB:=Color("#becada")
const MUTED:=Color("#9aabc0")
const DIM:=Color("#8093aa")
const GOLD:=Color("#ebc276")
const LINE:=Color("#2d4058")
const HOVER:=Color("#1d3147")
const PICK:=Color("#214973")
const ACTION:=Color("#85c2fb")
const SILVER:=Color("#c5d0de")
const BRONZE:=Color("#b99d8e")
const PICK_END:=Color("#152b45")
const RULE:=Color("#1c283a")
const PANEL_RULE:=Color("#1f2e42")
const POSITIVE:=Color("#76cea9")
const CLEAR:=Color.TRANSPARENT
static var _studio_grades:Dictionary={}
static var _selection_styles:Dictionary={}

# Only original studio photography is graded: no roster portraits, team marks,
# text, controls or actual 3D viewport are in the material's subtree.
static func cool_art(photo:TextureRect,gallery:bool=false)->void:
	if not _studio_grades.has(gallery):
		var material:=ShaderMaterial.new()
		material.shader=preload("res://assets/hltv_heritage/blue_studio.gdshader")
		material.set_shader_parameter("gallery",gallery)
		_studio_grades[gallery]=material
	photo.material=_studio_grades[gallery]

# One shared, read-only style for each state. Keep the original row/control hierarchy.
static func selection(hovered:bool=false)->StyleBoxTexture:
	if not _selection_styles.has(hovered):
		var ramp:=Gradient.new()
		ramp.colors=PackedColorArray([PICK.lightened(.055) if hovered else PICK,PICK_END.lightened(.055) if hovered else PICK_END])
		var fill:=GradientTexture2D.new()
		fill.gradient=ramp
		fill.width=256
		fill.height=1
		fill.fill_to=Vector2.RIGHT
		var style:=StyleBoxTexture.new()
		style.texture=fill
		_selection_styles[hovered]=style
	return _selection_styles[hovered]

var host:Control
var design:Vector2
var factor:Vector2
var font_factor:float
var raster_scale:=1.0
func _init(parent:Control,reference:Vector2,actual:Vector2)->void:
	host=parent
	design=reference
	factor=actual/reference
	font_factor=clampf(minf(factor.x,factor.y),0.75,1.55)
	if parent.is_inside_tree():
		var ratio:=parent.get_screen_transform().get_scale().abs()
		raster_scale=clampf(minf(ratio.x,ratio.y),.5,2.0)
func pos(x:float,y:float)->Vector2:return (Vector2(x,y)*factor).round()
func dims(w:float,h:float)->Vector2:return (Vector2(w,h)*factor).round().max(Vector2.ZERO)
func set_rect(c:Control,x:float,y:float,w:float,h:float)->void:
	c.position=pos(x,y)
	c.size=dims(w,h)
func px(value:float)->int:
	var logical:=maxi(11,roundi(value*font_factor))
	# At 720p the unchanged global 2133×1200 canvas gives tiny technical labels.
	# Raise only the local reading floor, not the scale or the design layout.
	if raster_scale<.73 and value<=25:
		var floor_px:=9.8 if value<=14 else (11.1 if value<=18 else 12.1)
		logical=maxi(logical,ceili(floor_px/raster_scale))
	return logical
func block(x:float,y:float,w:float,h:float,color:Color,border:Color=CLEAR,r:int=0)->Panel:
	var b:=K.block(host,0,0,1,1,color,border,r)
	set_rect(b,x,y,w,h)
	return b
func line(x:float,y:float,w:float,color:Color=RULE)->void:block(x,y,w,maxf(1.0,1.0/factor.y),color)
func txt(v:String,x:float,y:float,w:float,h:float,f:float=17,color:Color=INK,font:Font=BODY,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT)->Label:
	var l:=K.txt(host,v,0,0,1,1,px(f),color,false,align)
	l.add_theme_font_override("font",font)
	set_rect(l,x,y,w,h)
	return l
func pic(tex:Texture2D,x:float,y:float,w:float,h:float,cover:bool=false)->TextureRect:
	var t:=K.pic(host,tex,0,0,1,1)
	if cover:t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	set_rect(t,x,y,w,h)
	return t
func icon(key:String,x:float,y:float,s:float,c:Color)->TextureRect:
	var t:=K.icon(host,key,0,0,s,c)
	var z:=minf(factor.x,factor.y)*s
	t.position=pos(x,y)
	t.size=Vector2.ONE*z
	return t
func hit(tip:String,x:float,y:float,w:float,h:float,action:Callable,id:String="")->Button:
	var b:=K.btn(host,tip,0,0,1,1,action,CLEAR,CLEAR,2,Color("#85c2fb18"))
	b.add_theme_stylebox_override("focus",K.skin(CLEAR,ACTION,2,2))
	b.add_theme_stylebox_override("pressed",K.skin(PICK,ACTION,2))
	b.disabled=not action.is_valid()
	if not id.is_empty():b.name=id
	set_rect(b,x,y,w,h)
	return b
func pane(x:float,y:float,w:float,h:float)->Control:
	var c:=Control.new()
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	host.add_child(c)
	set_rect(c,x,y,w,h)
	return c

