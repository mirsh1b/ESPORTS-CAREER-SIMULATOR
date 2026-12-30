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
	["scrims","ПРАКИ","Командные матчи"],
	["my-career","МОЯ КАРЬЕРА","Навыки, FACEIT и HLTV"],
	["mail","ПОЧТА","Письма и уведомления"],
	["achievements","ГРАНИ","Достижения и медали"],
	["cs-updates","CS 2","Обновления игры"],
	["skins","SKIN MARKET","Скины и инвентарь"],
	["darknet","AnyELO","Аккаунты и буст"],
	["twitch","Twitch","Стриминг · Скоро"]
]
const SHOPPING := [
	["case-rush","CASE RUSH","Кейсы и награды","res://assets/cases/case_art.webp"],
	["housing","Переезд и покупка квартир","Выбор жилья и условия аренды","res://assets/housing/middle.webp"],
	["pc-store","PC Store","Комплектующие и периферия","res://assets/pc_store/rig-3.webp"],
	["delivery","Доставка еды","Рестораны и магазины","res://assets/delivery/burger.webp"]
]
const VITALS := [
	["energy", "Энергия", K.ACCENT],
	["form", "Форма", K.BLUE],
	["fatigue", "Усталость", K.WARM]
]
var letter_id := 0
var _hero: Panel
var _sky: Control
var _artwork: SubViewport
var _painting: TextureRect
var _day_mark: TextureRect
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
var _awaiting_size := false
var first_paint_pending := false

func _init(staged: bool=false, arena_owner: Node=null) -> void:
	name = "BrowserStartPage"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hero(arena_owner)
	if not staged: build_sections()

func build_sections(startup: SceneTree=null) -> void:
	if startup!=null: await startup.process_frame
	_build_condition()
	var started:=Time.get_ticks_usec()
	for group in [["Площадки",PRIMARY,true],["Сервисы",SECONDARY,false],["Покупки",SHOPPING,false]]:
		_section(group[0])
		for item in group[1]:
			if startup!=null and Time.get_ticks_usec()-started>=4000:
				await startup.process_frame
				started=Time.get_ticks_usec()
			_build_card(item,group[2])
	_cards.scrims.button.visible=false
	if startup!=null and not is_visible_in_tree():
		# A hidden career receives several provisional widths when first
		# shown. Let the scroll container settle before rasterizing the arena.
		_awaiting_size=true
		first_paint_pending=true
		# Keep the viewport, fonts and card artwork out of the shell's first
		# draw. These children have explicit geometry, independent of visibility.
		_hero.hide()
		_condition.hide()
		for id in _cards:
			# The scrims button's visibility is part of the layout spec.
			if id!="scrims": _cards[id].button.hide()
		visibility_changed.connect(_queue_initial_layout,CONNECT_ONE_SHOT)
	elif _sky.get_child_count()==0:
		for part in Arena.Layer.values(): _add_arena_layer(part)
	resized.connect(_layout)
	_layout()

func _activation(b: Button, id: String) -> void:
	b.pressed.connect(func(): route_requested.emit(id))
	_actions.append(b)

func _cta(parent: Node, title: String, id: String, glyph: String) -> Button:
	var fg := K.BG
	var b := K.button(parent,title,K.ACCENT,K.ACCENT,K.ACCENT,8,true)
	b.name = "StartCalendar" if id == "calendar" else "StartOpenLetter"
	var mark := K.texture(b,K.icon(glyph,Color.WHITE))
	mark.self_modulate = fg
	var caption := K.label(b,title,21,fg,true)
	var arrow := K.texture(b,K.icon("arrow",Color.WHITE))
	arrow.self_modulate = fg
	b.resized.connect(func():
		var w := b.size.x
		var h := b.size.y
		var small := w < 317
		mark.visible = not small
		arrow.visible = not small
		K.place(mark,21,(h-25)/2,25,25)
		K.place(arrow,w-45,(h-23)/2,23,23)
		K.place(caption,10 if small else 52,0,w-20 if small else w-104,h)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		K.fit(caption,caption.size.x,21,13)
	)
	# A live offer takes precedence, while the calendar remains accessible.
	if id == "calendar":
		_letter.visibility_changed.connect(func():
			var secondary := _letter.visible
			var fill := K.RAISED if secondary else K.ACCENT
			var ink := K.INK if secondary else K.BG
			b.add_theme_stylebox_override("normal",K.skin(fill,K.EDGE if secondary else fill,8))
			b.add_theme_stylebox_override("hover",K.skin(fill.lightened(0.13),K.ACCENT,8))
			b.add_theme_stylebox_override("pressed",K.skin(fill.darkened(0.12),K.ACCENT,8))
			b.add_theme_stylebox_override("disabled",K.skin(fill.darkened(0.06),K.EDGE,8))
			caption.add_theme_color_override("font_color",ink)
			mark.self_modulate = ink
			arrow.self_modulate = ink
		)
	_activation(b,id)
	return b

