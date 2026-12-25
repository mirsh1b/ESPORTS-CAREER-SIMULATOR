extends RefCounted
## FACEIT History B. Native controls; the approved page reference is 1920×1080.
## Coordinates below are authored against the reference content area, scaled
## by Godot's existing viewport; no additional global UI scaling is applied.
const EXACT:=&"nr_exact_design"
const REGULAR=preload("res://assets/career_home/inter/Inter_400Regular.ttf")
const BOLD=preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const Badge=preload("res://scripts/faceit_level_badge.gd")
const Art=preload("res://scripts/visual_assets.gd")
const Details=preload("res://scripts/profile_match_details_ui.gd")
const Date=preload("res://scripts/match_datetime.gd")
const Calendar=preload("res://scripts/career_calendar.gd")
const Parties=preload("res://scripts/match_party_snapshot.gd")
const Layout=preload("res://scripts/interface_ui.gd")
const BG:=Color("#111113")
const PANEL:=Color("#181a1e")
const RAISED:=Color("#202227")
const EDGE:=Color("#2d3036")
const INK:=Color("#f3f4f5")
const MUTED:=Color("#989ca6")
const DIM:=Color("#777d88")
const ORANGE:=Color("#ff5900")
const RED:=Color("#f17d87")
const GREEN:=Color("#6dd6a3")
const GOLD:=Color("#ddb97a")
const BLUE:=Color("#9bbde7")
static var _shade: GradientTexture2D
static var _search_icon: Texture2D
static var _arrow: Texture2D

static func active(ui) -> bool:
	return ui.faceit_workspace and ui.active_page=="FACEIT" and ui.faceit_tab=="MATCHES" and not ui.has_meta("faceit_archive_view")

static func roomy(ui) -> bool:
	return Layout.workspace_size(ui).x>=1450.0 and ui.get_tree().root.size.y>=900

static func exact(c: Control) -> void:
	c.set_meta(EXACT,true)

static func skin(fill: Color,border: Color=EDGE,radius: int=7) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(1 if border.a>0.0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(0)
	return s

static func field(c: Control) -> void:
	exact(c)
	var normal:=skin(RAISED,EDGE,5)
	normal.content_margin_left=14
	normal.content_margin_right=14
	c.add_theme_stylebox_override("normal",normal)
	c.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,5))
	c.add_theme_font_override("font",REGULAR)
	c.add_theme_font_size_override("font_size",15)
	c.add_theme_color_override("font_color",INK)
	c.add_theme_color_override("font_placeholder_color",MUTED)
	c.add_theme_color_override("caret_color",ORANGE)
	c.add_theme_color_override("selection_color",Color("#67361f"))
	c.custom_minimum_size.y=43
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if c is BaseButton:
		for state in ["hover","pressed","hover_pressed","disabled"]:
			var box:=normal.duplicate() as StyleBoxFlat
			box.bg_color=Color("#282b30") if state=="hover" else Color("#33241e") if state!="disabled" else PANEL
			box.border_color=ORANGE if state!="disabled" else EDGE
			c.add_theme_stylebox_override(state,box)
		c.add_theme_color_override("font_hover_color",INK)
		c.add_theme_color_override("font_pressed_color",INK)
		c.add_theme_color_override("font_disabled_color",DIM)
		c.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if c is OptionButton:
		if _arrow==null: _arrow=icon('<path d="M5 8L10 13L15 8" fill="none" stroke="#989ca6" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>',1.0)
		c.add_theme_icon_override("arrow",_arrow)
		c.add_theme_constant_override("arrow_margin",14)
		c.fit_to_longest_item=false
	if c is LineEdit: c.add_theme_constant_override("minimum_character_width",1)

static func icon(shape: String,scale: float=2.0) -> Texture2D:
	var i:=Image.new()
	if i.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20">'+shape+'</svg>',scale)!=OK: return null
	return ImageTexture.create_from_image(i)

static func frame(height: float,fill: Color=PANEL,border: Color=EDGE,radius: int=7) -> Panel:
	var p:=Panel.new()
	exact(p)
	p.custom_minimum_size.y=height
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel",skin(fill,border,radius))
	return p

