extends Control

const OverlayText = preload("res://scripts/ui_text_readability.gd")
const K = preload("res://scripts/career_home_kit.gd")
const R = preload("res://scripts/my_career/results.gd")
const Profile = preload("res://scripts/my_career/profile.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Portrait = preload("res://scripts/player_portraits.gd")
const A := K.ACCENT
const BLUE := Color("#81b1ff")
const INK := Color("#f2f7ff")
const SUB := Color("#a3b4cb")
const LINE := Color("#25354b")
const WIN := Color("#64e7b0")
const LOSS := Color("#ff8c90")
const CLEAR := Color.TRANSPARENT
const MID := HORIZONTAL_ALIGNMENT_CENTER
const END := HORIZONTAL_ALIGNMENT_RIGHT
const GLYPHS := {
	"logo":"M2 19 10 5h5L7 19z M10 19l8-14h5l-8 14z M18 19l4-7v7z",
	"aim":"M12 2v5m0 10v5M2 12h5m10 0h5M4 12a8 8 0 1 0 16 0 8 8 0 1 0-16 0M12 12h.01",
	"clock":"M12 7v5l3 2M3 12a9 9 0 1 0 18 0 9 9 0 1 0-18 0",
	"map":"M2 5 9 2l6 3 7-3v17l-7 3-6-3-7 3z M9 2v17M15 5v17",
	"glass":"M17 17l5 5M2 10a8 8 0 1 0 16 0 8 8 0 1 0-16 0",
	"up":"M4 17 10 11l4 4 7-9m-6 0h6v6",
	"heart":"M2 12h5l3-8 4 16 3-8h5"
}
var ui:Control
var overlay:CanvasLayer
var popup:Control
var tip:Control
var previous_focus:Control
var focus_items:Dictionary={}
static var glyphs:Dictionary={}
static var typefaces:Dictionary={}

# Inter tracking from the approved design, in logical pixels.
static func display_font(pt:int) -> Font:
	var tracking:=-3 if pt>=70 else (-2 if pt>=34 else (-1 if pt>=26 else 0))
	if not typefaces.has(tracking):
		var face:=FontVariation.new()
		face.base_font=K.BOLD
		face.spacing_glyph=tracking
		face.variation_embolden=0.22
		typefaces[tracking]=face
	return typefaces[tracking]

func box(parent:Control,x:float,y:float,w:float,h:float,fill:Color=K.PANEL,edge:Color=LINE,r:int=16) -> Panel:
	var panel:=K.panel(parent,fill,edge,r)
	K.place(panel,x,y,w,h)
	return panel

func txt(parent:Control,value:String,x:float,y:float,w:float,h:float,pt:int=19,color:Color=INK,bold:bool=false,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label:=K.label(parent,value,pt,color,bold,align)
	if (is_instance_valid(popup) and popup.is_ancestor_of(label)) or (is_instance_valid(tip) and tip.is_ancestor_of(label)):
		label.add_theme_font_override("font",OverlayText.overlay_font(bold))
		label.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	elif bold: label.add_theme_font_override("font",display_font(pt))
	K.place(label,x,y,w,h)
	return label

func picture(parent:Control,image:Texture2D,x:float,y:float,w:float,h:float) -> TextureRect:
	var rect:=K.texture(parent,image)
	rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	K.place(rect,x,y,w,h)
	return rect

func icon(parent:Control,key:String,x:float,y:float,extent:int=24) -> void:
	if not GLYPHS.has(key):
		picture(parent,K.icon(key,A),x,y,extent,extent)
		return
	if not glyphs.has(key):
		var style:="fill='#56f5c5'" if key=="logo" else "fill='none' stroke='#56f5c5' stroke-width='1.9' stroke-linejoin='round' stroke-linecap='round'"
		var image:=Image.new()
		image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 24 24'><path %s d='%s'/></svg>"%[style,GLYPHS[key]])
		image.generate_mipmaps()
		glyphs[key]=ImageTexture.create_from_image(image)
	picture(parent,glyphs[key],x,y,extent,extent)

func gradient(parent:Control,colors:Array,offsets:Array,vertical:bool=false) -> void:
	var g:=GradientTexture2D.new()
	g.gradient=Gradient.new()
	g.gradient.offsets=PackedFloat32Array(offsets)
	g.gradient.colors=PackedColorArray(colors)
	g.width=4 if vertical else 512
	g.height=256 if vertical else 4
	g.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	var rect:=K.texture(parent,g)
	rect.stretch_mode=TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func action(parent:Control,key:String,title:String,x:float,y:float,w:float,h:float,callback:Callable,active:bool=false,border:bool=false) -> Button:
	var b:=Button.new()
	b.name=key
	b.accessibility_name=title
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal",K.skin(CLEAR,LINE if border else CLEAR,9))
	b.add_theme_stylebox_override("hover",K.skin(Color(A,0.08),CLEAR,8))
	b.add_theme_stylebox_override("pressed",K.skin(Color(A,0.15),CLEAR,8))
	b.add_theme_stylebox_override("focus",K.skin(CLEAR,A,8,2))
	if callback.is_valid(): b.pressed.connect(callback)
	parent.add_child(b)
	K.place(b,x,y,w,h)
	if active: box(b,0,h-4,w,4,A,CLEAR,0)
	return b

func button(parent:Control,key:String,title:String,x:float,y:float,w:float,h:float,callback:Callable,active:bool=false,border:bool=false,pt:int=18) -> Button:
	var b:=action(parent,key,title,x,y,w,h,callback,active,border)
	var label:=txt(b,title,0,0,w,h,pt,A if active else SUB,true,MID)
	b.mouse_entered.connect(func(): label.add_theme_color_override("font_color",A))
	b.mouse_exited.connect(func(): label.add_theme_color_override("font_color",A if active else SUB))
	return b

func heading(parent:Control,title:String,key:String,link:String="",callback:Callable=Callable()) -> void:
	icon(parent,key,29,30)
	var right:=K.FONT.get_string_size(link,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+26 if link!="" else 0.0
	var label:=txt(parent,title,65,24,parent.size.x-98-right,35,26,INK,true)
	K.fit(label,label.size.x,26,19)
	if link!="":
		var b:=action(parent,"More",link,parent.size.x-right-21,23,right,38,callback)
		txt(b,link+"  ›",0,0,right,38,17,A,false,MID)

func clear_children(parent:Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func hide_tip() -> void:
	if is_instance_valid(tip):
		tip.hide()
		tip.queue_free()
	tip=null

func hint(b:Control,d:Array) -> void:
	if not b.is_inside_tree() or (is_instance_valid(popup) and not popup.is_ancestor_of(b)): return
	hide_tip()
	var rect:Rect2=b.get_parent_control().get_global_rect() if b.has_meta("skill_hint") else b.get_global_rect()
	var screen:=get_viewport_rect().size
	var card:=K.panel(overlay,K.PANEL,A,12)
	tip=card
	card.size=Vector2(392,150)
	var value:=str(d[1])
	var full:=value.length()>12
	var title:=txt(card,str(d[0]),23,15,346 if full else 236,33,21,INK,true)
	K.fit(title,title.size.x,21,15)
	if not full: txt(card,value,259,15,110,33,21,A,true,END)
	var body:=txt(card,(value+"\n" if full else "")+str(d[2]),23,56,346,26,19)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	body.add_theme_constant_override("line_spacing",5)
	body.size.y=maxf(30.0,body.get_line_count()*(K.FONT.get_height(19)+5.0)+5.0)
	card.size.y=body.size.y+79
	var y:=rect.position.y-card.size.y-12
	if y<100: y=rect.end.y+12
	card.position=Vector2(clampf(rect.get_center().x-196,10,screen.x-402),minf(y,screen.y-card.size.y-10))

func metric(parent:Control,d:Array,x:float,y:float,w:float,h:float) -> Button:
	var b:=action(parent,"Metric",str(d[0])+" · "+str(d[1])+". "+str(d[2]),x,y,w,h,Callable())
	b.mouse_default_cursor_shape=CURSOR_HELP
	b.add_theme_stylebox_override("hover",K.skin(Color(A,0.08),CLEAR,0))
	b.mouse_entered.connect(hint.bind(b,d))
	b.focus_entered.connect(hint.bind(b,d))
	b.focus_exited.connect(hide_tip)
	b.mouse_exited.connect(hide_tip)
	b.pressed.connect(hint.bind(b,d))
	if not is_instance_valid(popup) and not focus_items.has(d[0]): focus_items[d[0]]=b
	return b

func stats(parent:Control,items:Array,x:float,y:float,w:float,h:float,pt:int=42) -> void:
	var col:=w/items.size()
	for i in items.size():
		var d:Array=items[i]
		var b:=metric(parent,d,x+i*col,y,col,h)
		if i>0: box(b,0,0,1,h,LINE,CLEAR,0)
		var caption:=txt(b,d[0],3,-2,col-6,24,18,SUB,false,MID)
		K.fit(caption,col-6,18,14)
		var n:=txt(b,d[1],3,24,col-6,h-27,pt,A if not i else INK,true,MID)
		K.fit(n,col-6,pt,18)

func bars(parent:Control,items:Array,x:float,y:float,w:float,h:float,color:Color=A) -> void:
	var step:=h/items.size()
	for i in items.size():
		var d:Array=items[i]
		var b:=metric(parent,d,x,y+i*step,w,step)
		var name_width:=clampf(w*0.42,170,236)
		var caption:=txt(b,d[0],0,0,name_width,step,21)
		K.fit(caption,name_width,21,15)
		var track:=box(b,name_width+16,step/2-4,w-name_width-65,8,LINE,CLEAR,4)
		var value:=float(str(d[1]).replace(",","."))
		if value>0: box(track,0,0,track.size.x*minf(1,value/100),8,Color("#ffb36b") if d[0]=="Усталость" else color,CLEAR,4)
		txt(b,d[1],w-42,0,42,step,20,INK,true,END)

func close_popup() -> void:
	if is_instance_valid(popup):
		popup.hide()
		popup.queue_free()
	popup=null
	if is_instance_valid(previous_focus) and previous_focus.is_inside_tree(): previous_focus.grab_focus()
	previous_focus=null
	hide_tip()

func dialog(title:String,w:int,h:int) -> Panel:
	close_popup()
	previous_focus=get_viewport().gui_get_focus_owner()
	popup=ColorRect.new()
	popup.color=Color("#020713bc")
	overlay.add_child(popup)
	popup.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	popup.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT: close_popup())
	var p:=box(popup,0,0,w,h)
	p.mouse_filter=MOUSE_FILTER_STOP
	p.set_anchors_preset(PRESET_CENTER)
	p.position=(get_viewport_rect().size-p.size)/2
	txt(p,title,32,20,w-116,40,26,INK,true)
	button(p,"Close","×",w-70,16,50,48,close_popup,false,false,28).grab_focus()
	return p