func _build_hero(arena_owner: Node) -> void:
	_hero = K.panel(self,Arena.BASE,K.EDGE,13)
	_hero.name = "StartPageHero"
	# One rounded mask for all artwork. The buttons sit above the drawing.
	_hero.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	# The vector stadium is static but the renderer otherwise submits all
	# its primitives every frame. Bake only that opaque layer at the actual
	# display density. Text, controls, focus and time stay on the live canvas.
	# A return from a site often has precisely the same pixel geometry.
	# The career owns one dormant viewport, including its recorded layers.
	# Standalone views (e.g. previews) retain their own viewport as before.
	if arena_owner==null: arena_owner=_hero
	_artwork=arena_owner.get_node_or_null("OverviewArena") as SubViewport
	if _artwork==null:
		_artwork = SubViewport.new()
		_artwork.name = "OverviewArena"
		_artwork.disable_3d = true
		_artwork.gui_disable_input = true
		_artwork.render_target_update_mode = SubViewport.UPDATE_DISABLED
		arena_owner.add_child(_artwork,false,Node.INTERNAL_MODE_BACK)
		_sky = Control.new()
		_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sky.clip_contents = true
		_artwork.add_child(_sky)
	else:
		_sky = _artwork.get_child(0) as Control
	_painting = K.texture(_hero,_artwork.get_texture())
	_painting.stretch_mode = TextureRect.STRETCH_SCALE
	_painting.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_day_mark = K.texture(_hero,K.icon("slashes",K.ACCENT))
	_day = K.label(_hero,"",20,K.ACCENT,true)
	# Start at the maximum fitted size so a provisional minimum height
	# does not push the heading down during the first layout.
	_heading = K.label(_hero,"",46,K.INK,true)
	_detail = K.label(_hero,"",25,Color("#ccdbf1"))
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.max_lines_visible = 2
	_letter = _cta(_hero,"Открыть письмо","letter","letter")
	_calendar = _cta(_hero,"Открыть календарь","calendar","calendar")
	_letter.visible = false

func _build_condition() -> void:
	_condition = K.panel(self,K.PANEL,K.EDGE,13)
	_condition.name = "StartCondition"
	_condition_title = K.label(_condition,"Состояние игрока",30,K.INK,true)
	_condition_rule = K.panel(_condition,K.EDGE,K.CLEAR,0)
	for v in VITALS:
		var color: Color = v[2]
		var track := Ornament.new("gauge",color)
		_condition.add_child(track)
		_vital[v[0]] = {
			"mark": K.texture(_condition,K.icon(v[0],color)),
			"caption": K.label(_condition,v[1],21,K.INK,true,HORIZONTAL_ALIGNMENT_CENTER),
			"value": K.label(_condition,"—",33,color,true,HORIZONTAL_ALIGNMENT_CENTER),
			"bar": track
		}

func _section(caption: String) -> void:
	var title := K.label(self,caption,30,K.INK,true)
	var rule := K.panel(self,K.EDGE,K.CLEAR,0)
	_sections.append([title,rule,K.texture(self,K.icon("slashes",K.ACCENT))])

