extends RefCounted

## Shared artwork and controls for the two HLTV overview pages.
const K=preload("res://scripts/hltv_teams/kit.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Dates=preload("res://scripts/career_dates.gd")
const COLORS:=["8fc5ff","b599ff","fbc96c","4ee3c0","fe8464","e1ef58","ffa154","68b5ff"]
const SIGNS:=[
'M3 19 28 3l25 16-25 16L3 19Zm10 0 15 9 15-9-15-9-15 9Zm-10 7 21 13v13L3 39Zm50 0L32 39v13l21-13Z',
'M6 6h46l-6 10H23l-5 8h23l-6 10H12L6 44H1L20 11Zm18 34h10l-6 10H18Z',
'M8 2 52 28 8 54l7-15 19-11-19-11ZM8 18l16 10L8 38l4-10Z',
'M28 2 53 16v24L28 54 3 40V16l10 6v12l15 8 15-8V22l10-6-25 14L3 16ZM20 16l8 5 8-5-8-5Z',
'M2 26 17 6h35l-9 12H23l-7 9 7 10h19l9 12H17Zm21 1 4-5h22l-5 10H27Z',
'M28 2a26 26 0 1 1-1 0Zm-20 23h40l-8-10H16Zm4 7 8 10h16l8-10Z',
'M3 6h13v23l12 9 12-9V6h13v30L28 54 3 36Zm20 0h10v22H23Z',
'M2 3h34l16 15-8 15H31l23 20H34L12 31h-9l7-12h25l-4-5H9Z']
const SERIES:=["IEM","European Pro League","BLAST","Open Circuit","CCT","ESL","United21","RES"]
const MONTHS:=["янв","фев","мар","апр","мая","июн","июл","авг","сен","окт","ноя","дек"]
static var badges:Dictionary={}

static func mark(title:String)->Texture2D:
	var i:=posmod(title.hash(),SIGNS.size())
	for j in SERIES.size():
		if title.begins_with(SERIES[j]):
			i=j
			break
	if not badges.has(i):
		var image:=Image.new()
		var svg:="<svg xmlns='http://www.w3.org/2000/svg' width='112' height='112' viewBox='0 0 56 56'><path fill='#%s' fill-rule='evenodd' d='%s'/></svg>"%[COLORS[i],SIGNS[i]]
		if image.load_svg_from_string(svg)!=OK:return K.symbol("a_cup")
		badges[i]=ImageTexture.create_from_image(image)
	return badges[i]

static func date(day:int)->String:
	if day<1:return "—"
	var raw:=Dates.date_text(day)
	return "%d %s"%[int(raw.left(2)),MONTHS[clampi(int(raw.substr(3,2))-1,0,11)]]

static func span(e:Dictionary)->String:
	if e.start<=0 or e.end<=e.start:return date(e.start)
	var first:=date(e.start)
	var last:=date(e.end)
	if first.get_slice(" ",1)==last.get_slice(" ",1):first=first.get_slice(" ",0)
	return first+"–"+last

static func picture(parent:Control,tex:Texture2D)->void:
	var art:=K.pic(parent,tex,0,0,1,1)
	art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for vertical in [false,true]:
		var ramp:=Gradient.new()
		ramp.colors=PackedColorArray([Color("#111b2b00"),K.CARD] if vertical else [Color("#0b1528f7"),Color("#0b152820")])
		var layer:=GradientTexture2D.new()
		layer.gradient=ramp
		layer.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
		var veil:=K.pic(parent,layer,0,0,1,1)
		veil.stretch_mode=TextureRect.STRETCH_SCALE
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func photo(e:Dictionary)->Texture2D:
	if e.tier=="T1":
		const STAGE:="res://assets/ui/title_arena/stage.png"
		if ResourceLoader.exists(STAGE,"Texture2D"):
			var stage:=ResourceLoader.load(STAGE,"Texture2D") as Texture2D
			if stage!=null:return stage
	return Art.map_art({"T2":"ANUBIS","T3":"NUKE","AM":"INFERNO"}.get(e.tier,"MIRAGE"))

static func decorate(b:Button,icon:String,primary:bool=false)->void:
	b.icon=K.symbol("a_"+icon)
	b.add_theme_constant_override("icon_max_width",21)
	b.add_theme_constant_override("h_separation",9)
	for key in ["icon_normal_color","icon_hover_color","icon_focus_color","icon_pressed_color"]:
		b.add_theme_color_override(key,K.BG if primary else K.INK)
	b.custom_minimum_size.x+=30

static func tab(b:Button,active:bool,icon:String="")->void:
	if not icon.is_empty():decorate(b,icon)
	b.add_theme_font_override("font",K.BOLD)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color",K.SKY if active else K.MUTED)
	b.add_theme_color_override("font_hover_color",K.WHITE)
	b.add_theme_color_override("font_focus_color",K.WHITE)
	b.add_theme_color_override("icon_normal_color",K.SKY if active else K.MUTED)
	for state in ["normal","hover","pressed","focus"]:
		var shape:=K.skin(K.CLEAR if state=="focus" else ((K.SELECTED if active else K.CLEAR) if state=="normal" else K.HIGH),K.SKY if state=="focus" else K.CLEAR,9)
		shape.content_margin_left=15
		shape.content_margin_right=15
		b.add_theme_stylebox_override(state,shape)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

static func score(p:Control,x:float,y:float,w:float,h:float,a:int,b:int,px:int=22)->void:
	var gap:=px*0.42
	K.txt(p,str(a),x,y,w/2-gap,h,px,K.GREEN if a>b else K.WHITE,true,K.END)
	K.txt(p,":",x+w/2-gap,y,gap*2,h,px,K.DIM,true,K.MID)
	K.txt(p,str(b),x+w/2+gap,y,w/2-gap,h,px,K.GREEN if b>a else K.WHITE,true)