static func label(value: String,fs: int,ink: Color=INK,strong: bool=false,align: int=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l:=Label.new()
	exact(l)
	l.text=value
	l.add_theme_font_override("font",BOLD if strong else REGULAR)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",ink)
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	l.tooltip_text=value
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

static func place(p: Control,c: Control,x: float,right: float,y: float,h: float,ref: float=1864.0) -> void:
	p.add_child(c)
	c.anchor_left=x/ref
	c.anchor_right=right/ref
	c.offset_left=0
	c.offset_right=0
	c.offset_top=y
	c.offset_bottom=y+h

static func text(p: Control,x: float,right: float,y: float,value: String,fs: int,ink: Color=INK,strong: bool=false,align: int=HORIZONTAL_ALIGNMENT_LEFT,ref: float=1864.0) -> Label:
	var l:=label(value,fs,ink,strong,align)
	place(p,l,x,right,y-fs*0.92,fs*1.34,ref)
	return l

static func fill(p: Control,x: float,right: float,y: float,h: float,tint: Color,ref: float=1864.0,radius: int=0,edge: Color=Color.TRANSPARENT) -> Panel:
	var f:=frame(0,tint,edge,radius)
	place(p,f,x,right,y,h,ref)
	return f

static func picture(texture: Texture2D,cover: bool=false) -> TextureRect:
	var i:=TextureRect.new()
	exact(i)
	i.texture=texture
	i.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return i

static func search_box(parent: Control,input: LineEdit,height: int=43) -> PanelContainer:
	var outer:=PanelContainer.new()
	var surface:=Color("#1b1c20") if height==34 else RAISED
	exact(outer)
	outer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	outer.add_theme_stylebox_override("panel",skin(surface,EDGE,5))
	parent.add_child(outer)
	var pad:=MarginContainer.new()
	pad.add_theme_constant_override("margin_left",12)
	pad.add_theme_constant_override("margin_right",12)
	outer.add_child(pad)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	pad.add_child(row)
	if _search_icon==null: _search_icon=icon('<circle cx="8" cy="8" r="5.6" fill="none" stroke="#989ca6" stroke-width="1.6"/><path d="M12 12L17 17" stroke="#989ca6" stroke-width="1.6"/>')
	var search:=picture(_search_icon)
	search.custom_minimum_size=Vector2(20,20)
	search.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(search)
	field(input)
	input.custom_minimum_size.y=height
	input.add_theme_stylebox_override("normal",skin(Color.TRANSPARENT,Color.TRANSPARENT,0))
	input.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,Color.TRANSPARENT,0))
	input.focus_entered.connect(func(): outer.add_theme_stylebox_override("panel",skin(surface,ORANGE,5)))
	input.focus_exited.connect(func(): outer.add_theme_stylebox_override("panel",skin(surface,EDGE,5)))
	row.add_child(input)
	return outer

static func header(parent: Control) -> void:
	var h:=frame(74,Color.TRANSPARENT,Color.TRANSPARENT)
	h.name="FaceitArchiveHeader"
	parent.add_child(h)
	text(h,0,1864,13,"FACEIT / CS2",13,ORANGE,true)
	text(h,0,1864,50,"История матчей",35,INK,true)
	text(h,0,1864,72,"Архив результатов и личной статистики",15,MUTED)

static func top_brand(parent: HBoxContainer) -> void:
	var brand:=HBoxContainer.new()
	exact(brand)
	brand.add_theme_constant_override("separation",7)
	brand.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(brand)
	# Exact vector polygon from the approved B page, normalized to the icon.
	var mark:=picture(icon('<polygon points="0,20 7.27,0 20,0 12.73,7 9.70,20" fill="#ff5900"/>'))
	mark.custom_minimum_size=Vector2(33,20)
	mark.stretch_mode=TextureRect.STRETCH_SCALE
	mark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	brand.add_child(mark)
	var word:=label("FACEIT",21,INK,true)
	word.clip_text=false
	word.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	brand.add_child(word)
	var divider:=frame(29,EDGE,Color.TRANSPARENT,0)
	divider.custom_minimum_size.x=1
	divider.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	divider.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	brand.add_child(divider)
	var mode:=label("CS2",15,MUTED,true)
	mode.clip_text=false
	mode.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	brand.add_child(mode)

static func top_elo(parent: HBoxContainer,elo: int) -> void:
	var row:=HBoxContainer.new()
	exact(row)
	parent.add_child(row)
	row.add_child(Badge.make(elo,true,32.0,0,32.0))
	var l:=label("%d ELO"%elo,17,ORANGE,true)
	l.name="FaceitTopElo"
	l.clip_text=false
	l.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	row.add_child(l)

