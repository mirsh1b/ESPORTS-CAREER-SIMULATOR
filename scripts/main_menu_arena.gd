extends "res://scripts/main_menu_redesign.gd"
## Главное меню и настройки. Контроллеры создания карьеры, восстановления и загрузки наследуются.
## Текущие механики сохранений и сервиса музыки остаются в родительской сцене.
const ArenaHome = preload("res://scripts/title_arena/home.gd")
const ArenaOptions = preload("res://scripts/title_arena/settings_view.gd")
const ArenaMusic = preload("res://scripts/soundtrack.gd")
var arena_home:ArenaHome
var arena_options:ArenaOptions

func _show_view(view:String) -> void:
	if transitioning or menu_boot_failed or (menu_boot_pending and view!="HOME"): return
	var immersive := view=="HOME" or view=="SETTINGS"
	var previous_status := status
	if immersive: status=""
	super._show_view(view)
	if immersive: status=previous_status
	for bar in [brand_top,brand_sidebar,brand_footer]:
		if is_instance_valid(bar): bar.visible=not immersive
	var inset:=menu_shell.get_child(0) as MarginContainer
	for key in ["margin_left","margin_right","margin_top","margin_bottom"]:
		inset.add_theme_constant_override(key,0 if immersive else 15)
	var radio:=get_node_or_null("/root/Soundtrack")
	if radio: radio.set_radio_embedded(immersive)
	if immersive and not status.is_empty():
		if view=="HOME" and is_instance_valid(arena_home):
			var line:=arena_home.local_status
			line.custom_minimum_size.x=634
			line.max_lines_visible=3
			line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			line.mouse_filter=Control.MOUSE_FILTER_PASS
			line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			line.text=status
			line.tooltip_text=status
		if view=="SETTINGS" and is_instance_valid(arena_options):
			arena_options.status.text=status
			arena_options.status.max_lines_visible=3
			arena_options.status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
			arena_options.status.tooltip_text=status
			arena_options.status.mouse_filter=Control.MOUSE_FILTER_PASS

func _mount(page:Control) -> void:
	page.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	page.size_flags_vertical=Control.SIZE_EXPAND_FILL
	page.custom_minimum_size=Vector2(2133,1200)
	content.add_child(page)

func _build_home() -> void:
	arena_home=ArenaHome.new()
	_mount(arena_home)
	var snapshots:=[]
	var latest:=0
	if not menu_boot_pending:
		latest=SaveManager.browser_latest_slot()
		for slot in range(1,SaveManager.SLOT_COUNT+1):
			snapshots.append(SaveManager.browser_slot_info(slot))
	arena_home.action_requested.connect(_route_arena)
	arena_home.build(snapshots,latest,menu_boot_pending)

func _route_arena(kind:String,slot:int) -> void:
	if transitioning or _menu_closing: return
	if kind=="QUIT":
		_quit_prompt()
		return
	if kind=="RADIO":
		var radio:=get_node_or_null("/root/Soundtrack")
		if radio: radio.toggle_radio()
		return
	if menu_boot_pending or menu_boot_failed: return
	match kind:
		"OPEN":
			if slot>0 and slot<=SaveManager.SLOT_COUNT: _open_slot(slot)
		"CREATE":
			if slot<=0 or slot>SaveManager.SLOT_COUNT:
				_show_view("SLOTS")
				return
			var data:=SaveManager.browser_slot_info(slot)
			if data.is_empty() or data.get("occupied",false) or data.get("damaged",false) or data.get("unverified",false):
				_show_view("SLOTS")
			else: _start_create(slot)
		"HOME","SETTINGS","ABOUT","SLOTS": _navigate_view(kind)

func _build_settings() -> void:
	arena_options=ArenaOptions.new()
	_mount(arena_options)
	var values:=settings_values.duplicate()
	values.animations=animate_pages
	var options:=[]
	for resolution in Settings.RESOLUTIONS:
		options.append("%d × %d"%[resolution.x,resolution.y])
	var radio:=get_node_or_null("/root/Soundtrack")
	var state:=_music_state(radio)
	arena_options.action_requested.connect(_route_arena)
	arena_options.defaults_requested.connect(_restore_defaults)
	arena_options.commit_requested.connect(_commit_arena)
	arena_options.radio_requested.connect(_change_music)
	arena_options.build(values,options,ArenaMusic.TRACKS,state)
	if radio and not radio.changed.is_connected(_refresh_arena_music):
		radio.changed.connect(_refresh_arena_music)
	# Keep the original save/restore handlers, including their failure messages.
	display_options=arena_options.display_options
	fps_options=arena_options.fps_options
	resolution_options=arena_options.resolution_options
	vsync_toggle=arena_options.vsync_toggle
	volume_slider=arena_options.volume_slider
	animation_toggle=arena_options.animation_toggle

func _commit_arena(values:Dictionary) -> void:
	# The title keeps the selection staged until its existing Apply button.
	if settings_values.has("autosave_interval_minutes"):
		call("_apply_settings",int(values.get("autosave_interval_minutes",10)))
	else:
		_apply_settings()

func _music_state(radio:Node) -> Dictionary:
	if not is_instance_valid(radio): return {}
	return {"enabled":radio.enabled,"index":radio.track_index,"mode":radio.play_mode,"volume":radio.music_volume,"available":radio.audio_available,"playback_caption":radio.call("playback_caption")}

func _refresh_arena_music() -> void:
	if current_view!="SETTINGS" or not is_instance_valid(arena_options) or not arena_options.is_inside_tree(): return
	var radio:=get_node_or_null("/root/Soundtrack")
	if radio: arena_options.refresh_music(_music_state(radio))

func _change_music(method:String,value:int) -> void:
	var radio:=get_node_or_null("/root/Soundtrack")
	if not radio: return
	match method:
		"select_track": radio.select_track(value)
		"previous_track": radio.previous_track()
		"next_track": radio.next_track()
		"set_enabled": radio.set_enabled(bool(value))
		"set_music_volume": radio.set_music_volume(value)
		"set_play_mode": radio.set_play_mode(value)

func _unhandled_key_input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_ESCAPE: return
	if current_view not in ["HOME","SETTINGS"] or transitioning or _menu_closing: return
	if menu_boot_pending or menu_boot_failed or get_node_or_null("MenuConfirmation")!=null: return
	get_viewport().set_input_as_handled()
	if current_view=="SETTINGS": _navigate_view("HOME")
	else: _quit_prompt()
