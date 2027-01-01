extends Node
## A page-scoped skin for the real GlobalTimeControls. The game continues to
## own every button, pressed signal, selected speed, tooltip and busy guard.
## No second clock, callbacks to gameplay, clock polling or route replacement.
const K = preload("res://scripts/career_home_kit.gd")
const MorningStopButton = preload("res://scripts/morning_stop_button.gd")
const WIDE_SKIN_META := &"career_wide_clock_skin"
const MONTHS := ["января","февраля","марта","апреля","мая","июня","июля","августа","сентября","октября","ноября","декабря"]
const WIDTHS := {
	"GlobalTimeToggle":195, "GlobalTimeSpeed1":57,
	"GlobalTimeSpeed5":57, "GlobalTimeSpeedMax":69,
	"GlobalNextMorning":MorningStopButton.SLOT_SIZE.x, "GlobalMorningSpeed1":55,
	"GlobalMorningSpeed3":51, "GlobalMorningSpeedMax":82,
	"GlobalRest":128, "GlobalRadio":54
}
const GAPS := {
	"GlobalTimeSpeed1":12, "GlobalNextMorning":20, "GlobalMorningSpeed1":10,
	"GlobalRest":18, "GlobalRadio":14
}
const COLORS := ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_disabled_color","font_focus_color","font_outline_color"]
var _restore: Array = []
var _added: Array[Control] = []
var _draws: Array = []
var _panel: PanelContainer
var _pending_browser_paint := Callable()
var _stamp: Label
var _date: Label
var _career_day: Label
var _time: Label
var _state: Label
var _state_icon: TextureRect
var _stamp_line: Control

# Dynamic theme override properties return null for inherited values. Setting
# that null on exit restores inheritance instead of pinning a prior theme.
func _override(node: Control, property: String, value: Variant) -> void:
	_restore.append([node,property,node.get(property)])
	node.set(property,value)

func _observe(node: Control, callback: Callable) -> void:
	node.draw.connect(callback)
	_draws.append([node,callback])
	callback.call()

func _space(before: Control, pixels: int) -> void:
	var parent := before.get_parent()
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.custom_minimum_size.x = pixels
	parent.add_child(spacer)
	parent.move_child(spacer,before.get_index())
	_added.append(spacer)

func attach(ui, startup: SceneTree=null) -> void:
	# Override the surrounding inset only for this one route. The view handles
	# all spacing itself, including on a scrollbar or a shorter workspace.
	var inset := ui.page_container.get_parent() as MarginContainer
	if is_instance_valid(inset):
		for edge in ["left","right","top","bottom"]:
			_override(inset,"theme_override_constants/margin_"+edge,0)
	_override(ui.page_scroll,"theme_override_styles/panel",K.skin(K.BG,K.CLEAR,0))
	_override(ui.shell_background,"color",K.BG)
	if ui.get_viewport_rect().size.x < 2120.0: return # Keep the native wrapping bar in compact workspaces.
	_stamp = ui.global_clock_status as Label
	if not is_instance_valid(_stamp): return
	var flow := _stamp.get_parent() as HFlowContainer
	if flow == null: return
	var margins := flow.get_parent() as MarginContainer
	if margins == null: return
	var panel := margins.get_parent() as PanelContainer
	if panel == null or panel.name != "GlobalTimeControls" or panel.has_meta(WIDE_SKIN_META): return
	var group := flow.get_node_or_null("MorningSpeedControls") as HBoxContainer
	var speeds := flow.get_node_or_null("TimeSpeedControls") as HBoxContainer
	if group == null or speeds == null: return
	var controls := {}
	for b in flow.find_children("*","Button",true,false):
		controls[str(b.name)] = b
	# Keep the entire original row if a future version changes its controls.
	for key in WIDTHS:
		if key != "GlobalRadio" and not controls.has(key): return
	_panel = panel
	panel.set_meta(WIDE_SKIN_META,self)
	_override(panel,"theme_override_styles/panel",K.skin(K.PANEL,K.EDGE,0))
	for edge in ["left","right","top","bottom"]:
		_override(margins,"theme_override_constants/margin_"+edge,24 if edge in ["left","right"] else 17)
	_override(flow,"theme_override_constants/h_separation",0)
	_override(group,"theme_override_constants/separation",0)
	_override(speeds,"theme_override_constants/separation",0)
	_override(speeds,"custom_minimum_size",Vector2.ZERO)
	_style_stamp()
	var meter := flow.get_node_or_null("GlobalPracticeMeter") as Control
	if meter: _space(meter,18)
	var started:=Time.get_ticks_usec()
	for key in WIDTHS:
		if not controls.has(key): continue
		if startup!=null and Time.get_ticks_usec()-started>=4000:
			await startup.process_frame
			if not is_inside_tree() or not is_instance_valid(_panel): return
			started=Time.get_ticks_usec()
		var b: Button = controls[key]
		if GAPS.has(key):
			var before: Control = b
			if key == "GlobalNextMorning": before = group
			if key == "GlobalTimeSpeed1": before = speeds
			_space(before,GAPS[key])
		_style_button(b,key,WIDTHS[key])

