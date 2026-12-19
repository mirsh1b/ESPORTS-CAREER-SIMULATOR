extends MarginContainer
const TextReadability = preload("res://scripts/ui_text_readability.gd")
const CHART_FONT_SIZE := TextReadability.CHART_TEXT
signal section_requested(section: String)
signal match_requested(index: int)
const BG := Color("#121212")
const PANEL := Color("#1b1b1b")
const RAISED := Color("#252525")
const EDGE := Color("#393939")
const ORANGE := Color("#ff5500")
const WHITE := Color("#f3f3f3")
const MUTED := Color("#a4a4a4")
const GREEN := Color("#59d18a")
const RED := Color("#f27678")
var data: Dictionary = {}
var root: VBoxContainer
var bold_font: Font
var graph: Trend
# Embedded mode keeps the actual game's persistent section bar.
var embedded := false
var available_width := 0.0

class Trend extends Control:
	var values: Array = []
	func _draw() -> void:
		var area := Rect2(66,16,maxf(1,size.x-80),maxf(1,size.y-46))
		var font := get_theme_default_font()
		if values.is_empty():
			draw_string(font,Vector2(12,38),"Нет истории ELO",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#a4a4a4"))
			return
		var low := floorf(float(values.min())/50.0)*50.0
		var high := maxf(low+50,ceilf(float(values.max())/50.0)*50.0)
		for i in range(5):
			var y := area.end.y-area.size.y*i/4.0
			draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),Color("#343434"))
			draw_string(font,Vector2(0,y+4),str(roundi(lerpf(low,high,i/4.0))),HORIZONTAL_ALIGNMENT_LEFT,62,CHART_FONT_SIZE,Color("#a4a4a4"))
		var points := PackedVector2Array()
		for i in range(values.size()):
			points.append(Vector2(area.position.x+area.size.x*i/maxi(1,values.size()-1),area.end.y-area.size.y*(float(values[i])-low)/(high-low)))
		if points.size()>1:
			var fill := points.duplicate()
			fill.append(Vector2(points[-1].x,area.end.y)); fill.append(Vector2(points[0].x,area.end.y))
			draw_colored_polygon(fill,Color(1,0.33,0,0.10))
			draw_polyline(points,Color("#ff5500"),2.5,true)
		draw_circle(points[-1],4,Color("#ff995f"))
		draw_string(font,Vector2(area.position.x,size.y-5),"Начало периода",HORIZONTAL_ALIGNMENT_LEFT,-1,CHART_FONT_SIZE,Color("#a4a4a4"))
		draw_string(font,Vector2(area.end.x-90,size.y-5),"Сейчас",HORIZONTAL_ALIGNMENT_RIGHT,90,CHART_FONT_SIZE,Color("#a4a4a4"))

func _ready() -> void:
	bold_font=SystemFont.new()
	bold_font.font_names=PackedStringArray(["Noto Sans","Segoe UI","Arial"])
	bold_font.font_weight=700
	for edge in ["left","right","top","bottom"]: add_theme_constant_override("margin_"+edge,0 if embedded else 18)
	var t := Theme.new()
	TextReadability.apply_theme(t)
	t.default_font=get_theme_default_font()
	for state in ["normal","hover","pressed","focus","disabled"]:
		t.set_stylebox(state,"Button",skin(RAISED if state=="normal" else Color("#38302a"),EDGE if state=="normal" else ORANGE,8))
		t.set_stylebox(state,"OptionButton",skin(RAISED,EDGE,8))
	t.set_color("font_color","Button",WHITE)
	theme=t
	root=VBoxContainer.new(); root.add_theme_constant_override("separation",10); add_child(root)
	_rebuild()

	pass

func skin(fill: Color,border: Color,pad: int=12) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new(); s.bg_color=fill; s.border_color=border
	s.set_border_width_all(1); s.set_corner_radius_all(7); s.set_content_margin_all(pad)
	return s

func column(parent: Control, gap: int=7) -> VBoxContainer:
	var v:=VBoxContainer.new(); v.size_flags_horizontal=Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation",gap); parent.add_child(v); return v
func row(parent: Control,gap: int=10) -> HBoxContainer:
	var h:=HBoxContainer.new(); h.add_theme_constant_override("separation",gap); parent.add_child(h); return h
func content_width() -> float:
	return available_width if available_width>0.0 else maxf(320.0,get_viewport_rect().size.x-210.0)
func band(parent: Control,gap: int=10) -> BoxContainer:
	var b: BoxContainer=HBoxContainer.new() if content_width()>=940.0 else VBoxContainer.new(); b.add_theme_constant_override("separation",gap); parent.add_child(b); return b
func card(parent: Control,ratio: float=1.0,fill: Color=PANEL) -> VBoxContainer:
	var p:=PanelContainer.new(); p.size_flags_horizontal=Control.SIZE_EXPAND_FILL; p.size_flags_stretch_ratio=ratio
	p.add_theme_stylebox_override("panel",skin(fill,EDGE)); parent.add_child(p); return column(p,8)
