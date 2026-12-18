extends Control
## Career overview. It emits route ids only; the parent owns navigation.
## No world logic, no loading or saving, no simulation, no polling here.
signal route_requested(id: String)
const K = preload("res://scripts/career_home_kit.gd")
const Art = preload("res://scripts/browser_site_art.gd")
const Arena = preload("res://scripts/career_home_arena.gd")
const Ornament = preload("res://scripts/career_home_ornament.gd")
const PRIMARY := [
	["messages", "LINK", "Социальная сеть", "Профиль и общение"],
	["faceit", "FACEIT", "Матчмейкинг", "Матчи 5×5 и рейтинг"],
	["scene", "HLTV", "Про-сцена", "Команды и турниры"],
	["aim", "AIM HUB", "Дуэли", "Дуэли и кубки"],
	["cybershoke", "CYBERSHOKE", "Тренировки", "Серверы и аналитика"]
]
const SECONDARY := [
	["mail","ПОЧТА","Письма и уведомления"],
	["cs-updates","CS 2","Обновления игры"],
	["skins","SKIN MARKET","Скины и инвентарь"],
	["darknet","AnyELO","Аккаунты и буст"],
	["twitch","Twitch","Стриминг · Скоро"]
]
const VITALS := [
	["energy", "Энергия", Color("#a5e282")],
	["form", "Форма", Color("#75b5ff")],
	["fatigue", "Усталость", Color("#ff9661")]
]
var letter_id := 0
var _hero: Panel
var _sky: Control
var _artwork: SubViewport
var _painting: TextureRect
var _day: Label
var _heading: Label
var _detail: Label
var _calendar: Button
var _letter: Button
var _condition: Panel
var _condition_title: Label
var _condition_rule: Panel
var _vital := {}
var _sections: Array = []
var _cards := {}
var _rank: TextureRect
var _actions: Array[Button] = []
var _last := {}
var _busy := false

func _init() -> void:
	name = "BrowserStartPage"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hero()
	_build_condition()
	_section("Площадки")
	for item in PRIMARY: _build_card(item,true)
	_section("Сервисы")
	for item in SECONDARY: _build_card(item,false)
	resized.connect(_layout)
	_layout()

func _activation(b: Button, id: String) -> void:
	b.pressed.connect(func(): route_requested.emit(id))
	_actions.append(b)

func _cta(parent: Node, title: String, id: String, glyph: String, primary: bool) -> Button:
	var bg := K.ORANGE if primary else Color("#253244")
	var fg := K.BG if primary else K.INK
	var b := K.button(parent,title,bg,bg,bg if primary else K.MUTED,10,true)
	b.name = "StartCalendar" if id == "calendar" else "StartOpenLetter"
	var mark := K.texture(b,K.icon(glyph,fg))
	var caption := K.label(b,title,21,fg,true)
	var arrow := K.texture(b,K.icon("arrow",fg))
	b.resized.connect(func():
		var w := b.size.x
		var h := b.size.y
		var small := w < 250
		mark.visible = not small
		arrow.visible = not small
		K.place(mark,21,(h-25)/2,25,25)
		K.place(arrow,w-45,(h-23)/2,23,23)
		K.place(caption,10 if small else 52,0,w-20 if small else w-104,h)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		K.fit(caption,caption.size.x,21,13)
	)
	_activation(b,id)
	return b

func _build_hero() -> void:
	_hero = K.panel(self, Color("#161e2a"), K.CLEAR,18)
	_hero.name = "StartPageHero"
	# One rounded mask for all artwork. The buttons sit above the drawing.
	_hero.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	# The vector stadium is static but the renderer otherwise submits all
	# its primitives every frame. Bake only that opaque layer at the actual
	# display density. Text, controls, focus and time stay on the live canvas.
	_artwork = SubViewport.new()
	_artwork.disable_3d = true
	_artwork.gui_disable_input = true
	_artwork.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_hero.add_child(_artwork)
	_sky = Arena.new()
	_artwork.add_child(_sky)
	_painting = K.texture(_hero,_artwork.get_texture())
	_painting.stretch_mode = TextureRect.STRETCH_SCALE
	_painting.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_day = K.label(_hero,"",19,Color("#ffaa73"),true)
	_heading = K.label(_hero,"",56,K.INK,true)
	_detail = K.label(_hero,"",25,Color("#c1ccdc"))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.max_lines_visible = 2
	_letter = _cta(_hero,"Открыть письмо","letter","letter",true)
	_calendar = _cta(_hero,"Открыть календарь","calendar","calendar",true)
	_letter.visible = false