class Trend extends Control:
	var values: Array[float]=[]
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		if values.size()<2 or size.x<8 or size.y<8:return
		var lo: float=values.min()
		var hi: float=values.max()
		var spread:=maxf(20,hi-lo)
		var points:=PackedVector2Array()
		for t in [0.0,0.5,1.0]:
			var a:=Vector2(1,(size.y-2)*float(t)+1)
			if t==0.5: draw_dashed_line(a,a+Vector2(size.x-2,0),Color("#35373c"),1.0,5.0)
			else: draw_line(a,a+Vector2(size.x-2,0),Color("#35373c"),1.0)
		for i in values.size(): points.append(Vector2(1+(size.x-2)*i/float(values.size()-1),1+(size.y-2)*clampf(0.5-(values[i]-(lo+hi)*0.5)/spread,0,1)))
		for i in range(1,points.size()):
			var a:=points[i-1]
			var b:=points[i]
			# Per-vertex alpha reproduces the reference top-to-bottom fade.
			var clear:=Color(1.0,0.35,0,0)
			var ca:=Color(1.0,0.35,0,0.2*clampf(1.0-(a.y-1)/(size.y-2),0,1))
			var cb:=Color(1.0,0.35,0,0.2*clampf(1.0-(b.y-1)/(size.y-2),0,1))
			if a.y<size.y-1.1: draw_polygon(PackedVector2Array([a,Vector2(b.x,size.y-1),Vector2(a.x,size.y-1)]),PackedColorArray([ca,clear,clear]))
			if b.y<size.y-1.1: draw_polygon(PackedVector2Array([a,b,Vector2(b.x,size.y-1)]),PackedColorArray([ca,cb,clear]))
		draw_polyline(points,ORANGE,2.8,true)
		draw_circle(points[-1],4.0,ORANGE,true)

static func summary(ui,parent: Control,archive: Array,wide: bool) -> void:
	var row: BoxContainer=HBoxContainer.new() if wide else VBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	var overview:=frame(165)
	overview.name="HistorySummary"
	overview.size_flags_stretch_ratio=1036
	row.add_child(overview)
	var chart:=frame(165)
	chart.name="HistoryEloTrend"
	chart.size_flags_stretch_ratio=816
	row.add_child(chart)
	var elo:=int(ui.career.get("elo",650))
	var count:=archive.size()
	var wins:=0
	var rating:=0.0
	for e in archive:
		wins+=int(bool(e["won"]))
		rating+=float(e["rating"])
	fill(overview,0,5,0,165,ORANGE,1036,2)
	text(overview,21,278,23,"ТЕКУЩИЙ ELO",13,MUTED,true,0,1036)
	place(overview,picture(Badge.texture(elo)),21,84,37,63,1036)
	text(overview,98,214,81,str(elo),43,ORANGE,true,0,1036)
	text(overview,214,265,80,"ELO",14,MUTED,true,0,1036)
	text(overview,98,265,104,"Уровень %d"%Badge.level(elo),14,MUTED,false,0,1036)
	fill(overview,268,269,19,126,EDGE,1036)
	var values: Array=[["МАТЧИ",str(count),"В архиве",INK],["ВИНРЕЙТ","%.0f%%"%(100.0*wins/count) if count>0 else "—","%d W / %d L"%[wins,count-wins],GREEN],["СР. РЕЙТИНГ","%.2f"%(rating/count) if count>0 else "—","По архиву",GOLD]]
	for i in values.size():
		var x:=292.0+i*234.0
		text(overview,x,x+224,25,str(values[i][0]),12,MUTED,true,0,1036)
		text(overview,x,x+224,60,str(values[i][1]),31,values[i][3],true,0,1036)
		text(overview,x,x+224,79,str(values[i][2]),12,MUTED,false,0,1036)
	fill(overview,292,1016,91,1,EDGE,1036)
	var last:=mini(10,count)
	var recent_wins:=0
	for i in range(count-last,count): recent_wins+=int(bool(archive[i]["won"]))
	text(overview,292,490,115,"ПОСЛЕДНИЕ %d"%last,12,INK,true,0,1036)
	text(overview,495,905,115,"Старые → новые",11,DIM,false,HORIZONTAL_ALIGNMENT_CENTER,1036)
	text(overview,915,1016,115,"%d W / %d L"%[recent_wins,last-recent_wins],12,MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT,1036)
	if last==0: text(overview,292,1016,142,"Пока нет матчей",14,MUTED,false,0,1036)
	else:
		var width:=(724.0-5.0*(last-1))/last
		for i in last:
			var won:=bool(archive[count-last+i]["won"])
			var x:=292.0+i*(width+5)
			var cell:=fill(overview,x,x+width,125,25,Color("#20352b") if won else Color("#38272c"),1036,4,Color("#315343") if won else Color("#5a343b"))
			var l:=label("W" if won else "L",12,GREEN if won else RED,true,HORIZONTAL_ALIGNMENT_CENTER)
			cell.add_child(l)
			l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text(chart,18,600,22,"ДИНАМИКА ELO",14,INK,true,0,816)
	var graph:=Trend.new()
	for i in range(maxi(0,count-30),count): graph.values.append(float(archive[i]["elo"]))
	text(chart,610,797,22,"%d МАТЧЕЙ"%graph.values.size(),12,MUTED,true,HORIZONTAL_ALIGNMENT_RIGHT,816)
	if graph.values.size()<2:
		text(chart,18,797,83,"Нужно минимум два матча",14,MUTED,false,HORIZONTAL_ALIGNMENT_CENTER,816)
		graph.free()
	else:
		var low:=int(graph.values.min())
		var high:=int(graph.values.max())
		text(chart,10,64,44,str(high),11,DIM,false,HORIZONTAL_ALIGNMENT_RIGHT,816)
		text(chart,10,64,128,str(low),11,DIM,false,HORIZONTAL_ALIGNMENT_RIGHT,816)
		place(chart,graph,75,787,39,85,816)
		text(chart,18,133,153,"Мин. %d"%low,12,MUTED,false,0,816)
		text(chart,142,273,153,"Макс. %d"%high,12,MUTED,false,0,816)
		text(chart,283,671,153,"Старые → новые",12,DIM,false,HORIZONTAL_ALIGNMENT_CENTER,816)
		text(chart,675,797,153,"%d ELO"%int(graph.values[-1]),13,ORANGE,true,HORIZONTAL_ALIGNMENT_RIGHT,816)

