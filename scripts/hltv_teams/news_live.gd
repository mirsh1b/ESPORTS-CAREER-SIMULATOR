extends Control

const D := preload("res://scripts/hltv_teams/news_live_data.gd")
const Art := preload("res://scripts/visual_assets.gd")
const Kit := preload("res://scripts/hltv_teams/kit.gd")
const BG := Kit.BG
const SURFACE := Kit.CARD
const RAISED := Kit.HIGH
const BORDER := Kit.LINE
const WHITE := Kit.WHITE
const MUTED := Kit.MUTED
const QUIET := Kit.MUTED
const MINT := Kit.GREEN
const ORANGE := Kit.GOLD
const SKY := Kit.SKY
const MODES := ["Витрина","Лента","Два потока","Хронология","Матч-центр"]
const LEADS := [
	"Главная история дня, счёт и важные изменения в командах.",
	"Хронологичный архив: заголовок, время и контекст в одной строке.",
	"Результаты слева, изменения в составах справа. Ничего не теряется.",
	"Главные сюжеты в порядке событий: видно, как развивался игровой день.",
	"Сначала результаты и состояние турниров, затем связанные новости.",
]
var date_ids:Array[String]=[""]
var page:=0
const PAGE_SIZE:=25
var data:D
var state:Dictionary
var route:Callable

var mode := 0
var topic := 0
var day := ""
var query := ""
var team := ""
const accent := SKY
var regular: FontFile
var strong: FontFile
var poster: FontFile
var editorial: FontFile
var mono: FontFile
var scroll: ScrollContainer
var body: VBoxContainer
var modebar: HBoxContainer
var topicbar: FlowContainer
var date_control: OptionButton
var search: LineEdit
var info: Label
var scope: Label
var mode_buttons: Array[Button] = []
var topic_buttons: Array[Button] = []
var cards: Dictionary = {}
var league_links: Dictionary = {}
var overlay: ColorRect
var overlay_title: Label
var overlay_close: Button
var restore_story_focus:Control
var current_rows: Array[Dictionary] = []
var last_visible := ""
var render_pass_count := 0
var resize_bucket := -1

func setup(_tier:String,model:Dictionary,view:Dictionary,navigate:Callable) -> void:
	name="HLTVNews"
	state=view
	route=navigate
	data=D.new(model)
	mode=clampi(int(state.get("layout",0)),0,4)
	topic=clampi(int(state.get("live_topic",0)),0,D.TOPICS.size()-1)
	query=str(state.get("live_query",""))
	day=str(state.get("live_day",""))
	team=str(state.get("live_team",""))
	page=maxi(0,int(state.get("live_page",0)))
	date_ids.append_array(data.days)
	if not day in date_ids: day=""
	regular=Kit.REG
	strong=Kit.BOLD
	poster=Kit.BOLD
	editorial=Kit.BOLD
	mono=Kit.REG
	theme=Theme.new()
	theme.default_font=regular
	theme.default_font_size=23
	_build_shell()
	resized.connect(_resize_if_needed)
	_rebuild()
func _skin(color: Color, edge: Color=BORDER, radius: int=13, pad: int=0) -> StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=color
	st.border_color=edge
	st.set_border_width_all(1 if edge.a>0.0 else 0)
	st.set_corner_radius_all(radius)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		st.set_content_margin(side,pad)
	return st

func _margin(control: Control, left: int, top: int, right: int=-1, bottom: int=-1) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left",left)
	m.add_theme_constant_override("margin_top",top)
	m.add_theme_constant_override("margin_right",right if right>=0 else left)
	m.add_theme_constant_override("margin_bottom",bottom if bottom>=0 else top)
	control.add_child(m)
	return m

func _h(gap: int=12) -> HBoxContainer:
	var box:=HBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	return box

func _v(gap: int=10) -> VBoxContainer:
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",gap)
	return box

func _text(value: String, fs: int=22, ink: Color=WHITE, font: Font=null, wrap: bool=false) -> Label:
	var lbl:=Label.new()
	lbl.text=value
	lbl.add_theme_color_override("font_color",ink)
	lbl.add_theme_font_size_override("font_size",fs)
	if font!=null: lbl.add_theme_font_override("font",font)
	if wrap: lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return lbl

func _t(parent: Control, value: String, fs: int=22, ink: Color=WHITE, font: Font=null, wrap: bool=false) -> Label:
	var lbl:=_text(value,fs,ink,font,wrap)
	parent.add_child(lbl)
	return lbl

func _pill(title: String, action: Callable, selected: bool=false, compact: bool=false) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(0,42 if compact else 51)
	b.add_theme_font_override("font",strong)
	b.add_theme_font_size_override("font_size",19 if compact else 21)
	_style_pill(b,selected,compact)
	if action.is_valid(): b.pressed.connect(action)
	return b