func defer_browser_paint(paint: Callable) -> void:
	# The browser may already have switched palettes when this page exits.
	# Keep only its latest request; the wide skin still owns the button ink.
	_pending_browser_paint = paint

func _style_stamp() -> void:
	_override(_stamp,"custom_minimum_size",Vector2(672,52))
	_override(_stamp,"clip_text",true)
	_override(_stamp,"self_modulate",Color(1,1,1,0))
	_stamp_line = Control.new()
	_stamp_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.add_child(_stamp_line)
	_added.append(_stamp_line)
	K.place(_stamp_line,0,2,_stamp.custom_minimum_size.x,48)
	K.place(K.texture(_stamp_line,K.crest()),0,-1,48,50)
	_date = K.label(_stamp_line,"",19,K.INK,true)
	_career_day = K.label(_stamp_line,"",15,K.MUTED,true)
	_time = K.label(_stamp_line,"",24,K.INK,true)
	_state = K.label(_stamp_line,"",18,K.BLUE,true)
	_state_icon = K.texture(_stamp_line,K.icon("pause",K.BLUE))
	K.place(_date,68,0,270,25)
	K.place(_career_day,68,25,270,21)
	K.place(_time,360,-3,110,54)
	K.place(_state_icon,510,13,22,22)
	K.place(_state,540,-3,130,54)
	_observe(_stamp,_sync_stamp)

func _sync_stamp() -> void:
	# Use the actual display string, including the interpolated morning stamp.
	# Never replace a long/special state or save error with a generic pause.
	var parts := _stamp.text.split("  ",false,2)
	var status := parts[2].trim_prefix("·").strip_edges() if parts.size() == 3 else ""
	var normal := status == "ВРЕМЯ НА ПАУЗЕ" or status == "ВРЕМЯ ИДЁТ"
	_stamp_line.visible = normal
	if not normal:
		if _stamp.self_modulate != Color.WHITE: _stamp.self_modulate = Color.WHITE
		if _stamp.clip_text: _stamp.clip_text = false
		return
	if _stamp.self_modulate.a != 0: _stamp.self_modulate = Color(1,1,1,0)
	if not _stamp.clip_text: _stamp.clip_text = true
	var date := parts[0]
	var fields := date.split(" · ")
	if fields.size()==2:
		var ymd := fields[1].split(".")
		if ymd.size()==3 and ymd[1].to_int() >= 1 and ymd[1].to_int() <= 12:
			date = "%s, %d %s %s" % [fields[0],ymd[0].to_int(),MONTHS[ymd[1].to_int()-1],ymd[2]]
	if _date.text != date:
		_date.text = date
		K.fit(_date,_date.size.x,19,15)
	var time_parts := parts[1].split(" · ",true,1)
	_time.text = time_parts[0]
	_career_day.text = time_parts[1] if time_parts.size()>1 else ""
	var paused := status == "ВРЕМЯ НА ПАУЗЕ"
	var hue := K.BLUE if paused else K.ACCENT
	_state.text = "Пауза" if paused else "Идёт"
	if _state.get_theme_color("font_color") != hue: _state.add_theme_color_override("font_color",hue)
	_state_icon.texture = K.icon("pause" if paused else "play",hue)