func _build_card(item: Array, large: bool) -> void:
	var id: String = item[0]
	var locked := id == "twitch"
	var accent := Art.accent(id)
	var caption: String = item[2]
	var bg := K.PANEL if large else Color("#101928")
	var shop := item in SHOPPING
	if shop: bg = bg.lerp(accent,0.06)
	var b := K.button(self,item[1]+" · "+caption,bg,K.EDGE,accent,11)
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
	if shop:
		var photo := K.texture(b,load(item[3]) if ResourceLoader.exists(item[3]) else null)
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var fade := GradientTexture1D.new()
		fade.gradient = Gradient.new()
		fade.gradient.offsets = PackedFloat32Array([0.0,0.4,0.72,1.0])
		fade.gradient.colors = PackedColorArray([bg,Color(bg,0.24),Color(bg,0.12),bg])
		var veil := K.texture(photo,fade)
		veil.stretch_mode = TextureRect.STRETCH_SCALE
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		f.photo = photo
	if large:
		var art := Ornament.new(id,accent)
		b.add_child(art)
		f.art = art
		art.modulate.a = 0.88
		f.value = K.label(b,"",34,K.INK,true)
		if id == "faceit": f.delta = K.label(b,"",20,K.ACCENT,true)
		f.description = K.label(b,"",20,K.MUTED)
		f.fallback = item[3]
		if id == "faceit":
			_rank = K.texture(b,null)
			_rank.name = "StartFaceitLevel"
	if id == "mail":
		f.badge = K.panel(b,Art.surface_color(id),accent.darkened(0.45),7)
		f.unread = K.label(f.badge,"",19,Art.secondary(id),true,HORIZONTAL_ALIGNMENT_CENTER)
		f.unread.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if id == "achievements":
		f.count = K.label(b,"",19,accent,true,HORIZONTAL_ALIGNMENT_CENTER)
		f.count.name = "GraniCount"
		var progress := ProgressBar.new()
		progress.name = "GraniProgress"
		progress.show_percentage = false
		progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress.add_theme_stylebox_override("background",K.skin(Color("#383451"),K.CLEAR,3))
		progress.add_theme_stylebox_override("fill",K.skin(accent,K.CLEAR,3))
		b.add_child(progress)
		f.progress = progress
	f.mark = K.texture(b,Art.icon(id,64))
	f.mark.name = "TextureRect"
	f.title = K.label(b,item[1],24,K.INK if not locked else K.MUTED,true)
	f.subtitle = K.label(b,caption,19,K.MUTED)
	f.arrow = K.texture(b,K.icon("lock" if locked else "open",K.FAINT if locked else accent))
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
			b.modulate = Color(1,1,1,0.64 if busy else 1.0)
			b.tooltip_text = "Сначала заверши текущую активность." if busy else b.accessibility_name
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW if busy else Control.CURSOR_POINTING_HAND
	if _last == data and _rank.texture == level_art: return
	_last = data.duplicate(true)
	_day.text = str(data.get("day",""))
	_heading.text = str(data.get("heading",""))
	_detail.text = str(data.get("detail",""))
	letter_id = int(data.get("letter",0))
	_letter.visible = letter_id > 0
	_letter.set_meta("letter",letter_id)
	_calendar.accessibility_name = "Открыть календарь\n" + _detail.text
	if not busy: _calendar.tooltip_text = _calendar.accessibility_name
	var metrics: Dictionary = data.get("metrics",{})
	var tiles: Dictionary = data.get("tiles",{})
	for v in VITALS:
		var f: Dictionary = _vital[v[0]]
		var value := str(data.get(v[0],"—"))
		f.value.text = value
		var num := value.trim_suffix("%")
		f.bar.set_percentage(num.to_float() if num.is_valid_float() else -1.0)
	for item in PRIMARY:
		var id: String = item[0]
		var f: Dictionary = _cards[id]
		var pair: Array = metrics.get(id,[])
		f.value.text = str(pair[0]) if pair.size()>0 else "—"
		f.description.text = str(pair[1]) if pair.size()>1 else str(tiles.get(id,f.fallback))
		f.button.accessibility_name = item[1] + " · " + f.value.text + "\n" + f.description.text
		if not busy: f.button.tooltip_text = f.button.accessibility_name
		if id == "faceit":
			var parts: PackedStringArray = f.description.text.rsplit(": ",true,1)
			f.delta.text = ""
			if parts.size()==2 and parts[1].is_valid_int():
				f.description.text = parts[0]
				f.delta.text = parts[1]
				f.delta.add_theme_color_override("font_color",K.ACCENT if parts[1].to_int()>0 else K.WARM if parts[1].to_int()<0 else K.MUTED)
	_cards.scrims.button.visible=tiles.has("scrims")
	for item in SECONDARY + SHOPPING:
		var id: String = item[0]
		var f: Dictionary = _cards[id]
		f.subtitle.text = str(tiles.get(id,f.fallback))
		f.button.accessibility_name = item[1] + "\n" + f.subtitle.text
		if id == "achievements":
			var pair: Array = metrics.get(id,[0,0])
			f.count.text = "%d / %d" % pair
			f.progress.max_value = pair[1]
			f.progress.value = pair[0]
			f.button.accessibility_name += "\nОткрыто %d из %d" % pair
		if not busy or id=="twitch": f.button.tooltip_text = f.button.accessibility_name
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
	if not is_inside_tree() or _hero.size.x < 5 or _hero.size.y < 5: return
	# Sidebar and scrollbar layout can give the same hero several provisional
	# sizes in one frame. Display the previous texture until they settle.
	if not first_paint_pending and _sky.size.x>0:
		_painting.position=Vector2.ZERO
		_painting.size=_hero.size
		if not get_tree().process_frame.is_connected(_commit_arena_size):
			get_tree().process_frame.connect(_commit_arena_size,CONNECT_ONE_SHOT)
		return
	_commit_arena_size()