func _build_condition() -> void:
	_condition = K.panel(self,K.PANEL,K.EDGE,18)
	_condition.name = "StartCondition"
	_condition_title = K.label(_condition,"Состояние игрока",30,K.INK,true)
	_condition_rule = K.panel(_condition,K.EDGE,K.CLEAR,0)
	for v in VITALS:
		var color: Color = v[2]
		var track := Ornament.new("bar",color)
		_condition.add_child(track)
		_vital[v[0]] = {
			"mark": K.texture(_condition,K.icon(v[0],color)),
			"caption": K.label(_condition,v[1],22,K.INK),
			"value": K.label(_condition,"—",25,color,true,HORIZONTAL_ALIGNMENT_RIGHT),
			"bar": track
		}

func _section(caption: String) -> void:
	var title := K.label(self,caption,33,K.INK,true)
	var rule := K.panel(self,K.EDGE,K.CLEAR,0)
	_sections.append([title,rule])

func _build_card(item: Array, large: bool) -> void:
	var id: String = item[0]
	var locked := id == "twitch"
	var accent := Art.accent(id)
	var caption: String = item[2]
	var bg := K.PANEL if large else Color("#151d28")
	var b := K.button(self,item[1]+" · "+caption,bg,K.EDGE,accent,15)
	b.name = "StartSite_"+id
	b.custom_minimum_size = Vector2(180,180 if large else 96)
	if locked:
		b.name = "StartMediaTwitch"
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW
	else:
		_activation(b,id)
	var f := {"button":b,"fallback":caption}
	if large:
		var art := Ornament.new(id,accent)
		b.add_child(art)
		f.art = art
		art.modulate.a = 0.75
		f.value = K.label(b,"",34,K.INK,true)
		if id == "faceit": f.delta = K.label(b,"",20,Color("#a5e282"),true)
		f.description = K.label(b,"",20,K.MUTED)
		f.fallback = item[3]
		if id == "faceit":
			_rank = K.texture(b,null)
			_rank.name = "StartFaceitLevel"
	if id == "mail":
		f.badge = K.panel(b,Art.surface_color(id),accent.darkened(0.45),7)
		f.unread = K.label(f.badge,"",16,Art.secondary(id),true,HORIZONTAL_ALIGNMENT_CENTER)
		f.unread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.mark = K.texture(b,Art.icon(id,64))
	f.mark.name = "TextureRect"
	f.title = K.label(b,item[1],24,K.INK if not locked else K.MUTED,true)
	f.subtitle = K.label(b,caption,19,K.MUTED)
	f.arrow = K.texture(b,K.icon("lock" if locked else "open",K.FAINT))
	if locked:
		f.arrow.name = "TwitchLocked"
		f.mark.modulate = Color(1,1,1,0.64)
	_cards[id] = f