func _style_button(b: Button, key: String, width: int) -> void:
	var speed := b.has_meta("clock_speed") or b.has_meta("morning_speed")
	_override(b,"custom_minimum_size",Vector2(width,48))
	_override(b,"clip_text",true)
	b.begin_bulk_theme_override()
	_override(b,"theme_override_font_sizes/font_size",14)
	for color in COLORS:
		_override(b,"theme_override_colors/"+color,K.CLEAR)
	# Suppress only the base glyphs. The actual Button draws all interaction
	# states natively and receives pointer, keyboard, and gamepad events.
	var normal := K.skin(K.RAISED,Color("#354a69"),8)
	if speed: normal = K.skin(K.CLEAR,K.CLEAR,5)
	var pressed := K.skin(Color("#173b42"),Color("#278674"),7)
	var hover := K.skin(Color("#233856"),K.BLUE,7)
	if key=="GlobalTimeToggle":
		normal = K.skin(K.ACCENT,K.ACCENT,8)
		hover = K.skin(K.ACCENT.lightened(0.20),K.INK,8)
		pressed = K.skin(K.ACCENT.darkened(0.12),K.ACCENT,8)
	if speed:
		var first := key in ["GlobalTimeSpeed1","GlobalMorningSpeed1"]
		var last := key in ["GlobalTimeSpeedMax","GlobalMorningSpeedMax"]
		if first:
			var track := K.panel(b,K.BG,K.EDGE,9)
			track.show_behind_parent = true
			K.place(track,0,2,WIDTHS["GlobalTimeSpeed1"]+WIDTHS["GlobalTimeSpeed5"]+WIDTHS["GlobalTimeSpeedMax"] if key == "GlobalTimeSpeed1" else 188,48)
			_added.append(track)
		for box in [pressed,hover]:
			box.expand_margin_top = -4
			box.expand_margin_bottom = -4
			if first: box.expand_margin_left = -4
			if last: box.expand_margin_right = -4
	var styles := {"normal":normal,"hover":hover,"pressed":pressed,
		"hover_pressed":pressed,"disabled":K.skin(Color("#151e2b"),K.EDGE,7),
		"focus":K.skin(K.CLEAR,Color("#e2fff7"),7,3)}
	for state in styles: _override(b,"theme_override_styles/"+state,styles[state])
	b.end_bulk_theme_override()
	var copy := Control.new()
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(copy)
	_added.append(copy)
	K.place(copy,0,2,width,48)
	var mark := K.texture(copy,null)
	var caption := K.label(copy,"",17 if speed else 18,K.INK,true,HORIZONTAL_ALIGNMENT_CENTER)
	K.place(mark,16 if key!="GlobalRadio" else (width-23)/2.0,12,23,23)
	K.place(caption,0 if speed else 43,0,width if speed else width-53,48)
	_observe(b,_sync_button.bind(b,key,copy,mark,caption,speed))

func _sync_button(b: Button, key: String, copy: Control, mark: TextureRect, caption: Label, speed: bool) -> void:
	copy.modulate = Color(1,1,1,0.5 if b.disabled else 1.0)
	var text := b.text
	var glyph := ""
	match key:
		"GlobalTimeToggle":
			if text=="ПРОДОЛЖИТЬ ВРЕМЯ":
				text = "Продолжить"
				glyph = "play"
			elif text=="ПАУЗА ВРЕМЕНИ" or text=="ПАУЗА":
				text = "Пауза"
				glyph = "pause"
			else:
				glyph = "pause"
		"GlobalNextMorning":
			text = "Следующее утро"
			glyph = "sunrise"
		"GlobalRest":
			text = "Отдых"
			glyph = "moon"
		"GlobalRadio":
			text = ""
			glyph = "music"
		_:
			text = text.replace("x","×")
	var tint := K.INK
	if speed: tint = K.ACCENT if b.button_pressed else K.MUTED
	if key=="GlobalTimeToggle" and not b.disabled: tint = K.BG
	if caption.get_theme_color("font_color") != tint: caption.add_theme_color_override("font_color",tint)
	if caption.text != text:
		caption.text = text
		K.fit(caption,caption.size.x,20,19)
	if not glyph.is_empty(): mark.texture = K.icon(glyph,tint)

func _exit_tree() -> void:
	# Page removal precedes main.gd's incoming theme pass. Restore overrides
	# synchronously to avoid leaking this skin onto a neighbouring site.
	for entry in _draws:
		if is_instance_valid(entry[0]) and entry[0].draw.is_connected(entry[1]):
			entry[0].draw.disconnect(entry[1])
	_draws.clear()
	for node in _added:
		if is_instance_valid(node):
			node.hide()
			node.queue_free()
	_added.clear()
	for entry in _restore:
		if is_instance_valid(entry[0]): entry[0].set(entry[1],entry[2])
	_restore.clear()
	if is_instance_valid(_panel) and _panel.has_meta(WIDE_SKIN_META) and _panel.get_meta(WIDE_SKIN_META) == self:
		_panel.remove_meta(WIDE_SKIN_META)
		if _panel.is_inside_tree() and not _panel.is_queued_for_deletion() and _pending_browser_paint.is_valid():
			_pending_browser_paint.call()
	_pending_browser_paint = Callable()
	_panel = null