static func photo(parent: Control,x: float,right: float,mp: String,number: int) -> void:
	var p:=fill(parent,x,right,7,62,Color.WHITE,1864,5)
	p.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
	var img:=picture(Art.map_art(mp) if mp in Art.MAPS else null,true)
	p.add_child(img)
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _shade==null:
		var g:=Gradient.new()
		g.offsets=PackedFloat32Array([0.0,0.66,1.0])
		g.colors=PackedColorArray([Color("#101114c7"),Color("#10111442"),Color("#1011140f")])
		_shade=GradientTexture2D.new()
		_shade.gradient=g
		_shade.width=256
		_shade.height=4
	var overlay:=picture(_shade)
	overlay.stretch_mode=TextureRect.STRETCH_SCALE
	p.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text(p,12,181,23,mp,18,Color.WHITE,true,0,194)
	text(p,12,181,46,"#%d"%number,14,Color("#eeeeef"),true,0,194)

static func result(parent: Control,x: float,right: float,item: Dictionary) -> void:
	var p:=fill(parent,x,right,7,62,Color("#25272c"),1864,5)
	var won:=bool(item["won"])
	var tint:=GREEN if won else RED
	fill(p,0,3,0,62,tint,154,2)
	text(p,7,147,29,str(item["score"]).replace(":"," : "),29,INK,true,HORIZONTAL_ALIGNMENT_CENTER,154)
	text(p,7,147,49,"ПОБЕДА" if won else "ПОРАЖЕНИЕ",12,tint,true,HORIZONTAL_ALIGNMENT_CENTER,154)

static func metrics(parent: Control,x: float,right: float,y: float,item: Dictionary) -> void:
	var p:=fill(parent,x,right,y,62,Color("#15171a"),1864,5,Color("#282b31"))
	var r:=float(item["rating"])
	var data: Array=[["K / D / A","%d / %d / %d"%[int(item["kills"]),int(item["deaths"]),int(item["assists"])],INK,0,192],["ADR","%.1f"%float(item["adr"]),BLUE,192,372],["РЕЙТИНГ","%.2f"%r,GREEN if r>=1.15 else RED if r<0.85 else GOLD,372,542]]
	for v in data:
		text(p,float(v[3])+4,float(v[4])-4,20,str(v[0]),11,MUTED,true,HORIZONTAL_ALIGNMENT_CENTER,542)
		text(p,float(v[3])+4,float(v[4])-4,45,str(v[1]),20,v[2],true,HORIZONTAL_ALIGNMENT_CENTER,542)
	for xline in [192,371]: fill(p,xline,xline+1,10,42,EDGE,542)