func _style_pill(b: Button, selected: bool, compact: bool=false) -> void:
	var color:=accent if selected else MUTED
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,color if key=="font_color" or selected else WHITE)
	var pad:=12 if compact else 15
	b.add_theme_stylebox_override("normal",_skin(accent.darkened(0.78) if selected else Color("#132031"),accent.darkened(0.25) if selected else BORDER,8,pad))
	b.add_theme_stylebox_override("hover",_skin(accent.darkened(0.68) if selected else RAISED,accent.darkened(.32),8,pad))
	b.add_theme_stylebox_override("pressed",_skin(accent.darkened(.56),accent,8,pad))
	b.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,SKY,8))
	b.add_theme_stylebox_override("disabled",_skin(Color("#111b29"),BORDER,8,pad))

func _pane(parent: Control, color: Color=SURFACE, edge: Color=BORDER, pad: int=20, radius: int=14) -> PanelContainer:
	var p:=PanelContainer.new()
	p.add_theme_stylebox_override("panel",_skin(color,edge,radius,pad))
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	return p

func _empty_h(parent: Control) -> void:
	var spacer:=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(spacer)

func _line(parent: Control, ink: Color=BORDER) -> void:
	var hr:=ColorRect.new()
	hr.color=ink
	hr.custom_minimum_size.y=1
	hr.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(hr)

func _badge(parent: Control, text: String, color: Color, fs: int=17) -> void:
	var plate:=PanelContainer.new()
	plate.add_theme_stylebox_override("panel",_skin(color.darkened(.84),Color(color,.34),7,6))
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	plate.add_child(_text(text,fs,color,strong))
	parent.add_child(plate)

func _branch(row: Dictionary) -> Color:
	return Color(D.KIND_COLOR.get(row["kind"],"#aebbd2"))

func _kind(row: Dictionary) -> String:
	return str(D.KINDS.get(row["kind"],"Событие"))

func _logo(parent: Control, name: String, px: int=42, large: bool=false) -> void:
	var plate:=PanelContainer.new()
	var pad:=maxi(3,int(px*.10))
	plate.add_theme_stylebox_override("panel",_skin(Kit.HIGH,Color("#405776") if large else Color("#2d405b"),13 if large else 8,pad))
	plate.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(plate)
	var tag:=str(data.team_tags.get(name,name))
	var tx:=Kit.crest(tag,Art.logo(tag))
	if tx==null:
		var stub:=_t(plate,name.left(2).to_upper(),maxi(14,int(px*.34)),WHITE,poster)
		stub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		stub.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		stub.custom_minimum_size=Vector2(px,px)
	else:
		var art:=TextureRect.new()
		art.texture=tx
		art.custom_minimum_size=Vector2(px,px)
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		plate.add_child(art)

func _clip(value: Label) -> Label:
	value.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	value.clip_text=true
	value.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return value

func _logo_pair(parent: Control, row: Dictionary, px: int=30, arrow: bool=false) -> HBoxContainer:
	var pair:=_h(7)
	parent.add_child(pair)
	var teams: Array=row["teams"]
	for i in range(teams.size()):
		if i>0 and arrow: _t(pair,"→",24,MINT,poster)
		_logo(pair,str(teams[i]),px)
	return pair

func _section(parent: Control, title: String, note: String="", color: Color=WHITE) -> void:
	var line:=_h(15)
	parent.add_child(line)
	_t(line,title,27,color,poster)
	_empty_h(line)
	if not note.is_empty(): _t(line,note,17,QUIET,strong)

func _action(surface: Control, row: Dictionary, remember: bool=true) -> Button:
	var control:=Button.new()
	control.name="Open_"+str(row["id"]).replace("-","_")
	control.tooltip_text="Открыть: "+str(row["title"])
	control.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	surface.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.add_theme_stylebox_override("normal",_skin(Color.TRANSPARENT,Color.TRANSPARENT,11))
	control.add_theme_stylebox_override("hover",_skin(Color(0.48,0.69,1.0,.07),Color(SKY,.70),11))
	control.add_theme_stylebox_override("pressed",_skin(Color(0.48,0.69,1.0,.13),SKY,11))
	control.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,SKY,11))
	control.pressed.connect(_open_story.bind(row))
	if remember and not cards.has(row["id"]): cards[row["id"]]=control
	return control

