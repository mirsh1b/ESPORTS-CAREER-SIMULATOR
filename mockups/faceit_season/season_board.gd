extends Control
## Reusable view: consumes ranked rows, never changes career or awards.
signal player_selected(id: String)
signal back_requested
const D = preload("res://scripts/faceit_season_design.gd")
const BG := D.BG
const SURFACE := D.PANEL
const EDGE := D.EDGE
const INK := D.INK
const MUTED := D.MUTED
const ORANGE := D.ORANGE
const GOLD := D.GOLD
const GREEN := D.GREEN
const RED := D.RED
const RAIL_AT := 1450.0
const CELL_GAP := 4
const HERO_HEIGHT := 94
const STAT_SIZE := 16
# One grid definition for the frozen heading and every page of rows, including
# the unranked "inspect" control. W/L still sorts by wins; losses use the picker.
const COLUMNS := [
	["rank", 56, "#", "Место в официальном рейтинге"],
	["name", 190, "Игрок", "Никнейм"],
	["role", 111, "Роль", "Игровая роль"],
	["level", 55, "LVL", "Уровень FACEIT"],
	["elo", 78, "ELO", "Рейтинг ELO"],
	["gap", 82, "До №1", "Отставание от лидера в ELO"],
	["gain", 79, "± ELO", "Прирост ELO"],
	["played", 65, "Матчи", "Матчи сезона"],
	["wins", 77, "W/L", "Количество побед; поражения в меню"],
	["winrate", 78, "WIN%", "Процент побед"],
	["adr", 68, "ADR", "Урон за раунд"],
	["avg_kills", 79, "AVG K", "Убийств за матч"],
	["kdr", 68, "KDR", "Убийства / смерти"],
	["inspect", 59, "Обзор", "Сравнение с твоими показателями"]]

var rows: Array = []
var season: Dictionary = {}
var page := 0
var per_page := 20
var body: VBoxContainer
var pager: HBoxContainer
var counter: Label
var title: Label
var search: LineEdit
var filtered: Array = []
var root: VBoxContainer
var detail: Label
var ready_layout := false
var rail_scroll: ScrollContainer
var table_scroll: ScrollContainer
var sort_key := "rank"
var descending := false
var sort_picker: OptionButton
var sort_direction: Button
const SORT_KEYS := ["rank","elo","gain","played","wins","winrate","adr","avg_kills","kdr","name","role","level","gap","losses"]
const SORT_NAMES := ["Место","ELO","Прирост ELO","Матчи","Победы","Процент побед","ADR","AVG KILLS","KDR","Игрок","Роль","Уровень","До лидера","Поражения"]
const TOP_LIMITS := [50,100,200]
var top_limit := 200
var limit_picker: OptionButton
var header_buttons: Dictionary = {}
var header_captions: Dictionary = {}
var header_hints: Dictionary = {}
var jump_button: Button
var rail_jump: Button
var search_hint: Label
var expand_search: Button
var reset_button: Button
var outside_count := 0
var inspector: VBoxContainer
var player_banner: Control
var body_numbers := D.figures(D.BODY)
var bold_numbers := D.figures(D.BOLD)
var page_density: Label
var selected_id := ""
var selected_row: Dictionary = {}
var narrow_inspect := false
var table_frame: Control
var close_inspector: Button
const COLUMN_FLEX := {"name":0.9,"role":1.0,"elo":0.9,"gap":0.9,"gain":0.8,"played":0.6,"wins":0.9,"winrate":0.7,"adr":0.7,"avg_kills":0.8,"kdr":0.7}

func skin(bg: Color, edge: Color = EDGE, radius: int = 8, pad: int = 10) -> StyleBoxFlat:
	return D.skin(bg, edge, radius, pad)

func vbox(parent: Control, gap: int = 8) -> VBoxContainer:
	return D.column(parent, gap)

func hbox(parent: Control, gap: int = 8) -> HBoxContainer:
	return D.row(parent, gap)

func txt(parent: Control, value: String, px: int = 15, color: Color = INK, width: int = 0, heavy: bool = false) -> Label:
	var label := D.text(parent, value, maxi(px, 12), color, heavy)
	label.custom_minimum_size.x = width
	return label

func flex(parent: Control) -> void:
	var c := Control.new()
	c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(c)

func btn(parent: Control, caption: String, action: Callable, active: bool = false, width: int = 0) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(width, 34)
	D.action(b, active, 5 if width > 0 else 10)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func weight_column(control: Control, key: String) -> void:
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL if COLUMN_FLEX.has(key) else Control.SIZE_FILL
	if COLUMN_FLEX.has(key): control.size_flags_stretch_ratio = float(COLUMN_FLEX[key])

func metric_text(p: Dictionary,key: String,format: String) -> String:
	if p.get(key)==null: return "—"
	var covered:=int(p.get("adr_sample",p.get("sample",0))) if key=="adr" else int(p.get("sample",0))
	return (format%float(p[key]))+("*" if covered<int(p.get("played",0)) else "")

func card(parent: Control, gap: int = 8, accent: Color = EDGE) -> VBoxContainer:
	var frame := PanelContainer.new()
	var s := skin(SURFACE,accent,7,13)
	s.content_margin_top=9
	s.content_margin_bottom=9
	frame.add_theme_stylebox_override("panel",s)
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	return vbox(frame,gap)
func medal(rank: int) -> Color:
	return GOLD if rank==1 else Color("#cadaee") if rank==2 else Color("#efa977") if rank==3 else MUTED
func level(elo: int) -> int:
	var bounds := [2150,2385,2620,2855,3000,3235,3470,3705,3940,4175]
	for i in range(bounds.size()):
		if elo<=bounds[i]: return i+10
	return 20
func badge(parent: Control, elo: int, extent: int = 22) -> void:
	var factory: Callable=season.get("badge_factory",Callable())
	if factory.is_valid():
		var image: Control=factory.call(elo)
		image.custom_minimum_size=Vector2(extent,extent)
		parent.add_child(image)
		return
	var n := level(elo)
	var col := GOLD if n==20 else Color("#58d4e4") if n>=18 else ORANGE
	var path := "res://assets/faceit/levels/%d.svg"%n
	if ResourceLoader.exists(path,"Texture2D"):
		var icon := TextureRect.new()
		icon.texture=load(path)
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(extent,extent)
		parent.add_child(icon)
		return
	var p := PanelContainer.new()
	p.custom_minimum_size=Vector2(extent,extent)
	p.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel",skin(BG,col,14,0))
	parent.add_child(p)
	var l := txt(p,str(n),14,col,0,true)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