func _commit_arena_size() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	var transform_px := get_viewport().get_final_transform() * _hero.get_global_transform_with_canvas()
	var density := transform_px.get_scale().abs()
	if density.x <= 0 or density.y <= 0: return
	# Keep the original subpixel phase. The rounded parent mask clips the
	# fractional border; a texture texel corresponds to one display pixel.
	var phase := transform_px.origin - transform_px.origin.floor()
	var extent := Vector2i((phase + _hero.size*density).ceil())
	var canvas := Transform2D(0.0,density,0.0,phase)
	_painting.position = -phase/density
	_painting.size = Vector2(extent)/density
	if _artwork.size == extent and _artwork.canvas_transform == canvas and _sky.size==_hero.size: return
	_sky.size = _hero.size
	_artwork.size = extent
	_artwork.canvas_transform = canvas
	if not first_paint_pending or _sky.get_child_count()==Arena.Layer.size():
		_artwork.render_target_update_mode = SubViewport.UPDATE_ONCE

func _position_hero(w: float, h: float) -> void:
	_rasterize_arena()
	var pad := clampf(w*0.04,18,53)
	var wide := w > 970
	var content_width := minf(w-pad*2,maxf(560,w*0.54))
	var pad_y := roundf(h*0.075)
	K.place(_day_mark,pad,pad_y+2,23,23)
	K.place(_day,pad+34,pad_y,content_width-34,27)
	K.fit(_day,content_width-34,18,16)
	K.place(_heading,pad,pad_y+28,content_width,58)
	K.fit(_heading,content_width,46 if wide else 39,18)
	var action_width := minf(w-pad*2,328)
	var y := h-pad_y-54
	K.place(_detail,pad,pad_y+87,content_width,y-pad_y-95)
	_detail.add_theme_font_size_override("font_size",22 if wide else 20)
	if letter_id > 0:
		action_width = minf(action_width,(w-pad*2-12)/2.0)
		K.place(_letter,pad,y,action_width,54)
		K.place(_calendar,pad+action_width+12,y,action_width,54)
	else:
		K.place(_calendar,pad,y,action_width,54)