func _build_shell() -> void:
	var bg:=ColorRect.new()
	bg.color=BG
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell:=_margin(self,71,26,71,16)
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack:=_v(13)
	shell.add_child(stack)

	var header:=_h(17)
	header.custom_minimum_size.y=58
	stack.add_child(header)
	_t(header,"Новости",47,WHITE,poster)
	modebar=_h(9)
	header.add_child(modebar)
	for i in range(MODES.size()):
		var b:=_pill(MODES[i],_set_mode.bind(i),i==mode,true)
		b.name="Variant%d"%[i+1]
		b.tooltip_text=LEADS[i]
		modebar.add_child(b)
		mode_buttons.append(b)
	_empty_h(header)
	_t(header,data.report_date,19,QUIET,regular)
	var meta:=_v(3)
	header.add_child(meta)
	info=_t(meta,"",21,WHITE,strong)
	info.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	scope=_t(meta,"Игровая карьера",17,QUIET,regular)
	scope.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_pill("К командам",func(): route.call("SCENE",{}),false,true))

	var controls:=_pane(stack,Color("#101b2c"),BORDER,9,10)
	var controls_row:=_h(9)
	controls.add_child(controls_row)
	topicbar=HFlowContainer.new()
	topicbar.add_theme_constant_override("h_separation",6)
	topicbar.add_theme_constant_override("v_separation",6)
	topicbar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls_row.add_child(topicbar)
	for j in range(D.TOPICS.size()):
		var b:=_pill(D.TOPICS[j],_set_topic.bind(j),j==topic,true)
		b.name="Topic%d"%j
		topicbar.add_child(b)
		topic_buttons.append(b)
	date_control=OptionButton.new()
	date_control.name="DateFilter"
	date_control.custom_minimum_size=Vector2(196,42)
	date_control.add_theme_stylebox_override("normal",_skin(SURFACE,BORDER,8,7))
	date_control.add_theme_stylebox_override("hover",_skin(RAISED,SKY,8,7))
	date_control.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,SKY,8))
	date_control.add_theme_font_size_override("font_size",19)
	for id in date_ids: date_control.add_item("Все даты" if id.is_empty() else data.day_label(id))
	date_control.select(date_ids.find(day))
	date_control.item_selected.connect(_set_date)
	controls_row.add_child(date_control)
	search=LineEdit.new()
	search.name="NewsSearch"
	search.placeholder_text="Поиск команды или события"
	search.custom_minimum_size=Vector2(322,42)
	search.clear_button_enabled=true
	search.add_theme_font_size_override("font_size",19)
	search.add_theme_stylebox_override("normal",_skin(Color("#0d1728"),BORDER,8,8))
	search.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,SKY,8))
	search.add_theme_color_override("font_color",WHITE)
	search.add_theme_color_override("font_placeholder_color",QUIET)
	search.text=query
	search.text_changed.connect(_set_query)
	controls_row.add_child(search)

	scroll=ScrollContainer.new()
	scroll.name="NewsPage"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	var sb:=scroll.get_v_scroll_bar()
	sb.add_theme_stylebox_override("scroll",_skin(Color("#122033"),Color.TRANSPARENT,7,5))
	sb.add_theme_stylebox_override("grabber",_skin(Color("#4b6380"),Color.TRANSPARENT,7))
	sb.add_theme_stylebox_override("grabber_highlight",_skin(Color("#728fac"),Color.TRANSPARENT,7))
	sb.add_theme_stylebox_override("grabber_pressed",_skin(SKY,Color.TRANSPARENT,7))

	var footer:=_h(16)
	stack.add_child(footer)
	_t(footer,"ИГРОВЫЕ СОБЫТИЯ ВЫМЫШЛЕНЫ",16,QUIET,mono)
	_empty_h(footer)
	_t(footer,"1–5  сменить вид   ·   Esc  закрыть новость",16,QUIET,mono)

func _set_mode(i: int) -> void:
	if i<0 or i>=MODES.size(): return
	mode=i
	state.layout=i
	_close_story()
	_rebuild(true)

func _set_topic(i: int) -> void:
	topic=i
	page=0
	team=""
	_rebuild(true)

func _set_date(index: int) -> void:
	if index<0 or index>=date_ids.size(): return
	page=0
	day=date_ids[index]
	_rebuild(true)

func _set_query(value: String) -> void:
	page=0
	query=value
	_rebuild(true)

func _reset() -> void:
	page=0
	topic=0
	day=""
	team=""
	query=""
	search.set_block_signals(true)
	search.text=""
	search.set_block_signals(false)
	date_control.select(0)
	_rebuild(true)

func _resize_if_needed() -> void:
	var next := 1 if size.x>=1750 else 0
	if resize_bucket!=next and is_instance_valid(scroll):
		_rebuild.call_deferred(false)

func _unhandled_key_input(event: InputEvent) -> void:
	var key:=event as InputEventKey
	if key==null or not key.pressed or key.echo: return
	if key.keycode==KEY_ESCAPE and is_instance_valid(overlay):
		_close_story()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(search) and search.has_focus(): return
	var code:=int(key.keycode)
	if code>=KEY_1 and code<=KEY_5:
		_set_mode(code-KEY_1)
		get_viewport().set_input_as_handled()

func _count_words(n: int) -> String:
	var suffix:="материалов"
	if n%100<11 or n%100>14:
		if n%10==1: suffix="материал"
		elif n%10 in [2,3,4]: suffix="материала"
	return "%d %s"%[n,suffix]