# A single sort state drives both the header buttons and the compact selector.
func select_sort(key: String, toggle: bool = true) -> void:
	if not key in SORT_KEYS: return
	if sort_key==key and toggle:
		descending=not descending
	else:
		sort_key=key
		descending=not key in ["rank","name","role","gap"]
	sync_sort_controls()
	filter_rows()

func sync_sort_controls() -> void:
	sort_picker.select(SORT_KEYS.find(sort_key))
	sort_direction.text="↓" if descending else "↑"
	for key in header_buttons:
		var b: Button=header_buttons[key]
		var selected: bool=key==sort_key
		b.text=str(header_captions[key])+(" ↓" if descending else " ↑") if selected else str(header_captions[key])
		b.add_theme_color_override("font_color",ORANGE if selected else MUTED)
		b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		b.tooltip_text=str(header_hints[key])+" · нажми для сортировки"+(" · "+("по убыванию" if descending else "по возрастанию") if selected else "")

func sort_header(parent: Control, caption: String, key: String, width: int, hint: String, expand: bool = false) -> void:
	var b:=Button.new()
	b.set_meta(&"nr_exact_design",true)
	b.text=caption
	b.custom_minimum_size=Vector2(width,28)
	b.clip_text=true
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT if expand else HORIZONTAL_ALIGNMENT_CENTER
	weight_column(b,key)
	b.add_theme_font_size_override("font_size",14)
	b.add_theme_font_override("font",D.BOLD)
	b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover",skin(D.RAISED,EDGE,4,0))
	b.add_theme_stylebox_override("pressed",skin(Color("#35271f"),ORANGE,4,0))
	b.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,4,0))
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",ORANGE)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(func(): select_sort(key))
	parent.add_child(b)
	header_buttons[key]=b
	header_captions[key]=caption
	header_hints[key]=hint

func _num(n: int) -> String:
	var raw:=str(n)
	if n<1000: return raw
	var out:=""
	for i in range(raw.length()):
		if i>0 and (raw.length()-i)%3==0: out+=" "
		out+=raw.substr(i,1)
	return out

func _summary_part(parent: Control, width: float, caption: String, icon: String) -> HBoxContainer:
	var group := hbox(parent, 12)
	group.custom_minimum_size.x=width
	if parent.get_child_count()>1: D.rule(group,true)
	group.add_child(D.Mark.new(icon, MUTED))
	txt(group,caption,15,MUTED)
	return group

func summary(parent: Control) -> void:
	var strip := D.flow(D.frame(parent, SURFACE, 16, 7), 16)
	var picker := season.get("season_picker") as OptionButton
	var first := hbox(strip,0)
	first.size_flags_horizontal=Control.SIZE_FILL
	if picker != null:
		picker.custom_minimum_size=Vector2(224,34)
		picker.add_theme_font_size_override("font_size", 15)
		first.add_child(picker)
	else: txt(first,"Сезон %d"%int(season.get("number",1)),17,INK,0,true)
	var live := bool(season.get("live", true))
	var days := int(season.get("days_left", 0))
	var unit := "дней"
	if days%100 < 11 or days%100 > 14:
		if days%10 == 1: unit = "день"
		elif days%10 in [2,3,4]: unit = "дня"
	var clock := _summary_part(strip, 450, "До конца сезона" if live else "Статус сезона", "clock")
	clock.size_flags_stretch_ratio=1.6
	txt(clock,"%d %s"%[days,unit] if live else "Завершён",21,INK,0,true)
	var total := int(season.get("days_total", 0))
	if live and total > 0:
		var progress := ProgressBar.new()
		progress.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		progress.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		progress.show_percentage = false
		progress.max_value = total
		progress.value = clampi(total-days, 0, total)
		progress.custom_minimum_size.y=5
		progress.add_theme_stylebox_override("background", skin(EDGE, Color.TRANSPARENT, 2, 0))
		progress.add_theme_stylebox_override("fill", skin(ORANGE, Color.TRANSPARENT, 2, 0))
		progress.tooltip_text = "Прошло дней: %d из %d" % [int(progress.value), total]
		clock.add_child(progress)
		txt(clock,"%d / %d"%[int(progress.value),total],14,MUTED)
	var attendance := _summary_part(strip, 232, "Участников", "people")
	txt(attendance,_num(int(season.get("eligible", rows.size()))),21,INK,0,true)
	var gap := _summary_part(strip, 410, "Порог топ-20", "target")
	txt(gap,"%d ELO" % int(rows[19].elo) if rows.size() >= 20 else "—",21,INK,0,true)
	flex(gap)
	gap.add_child(D.Mark.new("cup", GOLD, 18))
	txt(gap,"Награды топ-20",14,GOLD,0,true)

# Pixel-aligned logical panel geometry; responsive wrapping is handled by HFlow.
func _place(parent: Control, child: Control, x: float, y: float, w: float, h: float, right: bool = false) -> void:
	if child.get_parent()==null: parent.add_child(child)
	if right:
		child.anchor_left=1.0
		child.anchor_right=1.0
		child.offset_left=-x-w
		child.offset_right=-x
		child.offset_top=y
		child.offset_bottom=y+h
	else:
		child.position=Vector2(x,y)
		child.size=Vector2(w,h)

func _hero_label(parent: Control, value: String, x: float, y: float, w: float, h: float, px: int, color: Color, heavy: bool=false, right: bool=false) -> Label:
	var l:=D.text(parent,value,px,color,heavy)
	l.clip_text=true
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.tooltip_text=value
	l.mouse_filter=Control.MOUSE_FILTER_PASS
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	_place(parent,l,x,y,w,h,right)
	return l

func _hero_photo(parent: Control, p: Dictionary, x: float, y: float, extent: float, right: bool = false) -> void:
	var factory:Callable=season.get("avatar_factory",Callable())
	if not factory.is_valid(): return
	var texture:Texture2D=factory.call(p)
	if texture==null: return
	var photo:=TextureRect.new()
	photo.texture=texture
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if extent >= 80:
		var fade := ShaderMaterial.new()
		fade.shader = preload("res://scripts/faceit_season/portrait.gdshader")
		photo.material = fade
	_place(parent,photo,x,y,extent,extent,right)

