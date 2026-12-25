extends RefCounted
## Artwork coordinates are local to each flexible section, not a replacement for the game's UI scale.
const K=preload("res://scripts/hltv_teams/kit.gd")
const BODY=preload("res://assets/ui/title_arena/fonts/manrope/Manrope_400Regular.ttf")
const BOLD=preload("res://assets/ui/title_arena/fonts/manrope/Manrope_700Bold.ttf")
const DISPLAY=preload("res://assets/hltv_heritage/fonts/cormorant/CormorantGaramond_700Bold.ttf")
const NUM=preload("res://assets/hltv_heritage/fonts/bodoni/BodoniModa_400Regular.ttf")
const BG:=Color("#101216")
const SIDE:=Color("#151619")
const INK:=Color("#eeece5")
const SUB:=Color("#c3c0be")
const MUTED:=Color("#aaa6a5")
const DIM:=Color("#929197")
const GOLD:=Color("#d9bb84")
const LINE:=Color("#35343a")
const HOVER:=Color("#29262b")
const PICK:=Color("#34262d")
const CLEAR:=Color.TRANSPARENT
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
func line(x:float,y:float,w:float)->void:block(x,y,w,maxf(1.0,1.0/factor.y),LINE)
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
	var b:=K.btn(host,tip,0,0,1,1,action,CLEAR,CLEAR,2,Color("#cfba9a18"))
	b.add_theme_stylebox_override("focus",K.skin(CLEAR,GOLD,2,2))
	b.add_theme_stylebox_override("pressed",K.skin(PICK,GOLD,2))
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