# Called with the exact dictionary supplied by StartPageSummary.snapshot().
# Suppress unchanged refreshes to preserve the cursor, keyboard focus and layout.
func present(data: Dictionary, level_art: Texture2D = null, busy: bool = false) -> void:
	if busy != _busy:
		_busy = busy
		for b in _actions:
			b.disabled = busy
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW if busy else Control.CURSOR_POINTING_HAND
	if _last == data and _rank.texture == level_art: return
	_last = data.duplicate(true)
	_day.text = str(data.get("day",""))
	_heading.text = str(data.get("heading",""))
	_detail.text = str(data.get("detail",""))
	letter_id = int(data.get("letter",0))
	_letter.visible = letter_id > 0
	_letter.set_meta("letter",letter_id)
	_calendar.modulate = Color("#d0d6df") if letter_id>0 else Color.WHITE
	_calendar.tooltip_text = ("Открыть календарь") + "\n" + _detail.text
	var metrics: Dictionary = data.get("metrics",{})
	var tiles: Dictionary = data.get("tiles",{})
	for v in VITALS:
		var f: Dictionary = _vital[v[0]]
		var value := str(data.get(v[0],"—"))
		f.value.text = value
		var num := value.trim_suffix("%")
		f.bar.visible = num.is_valid_float()
		f.bar.set_percentage(num.to_float() if num.is_valid_float() else -1.0)
	for item in PRIMARY:
		var id: String = item[0]
		var f: Dictionary = _cards[id]
		var pair: Array = metrics.get(id,[])
		f.value.text = str(pair[0]) if pair.size()>0 else "—"
		f.description.text = str(pair[1]) if pair.size()>1 else str(tiles.get(id,f.fallback))
		f.button.tooltip_text = item[1] + " · " + f.value.text + "\n" + f.description.text
		f.button.accessibility_name = f.button.tooltip_text
		if id == "faceit":
			var parts: PackedStringArray = f.description.text.rsplit(": ",true,1)
			f.delta.text = ""
			if parts.size()==2 and parts[1].is_valid_int():
				f.description.text = parts[0]
				f.delta.text = parts[1]
				f.delta.add_theme_color_override("font_color",Color("#a5e282") if parts[1].to_int()>0 else Color("#ff9661") if parts[1].to_int()<0 else K.MUTED)
	for item in SECONDARY:
		var id: String = item[0]
		var f: Dictionary = _cards[id]
		f.subtitle.text = str(tiles.get(id,f.fallback))
		f.button.tooltip_text = item[1] + "\n" + f.subtitle.text
		f.button.accessibility_name = f.button.tooltip_text
		if id == "mail":
			var count: String = f.subtitle.text.get_slice(" · ",1)
			f.badge.visible = count.is_valid_int() and count.to_int()>0
			if f.badge.visible:
				f.unread.text = count if count.length()<4 else "999+"
				f.subtitle.text = "Почта и связь"
	_rank.texture = level_art
	_rank.visible = int(data.get("elo",-1)) >= 0 and level_art != null
	_layout()

func _ready() -> void:
	# The logical layout can stay fixed when the window changes resolution.
	get_viewport().size_changed.connect(_rasterize_arena)
	_rasterize_arena()

func _rasterize_arena() -> void:
	if not is_inside_tree() or _sky.size.x < 5 or _sky.size.y < 5: return
	var transform_px := get_viewport().get_final_transform() * _hero.get_global_transform_with_canvas()
	var density := transform_px.get_scale().abs()
	if density.x <= 0 or density.y <= 0: return
	# Keep the original subpixel phase. The rounded parent mask clips the
	# fractional border; a texture texel corresponds to one display pixel.
	var phase := transform_px.origin - transform_px.origin.floor()
	var extent := Vector2i((phase + _sky.size*density).ceil())
	var canvas := Transform2D(0.0,density,0.0,phase)
	if _artwork.size == extent and _artwork.canvas_transform == canvas: return
	_artwork.size = extent
	_artwork.canvas_transform = canvas
	_painting.position = -phase/density
	_painting.size = Vector2(extent)/density
	_artwork.render_target_update_mode = SubViewport.UPDATE_ONCE

func _position_hero(w: float, h: float) -> void:
	K.place(_sky,0,0,w,h)
	_rasterize_arena()
	var pad := clampf(w*0.04,18,53)
	var wide := w > 970
	var content_width := minf(w-pad*2, maxf(640,w*0.60))
	K.place(_day,pad,h*0.113,content_width,30)
	K.fit(_day,content_width,19,14)
	K.place(_heading,pad,h*0.218,content_width,76)
	K.fit(_heading,content_width,58 if wide else 46,24)
	K.place(_detail,pad,h*0.425,content_width,72)
	_detail.add_theme_font_size_override("font_size",25 if w > 840 else 21)
	var action_width := minf(w-pad*2,328)
	var y := h-107
	if letter_id > 0:
		action_width = minf(action_width,(w-pad*2-12)/2.0)
		K.place(_letter,pad,y,action_width,62)
		K.place(_calendar,pad+action_width+12,y,action_width,62)
	else:
		K.place(_calendar,pad,y,action_width,62)

func _position_condition(w: float, h: float) -> void:
	var pad := clampf(w*0.063,18,38)
	K.place(_condition_title,pad,22,w-pad*2,50)
	K.fit(_condition_title,w-pad*2,30,22)
	K.place(_condition_rule,pad,87,w-pad*2,1)
	var step := (h-106)/3.0
	for i in range(VITALS.size()):
		var f: Dictionary = _vital[VITALS[i][0]]
		var y := 100.0+step*i
		K.place(f.mark,pad,y+8,26,26)
		K.place(f.caption,pad+38,y,w-pad*2-115,42)
		K.fit(f.caption,f.caption.size.x,22,15)
		K.place(f.value,w-pad-86,y,86,42)
		K.place(f.bar,pad,y+step*0.58,w-pad*2,9)