func txt(parent: Control,value: String,px: int=14,color: Color=WHITE,strong: bool=false,expand: bool=false) -> Label:
	var l:=Label.new(); l.text=value; l.add_theme_font_size_override("font_size",px); l.add_theme_color_override("font_color",color)
	if strong: l.add_theme_font_override("font",bold_font)
	if expand: l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(l); return l
func button(parent: Control,value: String,cb: Callable,tint: Color=WHITE) -> Button:
	var b:=Button.new(); b.text=value; b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND; b.add_theme_color_override("font_color",tint); b.pressed.connect(cb); parent.add_child(b); return b
func image(parent: Control,source: Variant,dim: Vector2) -> void:
	var texture: Texture2D=source as Texture2D if source is Texture2D else null
	if texture==null and source is String and ResourceLoader.exists(source): texture=load(source) as Texture2D
	var t:=TextureRect.new(); t.texture=texture; t.custom_minimum_size=dim; t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(t)
func bar(parent: Control,amount: float,tint: Color=ORANGE) -> void:
	var p:=ProgressBar.new(); p.max_value=100; p.value=clampf(amount,0,100); p.show_percentage=false; p.custom_minimum_size.y=7
	p.add_theme_stylebox_override("background",skin(Color("#343434"),Color("#343434"),0)); p.add_theme_stylebox_override("fill",skin(tint,tint,0)); parent.add_child(p)
func stat(parent: Control,title: String,value: String,sub: String="",tint: Color=WHITE) -> void:
	var v:=card(parent,1.0,RAISED); v.add_theme_constant_override("separation",3); txt(v,title,12,MUTED,true); txt(v,value,26,tint,true)
	if not sub.is_empty():
		var hint:=txt(v,sub,12,MUTED)
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
func set_data(value: Dictionary) -> void:
	data=value.duplicate(true)
	if is_instance_valid(root): _rebuild()