func _position_condition(w: float, h: float) -> void:
	var pad := clampf(w*0.053,16,34)
	K.place(_condition_title,pad,9,w-pad*2,39)
	K.fit(_condition_title,w-pad*2,25,19)
	K.place(_condition_rule,pad,56,w-pad*2,1)
	var step := (w-2*pad)/VITALS.size()
	var diameter := minf(h-116,step*0.88)
	var center_y := (h+20.0)/2.0
	for i in range(VITALS.size()):
		var f: Dictionary = _vital[VITALS[i][0]]
		var center_x := pad+step*(i+0.5)
		var glyph := clampf(diameter*0.18,17,30)
		K.place(f.bar,center_x-diameter/2,center_y-diameter/2,diameter,diameter)
		K.place(f.mark,center_x-glyph/2,center_y+diameter*0.31,glyph,glyph)
		var value_width := diameter*0.78
		K.place(f.value,center_x-value_width/2,center_y-25,value_width,48)
		K.fit(f.value,value_width,mini(39,roundi(diameter*0.26)),14)
		K.place(f.caption,center_x-step/2,center_y+diameter/2+1,step,32)
		K.fit(f.caption,step,20,14)

func _position_section(index: int, x: float, y: float, width: float, height: float) -> void:
	var title: Label = _sections[index][0]
	var extent := K.BOLD.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
	var center_y := y+height*0.53
	K.place(_sections[index][2],x,center_y-13,27,27)
	K.place(title,x+40,center_y-24,extent+6,48)
	K.place(_sections[index][1],x+extent+66,center_y,width-extent-66,1)