func _rebuild(reset_scroll: bool=false) -> void:
	render_pass_count+=1
	resize_bucket=1 if size.x>=1750 else 0
	var old_scroll:=scroll.scroll_vertical
	if is_instance_valid(body):
		scroll.remove_child(body)
		body.queue_free()
	body=_v(18)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	cards.clear()
	league_links.clear()
	for i in range(mode_buttons.size()): _style_pill(mode_buttons[i],i==mode,true)
	for j in range(topic_buttons.size()): _style_pill(topic_buttons[j],j==topic,true)
	var filtered:=data.filtered(topic,day,query,team)
	var last:=maxi(0,ceili(float(filtered.size())/PAGE_SIZE)-1)
	page=clampi(page,0,last)
	state.merge({"live_topic":topic,"live_day":day,"live_query":query,"live_team":team,"live_page":page},true)
	current_rows=filtered.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE)
	info.text=_count_words(filtered.size())
	scope.text= "Знакомства скрыты" if topic==0 else "Фильтр · "+D.TOPICS[topic]
	if not team.is_empty() or not query.is_empty() or not day.is_empty() or topic!=0:
		var filters:=_h()
		body.add_child(filters)
		_t(filters,"Срез: "+D.TOPICS[topic]+(" · "+team if not team.is_empty() else "")+(" · "+str(data.day_label(day)) if not day.is_empty() else ""),21,SKY,strong)
		_empty_h(filters)
		filters.add_child(_pill("Сбросить",_reset,false,true))

	if current_rows.is_empty():
		var box:=_v(7)
		_pane(body,SURFACE,BORDER,34).add_child(box)
		_t(box,"Ничего не найдено",39,WHITE,poster)
		_t(box,"Выбери другую тему, измени дату или убери часть запроса.",23,MUTED)
	else:
		match mode:
			0: _layout_front(body,current_rows)
			1: _layout_wire(body,current_rows)
			2: _layout_split(body,current_rows)
			3: _layout_timeline(body,current_rows)
			4: _layout_board(body,current_rows)
	if last>0:
		var nav:=_h(10)
		body.add_child(nav)
		_empty_h(nav)
		var prev:=_pill("‹ Назад",_set_page.bind(page-1),false,true)
		var next:=_pill("Дальше ›",_set_page.bind(page+1),false,true)
		prev.name="NewsPrevious"
		next.name="NewsNext"
		prev.disabled=page<=0
		next.disabled=page>=last
		nav.add_child(prev)
		_t(nav,"%d / %d"%[page+1,last+1],18,QUIET,mono)
		nav.add_child(next)
	scroll.set_deferred("scroll_vertical",0 if reset_scroll else old_scroll)

func _set_page(value:int)->void:
	page=value
	_rebuild(true)

func _slot(parent: Control, height: int) -> Control:
	var outer:=Control.new()
	outer.custom_minimum_size.y=height
	outer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(outer)
	return outer

func _box_on(outer: Control, color: Color, edge: Color, padding: int=20) -> VBoxContainer:
	var panel:=_pane(outer,color,edge,padding)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var inner:=_v(8)
	panel.add_child(inner)
	return inner

func _pair_columns(parent: Control, left_weight: float, right_weight: float, gap: int=22) -> Array[VBoxContainer]:
	var row: BoxContainer=_h(gap) if resize_bucket else _v(gap)
	parent.add_child(row)
	var result: Array[VBoxContainer]=[]
	for factor: float in [left_weight,right_weight]:
		var col:=_v(13)
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio=factor
		row.add_child(col)
		result.append(col)
	return result

func _subset(rows: Array[Dictionary], kinds: Array) -> Array[Dictionary]:
	var selected: Array[Dictionary]=[]
	for row in rows:
		if row["kind"] in kinds: selected.append(row)
	return selected

func _score_identity(parent: Control, row: Dictionary, px: int=42, title_size: int=25) -> void:
	var line:=_h(12)
	line.alignment=BoxContainer.ALIGNMENT_CENTER
	parent.add_child(line)
	var teams: Array=row["teams"]
	if teams.size()<2:
		_logo_pair(line,row,px)
		return
	_logo(line,str(teams[0]),px,true)
	_t(line,str(teams[0]),title_size,WHITE,poster)
	var point:=_t(line,str(row.get("score","—")),title_size+9,MINT,mono)
	point.custom_minimum_size.x=96
	point.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_t(line,str(teams[1]),title_size,WHITE,poster)
	_logo(line,str(teams[1]),px,true)

func _body_mini(parent: Control, title: String, subtitle: String="") -> void:
	var l:=_pane(parent,Color("#121d2e"),BORDER,17)
	var bx:=_v(6)
	l.add_child(bx)
	_t(bx,title,24,WHITE,poster,true)
	if not subtitle.is_empty(): _t(bx,subtitle,19,MUTED,strong,true)

func _mini(parent: Control, row: Dictionary, stamp: bool=false, height: int=110, narrow: bool=false) -> void:
	var outer:=_slot(parent,height)
	var box:=_box_on(outer,SURFACE if not narrow else Kit.DARK,BORDER,15)
	var title_line:=_h(10)
	box.add_child(title_line)
	if stamp: _t(title_line,str(row["time"]),18,QUIET,mono)
	_badge(title_line,_kind(row).to_upper(),_branch(row),15)
	_empty_h(title_line)
	if row.has("score"): _t(title_line,str(row["score"]),25,MINT,mono)
	var line:=_h(11)
	box.add_child(line)
	if not row["teams"].is_empty(): _logo_pair(line,row,25,row["kind"]=="transfer")
	_clip(_t(line,str(row["title"]),23,WHITE,strong))
	_action(outer,row)

