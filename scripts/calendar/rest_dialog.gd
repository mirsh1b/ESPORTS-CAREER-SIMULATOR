extends RefCounted

const Form = preload("res://scripts/player_form.gd")
const RecoveryMeter = preload("res://scripts/recovery_meter.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const TEXT := InterfaceUI.TEXT
const MUTED := InterfaceUI.MUTED
const REST_SPEEDS := [0, 1, 2, 4]


static func _caption(ui:Control,value:String,points:int,tint:Color,strong:bool) -> Label:
	var label:Label=ui._label(value,points,tint,strong)
	label.add_theme_font_override("font",InterfaceUI.TextReadability.overlay_font(strong))
	return label

# Dialog-local vector art, generated only on opening the rest planner.
static func _rest_icon(kind: String) -> Texture2D:
	var svg := ""
	if kind=="moon":
		svg='<svg xmlns="http://www.w3.org/2000/svg" width="44" height="44" viewBox="0 0 44 44"><rect x="1" y="1" width="42" height="42" rx="11" fill="#14333b" stroke="#39656b"/><path d="M25 10a13 13 0 1 0 9 20A13 13 0 0 1 25 10Z" fill="#79cfc4"/><path d="M32 10v8M28 14h8" stroke="#d4e9e3" stroke-width="1.5" stroke-linecap="round"/></svg>'
	else:
		var color := "#b4e8df" if kind=="knob_hover" else "#78cfc3"
		svg='<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><circle cx="12" cy="12" r="11" fill="#10232d" stroke="#467a7b"/><circle cx="12" cy="12" r="8" fill="%s"/><circle cx="12" cy="12" r="3" fill="#1e5358"/></svg>'%color
	var img := Image.new()
	if img.load_svg_from_string(svg)!=OK: return null
	return ImageTexture.create_from_image(img)


static func open(ui: Control) -> void:
	if not ui._can_start_rest() or is_instance_valid(ui.get_node_or_null("RestOptions")) or not Calendar.reason(ui.career,"REST").is_empty():
		return
	# Both actions can cross midnight. Only sleep earns sleep credit.
	var viewport_size: Vector2=ui.get_viewport_rect().size
	var wide:=viewport_size.x*0.92>=1030
	var dialog := Window.new()
	dialog.name = "RestOptions"
	dialog.borderless=true
	dialog.transparent_bg=true
	dialog.set_meta(&"decision_surface",true)
	dialog.title = "Отдых"
	dialog.transient = true
	dialog.exclusive = true
	dialog.unresizable = true
	dialog.visible = false
	ui.add_child(dialog)
	var surface := PanelContainer.new()
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell: StyleBoxFlat = ui._make_style(Color("#0b1722"),Color("#294c56"),12)
	shell.bg_color=Color("#0b1722")
	shell.border_color=Color("#294c56")
	shell.border_width_left=2
	shell.border_width_right=2
	shell.set_content_margin_all(0)
	shell.border_width_top=3
	surface.add_theme_stylebox_override("panel",shell)
	dialog.add_child(surface)
	var margin := MarginContainer.new()
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,24 if edge in ["left","right"] else 18)
	surface.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation",10)
	margin.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.name="RestOptionsScroll"
	scroll.follow_focus=true
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var layout := VBoxContainer.new()
	layout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation",10)
	scroll.add_child(layout)
	var accent := Color("#6ed5cc")
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation",10)
	layout.add_child(header)
	var emblem := TextureRect.new()
	emblem.texture=_rest_icon("moon")
	emblem.custom_minimum_size=Vector2(44,44)
	emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.mouse_filter=Control.MOUSE_FILTER_IGNORE
	header.add_child(emblem)
	var headings := VBoxContainer.new()
	headings.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	headings.add_theme_constant_override("separation",1)
	header.add_child(headings)
	headings.add_child(_caption(ui,"ЛИЧНОЕ ВРЕМЯ",11,accent,true))
	headings.add_child(_caption(ui,"Восстановление",23,Color("#edf5f5"),true))
	var clock_box := VBoxContainer.new()
	clock_box.add_theme_constant_override("separation",1)
	header.add_child(clock_box)
	var clock_caption: Label = _caption(ui,"СЕЙЧАС",11,Color("#99b1be"),false)
	clock_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	clock_box.add_child(clock_caption)
	var clock: Label = _caption(ui,Calendar.clock_text(int(Calendar.state(ui.career)["minute"])),22,Color("#edf5f5"),true)
	clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	clock_box.add_child(clock)
	var columns:=BoxContainer.new()
	columns.vertical=not wide
	columns.add_theme_constant_override("separation",16)
	layout.add_child(columns)
	var tile := PanelContainer.new()
	tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tile.size_flags_stretch_ratio=1.12
	var tile_skin: StyleBoxFlat = ui._make_style(Color("#102433"),Color("#2b4858"),10)
	tile_skin.bg_color=Color("#102433")
	tile_skin.border_color=Color("#2b4858")
	tile_skin.set_content_margin_all(18)
	tile.add_theme_stylebox_override("panel",tile_skin)
	columns.add_child(tile)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation",9)
	tile.add_child(controls)
	controls.add_child(_caption(ui,"ДЛИТЕЛЬНОСТЬ ПЕРЕРЫВА",11,Color("#a3b9c5"),true))
	var duration_row := HBoxContainer.new()
	duration_row.add_theme_constant_override("separation",8)
	controls.add_child(duration_row)
	var duration: Label = _caption(ui,"",34,accent,true)
	duration.name="RestDurationLabel"
	duration.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	duration_row.add_child(duration)
	var exact := SpinBox.new()
	exact.name="RestExactMinutes"
	exact.min_value=15
	exact.max_value=240
	exact.step=1
	exact.value=60
	exact.custom_minimum_size=Vector2(148,44)
	exact.alignment=HORIZONTAL_ALIGNMENT_CENTER
	exact.tooltip_text="Введи точное количество минут (15–240)"
	exact.suffix="мин"
	exact.get_line_edit().add_theme_stylebox_override("normal",ui._make_style(Color("#0e1c2a"),Color("#3a6074"),5))
	duration_row.add_child(exact)
	var slider := HSlider.new()
	slider.name = "RestDuration"
	slider.min_value=15
	slider.max_value=240
	slider.step=1
	slider.value=60
	slider.custom_minimum_size=Vector2(0,38)
	slider.tooltip_text="Стрелки клавиатуры — шаг 1 минута"
	var track: StyleBoxFlat = ui._make_style(Color("#08141f"),Color("#304c5d"),7)
	track.bg_color=Color("#08141f")
	track.border_color=Color("#304c5d")
	track.content_margin_top=7
	track.content_margin_bottom=7
	var fill: StyleBoxFlat = ui._make_style(Color("#3b9691"),Color("#68c3b9"),7)
	fill.bg_color=Color("#3b9691")
	fill.border_color=Color("#68c3b9")
	fill.content_margin_top=7
	fill.content_margin_bottom=7
	slider.add_theme_icon_override("grabber",_rest_icon("knob"))
	slider.add_theme_icon_override("grabber_highlight",_rest_icon("knob_hover"))
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",fill)
	slider.add_theme_stylebox_override("grabber_area_highlight",fill)
	controls.add_child(slider)
	var bounds := HBoxContainer.new()
	controls.add_child(bounds)
	var lower: Label = _caption(ui,"15 мин",11,MUTED,false)
	lower.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bounds.add_child(lower)
	bounds.add_child(_caption(ui,"4 ч",11,MUTED,false))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation",5)
	controls.add_child(presets)
	var preset_buttons: Dictionary={}
	for amount in [15,30,60,120,240]:
		var title := str(amount)+" мин"
		if amount>=60: title=str(int(amount/60.0))+" ч"
		var preset: Button = ui._button(title,func(): slider.value=amount,false)
		preset.toggle_mode=true
		preset.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		preset.custom_minimum_size=Vector2(0,42)
		preset.clip_text=false
		preset.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		preset.add_theme_stylebox_override("normal",ui._make_style(Color("#102030"),Color("#315568"),6))
		preset.add_theme_stylebox_override("hover",ui._make_style(Color("#193848"),accent,6))
		preset.add_theme_stylebox_override("pressed",ui._make_style(Color("#23575c"),accent,6))
		preset.add_theme_stylebox_override("hover_pressed",ui._make_style(Color("#23575c"),accent,6))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]: preset.add_theme_color_override(state,Color("#edfafa"))
		preset_buttons[amount]=preset
		presets.add_child(preset)
		preset.pressed.connect(func(): preset.set_pressed_no_signal(int(slider.value)==amount))
	var finish: Label = _caption(ui,"",13,TEXT,true)
	finish.name="RestEndTime"
	finish.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(finish)
	var recovery_tile := PanelContainer.new()
	var recovery_skin: StyleBoxFlat = ui._make_style(Color("#10232d"),Color("#294b50"),10)
	recovery_skin.bg_color=Color("#10232d")
	recovery_skin.border_color=Color("#294b50")
	recovery_skin.set_content_margin_all(18)
	recovery_tile.add_theme_stylebox_override("panel",recovery_skin)
	recovery_tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	columns.add_child(recovery_tile)
	var recovery_layout := VBoxContainer.new()
	recovery_layout.add_theme_constant_override("separation",8)
	recovery_tile.add_child(recovery_layout)
	var sleep_note: Label=_caption(ui,"",14,TEXT,true)
	sleep_note.name="NapForecast"
	sleep_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	recovery_layout.add_child(_caption(ui,"ОБЫЧНЫЙ ОТДЫХ",13,accent,true))
	var recovery: Label = _caption(ui,"",14,accent,true)
	recovery.name="RestEnergyForecast"
	recovery_layout.add_child(recovery)
	var energy_bar := ProgressBar.new()
	energy_bar.name="RestEnergyPreview"
	energy_bar.max_value=100
	energy_bar.show_percentage=false
	energy_bar.custom_minimum_size.y=9
	energy_bar.add_theme_stylebox_override("background",ui._make_style(Color("#0b1725"),Color("#294b5a"),4))
	energy_bar.add_theme_stylebox_override("fill",ui._make_style(Color("#4baa91"),Color("#64c8ad"),4))
	recovery_layout.add_child(energy_bar)
	var freshness: Label = _caption(ui,"",13,TEXT,false)
	freshness.name="RestFreshnessForecast"
	recovery_layout.add_child(freshness)
	var fresh_bar := ProgressBar.new()
	fresh_bar.name="RestFreshnessPreview"
	fresh_bar.max_value=100
	fresh_bar.show_percentage=false
	fresh_bar.custom_minimum_size.y=8
	fresh_bar.add_theme_stylebox_override("background",ui._make_style(Color("#0b1725"),Color("#294b5a"),4))
	fresh_bar.add_theme_stylebox_override("fill",ui._make_style(Color("#578dbe"),Color("#79b5d8"),4))
	recovery_layout.add_child(fresh_bar)
	var strain_forecast: Label = _caption(ui,"",13,TEXT,true)
	strain_forecast.name="RestStrainForecast"
	strain_forecast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	recovery_layout.add_child(strain_forecast)
	var strain_bar := RecoveryMeter.make_bar()
	strain_bar.name="RestStrainPreview"
	recovery_layout.add_child(strain_bar)
	var break_note: Label = _caption(ui,"",12,MUTED,false)
	break_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	recovery_layout.add_child(break_note)
	var divider:=ColorRect.new()
	divider.color=Color("#315463")
	divider.custom_minimum_size.y=1
	recovery_layout.add_child(divider)
	var sleep_title:=_caption(ui,"СОН",13,accent,true)
	recovery_layout.add_child(sleep_title)
	recovery_layout.add_child(sleep_note)
	var update_duration := func(value: float):
		var minutes := int(value)
		var hours := floori(float(minutes)/60.0)
		var rem := minutes%60
		duration.text=("%d ч")%hours if hours>0 else ""
		if rem>0: duration.text+=(" " if hours>0 else "")+(("%d мин")%rem)
		# Use the ordinary setters so the SpinBox text stays synchronized.
		if exact.value!=value: exact.value=value
		if slider.value!=value: slider.value=value
		for amount in preset_buttons: preset_buttons[amount].set_pressed_no_signal(int(amount)==minutes)
		var target := int(Calendar.state(ui.career)["minute"])+minutes
		var finish_day := int(ui.career.get("day",1))+floori(float(target)/1440.0)
		finish.text=("Окончание: %s · %s")%[Calendar.clock_text(posmod(target,1440)),Calendar.display_date(finish_day,ui.ui_language)]
		var energy := floori(float(Calendar.REST_ENERGY)*minutes/60.0)
		var current := int(Calendar.state(ui.career)["energy"])
		var projected := mini(100,current+energy)
		recovery.text=("Энергия: %d → %d  (+%d)")%[current,projected,projected-current]
		energy_bar.value=projected
		var condition := Form.ensure(ui.career)
		var nap_result:=Calendar.sleep_projection(ui.career,finish_day,minutes,true,minutes)
		sleep_title.text="СОН   /   %.1f из 8 ч за день"%[float(nap_result.total)/60.0]
		sleep_note.text="Недосып  %.1f → %.1f ч\nЭнергия  %d → %d"%[float(condition.sleep_debt),nap_result.hours,current,mini(100,current+roundi(minutes*100.0/480.0))]
		var after_strain := Form.rest_strain(condition,minutes)
		var after_fatigue := Form.rest_fatigue(condition,minutes)
		var predicted_freshness := 100.0-clampf(after_fatigue,0.0,100.0)
		freshness.text=("Свежесть: %.0f%% → ≈%.0f%%")%[Form.freshness(condition),predicted_freshness]
		fresh_bar.value=predicted_freshness
		strain_forecast.text=("Переутомление: %.1f → %.1f / 60  (−%.1f)" if ui.ui_language=="ru" else "Overload: %.1f → %.1f / 60  (−%.1f)")%[Form.strain(condition),after_strain,maxf(0.0,Form.strain(condition)-after_strain)]
		strain_forecast.text=strain_forecast.text.trim_suffix("  (−0.0)")
		RecoveryMeter.paint_bar(strain_bar,after_strain)
		break_note.text=("Перерыв сбросит серию матчей.") if minutes>=Calendar.REST_MINUTES else ("Короткая пауза не сбрасывает серию матчей.")
	slider.value_changed.connect(update_duration)
	exact.value_changed.connect(update_duration)
	update_duration.call(60.0)
	controls.add_child(_caption(ui,"СКОРОСТЬ ВРЕМЕНИ",12,Color("#a3b9c5"),true))
	var speed_choice := HBoxContainer.new()
	speed_choice.name="RestSpeed"
	speed_choice.add_theme_constant_override("separation",5)
	speed_choice.set_meta("selected_speed",ui.rest_speed if ui.rest_speed in REST_SPEEDS else 0)
	controls.add_child(speed_choice)
	var speed_group := ButtonGroup.new()
	for speed in [1,2,4,0]:
		var speed_button: Button = ui._button(("Макс.") if speed==0 else "×%d"%speed,func(): speed_choice.set_meta("selected_speed",speed),false)
		speed_button.name="RestSpeed_%d"%speed
		speed_button.toggle_mode=true
		speed_button.button_group=speed_group
		speed_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		speed_button.custom_minimum_size.y=42
		speed_button.add_theme_stylebox_override("normal",ui._make_style(Color("#112433"),Color("#2e4c5c"),7))
		speed_button.add_theme_stylebox_override("hover",ui._make_style(Color("#1a3545"),accent,7))
		speed_button.add_theme_stylebox_override("pressed",ui._make_style(Color("#214d52"),accent,7))
		speed_button.add_theme_stylebox_override("hover_pressed",ui._make_style(Color("#214d52"),accent,7))
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]: speed_button.add_theme_color_override(state,Color("#dceeed"))
		speed_button.tooltip_text=("Без искусственной задержки") if speed==0 else "×%d"%speed
		speed_choice.add_child(speed_button)
		speed_button.set_pressed_no_signal(speed==int(speed_choice.get_meta("selected_speed")))
	var info: Label = _caption(ui,"Во время отдыха игра продолжается. Восполнить недосып можно только во сне.",12,MUTED,false)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(info)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",8)
	outer.add_child(actions)
	var cancel := func():
		dialog.hide()
		dialog.queue_free()
	var confirm: Button = ui._button("Отдохнуть",func():
		if dialog.is_queued_for_deletion(): return
		exact.apply()
		var minutes := int(slider.value)
		var speed := int(speed_choice.get_meta("selected_speed",0))
		dialog.hide()
		dialog.queue_free()
		ui._calendar_rest_for(minutes, speed),true)
	confirm.name = "RestConfirm"
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.custom_minimum_size.y = 50
	confirm.size_flags_stretch_ratio=1.8
	confirm.add_theme_stylebox_override("normal",ui._make_style(Color("#246e70"),accent,7))
	confirm.add_theme_stylebox_override("hover",ui._make_style(Color("#32878a"),accent,7))
	confirm.add_theme_stylebox_override("pressed",ui._make_style(Color("#1c555a"),accent,7))
	for state in ["font_color","font_hover_color","font_pressed_color"]: confirm.add_theme_color_override(state,Color("#edfafa"))
	actions.add_child(confirm)
	var nap: Button=ui._button("Поспать",func():
		if dialog.is_queued_for_deletion(): return
		exact.apply()
		dialog.hide()
		dialog.queue_free()
		ui._calendar_rest_for(int(slider.value),int(speed_choice.get_meta("selected_speed",0)),true),false)
	nap.name="NapConfirm"
	nap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nap.custom_minimum_size.y=44
	nap.tooltip_text="Сон за сегодня суммируется. Норма — 8 ч. Сейчас недосып %.1f ч. Сон восполняет недосып."%float(Form.ensure(ui.career).get("sleep_debt",0.0))
	actions.add_child(nap)
	var refresh_confirm := func(value: float):
		confirm.text=("Отдохнуть · %d мин")%int(value)
	slider.value_changed.connect(refresh_confirm)
	exact.value_changed.connect(refresh_confirm)
	refresh_confirm.call(slider.value)
	var cancel_button: Button = ui._button("Отмена",cancel,false)
	cancel_button.name = "RestCancel"
	cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_button.custom_minimum_size.y = 44
	cancel_button.add_theme_stylebox_override("normal",ui._make_style(Color("#142534"),Color("#2d4a5b"),7))
	cancel_button.add_theme_stylebox_override("hover",ui._make_style(Color("#1c3444"),Color("#6b9aa9"),7))
	actions.add_child(cancel_button)
	dialog.close_requested.connect(cancel)
	dialog.window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel"): cancel.call())
	for button:Button in surface.find_children("*","Button",true,false):
		button.add_theme_font_override("font",InterfaceUI.TextReadability.overlay_font(true))
		button.add_theme_font_size_override("font_size",19)
	dialog.popup_centered(Vector2i(mini(1140 if wide else 650,int(viewport_size.x*0.92)),mini(570 if wide else 940,int(viewport_size.y*0.90))))