func _hero_card(parent: Control,p: Dictionary) -> void:
	var rank:=int(p.get("rank",0))
	var art := D.HeroArt.new(medal(rank), 114, 1.0 if rank==1 else 0.72)
	art.custom_minimum_size=Vector2(430,HERO_HEIGHT)
	art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(art)
	_place(art,D.Insignia.new(rank,medal(rank)),8,13,70,70)
	_hero_photo(art,p,74,0,HERO_HEIGHT)
	var name:=_hero_label(art,str(p.get("name","—")),176,7,140,38,26,INK,true)
	name.anchor_right=1.0
	name.offset_right=-124
	var role:=_hero_label(art,str(p.get("role","—")),177,43,132,19,13,medal(rank),true)
	role.anchor_right=1.0
	role.offset_right=-110
	var rating:=_hero_label(art,str(p.get("elo",0)),18,11,101,43,34,INK,true,true)
	rating.add_theme_font_override("font", D.DISPLAY)
	var gain:=int(p.get("gain",0))
	_hero_label(art,"%+d ELO"%gain,18,55,106,22,16,GREEN if gain>=0 else RED,true,true)
	var games:=int(p.get("wins",0))+int(p.get("losses",0))
	var win:="—" if games==0 else "%.1f%%%s побед"%[100.0*int(p.get("wins",0))/games,"*" if not bool(p.get("wl_full",false)) and int(p.get("sample",0))<int(p.get("played",0)) else ""]
	var record:=_hero_label(art,"%s  ·  %d матч."%[win,int(p.get("played",0))],177,65,210,20,14,Color("#bdc6d4"))
	record.anchor_right=1.0
	record.offset_right=-121
	var hit:=Button.new()
	hit.name="SeasonPodium_%d"%rank
	hit.tooltip_text="Сравнить: %s"%str(p.get("name","—"))
	hit.set_meta(&"nr_exact_design",true)
	hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	hit.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover",skin(Color(1,1,1,0.035),medal(rank),7,0))
	hit.add_theme_stylebox_override("pressed",skin(Color(1,1,1,0.07),medal(rank),7,0))
	hit.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,medal(rank),7,0))
	art.add_child(hit)
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.pressed.connect(func():select_preview(p))