func _hero(parent: Control, row: Dictionary) -> void:
	var outer:=_slot(parent,586)
	outer.clip_contents=true
	Kit.backdrop(outer,Art.map_art(str(row.get("art","Mirage"))))
	var crest:=str(row.get("winner",""))
	if crest.is_empty() and row.teams.size()==1: crest=str(row.teams.front())
	var with_logo:=resize_bucket==1 and not crest.is_empty()
	if with_logo:
		var insignia:=_margin(outer,0,0,56,0)
		insignia.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var center:=CenterContainer.new()
		center.size_flags_horizontal=Control.SIZE_SHRINK_END
		insignia.add_child(center)
		var tag:=str(data.team_tags.get(crest,crest))
		var mark:=Kit.pic(center,Kit.crest(tag,Art.logo(tag)),0,0,1,1)
		mark.custom_minimum_size=Vector2(273,273)
	var padded:=_margin(outer,55,48,415 if with_logo else 55,48)
	padded.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col:=_v(10)
	padded.add_child(col)
	var top:=_h(10)
	col.add_child(top)
	_badge(top,"ФИНАЛ" if row.get("final",false) else _kind(row).to_upper(),ORANGE,20)
	_t(top,str(row["competition"]),20,WHITE,strong)
	_empty_h(top)
	_t(top,data.day_label(row.day),21,WHITE,regular)
	var space:=Control.new()
	space.custom_minimum_size.y=21
	col.add_child(space)
	var title:=str(row.title)
	if row.get("final",false) and not crest.is_empty(): title=crest+" выигрывает\n"+str(row.competition)
	elif row.kind=="score" and row.teams.size()==2 and not crest.is_empty():
		title=crest+" побеждает "+str(row.teams[1] if crest==row.teams[0] else row.teams[0])
	var headline:=_t(col,title,62 if title.length()<40 else 49,WHITE,poster,true)
	headline.max_lines_visible=3
	headline.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if not row.get("final",false): _t(col,str(row["subtitle"]),23,WHITE,strong,true).max_lines_visible=2
	if row.has("score"):
		var score_board:=_h(0)
		col.add_child(score_board)
		_score_identity(score_board,row,50,31)
	elif not row["teams"].is_empty():
		_logo_pair(col,row,47,row["kind"]=="transfer")
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	_action(outer,row)
	var actions:=_h(18)
	col.add_child(actions)
	if row.has("series_key"):
		var jump:=_pill("Открыть серию  →",_open_series.bind(row),true)
		jump.add_theme_stylebox_override("normal",_skin(SKY,SKY,10,19))
		jump.add_theme_color_override("font_color",BG)
		actions.add_child(jump)
	actions.add_child(_pill("Открыть материал  →",_open_story.bind(row)))
	outer.move_child(padded,-1)
	_pass_clicks(padded)

func _pass_clicks(root:Control)->void:
	if root is BaseButton: return
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in root.get_children():
		if child is Control: _pass_clicks(child)

func _cover_card(parent:Control,story:Dictionary,i:int)->void:
	var tile:=_slot(parent,372)
	tile.clip_contents=true
	var map:=str(story.get("art",["Ancient","Nuke","Mirage"][i%3]))
	Kit.backdrop(tile,Art.map_art(map))
	Kit.veil(tile,true)
	var pad:=_margin(tile,26,28)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body_col:=_v(17)
	pad.add_child(body_col)
	var stamp:=_h(12)
	body_col.add_child(stamp)
	_badge(stamp,str(story.competition) if story.kind=="event" else "Матч",SKY,18)
	_t(stamp,data.day_label(story.day),20,WHITE,strong)
	var spacer:=Control.new()
	spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body_col.add_child(spacer)
	_t(body_col,str(story.title),34,WHITE,poster,true).max_lines_visible=3
	var footer:=_h(12)
	body_col.add_child(footer)
	var winner:=str(story.get("winner",""))
	if not winner.is_empty():
		var tag:=str(data.team_tags.get(winner,winner))
		Kit.pic(footer,Kit.crest(tag,Art.logo(tag)),0,0,1,1).custom_minimum_size=Vector2(40,40)
		_clip(_t(footer,winner,23,WHITE,strong))
	else:
		_clip(_t(footer,str(story.subtitle),21,MUTED,strong))
	var number:="$"+Kit.grouped(int(story.prize)) if story.has("prize") else str(story.get("score",""))
	_t(footer,number,23,ORANGE,strong)
	_action(tile,story)

func _feed_link(parent:Control,row:Dictionary)->void:
	var outer:=_slot(parent,129)
	var pad:=_margin(outer,6,17)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line:=_h(21)
	pad.add_child(line)
	var frame:=Control.new()
	frame.clip_contents=true
	frame.custom_minimum_size=Vector2(123,94)
	line.add_child(frame)
	Kit.backdrop(frame,Art.map_art(str(row.get("art","Mirage"))))
	var crest:=str(row.get("winner",""))
	if crest.is_empty() and not row.teams.is_empty(): crest=str(row.teams.front())
	if crest.is_empty():
		Kit.icon(frame,"paper",36,22,50,SKY)
	else:
		var tag:=str(data.team_tags.get(crest,crest))
		Kit.pic(frame,Kit.crest(tag,Art.logo(tag)),26,12,70,70)
	var col:=_v(7)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.alignment=BoxContainer.ALIGNMENT_CENTER
	line.add_child(col)
	var rail:=_h(13)
	col.add_child(rail)
	_t(rail,_kind(row),19,SKY,strong)
	_t(rail,data.day_label(row.day),19,MUTED,regular)
	if row.has("score"): _t(rail,str(row.score),20,MINT,strong)
	var title:=str(row.title)
	if row.kind=="event" and row.has("winner"): title+="   ·   Победитель — "+str(row.winner)
	var label:=_t(col,title,24,WHITE,strong,true)
	label.max_lines_visible=2
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	Kit.icon(line,"chev",0,0,24,MUTED).custom_minimum_size=Vector2(24,24)
	_action(outer,row)
	_line(parent)