func _position_card(id: String, w: float, h: float, large: bool) -> void:
	var f: Dictionary = _cards[id]
	var edge := clampf(w*0.075,17,29)
	if f.has("photo"):
		_position_shop(f,w,h,edge)
		return
	var glyph := 62 if large else 52
	var top := 27.0 if large else (h-glyph)/2.0
	if id == "achievements": top -= 10
	var text_x := edge+glyph+16
	var text_w := w-text_x-47
	K.place(f.mark,edge,top,glyph,glyph)
	K.place(f.title,text_x,top-3,text_w,34)
	K.fit(f.title,text_w,26 if large else 22,16)
	K.place(f.arrow,w-43,27 if large else top+2,22,22)
	if large:
		K.place(f.art,1,1,w-2,h-2)
		K.place(f.subtitle,text_x,top+32,w-text_x-10,27)
		K.fit(f.subtitle,w-text_x-10,19,15)
		var offset := 52 if id == "faceit" and _rank.visible else 0
		if id == "faceit": K.place(_rank,edge-2,h-108,45,45)
		K.place(f.value,edge+offset,h-111,w-edge*2-offset,50)
		K.fit(f.value,w-edge*2-offset,38,19)
		K.place(f.description,edge,h-58,w-edge*2,31)
		K.fit(f.description,w-edge*2,20,16)
		if id == "faceit":
			var x := edge + K.FONT.get_string_size(f.description.text,HORIZONTAL_ALIGNMENT_LEFT,-1,f.description.get_theme_font_size("font_size")).x+9
			K.place(f.delta,x,h-58,w-x-edge,31)
	else:
		K.place(f.subtitle,text_x,top+29,w-text_x-12,32)
		K.fit(f.subtitle,w-text_x-12,19,15)
		if id == "achievements":
			var compact := text_w < 158
			f.subtitle.visible = not compact
			var x := text_x if compact else text_x+K.BOLD.get_string_size(f.title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+13
			var cw := minf(80,w-x-(12 if compact else 47))
			K.place(f.count,x,top+29 if compact else top-3,cw,34)
			K.fit(f.count,cw,19,15)
			K.place(f.progress,edge,h-22,w-2*edge,6)
		if id == "mail":
			var bw := 28 if f.unread.text.length()<2 else (39 if f.unread.text.length()<3 else 61)
			if f.badge.visible: K.fit(f.title,text_w-bw-10,22,15)
			var x := text_x + K.BOLD.get_string_size(f.title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,f.title.get_theme_font_size("font_size")).x+10
			K.place(f.badge,x,top+1,bw,26)

func _position_shop(f: Dictionary, w: float, h: float, edge: float) -> void:
	var glyph := 58 if w>=500 else 44
	var text_x := edge+glyph+16
	var photo_w := clampf(w-345 if w>=440 else 0,0,minf(w*0.34,h*2.7))
	f.photo.visible = photo_w>=95 and f.photo.texture!=null
	if f.photo.visible: K.place(f.photo,w-photo_w-5,4,photo_w,h-8)
	var text_w: float = w-text_x-(photo_w+6 if f.photo.visible else 52)
	var mid := h/2.0
	K.place(f.mark,edge,mid-glyph/2.0,glyph,glyph)
	K.place(f.title,text_x,mid-33,text_w,36)
	K.fit(f.title,text_w,25,15)
	K.place(f.subtitle,text_x,mid+3,text_w,30)
	K.fit(f.subtitle,text_w,19,14)
	K.place(f.arrow,w-44,mid-12,24,24)

static func spec_for_width(available: float) -> Dictionary:
	var margin := clampf(available*0.024,14,54)
	var gap := 20.0 if available > 1650 else 16.0
	var width := available-2*margin
	var columns := 5 if width >= 1710 else (3 if width >= 1030 else (2 if width >= 665 else 1))
	return {"margin":margin,"gap":gap,"width":width,"primary":columns,"secondary":columns,"split":width>=1180,"density":1.0}

func _add_arena_layer(part: Arena.Layer) -> void:
	var layer:=Arena.new(part)
	_sky.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _queue_initial_layout() -> void:
	if not is_inside_tree(): return
	var tree:=get_tree()
	await tree.process_frame
	_awaiting_size=false
	_layout()
	# Resizing a SubViewport invalidates its canvas commands. Record each
	# layer only after layout, then submit the complete picture once.
	await tree.process_frame
	_add_arena_layer(Arena.Layer.LIGHTS)
	_hero.show()
	await tree.process_frame
	_add_arena_layer(Arena.Layer.STAGE)
	_condition.show()
	await tree.process_frame
	_add_arena_layer(Arena.Layer.CROWD)
	await tree.process_frame
	_artwork.render_target_update_mode = SubViewport.UPDATE_ONCE
	for group in [PRIMARY,SECONDARY,SHOPPING]:
		await tree.process_frame
		for item in group:
			if item[0]!="scrims": _cards[item[0]].button.show()
	await tree.process_frame
	first_paint_pending=false

func _layout() -> void:
	if _awaiting_size or size.x < 100: return
	var spec := spec_for_width(size.x)
	var margin: float = spec.margin
	var gap: float = spec.gap
	var width: float = spec.width
	var columns: int = spec.primary
	var split: bool = spec.split
	var extra := clampf(size.y-942,0,140) if columns==5 else 0.0
	var y := 22.0
	var hero_h := 254.0+extra*0.20
	var status_w := clampf(width*0.303,420,770) if split else width
	var hero_w := width-status_w-gap if split else width
	K.place(_hero,margin,y,hero_w,hero_h)
	_position_hero(hero_w,hero_h)
	if not split: y += hero_h+gap
	K.place(_condition,margin+hero_w+gap if split else margin,y,status_w,hero_h)
	_position_condition(status_w,hero_h)
	y += hero_h
	var sections := [PRIMARY,SECONDARY if _cards.scrims.button.visible else SECONDARY.slice(1),SHOPPING]
	for section_index in sections.size():
		var main := section_index == 0
		var heading_h := 60.0+extra*0.08
		_position_section(section_index,margin,y,width,heading_h)
		y += heading_h
		var card_h := (232.0+extra*0.20) if main else (114.0+extra*0.12)
		var specs: Array = sections[section_index]
		var count := (4 if width>=1760 else (2 if width>=880 else 1)) if section_index==2 else columns
		if section_index==1 and columns==5 and specs.size()>=6: count=specs.size()
		var index := 0
		while index < specs.size():
			var n := mini(count,specs.size()-index)
			var card_w := (width-gap*(n-1))/n
			for c in range(n):
				var id: String = specs[index][0]
				K.place(_cards[id].button,margin+c*(card_w+gap),y,card_w,card_h)
				_position_card(id,card_w,card_h,main)
				index += 1
			y += card_h
			if index < specs.size(): y += gap
	custom_minimum_size.y = ceilf(y+22)