func _rebuild() -> void:
	for child in root.get_children(): root.remove_child(child); child.queue_free()
	var top:=row(root); txt(top,"СТАТИСТИКА",29,WHITE,true,true); txt(top,str(data.get("name",""))+"  ·  CS2 / 5v5",14,MUTED,true)
	if bool(data.get("demo",false)): txt(top,"МАКЕТ",12,ORANGE,true)
	if not embedded:
		var tabs:=HFlowContainer.new(); tabs.add_theme_constant_override("h_separation",5); tabs.add_theme_constant_override("v_separation",5); root.add_child(tabs)
		for section in ["Обзор","Динамика ELO","Показатели","Рекорды","Карты","Последний матч"]:
			var b:=button(tabs,section,section_requested.emit.bind(section),ORANGE if section=="Обзор" else MUTED)
			if section=="Обзор": b.add_theme_stylebox_override("normal",skin(Color("#382419"),ORANGE,9))
	var hero:=band(root,10)
	var elo:=card(hero,1.1); txt(elo,"УРОВЕНЬ FACEIT",12,MUTED,true)
	var rating:=row(elo,12); image(rating,data.get("level_texture","res://assets/faceit/levels/%d.svg"%int(data.get("level",3))),Vector2(66,66))
	var rank:=column(rating,0); txt(rank,str(data.get("elo","—"))+" ELO",36,WHITE,true); txt(rank,"Уровень %s"%data.get("level","—"),14,GREEN,true)
	var progress:=row(elo); txt(progress,"Пик: %s"%data.get("peak","—"),13,MUTED,true,true); txt(progress,"%s до пика"%data.get("to_peak","—"),13,ORANGE,true)
	bar(elo,float(data.get("peak_progress",0)))
	txt(elo,"Личный максимум · %s ELO"%data.get("peak","—"),12,MUTED)
	var metrics:=column(hero,8); metrics.size_flags_stretch_ratio=2.5
	var grid:=GridContainer.new(); grid.columns=3 if content_width()>=620.0 else 2
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",8); grid.add_theme_constant_override("v_separation",8); metrics.add_child(grid)
	var items: Array=data.get("metrics",[])
	for i in range(items.size()):
		var m: Array=items[i]
		var tint:=WHITE
		if i==1: tint=MUTED if str(m[1])=="—" else (GREEN if float(str(m[1]).trim_suffix("%"))>=50.0 else RED)
		stat(grid,str(m[0]),str(m[1]),str(m[2]),tint)
	var middle:=band(root,10)
	var trend:=card(middle,2.1); var trend_top:=row(trend); txt(trend_top,"ДИНАМИКА ELO",16,WHITE,true,true)
	var period:=OptionButton.new()
	for n in [10,30,0]: period.add_item("Весь архив" if n==0 else "Последние %d"%n,n)
	period.select(2); trend_top.add_child(period)
	graph=Trend.new(); graph.custom_minimum_size.y=145; graph.size_flags_horizontal=Control.SIZE_EXPAND_FILL; trend.add_child(graph)
	graph.values=data.get("trend",[]); graph.queue_redraw(); graph.resized.connect(graph.queue_redraw)
	period.item_selected.connect(func(i: int):
		var all: Array=data.get("trend",[]); var n:=period.get_item_id(i); graph.values=all.slice(maxi(0,all.size()-n)) if n>0 else all; graph.queue_redraw())
	var form:=card(middle,1.0)
	var recent: Array=data.get("recent",[])
	var won_flags: Array=data.get("recent_won",[])
	var hints: Array=data.get("recent_hints",[])
	txt(form,"ПОСЛЕДНИЕ МАТЧИ · %d"%recent.size(),16,WHITE,true)
	var chips:=HFlowContainer.new(); chips.add_theme_constant_override("h_separation",4); chips.add_theme_constant_override("v_separation",4); form.add_child(chips)
	for i in range(recent.size()):
		var delta:=int(recent[i]); var won:=bool(won_flags[i]) if i<won_flags.size() else delta>0
		var tint:=GREEN if won else RED
		var b:=button(chips,("W" if won else "L")+"\n%+d"%delta,match_requested.emit.bind(i),tint)
		b.custom_minimum_size=Vector2(36,44); b.add_theme_font_size_override("font_size",13)
		b.tooltip_text="Открыть протокол · "+str(hints[i]) if i<hints.size() else "Открыть протокол"
		b.add_theme_stylebox_override("normal",skin(Color("#203329") if won else Color("#382628"),tint.darkened(0.55),4))
	if recent.is_empty(): txt(form,"Нет сохранённых подробных матчей",13,MUTED)
	txt(form,"БАЛАНС ЗА КАРЬЕРУ",12,MUTED,true)
	var balance:=row(form); txt(balance,str(data.get("wins","—"))+" побед",14,GREEN,true,true); txt(balance,str(data.get("losses","—"))+" поражений",14,RED,true)
	var known:=int(data.get("known_results",int(data.get("wins",0))+int(data.get("losses",0))))
	if known>0:
		var split:=row(form,2)
		for count in [int(data.get("wins",0)),int(data.get("losses",0))]:
			if count<=0: continue
			var segment:=ColorRect.new(); segment.color=GREEN if split.get_child_count()==0 and int(data.get("wins",0))>0 else RED
			segment.custom_minimum_size.y=7; segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL; segment.size_flags_stretch_ratio=float(count); segment.mouse_filter=Control.MOUSE_FILTER_IGNORE; split.add_child(segment)
	else: txt(form,"Нет известных исходов",12,MUTED)
	var numbers:=row(form); txt(numbers,"Форма: "+str(data.get("form","—")),13,MUTED,true,true).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var change_text:=str(data.get("change","—")); var change_value:=int(data.get("change_value",change_text.replace("−","-").to_int()))
	txt(numbers,change_text+" ELO",15,GREEN if change_value>0 else RED if change_value<0 else MUTED,true)
	if data.has("recent_wr"): txt(form,"Винрейт выборки: "+str(data["recent_wr"])+" · Серия: "+str(data.get("streak","—")),12,MUTED).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var bottom:=band(root,10); var maps:=card(bottom,2.1); var map_top:=row(maps); txt(map_top,"СТАТИСТИКА КАРТ",16,WHITE,true,true); button(map_top,"Все карты ›",section_requested.emit.bind("Карты"),ORANGE)
	var head:=row(maps); txt(head,"КАРТА",12,MUTED,true,true); cell(head,"МАТЧИ",68); cell(head,"WINRATE",88); cell(head,"K/D",60)
	for m in data.get("maps",[]):
		var line:=row(maps,10); var source: Variant=m[4]
		if source is String: source="res://assets/maps/"+str(m[0]).to_lower()+str(source)
		image(line,source,Vector2(60,32))
		var map_info:=column(line,4); txt(map_info,str(m[0]).to_upper(),13,WHITE,true); bar(map_info,float(str(m[2]).trim_suffix("%")),ORANGE)
		cell(line,str(m[1]),68,WHITE); cell(line,str(m[2]),88,GREEN if float(str(m[2]).trim_suffix("%"))>=50.0 else RED); cell(line,str(m[3]),60,WHITE)
	if data.get("maps",[]).is_empty(): txt(maps,"Статистика карт появится после матчей",13,MUTED)
	var records:=card(bottom,1.0); txt(records,"ЛИЧНЫЕ РЕКОРДЫ",16,WHITE,true)
	for entry in data.get("records",[]):
		var line:=row(records); txt(line,str(entry[0]),14,MUTED,false,true); txt(line,str(entry[1]),18,WHITE,true)
	button(records,"Все показатели ›",section_requested.emit.bind("Показатели"),ORANGE)
	var footer:=row(root); txt(footer,str(data.get("coverage","")),12,MUTED,false,true).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; txt(footer,"FACEIT / CS2",12,MUTED,true)
func cell(parent: Control,value: String,width: float,tint: Color=MUTED) -> void:
	var l:=txt(parent,value,13,tint,true); l.custom_minimum_size.x=width; l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