func _layout_front(parent: Control, rows: Array[Dictionary]) -> void:
	var parts:=_pair_columns(parent,1.53,1.0,23)
	var left:=parts[0]
	var right:=parts[1]
	_hero(left,rows[0])
	var remaining:=rows.slice(1)
	var highlights:=_subset(remaining,["event"]).slice(0,3)
	if highlights.is_empty(): highlights=_subset(remaining,["score"]).slice(0,3)
	if not highlights.is_empty():
		var heading:=_h(18)
		left.add_child(heading)
		_t(heading,"Турниры" if highlights[0].kind=="event" else "Последние матчи",28,WHITE,strong)
		_empty_h(heading)
		heading.add_child(_pill("Все турниры  →",func():route.call("TOURNAMENTS",{}),false,true))
		var strip:BoxContainer=_h(19) if resize_bucket else _v(15)
		left.add_child(strip)
		for i in highlights.size(): _cover_card(strip,highlights[i],i)
	var stream:=_pane(right,SURFACE,BORDER,18)
	var feed:=_v(9)
	stream.add_child(feed)
	_section(feed,"Лента событий","",WHITE)
	for row in remaining: _feed_link(feed,row)
	if remaining.is_empty():
		_t(feed,"В выбранном срезе только одна новость.",20,MUTED,strong,true)

func _wire_row(parent: Control, row: Dictionary, first: bool) -> void:
	var outer:=_slot(parent,63)
	var panel:=_pane(outer,Color("#20364b") if first else Color("#131f31"),Color("#59748f") if first else BORDER,8,7)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cells:=_h(15)
	panel.add_child(cells)
	var ts:=_t(cells,str(row["time"]),19,QUIET,mono)
	ts.custom_minimum_size.x=86
	var topic_label:=_t(cells,_kind(row).to_upper(),17,_branch(row),strong)
	topic_label.custom_minimum_size.x=148
	var logos:=_logo_pair(cells,row,24)
	logos.custom_minimum_size.x=107
	_clip(_t(cells,str(row["title"]),22,WHITE,poster if first else strong))
	var score:=_t(cells,str(row.get("score","→")),22,MINT if row.has("score") else SKY,mono)
	score.custom_minimum_size.x=73
	score.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_action(outer,row)

func _layout_wire(parent: Control, rows: Array[Dictionary]) -> void:
	var parts:=_pair_columns(parent,2.52,1.0,25)
	var timeline:=parts[0]
	var context:=parts[1]
	var wire_head:=_h(14)
	timeline.add_child(wire_head)
	_t(wire_head,"НОВОСТНАЯ ЛЕНТА",28,SKY,poster)
	_empty_h(wire_head)
	_t(wire_head,"СНАЧАЛА НОВЫЕ",17,QUIET,mono)
	var current:=""
	var first:=true
	for row in rows:
		if row["day"]!=current:
			current=row["day"]
			var date_line:=_pane(timeline,Color("#1a293e"),Color("#3e5471"),10,7)
			var date_content:=_h(12)
			date_line.add_child(date_content)
			_t(date_content,str(data.day_label(current)),22,WHITE,poster)
			_empty_h(date_content)
			_t(date_content,_count_words(data.filtered(topic,current,query,team).size()),17,QUIET,mono)
			first=true
		_wire_row(timeline,row,first)
		first=false
	var side:=_pane(context,Color("#121f32"),BORDER,20)
	var inner:=_v(12)
	side.add_child(inner)
	_section(inner,"Срез сцены","За выбранные дни")
	for key in ["score","transfer","roster","event","friend","career","other"]:
		var n:=_subset(rows,[key]).size()
		if n==0: continue
		var l:=_h(10)
		inner.add_child(l)
		_t(l,str(D.KINDS[key]),22,Color(D.KIND_COLOR[key]),strong)
		_empty_h(l)
		_t(l,str(n),24,WHITE,mono)
		_line(inner)
	if topic==0:
		_body_mini(context,"Социальный журнал","Знакомства не засоряют основную ленту. Они доступны по отдельному фильтру.")
		context.add_child(_pill("Показать знакомства  →",_set_topic.bind(5)))

func _match_sheet(parent: Control, row: Dictionary, shorter: bool=false) -> void:
	var outer:=_slot(parent,155 if shorter else 187)
	var box:=_box_on(outer,Color("#162a42"),Color("#3a536f"),14)
	var bar:=_h(10)
	box.add_child(bar)
	_t(bar,str(row["competition"]),17,SKY,strong)
	_empty_h(bar)
	_t(bar,str(row["time"]),17,QUIET,mono)
	_score_identity(box,row,31,22)
	var mapline:=_t(box,"   ·   ".join(PackedStringArray(row.get("maps",[]))),17,MUTED,mono)
	mapline.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_action(outer,row)