func _position_section(index: int, x: float, y: float, width: float, height: float) -> void:
	var title: Label = _sections[index][0]
	var extent := K.BOLD.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,33).x
	var offset := (height-48.0)/2.0 + 5.0
	K.place(title,x,y+offset,extent+6,48)
	K.place(_sections[index][1],x+extent+29,y+offset+26,width-extent-29,1)

func _position_card(id: String, w: float, h: float, large: bool) -> void:
	var f: Dictionary = _cards[id]
	var edge := clampf(w*0.075,17,29)
	var glyph := 62 if large else 51
	var top := 30.0 if large else (h-glyph)/2.0
	var text_x := edge+glyph+16
	var text_w := w-text_x-47
	K.place(f.mark,edge,top,glyph,glyph)
	K.place(f.title,text_x,top-3,text_w,34)
	K.fit(f.title,text_w,26 if large else 22,16)
	K.place(f.arrow,w-44,26 if large else top+2,22,22)
	if large:
		K.place(f.art,1,1,w-2,h-2)
		K.place(f.subtitle,text_x,top+32,w-text_x-10,27)
		K.fit(f.subtitle,w-text_x-10,19,15)
		var offset := 52 if id == "faceit" and _rank.visible else 0
		if id == "faceit": K.place(_rank,edge-2,h-108,45,45)
		K.place(f.value,edge+offset,h-111,w-edge*2-offset,50)
		K.fit(f.value,w-edge*2-offset,36,21)
		K.place(f.description,edge,h-58,w-edge*2,31)
		K.fit(f.description,w-edge*2,20,16)
		if id == "faceit":
			var x := edge + K.FONT.get_string_size(f.description.text,HORIZONTAL_ALIGNMENT_LEFT,-1,f.description.get_theme_font_size("font_size")).x+9
			K.place(f.delta,x,h-58,w-x-edge,31)
	else:
		K.place(f.subtitle,text_x,top+29,w-text_x-12,32)
		K.fit(f.subtitle,w-text_x-12,18,13)
		if id == "mail":
			var x := text_x + K.BOLD.get_string_size(f.title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,f.title.get_theme_font_size("font_size")).x+10
			var bw := 28 if f.unread.text.length()<2 else (39 if f.unread.text.length()<3 else 61)
			K.place(f.badge,x,top+1,bw,26)

static func spec_for_width(available: float) -> Dictionary:
	var margin := clampf(available*0.024,14,54)
	var gap := 20.0 if available > 1650 else 16.0
	var width := available-2*margin
	var columns := 5 if width >= 1710 else (3 if width >= 1030 else (2 if width >= 665 else 1))
	return {"margin":margin,"gap":gap,"width":width,"primary":columns,"secondary":columns,"split":width>=1180,"density":1.0}

func _layout() -> void:
	if size.x < 100: return
	var spec := spec_for_width(size.x)
	var margin: float = spec.margin
	var gap: float = spec.gap
	var width: float = spec.width
	var columns: int = spec.primary
	var split: bool = spec.split
	var extra := clampf(size.y-996,0,140)
	var y := 28.0+extra*0.06
	var hero_h := 358.0+extra*0.22
	var status_w := clampf(width*0.303,420,770) if split else width
	var hero_w := width-status_w-gap if split else width
	K.place(_hero,margin,y,hero_w,hero_h)
	_position_hero(hero_w,hero_h)
	if not split: y += hero_h+gap
	K.place(_condition,margin+hero_w+gap if split else margin,y,status_w,hero_h)
	_position_condition(status_w,hero_h)
	y += hero_h
	for section_index in range(2):
		var main := section_index == 0
		var heading_h := 90.0+extra*0.085
		_position_section(section_index,margin,y,width,heading_h)
		y += heading_h
		var card_h := (256.0+extra*0.22) if main else (133.0+extra*0.105)
		var specs := PRIMARY if main else SECONDARY
		var index := 0
		while index < specs.size():
			var n := mini(columns,specs.size()-index)
			var card_w := (width-gap*(n-1))/n
			for c in range(n):
				var id: String = specs[index][0]
				K.place(_cards[id].button,margin+c*(card_w+gap),y,card_w,card_h)
				_position_card(id,card_w,card_h,main)
				index += 1
			y += card_h
			if index < specs.size(): y += gap
	custom_minimum_size.y = ceilf(y+28)
