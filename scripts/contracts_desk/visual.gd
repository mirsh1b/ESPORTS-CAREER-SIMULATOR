extends RefCounted
## Presentation primitives private to the contracts desk. Reuse the HLTV fonts
## and artwork, but keep its dossier/ledger hierarchy out of other sites.
const Kit = preload("res://scripts/hltv_teams/kit.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Surface := Color("#131e2d")
const Inset := Color("#101a28")
const Raised := Color("#1b2b3c")
const Edge := Color("#304254")
const Text := Color("#e8eff5")
const Muted := Color("#afbfcc")
const Ice := Color("#98cce9")
const Gold := Color("#d9be88")
const Good := Color("#8fd6b7")
const Danger := Color("#efaba7")

static func skin(fill:Color, edge:Color=Edge,pad:int=0,radius:int=5) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_corner_radius_all(radius)
	s.set_border_width_all(1 if edge.a>0.0 else 0)
	s.set_content_margin_all(pad)
	return s

static func sheet(parent:Control, fill:Color=Surface, pad:int=14) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",skin(fill,Edge,pad))
	parent.add_child(panel)
	var content:=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",9)
	panel.add_child(content)
	return content

static var _veil: GradientTexture2D
static func passport(parent:Control) -> VBoxContainer:
	var panel:=PanelContainer.new()
	panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel.clip_contents=true
	panel.add_theme_stylebox_override("panel",skin(Surface,Edge))
	parent.add_child(panel)
	# The image and the continuous veil always follow the actual panel bounds.
	# Neither owns focus, intercepts a click, or contributes a texture minimum.
	var picture:=TextureRect.new()
	picture.texture=Art.map_art("INFERNO")
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(picture)
	if _veil==null:
		_veil=GradientTexture2D.new()
		_veil.fill_from=Vector2(0,0)
		_veil.fill_to=Vector2(1,0)
		_veil.gradient=Gradient.new()
		_veil.gradient.offsets=PackedFloat32Array([0.0,0.38,0.68,1.0])
		_veil.gradient.colors=PackedColorArray([Color("#142231f8"),Color("#17283ad8"),Color("#132333e9"),Color("#101d2bf2")])
	var shade:=TextureRect.new()
	shade.texture=_veil
	shade.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode=TextureRect.STRETCH_SCALE
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(shade)
	var margin:=MarginContainer.new()
	for side in ["left","right"]:margin.add_theme_constant_override("margin_"+side,18)
	for side in ["top","bottom"]:margin.add_theme_constant_override("margin_"+side,12)
	panel.add_child(margin)
	var body:=VBoxContainer.new()
	margin.add_child(body)
	return body

static func label(parent:Control,caption:String,size:int=16,tint:Color=Text,bold:bool=false,wrap:bool=false) -> Label:
	var l:=Label.new()
	l.text=caption
	l.add_theme_font_override("font",Kit.BOLD if bold else Kit.REG)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",tint)
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if wrap:
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:
		l.clip_text=true
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text=caption
	l.mouse_filter=Control.MOUSE_FILTER_PASS
	parent.add_child(l)
	return l

static func rule(parent:Control)->void:
	var r:=ColorRect.new()
	r.color=Edge
	r.custom_minimum_size.y=1
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

static func v_rule(parent:Control)->void:
	var r:=ColorRect.new()
	r.color=Edge
	r.custom_minimum_size.x=1
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

static func heading(parent:Control,title:String,icon:String="",tint:Color=Ice)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",9)
	parent.add_child(row)
	if not icon.is_empty():
		var badge:=TextureRect.new()
		badge.texture=Kit.symbol(icon);badge.modulate=tint
		badge.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size=Vector2(20,20)
		badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		row.add_child(badge)
	label(row,title,21,Text,true,true)
	return row

static func readout(parent:Control,caption:String,value:String,tint:Color=Text,sz:int=23)->void:
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.alignment=BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation",1)
	parent.add_child(col)
	label(col,caption,14,Muted,false,true)
	label(col,value,sz,tint,true,true)

static func figures(parent:Control,items:Array,columns:int)->GridContainer:
	var grid:=GridContainer.new()
	grid.columns=clampi(columns,1,maxi(1,items.size()))
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",7)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	for v in items:readout(grid,str(v[0]),str(v[1]),v[2] if v.size()>2 else Text)
	return grid

static func field(parent:Control,caption:String,value:String,tint:Color=Text)->void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	var l:=label(row,caption,15,Muted,false,true)
	l.size_flags_stretch_ratio=1.0
	var v:=label(row,value,16,tint,true,true)
	v.size_flags_stretch_ratio=1.25
	v.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

static func tab(b:Button,active:bool,major:bool=false)->void:
	b.set_pressed_no_signal(active)
	b.focus_mode=Control.FOCUS_ALL
	b.custom_minimum_size.y=48 if major else 40
	b.add_theme_font_override("font",Kit.BOLD if active else Kit.REG)
	b.add_theme_font_size_override("font_size",18 if major else 16)
	for state in ["normal","pressed","hover","hover_pressed"]:
		var on:bool=active or state in ["pressed","hover_pressed"]
		var over:bool=state in ["hover","hover_pressed"]
		var fill:=Color("#254359") if on and over else (Color("#20394d") if on else (Raised if over else Color.TRANSPARENT))
		var box:=skin(fill,Color.TRANSPARENT,0,3)
		box.content_margin_left=13
		box.content_margin_right=13
		box.content_margin_top=3
		box.content_margin_bottom=3
		if on:
			box.border_color=Ice
			box.border_width_bottom=2 if major else 1
		b.add_theme_stylebox_override(state,box)
	b.add_theme_stylebox_override("focus",Kit.skin(Color.TRANSPARENT,Ice,3,2))
	b.add_theme_color_override("font_color",Text if active else Muted)
	b.add_theme_color_override("font_pressed_color",Text)
	b.add_theme_color_override("font_hover_color",Text)
	b.add_theme_color_override("font_hover_pressed_color",Text)

static func action(b:Button,primary:bool=false,quiet:bool=false)->Button:
	b.custom_minimum_size.y=37
	b.focus_mode=Control.FOCUS_ALL
	b.add_theme_font_override("font",Kit.BOLD)
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed","disabled"]:
		var fill:=Color("#213d51") if primary else (Color.TRANSPARENT if quiet else Raised)
		var ink:=Ice if primary else Edge
		if state=="hover":fill=fill.lightened(.09);ink=Ice
		if state=="disabled":fill=Inset;ink=Edge.darkened(.16)
		var s:=skin(fill,ink if not quiet or state=="hover" else Color.TRANSPARENT,5,4)
		s.content_margin_left=12
		s.content_margin_right=12
		b.add_theme_stylebox_override(state,s)
	b.add_theme_stylebox_override("focus",Kit.skin(Color.TRANSPARENT,Ice,4,2))
	b.add_theme_color_override("font_color",Text if primary or not quiet else Muted)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_color_override("font_pressed_color",Text)
	b.add_theme_color_override("font_disabled_color",Color("#899ba8"))
	return b

static func meter(ui,parent:Control,caption:String,value:float,tint:Color=Ice)->void:
	var d=preload("res://scripts/cyber_design.gd")
	d.meter(ui,parent,caption,value,tint)
	var row:=parent.get_child(-1) as HBoxContainer
	row.custom_minimum_size.y=26
	var title:=row.get_child(0) as Label
	title.custom_minimum_size.x=140
	title.add_theme_font_override("font",Kit.REG)
	title.add_theme_font_size_override("font_size",15)
	var progress:=row.get_child(1) as ProgressBar
	progress.custom_minimum_size.y=5
	progress.add_theme_stylebox_override("background",skin(Color("#2d4051"),Color.TRANSPARENT,0,2))
	progress.add_theme_stylebox_override("fill",skin(tint,Color.TRANSPARENT,0,2))
	var n:=row.get_child(2) as Label
	n.custom_minimum_size.x=46
	n.add_theme_font_override("font",Kit.BOLD)
	n.add_theme_font_size_override("font_size",16)


## A short document letterhead (not a full-screen card); the second crest is
## decoration on a clipping Control and cannot affect size, focus or input.
static func letterhead(parent:Control,logo:Texture2D,kind:String,club:String,status:String)->void:
	var band:=PanelContainer.new()
	band.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	band.clip_contents=true
	var surface:=skin(Color("#192d40"),Color("#324b5e"),0,4)
	surface.border_width_left=3
	band.add_theme_stylebox_override("panel",surface)
	parent.add_child(band)
	var art:=Control.new()
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	band.add_child(art)
	if logo!=null:
		var ghost:=TextureRect.new()
		ghost.texture=logo
		ghost.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		ghost.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ghost.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ghost.modulate=Color(0.55,0.76,0.88,0.10)
		art.add_child(ghost)
		ghost.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		ghost.offset_left=-148
		ghost.offset_right=-12
		ghost.offset_top=-59
		ghost.offset_bottom=59
	var inset:=MarginContainer.new()
	for side in ["left","right"]:inset.add_theme_constant_override("margin_"+side,14)
	for side in ["top","bottom"]:inset.add_theme_constant_override("margin_"+side,8)
	band.add_child(inset)
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",12)
	inset.add_child(h)
	if logo!=null:h.add_child(Art.view(logo,Vector2(45,45)))
	var copy:=VBoxContainer.new()
	copy.alignment=BoxContainer.ALIGNMENT_CENTER
	copy.add_theme_constant_override("separation",0)
	copy.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	h.add_child(copy)
	label(copy,kind,15,Muted)
	label(copy,club,27,Text,true,true)
	var badge:=label(h,status,16,Gold,true)
	badge.name="ContractLetterheadStatus"
	badge.clip_text=false
	badge.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	badge.size_flags_horizontal=Control.SIZE_SHRINK_END
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

static func focused_key(subtree:Control)->String:
	if not subtree.is_inside_tree():return ""
	var current:=subtree.get_viewport().gui_get_focus_owner()
	if is_instance_valid(current) and subtree.is_ancestor_of(current):
		return str(current.name)
	return ""

static func restore_focus(subtree:Control,key:String,fallback:String="")->void:
	if key.is_empty() or not is_instance_valid(subtree) or not subtree.is_inside_tree():return
	if subtree.get_viewport().gui_get_focus_owner()!=null:return
	var next:=subtree.find_child(key,true,false) as Button
	if (not is_instance_valid(next) or not next.is_visible_in_tree() or next.disabled) and not fallback.is_empty():
		next=subtree.find_child(fallback,true,false) as Button
	if is_instance_valid(next) and next.is_visible_in_tree() and not next.disabled:next.grab_focus()