func _market_row(parent: Control, row: Dictionary) -> void:
	var outer:=_slot(parent,133)
	var box:=_box_on(outer,Color("#163037"),Color("#365b65"),16)
	var top:=_h(9)
	box.add_child(top)
	_badge(top,_kind(row).to_upper(),_branch(row),15)
	_empty_h(top)
	_t(top,str(data.day_label(row["day"]))+" · "+str(row["time"]),17,QUIET,mono)
	var text:=_h(11)
	box.add_child(text)
	_logo_pair(text,row,28,row["kind"]=="transfer")
	_clip(_t(text,str(row["title"]),23,WHITE,poster))
	_clip(_t(box,str(row["subtitle"]),18,MUTED,strong))
	_action(outer,row)

func _only_social(parent: Control, rows: Array[Dictionary]) -> bool:
	if rows.is_empty() or _subset(rows,["friend"]).size()!=rows.size(): return false
	_section(parent,"Знакомства","Отдельный социальный журнал",SKY)
	for row in rows: _mini(parent,row,true,110)
	return true

func _layout_split(parent: Control, rows: Array[Dictionary]) -> void:
	if _only_social(parent,rows): return
	var columns:=_pair_columns(parent,1.0,1.0,23)
	var matches:=columns[0]
	var market:=columns[1]
	var results:=_subset(rows,["score"])
	var moves:=_subset(rows,["transfer","roster"])
	var extras:=_subset(rows,["event","friend","career","other"])
	_section(matches,"Матчи и результаты",str(results.size()),SKY)
	_section(market,"Трансферы и составы",str(moves.size()),MINT)
	if results.is_empty(): _body_mini(matches,"Серия не найдена","Выбранный срез не содержит игровых результатов.")
	if moves.is_empty(): _body_mini(market,"Без переходов","Здесь появятся сделки и изменения составов из того же среза.")
	for row in results: _match_sheet(matches,row)
	for row in moves: _market_row(market,row)
	if not extras.is_empty():
		_section(parent,"События вне двух потоков",str(extras.size()),ORANGE)
		var sides:=_pair_columns(parent,1.0,1.0,14)
		for i in range(extras.size()): _mini(sides[i%2],extras[i],true,104)

func _timeline_card(parent: Control, row: Dictionary, major: bool) -> void:
	var outer:=_slot(parent,257 if major else 126)
	var box:=_box_on(outer,Color("#222638") if major else Color("#192435"),Color("#846e57") if major else BORDER,16)
	var line:=_h(16)
	box.add_child(line)
	var text:=_v(8)
	text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(text)
	var top:=_h(13)
	text.add_child(top)
	_t(top,str(row["time"]),20,ORANGE,mono)
	_badge(top,_kind(row).to_upper(),_branch(row),15)
	if row.has("score"): _t(top,str(row["score"]),21,MINT,mono)
	_t(text,str(row["title"]),38 if major else 24,WHITE,editorial if major else strong,true)
	_clip(_t(text,str(row["subtitle"]),21 if major else 18,MUTED,regular))
	if major and not row["teams"].is_empty(): _logo_pair(text,row,38)
	if major and resize_bucket:
		var photo:=Control.new()
		photo.clip_contents=true
		photo.custom_minimum_size=Vector2(380,210)
		line.add_child(photo)
		Kit.backdrop(photo,Art.map_art(str(row.get("art","Mirage"))))
	_action(outer,row)

func _layout_timeline(parent: Control, rows: Array[Dictionary]) -> void:
	var title:=_h(18)
	parent.add_child(title)
	_t(title,"Хронология сцены",36,ORANGE,editorial)
	_empty_h(title)
	_t(title,"ВРЕМЯ В ИГРОВОМ МИРЕ",17,QUIET,mono)
	var day_sections: Dictionary={}
	for row in rows:
		if not day_sections.has(row["day"]): day_sections[row["day"]]=[]
		day_sections[row["day"]].append(row)
	for key in day_sections:
		var lane:=_h(18)
		parent.add_child(lane)
		var date:=_pane(lane,Color("#261f2b"),Color("#6f5444"),16)
		date.size_flags_horizontal=0
		date.custom_minimum_size.x=252 if resize_bucket else 178
		var side:=_v(4)
		date.add_child(side)
		_t(side,data.day_label(str(key)).get_slice(".",0),65,ORANGE,poster)
		_t(side,data.day_label(str(key)).substr(3),16,QUIET,mono)
		_t(side,_count_words(day_sections[key].size()),19,MUTED,strong,true)
		var sections:=_v(11)
		sections.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		lane.add_child(sections)
		for i in range(day_sections[key].size()):
			var r: Dictionary=day_sections[key][i]
			_timeline_card(sections,r,i==0)

