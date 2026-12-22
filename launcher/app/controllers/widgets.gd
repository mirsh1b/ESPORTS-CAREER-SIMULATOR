extends RefCounted

const State = preload("res://controllers/state.gd")

var scene: State


func _init(parent_scene: State) -> void:
	scene = parent_scene

func style(bg: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	return s

func panel(r: Rect2, bg: String = "111b2b", border: String = "283a51", parent: Node = scene) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel",style(Color(bg),Color(border)))
	parent.add_child(p)
	return p

func label(text: String, r: Rect2, size_px: int = 18, color: Color = State.WHITE, bold: bool = false, parent: Node = scene) -> Label:
	var l := Label.new()
	l.clip_text = true
	l.text = text
	l.position = r.position
	l.size = r.size
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",color)
	if bold:
		l.add_theme_font_override("font",State.Style.BOLD)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(text: String, r: Rect2, action: Callable, accent: bool = false, parent: Node = scene) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.position = r.position
	b.size = r.size
	b.add_theme_font_size_override("font_size",25 if accent else 17)
	b.add_theme_stylebox_override("normal",style(State.ACCENT if accent else Color("19273b"),Color("85ffe1") if accent else Color("354c66")))
	b.add_theme_stylebox_override("hover",style(Color("8cffe1") if accent else Color("253d58"),Color("74a8ff")))
	b.add_theme_stylebox_override("pressed",style(Color("3fc49e") if accent else Color("113832"),State.ACCENT))
	b.add_theme_stylebox_override("disabled",style(Color("101a29"),Color("283a51")))
	var focus := style(Color.TRANSPARENT,Color("92baff"))
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,State.Style.INK if accent else State.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("859bb6"))
	b.pressed.connect(action)
	parent.add_child(b)
	# Animate tint only: the hitbox and keyboard focus never move.
	b.mouse_entered.connect(func(): animate_button(b,Color(1.09,1.09,1.09)) if not b.disabled else animate_button(b,Color.WHITE))
	b.mouse_exited.connect(func(): animate_button(b,Color.WHITE))
	return b

# Shared visual treatment for the two real career-folder shortcuts.
func save_shortcut(r: Rect2, node_name: String, parent: Node = scene) -> Button:
	var b := button("Открыть папку сохранений",r,scene.open_save_folder,false,parent)
	b.name = node_name
	b.icon = State.Glyph.get_icon("folder")
	b.add_theme_color_override("icon_normal_color",State.ACCENT)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width",20)
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_color_override("font_color",Color("c2ffed"))
	b.add_theme_color_override("font_hover_color",State.WHITE)
	b.add_theme_color_override("font_pressed_color",State.WHITE)
	var states := {"normal":["10332e","266358"],"hover":["175143","56f5c5"],"pressed":["246253","56f5c5"]}
	for state in states:
		var colors: Array = states[state]
		var skin := style(Color(colors[0]),Color(colors[1]),7)
		skin.content_margin_left = 12
		skin.content_margin_right = 12
		skin.content_margin_top = 4
		skin.content_margin_bottom = 4
		b.add_theme_stylebox_override(state,skin)
	var focus := style(Color.TRANSPARENT,Color("92baff"),7)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.tooltip_text = scene.game_data_path().path_join("careers")
	return b

func save_secondary(text: String, r: Rect2, node_name: String, glyph: Texture2D, action: Callable, parent: Node) -> Button:
	var b := button(text,r,action,false,parent)
	b.name=node_name
	b.icon=glyph
	b.add_theme_color_override("icon_normal_color",State.ACCENT)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("icon_max_width",20)
	b.add_theme_constant_override("h_separation",10)
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed","disabled"]:
		var bg := Color("19273b") if state=="normal" else (Color("253d58") if state=="hover" else (Color("113832") if state=="pressed" else Color("101a29")))
		var edge := Color("354c66") if state=="normal" else (Color("56f5c5") if state!="disabled" else Color("283a51"))
		var skin := style(bg,edge,7)
		skin.content_margin_left=12
		skin.content_margin_right=12
		skin.content_margin_top=4
		skin.content_margin_bottom=4
		b.add_theme_stylebox_override(state,skin)
	var focus := style(Color.TRANSPARENT,Color("92baff"),7)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	return b

func copy_save_path() -> void:
	var path: String = scene.game_data_path().path_join("careers")
	DisplayServer.clipboard_set(path)
	if is_instance_valid(scene.tab_status):
		scene.tab_status.text="Путь к сохранениям скопирован" if DisplayServer.clipboard_get()==path else "Не удалось скопировать путь"

func refresh_save_controls() -> void:
	if scene.selected_tab!=4 or not is_instance_valid(scene.overlay): return
	var backup := scene.overlay.find_child("BackupCareer",true,false) as Button
	if not is_instance_valid(backup): return
	backup.disabled=scene.busy or scene._game_running()
	backup.tooltip_text="Закрой игру и дождись завершения обновления" if backup.disabled else "Создать проверенную копию всех локальных карьер"

func animate_button(b: Button, tint: Color) -> void:
	if b.has_meta("hover_tween"):
		var old: Tween=b.get_meta("hover_tween")
		if old!=null and old.is_valid(): old.kill()
	var tween := b.create_tween()
	b.set_meta("hover_tween",tween)
	tween.tween_property(b,"modulate",tint,0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func animate_page(page: Control) -> void:
	page.modulate.a=0.0
	page.create_tween().tween_property(page,"modulate:a",1.0,0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func set_button_icon(b: Button, glyph: Texture2D, width_px: int=20) -> void:
	b.icon=glyph
	b.add_theme_color_override("icon_normal_color",State.ACCENT)
	b.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_constant_override("icon_max_width",width_px)
	b.add_theme_constant_override("h_separation",8)
	for state in ["normal","hover","pressed","disabled"]:
		var skin := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		skin.content_margin_left=10
		skin.content_margin_right=10
		b.add_theme_stylebox_override(state,skin)