static func pill(p: Control,x: float,right: float,y: float,msg: String,tint: Color,color: Color,edge: Color) -> void:
	var f:=fill(p,x,right,y,30,color,1864,4,edge)
	var l:=label(msg,13,tint,true,HORIZONTAL_ALIGNMENT_CENTER)
	f.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func match_row(ui,parent: Control,item: Dictionary,index: int,wide: bool) -> void:
	var entry:=Details.timed_entry(ui.career,"you",item)
	var profile: Dictionary={"id":"you","name":ui.career.get("player_name","You")}
	var hit: Button=ui._button("",func(): Details.open(ui,profile,entry),false)
	hit.name="FaceitArchiveMatch%d"%index
	exact(hit)
	hit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hit.custom_minimum_size.y=76 if wide else 151
	hit.add_theme_stylebox_override("normal",skin(Color("#1b1d21")))
	hit.add_theme_stylebox_override("hover",skin(Color("#24262a"),ORANGE))
	hit.add_theme_stylebox_override("pressed",skin(Color("#2e231e"),ORANGE))
	hit.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE))
	hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	hit.tooltip_text="Открыть статистику матча\n"+str(item["map"])+" · "+str(item["opponent"])+"\n"+Date.description(entry,true)+"\n"+Parties.tooltip(entry.get("_history_party",{}),true)
	parent.add_child(hit)
	var p:=Control.new()
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hit.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill(p,1,5,9,58 if wide else 133,GREEN if item["won"] else RED,1864,2)
	var mp:=str(item["map"]).strip_edges().to_upper()
	var timing:=Date.stamps(entry)
	var interval:=Date.interval(entry,true)
	if timing.has_all(["started_at","finished_at"]):
		var a:=int(timing["started_at"]);var b:=int(timing["finished_at"])
		if a/1440==b/1440: interval=Calendar.date_text(a/1440+1)+" · "+Calendar.clock_text(posmod(a,1440))+" → "+Calendar.clock_text(posmod(b,1440))
	photo(p,10,204 if wide else 495,mp,int(item["number"]))
	text(p,222 if wide else 527,621 if wide else 1329,28,str(item["opponent"]),19,INK,true)
	text(p,223 if wide else 527,621 if wide else 1329,51,interval,13,MUTED)
	text(p,223 if wide else 527,621 if wide else 1329,65,Date.duration_text(entry,true),11,DIM)
	result(p,631 if wide else 1365,785 if wide else 1766,item)
	metrics(p,802 if wide else 15,1344 if wide else 974,7 if wide else 81,item)
	var delta:=int(item["delta"])
	var tint:=GREEN if delta>0 else RED if delta<0 else MUTED
	var x:=1365.0 if wide else 1014.0
	var y:=23.0 if wide else 100.0
	text(p,x,x+77,y+1,"ELO",11,MUTED,true)
	text(p,x,x+108,y+27,str(item["elo"]),24,INK,true)
	pill(p,x+77,x+143,y,"%+d"%delta,tint,Color("#23382d") if delta>0 else Color("#39272d") if delta<0 else RAISED,Color("#345446") if delta>0 else Color("#57343b") if delta<0 else EDGE)
	var party: Dictionary=entry.get("_history_party",{})
	var group:=not party.is_empty() and int(party.get("number",0))>0
	var party_left:=1622.0 if wide else 1320.0
	pill(p,party_left,party_left+119,y,Parties.short_label(party,true) if not party.is_empty() else "—",BLUE if group else MUTED,Color("#212e40") if group else RAISED,Color("#354965") if group else EDGE)
	text(p,1800,1860,44 if wide else 79,"›",26,ORANGE,true,HORIZONTAL_ALIGNMENT_CENTER)

static func pager(p,count: int,page_size: int) -> Label:
	p.add_theme_constant_override("separation",18)
	p.body.add_theme_constant_override("separation",6)
	p.nav.add_theme_constant_override("separation",12)
	for button in [p.previous,p.next]:
		field(button)
		button.custom_minimum_size=Vector2(42,37)
		button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		button.add_theme_color_override("font_color",ORANGE)
	p.counter.add_theme_font_override("font",BOLD)
	p.counter.add_theme_font_size_override("font_size",15)
	exact(p.counter)
	var shown:=label("Показано %d из %d"%[mini(page_size,count),count],13,MUTED)
	shown.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.nav.add_child(shown)
	p.nav.move_child(shown,0)
	var hint:=label("Нажмите на матч, чтобы открыть статистику",13,DIM,false,HORIZONTAL_ALIGNMENT_RIGHT)
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.nav.add_child(hint)
	return shown