func _ladder_stat(parent: Control, label: String, amount: int, color: Color) -> void:
	var panel:=_pane(parent,Color("#15233a"),Color("#455878"),11,8)
	var row:=_h(11)
	panel.add_child(row)
	_t(row,"%02d"%amount,24,color,mono)
	_clip(_t(row,label,18,MUTED,strong))

func _layout_board(parent: Control, rows: Array[Dictionary]) -> void:
	if _only_social(parent,rows): return
	var results:=_subset(rows,["score"])
	var events:=_subset(rows,["event"])
	var moves:=_subset(rows,["transfer","roster"])
	var digest:=_h(11)
	parent.add_child(digest)
	_ladder_stat(digest,"Матчи",results.size(),SKY)
	_ladder_stat(digest,"Турнирные новости",events.size(),Color("#cbbbf8"))
	_ladder_stat(digest,"Изменения составов",moves.size(),MINT)
	_section(parent,"Последние серии","Счёт и карты по каждой серии",SKY)
	if results.is_empty():
		_body_mini(parent,"В этом срезе нет серий","Сменить тему или очистить выбранные фильтры можно сверху.")
	else:
		var scoreboard:=GridContainer.new()
		scoreboard.columns=3 if resize_bucket else 1
		scoreboard.add_theme_constant_override("h_separation",15)
		scoreboard.add_theme_constant_override("v_separation",10)
		parent.add_child(scoreboard)
		for r in results: _match_sheet(scoreboard,r,true)
	var columns:=_pair_columns(parent,1.1,1.0,23)
	_section(columns[0],"Календарь сцены","Турниры",Color("#cfbeff"))
	_section(columns[1],"Клубные новости","Рынок",MINT)
	if events.is_empty(): _body_mini(columns[0],"Нет турнирных новостей")
	if moves.is_empty(): _body_mini(columns[1],"Нет изменений составов")
	for r in events: _mini(columns[0],r,true,105)
	for r in moves: _mini(columns[1],r,true,105)
	var other:=_subset(rows,["career","other"])
	if not other.is_empty():
		_section(parent,"Другие события")
		for r in other: _mini(parent,r,true,101)
	var friends:=_subset(rows,["friend"])
	if not friends.is_empty():
		_section(parent,"Знакомства","Социальный журнал")
		for r in friends: _mini(parent,r,true,101)

func _close_story() -> void:
	if not is_instance_valid(overlay): return
	remove_child(overlay)
	overlay.queue_free()
	overlay=null
	if is_instance_valid(restore_story_focus):
		_restore_focus.call_deferred(restore_story_focus)
	restore_story_focus=null

func _restore_focus(control:Control)->void:
	if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
		control.grab_focus()

func _select_team(label: String) -> void:
	page=0
	_close_story()
	search.set_block_signals(true)
	search.text=""
	search.set_block_signals(false)
	query=""
	day=""
	date_control.select(0)
	topic=0
	team=label
	_rebuild(true)

func _open_story(item: Dictionary) -> void:
	_close_story()
	last_visible=str(item["id"])
	restore_story_focus=cards.get(last_visible)
	overlay=ColorRect.new()
	overlay.name="StoryOverlay"
	overlay.color=Color(0.015,0.02,0.035,.83)
	overlay.z_index=20
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet:=_pane(center,Color("#142337"),Color("#5e7897"),28,16)
	sheet.custom_minimum_size.x=minf(size.x-140.0,1120.0)
	var stack:=_v(13)
	sheet.add_child(stack)
	var cap:=_h(15)
	stack.add_child(cap)
	_badge(cap,_kind(item).to_upper(),_branch(item),18)
	_t(cap,data.day_label(item["day"])+" · "+item["time"],19,QUIET,mono)
	_empty_h(cap)
	overlay_close=_pill("Закрыть  ×",_close_story)
	overlay_close.name="CloseStory"
	cap.add_child(overlay_close)
	overlay_title=_t(stack,str(item["title"]),43,WHITE,poster,true)
	_t(stack,str(item["subtitle"]),25,MUTED,strong,true)
	_line(stack)
	if item.has("score"):
		_score_identity(stack,item,44,26)
		var maps:=_t(stack,"   ·   ".join(PackedStringArray(item["maps"])),21,SKY,mono)
		maps.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_t(stack,str(item["body"]),23,WHITE,regular,true)
	if not item["teams"].is_empty():
		var links:=_h(9)
		stack.add_child(links)
		_t(links,"Больше о команде:",21,QUIET,strong)
		for n in item["teams"]:
			var b:=_pill(str(n),_select_team.bind(str(n)),false,true)
			links.add_child(b)
			league_links[n]=b
	if item.has("series_key"):
		var report:=_pill("Открыть отчёт серии",_open_series.bind(item),false,true)
		report.name="NewsOpenSeries"
		stack.add_child(report)
	elif item["kind"]=="event":
		stack.add_child(_pill("К турнирам",func(): route.call("TOURNAMENTS",{}),false,true))
	_t(stack,"Новость из текущей игровой карьеры",17,QUIET,mono)
	overlay_close.grab_focus.call_deferred()


func _open_series(item:Dictionary)->void:
	route.call("MEETING_SERIES",{"key":item.series_key,"focus":"Variant%d"%(mode+1)})