func _personal_card(parent: Control) -> void:
	var p:Dictionary=season.get("personal",{})
	var art:=D.HeroArt.new(ORANGE, 16, 0.58)
	art.custom_minimum_size=Vector2(360,HERO_HEIGHT)
	art.size_flags_horizontal=Control.SIZE_FILL
	parent.add_child(art)
	_hero_label(art,"МОЯ ПОЗИЦИЯ",16,5,153,19,13,Color("#ffb187"),true)
	if p.is_empty():
		var reason:="Для участия нужно 10 матчей" if bool(season.get("live",true)) else "Нет позиции в этом сезоне"
		_hero_label(art,"Нет позиции",16,29,312,30,22,INK,true)
		_hero_label(art,reason,16,61,312,20,14,MUTED)
		return
	var rank:=int(p.get("rank",0))
	var elo:=int(p.get("elo",0))
	var gain:=int(p.get("gain",0))
	rail_jump=Button.new()
	rail_jump.name="SeasonPersonalJump"
	rail_jump.text="Показать меня →" if rank>0 and rank<=rows.size() else "ВНЕ ТОП-200"
	rail_jump.disabled=rank<1 or rank>rows.size()
	rail_jump.tooltip_text="Нет позиции в доступной части рейтинга" if rail_jump.disabled else "Перейти к своей строке в рейтинге"
	D.action(rail_jump)
	rail_jump.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	rail_jump.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
	rail_jump.add_theme_font_size_override("font_size",13)
	rail_jump.alignment=HORIZONTAL_ALIGNMENT_RIGHT
	rail_jump.add_theme_color_override("font_disabled_color",MUTED)
	rail_jump.pressed.connect(jump_to_me)
	_place(art,rail_jump,14,3,155,24,true)
	_hero_photo(art,p,17,26,30)
	var position_label:=_hero_label(art,"#%s"%rank if rank>0 else "—",55,24,85,32,23,INK,true)
	var nick_x := 65 + position_label.get_theme_font("font").get_string_size(position_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
	var nick:=_hero_label(art,str(p.get("name","—")),nick_x,29,85,24,15,INK,true)
	nick.anchor_right=1.0
	nick.offset_right=-117
	_hero_label(art,"%d ELO"%elo,16,26,102,29,20,INK,true,true)
	_hero_label(art,"%+d ELO"%gain,17,57,114,21,15,GREEN if gain>=0 else RED,true)
	if rows.size()>=20:
		var target:=int(rows[19].elo)
		var need:=maxi(0,target-elo)
		var chase:=_hero_label(art,"+%d до топ-20"%need if need>0 else "Порог топ-20 достигнут",16,57,204,21,15,Color("#ff934f"),true,true)
		chase.tooltip_text="При одинаковом ELO позиции могут различаться: сравниваются прирост и число матчей."
		var bar:=D.ChaseBar.new()
		bar.ratio=float(elo)/maxi(1,target)
		art.add_child(bar)
		bar.anchor_left=0
		bar.anchor_right=1
		bar.offset_left=17
		bar.offset_right=-17
		bar.offset_top=HERO_HEIGHT-16
		bar.offset_bottom=HERO_HEIGHT-3

func podium_strip(parent: Control) -> void:
	var hero:=D.flow(parent,12)
	# Official standings, independent from user sort/filter/pagination. Two–one–three.
	for i in [1,0,2]:
		if i<rows.size(): _hero_card(hero,rows[i])
	_personal_card(hero)

func select_preview(p: Dictionary) -> void:
	selected_row=p
	selected_id=str(p.get("id",""))
	update_inspector()
	if size.x<RAIL_AT:
		narrow_inspect=true
		adapt()
	else:
		render_page()

func _compare_value(parent: Control, value: String, tint: Color, width: int = 58, heavy: bool = false) -> void:
	var cell := txt(parent, value, 15, tint, width, heavy)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.tooltip_text = value
	cell.clip_text = true
	cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func comparison_line(parent: Control, p: Dictionary, own: Dictionary, key: String, caption: String, fmt: String) -> void:
	var group:=vbox(parent,3)
	var head:=hbox(group,5)
	txt(head,caption,15,MUTED,0,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var diff:="—"
	var tint:=MUTED
	if p.get(key)!=null and own.get(key)!=null:
		var d:=float(p[key])-float(own[key])
		diff=("%+.2f" if key=="kdr" else "%+.1f")%d
		if metric_text(p,key,fmt).ends_with("*") or metric_text(own,key,fmt).ends_with("*"): diff+="*"
		tint=GREEN if d>0.0 else RED if d<0.0 else MUTED
	_compare_value(head,diff,tint,75,true)
	var values:=hbox(group,8)
	txt(values,metric_text(p,key,fmt),22,INK,64,true)
	txt(values,"/ "+metric_text(own,key,fmt),15,MUTED,66)
	if p.get(key)!=null and own.get(key)!=null:
		var pair := vbox(values, 4)
		pair.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var highest := maxf(0.01,maxf(float(p[key]),float(own[key])))
		for entry in [p,own]:
			var track := ProgressBar.new()
			track.show_percentage=false
			track.max_value=highest
			track.step=0.0
			track.value=float(entry[key])
			track.custom_minimum_size.y=5
			track.add_theme_stylebox_override("background",skin(EDGE,Color.TRANSPARENT,2,0))
			var ink := Color("#c4d2e7") if pair.get_child_count()==0 else Color("#646f82")
			track.add_theme_stylebox_override("fill",skin(ink,Color.TRANSPARENT,2,0))
			track.tooltip_text="%s · %s"%[str(entry.get("name","—")),metric_text(entry,key,fmt)]
			pair.add_child(track)
	D.rule(group)

func update_inspector() -> void:
	if not is_instance_valid(inspector): return
	for child in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	for child in player_banner.get_children():
		player_banner.remove_child(child)
		child.queue_free()
	var p := selected_row
	player_banner.visible=not p.is_empty()
	if p.is_empty():
		txt(inspector, "Участников пока нет" if rows.is_empty() else "Выбери игрока в таблице", 16, MUTED)
		return
	var rank:=int(p.get("rank",0))
	var accent:=medal(rank) if rank<=3 else D.BLUE
	var head := D.HeroArt.new(accent, 78, 0.87, true)
	player_banner.add_child(head)
	head.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero_photo(head,p,0,0,146,true)
	_hero_label(head, "№ %d  /  СЕЗОН %d"%[rank, int(season.get("number",1))],18,15,173,21,14,accent,true)
	var name := _hero_label(head, str(p.get("name","—")), 17, 40, 180, 47, 32, INK, true)
	name.anchor_right=1.0
	name.offset_right=-133
	var factory:Callable=season.get("level_factory",Callable())
	var lvl:int=factory.call(int(p.elo)) if factory.is_valid() else level(int(p.elo))
	var identity:=HBoxContainer.new()
	identity.add_theme_constant_override("separation",6)
	_place(head, identity, 16, 94, 195, 32)
	badge(identity,int(p.elo),30)
	txt(identity, "LVL %d"%lvl, 15, INK, 0, true)
	txt(identity, " ·  "+str(p.get("role","—")).capitalize(), 15, MUTED)
	var elo_row:=hbox(inspector,5)
	txt(elo_row,str(p.get("elo",0)),33,INK,0,true).add_theme_font_override("font",D.DISPLAY)
	txt(elo_row,"ELO",13,MUTED,0,true)
	flex(elo_row)
	var gain:=int(p.get("gain",0))
	txt(elo_row,"%+d"%gain,22,GREEN if gain>=0 else RED,0,true)
	var outcomes:=int(p.get("wins",0))+int(p.get("losses",0))
	var wl_partial:=not bool(p.get("wl_full",false)) and int(p.get("sample",0))<int(p.get("played",0))
	if outcomes>0:
		var wins:=hbox(inspector,4)
		txt(wins,"%d побед"%int(p.get("wins",0)),15,GREEN,0,true)
		flex(wins)
		txt(wins,"%d поражений"%int(p.get("losses",0)),15,RED,0,true)
		var bar:=ProgressBar.new()
		bar.show_percentage=false
		bar.max_value=outcomes
		bar.value=int(p.get("wins",0))
		bar.custom_minimum_size.y=7
		bar.add_theme_stylebox_override("background",skin(RED,Color.TRANSPARENT,3,0))
		bar.add_theme_stylebox_override("fill",skin(GREEN,Color.TRANSPARENT,3,0))
		inspector.add_child(bar)
	var played:=hbox(inspector,4)
	txt(played,"%d матч."%int(p.get("played",0)),15,MUTED)
	flex(played)
	txt(played,"%.1f%% WIN%s"%[100.0*int(p.get("wins",0))/outcomes,"*" if wl_partial else ""] if outcomes>0 else "—",16,GREEN if outcomes>0 else MUTED,0,true)
	D.rule(inspector)
	var compare:=hbox(inspector,8)
	compare.add_child(D.Mark.new("chart", ORANGE, 17))
	var own:Dictionary=season.get("personal",{})
	var compare_title:=txt(compare,"Сравнение с "+str(own.get("name","тобой")),16,INK,0,true)
	compare_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	compare_title.clip_text=true
	compare_title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	compare_title.tooltip_text=compare_title.text
	compare_title.mouse_filter=Control.MOUSE_FILTER_PASS
	comparison_line(inspector,p,own,"adr","ADR","%.1f")
	comparison_line(inspector,p,own,"avg_kills","Сред. убийств","%.1f")
	comparison_line(inspector,p,own,"kdr","KDR","%.2f")
	txt(inspector,"Учтено матчей  ·  %d из %d"%[int(p.get("sample",0)),int(p.get("played",0))],14,MUTED)
	if own.is_empty(): txt(inspector,"Для сравнения нужна твоя статистика за сезон.",12,MUTED).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var profile_factory:Callable=season.get("profile_factory",Callable())
	if profile_factory.is_valid():
		var open_button:Button=profile_factory.call(p)
		D.action(open_button,true)
		open_button.add_theme_stylebox_override("normal",skin(ORANGE,Color.TRANSPARENT,6,12))
		open_button.add_theme_stylebox_override("hover",skin(Color("#ff905a"),Color.TRANSPARENT,6,12))
		for state in ["font_color","font_hover_color","font_focus_color"]:
			open_button.add_theme_color_override(state,BG)
		open_button.add_theme_font_size_override("font_size",16)
		open_button.name="SeasonOpenProfile"
		open_button.text="Открыть профиль  →"
		open_button.icon=null
		open_button.alignment=HORIZONTAL_ALIGNMENT_CENTER
		open_button.custom_minimum_size.y=40
		open_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		inspector.add_child(open_button)
	else:
		btn(inspector,"Открыть профиль  →",func():pass,true).disabled=true

func _rank(parent: Control, rank: int, width: int) -> void:
	var cell:=txt(parent, str(rank), 16 if rank<=3 else 15, medal(rank), width,rank<=3)
	cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if rank<=3:
		cell.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var backing:=skin(Color(medal(rank),0.14),Color.TRANSPARENT,5,0)
		backing.expand_margin_left=-12
		backing.expand_margin_right=-12
		backing.expand_margin_top=2
		backing.expand_margin_bottom=2
		cell.add_theme_stylebox_override("normal",backing)

func _row_style(selected: bool, own: bool, alternate: bool) -> StyleBoxFlat:
	var fill:=Color("#1c3043") if own else Color("#191d24") if alternate else SURFACE
	if selected: fill=Color("#36271f")
	var result:=D.skin(fill,Color.TRANSPARENT,4,6)
	if selected or own:
		result.border_width_left=3
		result.border_color=ORANGE if selected else D.BLUE
	return result

func _get_minimum_size() -> Vector2:
	# Wrapped summary/podium controls increase the vertical budget, never page width.
	return Vector2(0,root.get_combined_minimum_size().y) if is_instance_valid(root) else Vector2.ZERO

func configure(data: Array, context: Dictionary) -> void:
	set_meta(&"nr_exact_design",true)
	rows=data.slice(0,200)
	season=context
	var bg := ColorRect.new()
	bg.color=BG
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,0 if bool(season.get("embedded",false)) else 18)
	root=vbox(margin,9)
	root.minimum_size_changed.connect(update_minimum_size)
	if not bool(season.get("embedded",false)):
		var nav:=hbox(root,8)
		btn(nav,"‹ FACEIT",func(): back_requested.emit())
		txt(nav,"/  СЕЗОННЫЙ РЕЙТИНГ",12,MUTED,0,true)
		flex(nav)
		txt(nav,"КОНЦЕПТ / ДЕМО-ДАННЫЕ",11,MUTED,0,true)
		var heading:=hbox(root,10)
		var copy:=vbox(heading,1)
		txt(copy,"СЕЗОН %02d   ·   FACEIT"%int(season.get("number",1)),12,ORANGE,0,true)
		txt(copy,"Сезонный рейтинг",29,INK,0,true)
		txt(copy,"Минимум 10 матчей  ·  Награды за топ-20",12,MUTED)
	summary(root)
	podium_strip(root)
	var split := hbox(root, 12)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.custom_minimum_size.y=350
	var table := card(split, 5)
	table_frame = table.get_parent() as Control
	table_frame.size_flags_stretch_ratio = 4.0
	# Wrap whole control groups, not individual labels separated from their selectors.
	var tools := D.flow(table, 10)
	var lookup := hbox(tools, 8)
	lookup.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var search_box:=PanelContainer.new()
	search_box.custom_minimum_size=Vector2(316,39)
	search_box.add_theme_stylebox_override("panel",skin(Color("#131416"),EDGE,5,8))
	lookup.add_child(search_box)
	var search_line:=hbox(search_box,8)
	var glass:=TextureRect.new()
	glass.texture=preload("res://assets/faceit/ui/ladder_search.svg")
	glass.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	glass.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glass.custom_minimum_size=Vector2(19,19)
	glass.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	glass.mouse_filter=Control.MOUSE_FILTER_IGNORE
	search_line.add_child(glass)
	search = LineEdit.new()
	search.set_meta(&"nr_exact_design",true)
	search.name="SeasonSearch"
	search.placeholder_text = "Поиск по нику / месту"
	search.clear_button_enabled = true
	search.tooltip_text = "Например, #87 — точное место в рейтинге"
	search.custom_minimum_size = Vector2(260, 39)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.add_theme_font_override("font", D.BODY)
	search.add_theme_font_size_override("font_size", 15)
	search.add_theme_color_override("font_color", INK)
	search.add_theme_color_override("font_placeholder_color", MUTED)
	search.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	search.add_theme_stylebox_override("focus", skin(Color.TRANSPARENT, ORANGE, 5, 0))
	search.text = str(season.get("view_state", {}).get("query", ""))
	search.text_changed.connect(func(_value: String): filter_rows())
	search_line.add_child(search)
	jump_button = btn(lookup, "Моё место", func(): jump_to_me(),false,116)
	jump_button.name="SeasonJump"
	jump_button.custom_minimum_size.y=39
	jump_button.disabled = int(season.get("personal", {}).get("rank", 0)) < 1 or int(season.get("personal", {}).get("rank", 0)) > rows.size()
	jump_button.tooltip_text = "Нет позиции в доступной части рейтинга" if jump_button.disabled else "Перейти к своей строке в рейтинге"
	var sorting := hbox(tools, 6)
	sorting.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sort_picker = OptionButton.new()
	sort_picker.name="SeasonSort"
	sort_picker.custom_minimum_size = Vector2(126, 39)
	D.option(sort_picker)
	sort_picker.fit_to_longest_item=false
	for caption in SORT_NAMES: sort_picker.add_item(caption)
	var saved: Dictionary=season.get("view_state",{})
	top_limit=int(saved.get("top_limit",200))
	if not top_limit in TOP_LIMITS: top_limit=200
	sort_key=str(saved.get("sort","rank"))
	if not sort_key in SORT_KEYS: sort_key="rank"
	descending=bool(saved.get("descending",sort_key!="rank"))
	sort_picker.select(SORT_KEYS.find(sort_key))
	sorting.add_child(sort_picker)
	sort_direction=btn(sorting,"↓" if descending else "↑",func():
		select_sort(sort_key),false,38)
	sort_direction.custom_minimum_size.y=39
	sort_direction.tooltip_text="Изменить направление сортировки"
	sort_picker.item_selected.connect(func(index: int): select_sort(SORT_KEYS[index],false))
	var limits := hbox(tools, 6)
	limits.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	limit_picker=OptionButton.new()
	limit_picker.name="SeasonLimit"
	limit_picker.custom_minimum_size=Vector2(115,39)
	D.option(limit_picker)
	for limit in TOP_LIMITS: limit_picker.add_item("Топ-%d"%limit,limit)
	limit_picker.select(TOP_LIMITS.find(top_limit))
	limit_picker.tooltip_text="Ограничить рейтинг первыми местами по ELO, затем сортировать выбранных игроков"
	limit_picker.item_selected.connect(func(index: int):
		top_limit=TOP_LIMITS[index]
		filter_rows())
	limits.add_child(limit_picker)
	reset_button=btn(limits,"Сбросить",func(): reset_filters())
	reset_button.name="SeasonReset"
	reset_button.custom_minimum_size.y=39
	reset_button.tooltip_text="Очистить поиск, вернуть сортировку по месту и топ-200"
	title=txt(tools,"",14,MUTED,0,true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var search_status:=hbox(table,6)
	search_hint=txt(search_status,"",12,MUTED)
	search_hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search_hint.clip_text=true
	expand_search=btn(search_status,"Искать в топ-200",func():
		top_limit=200
		limit_picker.select(TOP_LIMITS.find(top_limit))
		filter_rows())
	expand_search.custom_minimum_size.y=28
	expand_search.visible=false
	search_status.visible=false
	var status_text:=str(season.get("status","Статистика за доступные матчи сезона · * неполные данные"))
	# Header and body share the same horizontal scroller and reserved scrollbar
	# gutter. Only the body scrolls vertically, including when a page is short.
	var sheet := ScrollContainer.new()
	sheet.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.add_child(sheet)
	var grid := vbox(sheet, 2)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var headings := ScrollContainer.new()
	headings.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	headings.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	headings.custom_minimum_size.y = 31
	grid.add_child(headings)
	var header_panel := PanelContainer.new()
	header_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_panel.add_theme_stylebox_override("panel", D.skin(D.RAISED, Color.TRANSPARENT, 4, 6, 2))
	headings.add_child(header_panel)
	var header := hbox(header_panel, CELL_GAP)
	for column in COLUMNS:
		var key := str(column[0])
		var width := int(column[1])
		if key == "inspect":
			txt(header, str(column[2]), 14, MUTED, width, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			sort_header(header, str(column[2]), key, width, str(column[3]), key in ["name","role"])
	sync_sort_controls()
	table_scroll = ScrollContainer.new()
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	table_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_child(table_scroll)
	body = vbox(table_scroll, 1)
	var footer := D.flow(table, 6)
	counter = txt(footer, "", 14, MUTED)
	counter.custom_minimum_size.x=200
	counter.tooltip_text=status_text
	flex(footer)
	pager = hbox(footer, 4)
	pager.size_flags_horizontal = Control.SIZE_SHRINK_END
	flex(footer)
	page_density=txt(footer,"",14,MUTED)
	page_density.tooltip_text=status_text
	rail_scroll = ScrollContainer.new()
	rail_scroll.custom_minimum_size.x=360
	rail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(rail_scroll)
	var rail := vbox(rail_scroll,10)
	close_inspector=btn(rail,"‹ К таблице",func():
		narrow_inspect=false
		adapt())
	close_inspector.visible=false
	var focus_card := vbox(D.frame(rail,SURFACE,0,0),0)
	player_banner = Control.new()
	player_banner.custom_minimum_size.y=146
	focus_card.add_child(player_banner)
	var content := MarginContainer.new()
	for side in ["left","right","bottom"]:
		content.add_theme_constant_override("margin_"+side,16)
	content.add_theme_constant_override("margin_top",6)
	focus_card.add_child(content)
	inspector=vbox(content,8)
	if not rows.is_empty():
		selected_row=rows[0]
		var previous_id:=str(saved.get("selected_id",""))
		for entry in rows:
			if str(entry.id)==previous_id:
				selected_row=entry
				break
		selected_id=str(selected_row.id)
	update_inspector()
	var conditions:=card(rail,14)
	(conditions.get_parent() as Control).custom_minimum_size.y=147
	var rules := hbox(conditions, 9)
	rules.add_child(D.Mark.new("cup", GOLD, 19))
	txt(rules,"Условия сезона",17,INK,0,true)
	for fact in [["Матчи для участия","10+"],["Награды","Топ-20"],["Порог топ-20","%d ELO"%int(rows[19].elo) if rows.size()>=20 else "—"]]:
		var line:=hbox(conditions,8)
		txt(line,str(fact[0]),15,MUTED)
		flex(line)
		txt(line,str(fact[1]),15,GOLD if fact[0]!="Матчи для участия" else INK,0,true)
	if status_text.contains("Старый архив") or status_text.contains("не полностью"):
		var coverage:=txt(rail,status_text,12,MUTED)
		coverage.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	player_selected.connect(func(id: String):
		for entry in rows:
			if str(entry.id)==id:
				select_preview(entry)
				break)
	ready_layout=true
	per_page=10
	if get_viewport_rect().size.y>=1000: per_page=20
	page=floori(float(maxi(0,int(saved.get("offset",0))))/per_page)
	resized.connect(adapt)
	adapt()
func adapt() -> void:
	if not ready_layout: return
	var wide:=size.x>=RAIL_AT
	if wide: narrow_inspect=false
	rail_scroll.visible=wide or narrow_inspect
	table_frame.visible=wide or not narrow_inspect
	rail_scroll.size_flags_horizontal=Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
	close_inspector.visible=not wide and narrow_inspect
	var next := 20 if (get_viewport_rect().size.y if bool(season.get("embedded",false)) else size.y)>=1000.0 else 10
	var first := page*per_page
	per_page=next
	page=floori(float(first)/per_page)
	filter_rows(false)
func sort_value(p: Dictionary) -> Variant:
	if sort_key=="name": return str(p.get("name","")).to_lower()
	if sort_key=="role": return str(p.get("role","—")) if str(p.get("role","—"))!="—" else null
	if sort_key=="gap": return int(rows[0].elo)-int(p.elo) if not rows.is_empty() else null
	if sort_key=="level":
		var factory: Callable=season.get("level_factory",Callable())
		return factory.call(int(p.elo)) if factory.is_valid() else level(int(p.elo))
	if sort_key=="winrate":
		if not p.has("wins") or not p.has("losses"): return null
		var games:=int(p["wins"])+int(p["losses"])
		return float(p["wins"])/games if games>0 else null
	return p.get(sort_key)
func filter_rows(reset: bool = true) -> void:
	if reset:
		page=0
		table_scroll.scroll_vertical=0
	var q := search.text.strip_edges().to_lower()
	var scope:=rows.slice(0,top_limit)
	filtered=scope.filter(func(p): return matches_query(p,q))
	outside_count=0
	if not q.is_empty() and top_limit<rows.size():
		for p in rows.slice(top_limit):
			if matches_query(p,q): outside_count+=1
	expand_search.visible=outside_count>0
	search_hint.text="Ещё %d за пределами топ-%d"%[outside_count,top_limit] if outside_count>0 else ""
	(search_hint.get_parent() as Control).visible=outside_count>0
	reset_button.disabled=q.is_empty() and top_limit==200 and sort_key=="rank" and not descending
	filtered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var av: Variant=sort_value(a)
		var bv: Variant=sort_value(b)
		if av==null: return bv==null and int(a.rank)<int(b.rank)
		if bv==null: return true
		if av==bv: return int(a.rank)<int(b.rank)
		if av is String and bv is String:
			var cmp: int=av.naturalnocasecmp_to(bv)
			if cmp==0: return int(a.rank)<int(b.rank)
			return cmp>0 if descending else cmp<0
		return av>bv if descending else av<bv)
	render_page()
func matches_query(p: Dictionary,q: String) -> bool:
	if q.is_empty(): return true
	if q.begins_with("#"):
		var number:=q.trim_prefix("#").strip_edges()
		return number.is_valid_int() and int(number)==int(p.rank)
	return str(p.name).to_lower().contains(q) or (q.is_valid_int() and int(q)==int(p.rank))

func reset_filters() -> void:
	search.text=""
	top_limit=200
	limit_picker.select(TOP_LIMITS.find(top_limit))
	sort_key="rank"
	descending=false
	sync_sort_controls()
	filter_rows()

func jump_to_me() -> void:
	if narrow_inspect:
		narrow_inspect=false
		adapt()
	var own_rank:=int(season.get("personal",{}).get("rank",0))
	if own_rank<1 or own_rank>rows.size(): return
	# Expand only when necessary so a top-50 filter cannot hide the player's jump.
	if own_rank>top_limit:
		for limit in TOP_LIMITS:
			if own_rank<=limit:
				top_limit=limit
				break
		limit_picker.select(TOP_LIMITS.find(top_limit))
	search.text=""
	sort_key="rank"
	descending=false
	sync_sort_controls()
	filter_rows()
	for i in range(filtered.size()):
		if bool(filtered[i].get("active",filtered[i].get("own",false))):
			page=floori(float(i)/per_page)
			render_page()
			return
func set_page(n: int) -> void:
	page=n
	table_scroll.scroll_vertical=0
	render_page()
func render_page() -> void:
	for node in body.get_children(): body.remove_child(node); node.queue_free()
	for node in pager.get_children(): pager.remove_child(node); node.queue_free()
	var pages := maxi(1,ceili(float(filtered.size())/per_page))
	page=clampi(page,0,pages-1)
	var first := page*per_page
	var last := mini(first+per_page,filtered.size())
	var save_view: Callable=season.get("save_view",Callable())
	if save_view.is_valid(): save_view.call({"offset":first,"query":search.text,"sort":sort_key,"descending":descending,"top_limit":top_limit,"selected_id":selected_id})
	title.text="%d–%d из %d"%[first+1 if last>0 else 0,last,filtered.size()]
	counter.text="Страница %d из %d"%[page+1,pages]
	page_density.text="%d игроков / страница"%per_page
	for i in range(first,last):
		var p: Dictionary=filtered[i]
		var frame := PanelContainer.new()
		var own := bool(p.get("active",p.get("own",false)))
		var rank := int(p.rank)
		var selected := str(p.id) == selected_id
		var row_style := _row_style(selected, own, i%2 == 0)
		frame.add_theme_stylebox_override("panel",row_style)
		var base_color := row_style.bg_color
		frame.mouse_entered.connect(func(): row_style.bg_color=base_color.lightened(0.055))
		frame.mouse_exited.connect(func(): row_style.bg_color=base_color)
		frame.name="SeasonRank_%d"%rank
		frame.custom_minimum_size.y = 30
		body.add_child(frame)
		var r := hbox(frame, CELL_GAP)
		_rank(r, rank, int(COLUMNS[0][1]))
		var factory: Callable=season.get("profile_factory",Callable())
		var name: Button
		if factory.is_valid():
			name=factory.call(p)
		else:
			name=Button.new()
			name.text=str(p.name)
			var avatar_factory: Callable=season.get("avatar_factory",Callable())
			if avatar_factory.is_valid():
				name.icon=avatar_factory.call(p)
				name.expand_icon=true
				name.add_theme_constant_override("icon_max_width",26)
			name.pressed.connect(func(): player_selected.emit(str(p.id)))
		if own: name.text+=" · ВЫ"
		name.alignment=HORIZONTAL_ALIGNMENT_LEFT
		name.clip_text=true
		name.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		name.set_meta(&"nr_exact_design",true)
		name.custom_minimum_size.y=30
		name.add_theme_constant_override("icon_max_width",24)
		name.add_theme_constant_override("h_separation",9)
		name.add_theme_color_override("icon_disabled_color",Color.WHITE)
		name.add_theme_font_size_override("font_size",17)
		name.add_theme_font_override("font",D.BOLD)
		name.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		name.add_theme_stylebox_override("hover",skin(D.RAISED,ORANGE.darkened(0.35),4,0))
		name.add_theme_stylebox_override("pressed",skin(Color("#38271f"),ORANGE,4,0))
		name.add_theme_stylebox_override("focus",skin(Color.TRANSPARENT,ORANGE,4,0))
		name.add_theme_color_override("font_color",D.BLUE if own else INK)
		r.add_child(name)
		var role := str(p.get("role","—"))
		var role_cell := hbox(r,7)
		if role!="—":
			role_cell.add_child(D.Mark.new(role,p.get("role_color",MUTED),17))
		var role_label := txt(role_cell,role.capitalize(),15,Color("#bcc3ce"))
		role_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		role_label.clip_text=true
		role_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		role_label.tooltip_text=role_label.text
		role_label.mouse_filter=Control.MOUSE_FILTER_PASS
		var rank_box := hbox(r,0)
		rank_box.size_flags_horizontal=Control.SIZE_FILL
		rank_box.alignment=BoxContainer.ALIGNMENT_CENTER
		badge(rank_box,int(p.elo),25)
		txt(r,str(p.elo),17,INK,0,true)
		var delta := int(rows[0].elo)-int(p.elo) if not rows.is_empty() else 0
		var gap := "Лидер" if rank == 1 else "0" if delta == 0 else "−%d" % delta
		txt(r, gap, 15, GOLD if rank == 1 else MUTED)
		txt(r,"%+d"%int(p.gain),STAT_SIZE,GREEN if int(p.gain)>=0 else RED,0,true)
		txt(r,str(p.played),STAT_SIZE,INK)
		var sample:=int(p.get("sample",0))
		var partial:=sample<int(p.played)
		var suffix: String="*" if partial else ""
		var wl_suffix: String="" if bool(p.get("wl_full",false)) else suffix
		var adr_suffix: String="*" if int(p.get("adr_sample",sample))<int(p.played) else ""
		var wl:=txt(r,"%d/%d%s"%[int(p.get("wins",0)),int(p.get("losses",0)),wl_suffix] if p.has("wins") else "—",STAT_SIZE,INK)
		var total_wl:=int(p.get("wins",0))+int(p.get("losses",0))
		var win_percent:=txt(r,"%.1f%%%s"%[100.0*int(p.get("wins",0))/total_wl,wl_suffix] if total_wl>0 else "—",STAT_SIZE,GREEN if total_wl>0 and int(p.get("wins",0))*2>=total_wl else RED if total_wl>0 else MUTED,0,true)
		var adr:=txt(r,"%.1f%s"%[float(p["adr"]),adr_suffix] if p.get("adr")!=null else "—",STAT_SIZE,INK)
		var avg:=txt(r,"%.1f%s"%[float(p["avg_kills"]),suffix] if p.get("avg_kills")!=null else "—",STAT_SIZE,INK)
		var kd:=txt(r,"%.2f%s"%[float(p["kdr"]),suffix] if p.get("kdr")!=null else "—",STAT_SIZE,INK)
		var outcomes:=int(p.get("wins",0))+int(p.get("losses",0))
		var wl_note: String=" · %.1f%% побед"%(100.0*int(p.get("wins",0))/outcomes) if outcomes>0 else ""
		wl.tooltip_text="Победы / поражения. Доступно: %d / %d матчей."%[int(p.played) if bool(p.get("wl_full",false)) else sample,int(p.played)]+wl_note
		if outcomes>0:
			wl.add_theme_color_override("font_color",INK)
		adr.tooltip_text="Средний урон за раунд. Матчей с уроном: %d / %d."%[int(p.get("adr_sample",sample)),int(p.played)]
		avg.tooltip_text="Убийств за матч. Доступно: %d / %d."%[sample,int(p.played)]
		kd.tooltip_text="Убийства / смерти. Доступно: %d / %d."%[sample,int(p.played)]
		var inspect_button:=btn(r,"›",func(): select_preview(p),false,48)
		inspect_button.name="SeasonInspect_%d"%rank
		inspect_button.custom_minimum_size.y=22
		inspect_button.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		inspect_button.add_theme_color_override("font_color",ORANGE if selected else MUTED)
		inspect_button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		inspect_button.add_theme_font_size_override("font_size", 21)
		inspect_button.tooltip_text="Сравнить статистику игрока со своей"
		win_percent.tooltip_text=wl.tooltip_text
		for column in range(r.get_child_count()):
			var cell:=r.get_child(column) as Control
			var key := str(COLUMNS[column][0])
			cell.custom_minimum_size.x = float(COLUMNS[column][1])
			weight_column(cell,key)
			if cell is Label:
				cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
				cell.add_theme_font_override("font",bold_numbers if cell.get_theme_font("font")==D.BOLD else body_numbers)
				cell.clip_text=true
				cell.mouse_filter=Control.MOUSE_FILTER_PASS
				if cell.tooltip_text.is_empty(): cell.tooltip_text=cell.text
				if sort_key==key and key in ["adr","avg_kills","kdr","played","gap"]:
					cell.add_theme_color_override("font_color",Color("#ffd1b9"))
	if filtered.is_empty():
		var no_entries := rows.is_empty()
		var no_season := "Пока нет участников" if bool(season.get("live", true)) else "В архиве нет строк рейтинга"
		var no_match := "Нет совпадений в выбранном топе" if outside_count > 0 else "По запросу ничего не найдено"
		var empty := vbox(body, 3)
		var heading := txt(empty, no_season if no_entries else no_match, 18, INK, 0, true)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		heading.custom_minimum_size.y = 56
		var hint := "Попробуй другой ник или точное место, например #87." if outside_count == 0 else "Расширь поиск до топ-200."
		if no_entries:
			hint = "Для участия нужно сыграть 10 матчей сезона." if bool(season.get("live", true)) else "Выбери другой сезон."
		txt(empty, hint, 14, MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var prev:=btn(pager,"‹",func(): set_page(page-1),false,30)
	prev.custom_minimum_size.y=29
	prev.disabled=page==0
	var previous_visible:=-1
	for n in range(pages):
		if pages>10 and n!=0 and n!=pages-1 and absi(n-page)>2: continue
		if previous_visible>=0 and n>previous_visible+1: txt(pager,"…",14,MUTED)
		btn(pager,str(n+1),func(): set_page(n),n==page,30).custom_minimum_size.y=29
		previous_visible=n
	var next:=btn(pager,"›",func(): set_page(page+1),false,30)
	next.custom_minimum_size.y=29
	next.disabled=page==pages-1
