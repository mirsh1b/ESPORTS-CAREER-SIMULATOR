extends RefCounted
const NeutralPalette = preload("res://scripts/ui_neutral_palette.gd")
const SiteArt = preload("res://scripts/esports_site_art.gd")

# FACEIT matchmaking visual components. All actions and validation stay in
# their existing gameplay controllers; no timers or simulation work here.
const FORMAT = preload("res://scripts/match_score_rules.gd")
const ART = preload("res://scripts/faceit/client_art.gdshader")
enum Treatment { MAP, LOBBY, ACCOUNT, PLAYER, BACKDROP }

static func artwork(rect: TextureRect, treatment: Treatment, radius: float=9.0) -> void:
	var material := ShaderMaterial.new()
	material.shader=ART
	material.set_shader_parameter("treatment",treatment)
	material.set_shader_parameter("radius",radius)
	rect.stretch_mode=TextureRect.STRETCH_SCALE
	rect.material=material
	var sync := func(): material.set_shader_parameter("bounds",rect.size.max(Vector2.ONE))
	rect.resized.connect(sync)
	sync.call()

const GLYPHS := {
	"stack":"M2 7l10-5 10 5-10 5zM2 12l10 5 10-5M2 17l10 5 10-5",
	"invite":"M3 20v-1a6 5 0 0 1 12 0v1M9 4a3.5 3.5 0 1 0 .1 0M19 6v8M15 10h8",
	"history":"M3 10a9 9 0 1 1 1 7M3 4v6h6M12 7v5l3 2",
	"shield":"M12 2l8 3v7q0 6-8 10-8-4-8-10V5zM8 12l3 3 5-6",
	"users":"M15 20v-1a6 5 0 0 0-12 0v1M9 4a3.5 3.5 0 1 0 .1 0M16 5a3 3 0 0 1 0 6M18 14q4 1 4 6",
	"wallet":"M20 9V6H5a2 2 0 0 1 0-4h12v4M3 4v15q0 2 2 2h15v-5M21 11h-5a2 2 0 0 0 0 5h5z",
	"map":"M3 6l6-3 6 3 6-3v15l-6 3-6-3-6 3zM9 3v15M15 6v15",
	"wave":"M2 12h5l3-9 4 18 3-9h5",
	"bars":"M4 20v-5m5 5V9m5 11V5m5 15V2",
	"aim":"M20 12a8 8 0 1 0-16 0 8 8 0 1 0 16 0M12 1v6m0 10v6M1 12h6m10 0h6"
}
static var _glyphs := {}

static func glyph(key: String) -> Texture2D:
	if not _glyphs.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>'%GLYPHS[key]
		var image := Image.new()
		if image.load_svg_from_string(svg)!=OK: return null
		_glyphs[key]=ImageTexture.create_from_image(image)
	return _glyphs[key]

static func tool_icon(button: Button, key: String) -> void:
	button.icon=glyph(key)
	button.expand_icon=true
	button.add_theme_constant_override("icon_max_width",20)
	button.add_theme_constant_override("h_separation",9)
	button.add_theme_color_override("icon_normal_color",Color("#adb0ba"))
	button.add_theme_color_override("icon_hover_color",ORANGE)

static func heading(label: Label,key: String) -> void:
	var icon := glyph(key)
	var inset := StyleBoxEmpty.new()
	inset.content_margin_left=36
	label.add_theme_stylebox_override("normal",inset)
	label.draw.connect(func():
		label.draw_texture_rect(icon,Rect2(0,(label.size.y-24)/2,24,24),false,Color("#ff6927"))
	)

const ORANGE:=Color("#ff5500")
const INK:=Color("#f3f3f3")
const MUTED:=Color("#b3b3b3")
static var _invite: Texture2D
static var _found_chime: AudioStreamWAV

static func skin(fill: Color,edge: Color,radius: int=8,pad: int=8,accent: bool=false) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=NeutralPalette.faceit_surface(fill)
	s.border_color=NeutralPalette.faceit_surface(edge)
	s.set_border_width_all(1)
	if accent: s.border_width_top=3
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

static func surface(body: VBoxContainer,accent: bool=false) -> void:
	var margin:=body.get_parent() as MarginContainer
	if margin==null: return
	var panel:=margin.get_parent() as PanelContainer
	if panel==null: return
	panel.add_theme_stylebox_override("panel",skin(Color("#1e1e1e") if accent else Color("#222222"),Color("#b06743") if accent else Color("#464646"),8,0,accent))
	for side in ["top","bottom","left","right"]: margin.add_theme_constant_override("margin_"+side,11)
	body.add_theme_constant_override("separation",8)

# Use the compact layout in small windows and keep the search action pinned.
static func roomy(ui) -> bool:
	var size: Vector2 = ui.get_viewport_rect().size
	return size.x >= 1500 and size.y >= 1000

# Margin containers may be wider after the browser sidebar changes.
# Recenter both the pinned banner and the scrollable body on resize.
static func center(panel: MarginContainer, target: int, minimum: int) -> void:
	var resize := func():
		var side := maxi(minimum,int((panel.size.x-target)/2.0))
		for edge in ["margin_left","margin_right"]:
			if panel.get_theme_constant(edge)!=side: panel.add_theme_constant_override(edge,side)
	panel.resized.connect(resize)
	resize.call()

static func lobby_surface(body: VBoxContainer, spacious: bool) -> void:
	var margin := body.get_parent() as MarginContainer
	var frame := margin.get_parent() as PanelContainer
	var style := skin(Color("#191c22"),Color("#343944"),9,0)
	style.set_corner_radius_all(12)
	style.set_meta("lobby_surface",true)
	style.bg_color = Color("#1a1b1f")
	style.border_color = Color("#2e3036")
	style.shadow_color=Color("#00000024")
	style.shadow_size=5
	style.shadow_offset=Vector2(0,3)
	frame.add_theme_stylebox_override("panel",style)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,24 if spacious else 10)
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,28 if spacious else 12)
	body.add_theme_constant_override("separation",20 if spacious else 8)

static func lobby_banner(body: VBoxContainer, photo: Texture2D) -> void:
	var frame := body.get_parent().get_parent() as PanelContainer
	var image := TextureRect.new()
	image.name = "FaceitLobbyArtwork"
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture = photo
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(image)
	frame.move_child(image,0)
	artwork(image,Treatment.LOBBY,12)
	frame.clip_contents=true

static func cta(button: Button,searching: bool) -> void:
	var fill:=Color("#352329") if searching else Color("#ff641d")
	button.add_theme_font_override("font",SiteArt.BOLD)
	var edge:=Color("#a45665") if searching else fill.lightened(0.10)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var s:=skin(fill,edge,8,8)
		if state in ["normal","hover"]:
			s.shadow_size=7
			s.shadow_color=Color("#00000035")
			s.shadow_offset=Vector2(0,3)
		if state=="hover": s.bg_color=fill.lightened(0.13)
		elif state=="pressed": s.bg_color=fill.darkened(0.16)
		elif state=="disabled":
			s.bg_color=Color("#242424")
			s.border_color=Color("#484848")
		elif state=="focus":
			s.draw_center=false
			s.border_color=Color("#ffca9e")
			s.set_border_width_all(2)
		button.add_theme_stylebox_override(state,s)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		button.add_theme_color_override(state,INK if searching else Color("#17100a"))
	button.add_theme_color_override("font_disabled_color",Color("#929292"))

# Search telemetry is presentation only. Values are supplied by the
# controller after each settled world step; no extra matchmaking pass.
static func _search_metric(ui, grid: GridContainer, caption: String, tint: Color, node_name: String) -> Label:
	var card := PanelContainer.new()
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var surface_style:=skin(Color("#1b1b1f"),Color("#343438"),7,9)
	surface_style.set_meta("lobby_surface",true)
	surface_style.border_width_left=1
	card.add_theme_stylebox_override("panel",surface_style)
	grid.add_child(card)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",3)
	card.add_child(body)
	var heading: Label=ui._label(caption,14,MUTED,true)
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(heading)
	var value: Label=ui._label("—",23,tint,true)
	value.name=node_name
	value.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(value)
	return value

static func search_console(ui, parent: Control, compact: bool=false) -> Dictionary:
	var ru: bool=ui.ui_language=="ru"
	var root := VBoxContainer.new()
	root.name="FaceitSearchConsole"
	root.add_theme_constant_override("separation",3 if compact else 8)
	parent.add_child(root)
	var header := HBoxContainer.new()
	root.add_child(header)
	var live: Label=ui._label("●  LIVE / "+("МИР АКТИВЕН" if ru else "WORLD ACTIVE"),12,Color("#91e6ad"),true)
	live.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	live.name="FaceitSearchLive"
	header.add_child(live)
	var activity:=HBoxContainer.new()
	activity.alignment=BoxContainer.ALIGNMENT_CENTER
	activity.mouse_filter=Control.MOUSE_FILTER_IGNORE
	activity.add_theme_constant_override("separation",4)
	header.add_child(activity)
	var dots: Array[ColorRect]=[]
	for i in range(3):
		var dot:=ColorRect.new()
		dot.color=ORANGE
		dot.custom_minimum_size=Vector2(7,7)
		dot.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		dot.mouse_filter=Control.MOUSE_FILTER_IGNORE
		activity.add_child(dot)
		dots.append(dot)
	var speed: Label=ui._label("×1",14,ORANGE,true)
	speed.name="FaceitSearchSpeed"
	header.add_child(speed)
	var grid := GridContainer.new()
	grid.columns=4 if compact else 2
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	root.add_child(grid)
	var elapsed := _search_metric(ui,grid,"◷  В ОЧЕРЕДИ, МИН" if ru else "◷  WAIT, MIN",Color("#ffad77"),"FaceitSearchElapsed")
	var radius := _search_metric(ui,grid,"◇  ДИАПАЗОН ELO" if ru else "◇  ELO RANGE",ORANGE,"FaceitSearchRadius")
	var queued := _search_metric(ui,grid,"◉  NPC ИЩУТ" if ru else "◉  NPCS QUEUED",INK,"FaceitSearchQueued")
	var compatible := _search_metric(ui,grid,"✓  ПОДХОДЯТ ПО ELO" if ru else "✓  RATING COMPATIBLE",Color("#79e4b2"),"FaceitSearchCompatible")
	var slots_panel:=PanelContainer.new()
	slots_panel.add_theme_stylebox_override("panel",skin(Color("#242424"),Color("#535353"),7,4 if compact else 8))
	root.add_child(slots_panel)
	var slots_body:=VBoxContainer.new()
	slots_body.add_theme_constant_override("separation",3 if compact else 6)
	slots_panel.add_child(slots_body)
	var slots_header:=HBoxContainer.new()
	slots_body.add_child(slots_header)
	var slots_title: Label=ui._label("ПУЛ СОПЕРНИКОВ" if ru else "CANDIDATE POOL",11,MUTED,true)
	slots_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	slots_header.add_child(slots_title)
	var slots_value: Label=ui._label("—",12,INK,true)
	slots_header.add_child(slots_value)
	var slots_row:=HBoxContainer.new()
	slots_row.add_theme_constant_override("separation",4)
	slots_body.add_child(slots_row)
	var slots: Array[Panel]=[]
	for i in range(9):
		var cell:=Panel.new()
		cell.custom_minimum_size=Vector2(0,12)
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		slots_row.add_child(cell)
		slots.append(cell)
	var slot_styles: Array[StyleBoxFlat]=[
		skin(Color("#2b2b2b"),Color("#525252"),3,0),
		skin(Color("#206f55"),Color("#79e4b2"),3,0),
		skin(Color("#694723"),Color("#ffb568"),3,0),
		skin(Color("#303034"),Color("#48484f"),3,0)]
	var limit: Label=ui._label("ЛИМИТ ОЖИДАНИЯ" if ru else "SEARCH TIME LIMIT",10,MUTED,true)
	root.add_child(limit)
	var bar := ProgressBar.new()
	bar.name="FaceitSearchTimeLimit"
	bar.min_value=0.0
	bar.max_value=60.0
	bar.step=0.0
	bar.show_percentage=false
	bar.custom_minimum_size.y=7
	bar.add_theme_stylebox_override("background",skin(Color("#1d1d1d"),Color("#4c4c4c"),4,0))
	bar.add_theme_stylebox_override("fill",skin(ORANGE,ORANGE,4,0))
	root.add_child(bar)
	var hint: Label=ui._label("",12,MUTED,false)
	hint.name="FaceitSearchHint"
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)
	root.hide()
	return {"root":root,"dots":dots,"animate":bool(ui.animate_pages),"live":live,"speed":speed,"elapsed":elapsed,"radius":radius,"queued":queued,"compatible":compatible,"bar":bar,"hint":hint,"slots":slots,"slots_value":slots_value,"slot_styles":slot_styles}

static func _caption(label: Label, caption: String) -> void:
	if label.text!=caption: label.text=caption

static func _tint(label: Label, tint: Color) -> void:
	if label.get_theme_color("font_color")!=tint:
		label.add_theme_color_override("font_color",tint)

# Never read a missing metadata key with a null default: Godot logs an error.
# Node-owned tweens also stop when the console is removed from the scene tree.
static func _stop_motion(node: Node, key: StringName) -> void:
	if not node.has_meta(key): return
	var motion:=node.get_meta(key) as Tween
	if motion!=null and motion.is_valid(): motion.kill()
	node.remove_meta(key)

static func _search_activity(root: Control, dots: Array, running: bool, cancelling: bool) -> void:
	if running and root.has_meta("search_pulse"):
		var existing:=root.get_meta("search_pulse") as Tween
		if existing!=null and existing.is_valid(): return
	_stop_motion(root,"search_pulse")
	for dot in dots:
		dot.color=Color("#ffb568") if cancelling else ORANGE
		dot.modulate.a=0.25 if running else 0.8
	if not running or dots.is_empty(): return
	var pulse:=root.create_tween().set_loops()
	pulse.set_parallel(true)
	for i in range(dots.size()):
		pulse.tween_property(dots[i],"modulate:a",1.0,0.22).set_delay(float(i)*0.12).set_trans(Tween.TRANS_SINE)
	pulse.chain().tween_property(dots[0],"modulate:a",0.25,0.30).set_trans(Tween.TRANS_SINE)
	for i in range(1,dots.size()):
		pulse.parallel().tween_property(dots[i],"modulate:a",0.25,0.30).set_delay(float(i)*0.08).set_trans(Tween.TRANS_SINE)
	root.set_meta("search_pulse",pulse)

static func refresh_search_console(controls: Dictionary, data: Dictionary, ru: bool) -> void:
	var root: Control=controls.get("root") as Control
	if not is_instance_valid(root): return
	var bar: ProgressBar=controls["bar"]
	var animate:=bool(controls.get("animate",true))
	root.visible=bool(data.get("active",false))
	if not root.visible:
		_stop_motion(root,"search_pulse")
		_stop_motion(bar,"motion")
		if bar.has_meta("target"): bar.remove_meta("target")
		bar.value=0.0
		return
	var cancelling:=bool(data.get("cancelling",false))
	_search_activity(root,controls.get("dots",[]),animate and not cancelling,cancelling)
	var waited:=int(data["waited"])
	var limit:=int(data["limit"])
	var radius:=int(data["radius"])
	var queued:=int(data["queued"])
	var needed:=int(data["needed"])
	var compatible:=int(data["compatible"])
	_caption(controls["live"],"●  "+("ОТМЕНА ПОИСКА" if ru else "CANCELLING") if cancelling else "●  LIVE / "+("МИР АКТИВЕН" if ru else "WORLD ACTIVE"))
	var shown_speed: float = float(data.get("speed",1.0))
	_caption(controls["speed"],"MAX" if is_zero_approx(shown_speed) else "×%d"%int(shown_speed))
	_caption(controls["elapsed"],"%02d / %02d"%[waited,limit])
	_caption(controls["radius"],"±%d"%radius if radius>=0 and radius<999999 else ("ЛЮБОЙ" if ru else "OPEN") if radius>=999999 else "—")
	_caption(controls["queued"],str(queued))
	var age:=int(data.get("sample_age",0))
	var declined:=int(data.get("declined",0))
	_caption(controls["compatible"],"%d / %d"%[compatible,needed] if compatible>=0 else "Проверка…")
	var hint: String
	if cancelling:
		hint="Завершаем текущий шаг мира." if ru else "Settling the current world step."
	elif declined>0:
		hint="Матч отклонили: %d NPC. Проверяем новый состав."%declined
	elif queued<needed:
		hint=("Не хватает минимум %d NPC · проверка прибытий через %d мин." if ru else "At least %d NPCs missing · arrivals checked in %d min.")%[needed-queued,int(data["arrival"])]
	elif compatible<0:
		hint="Состав очереди меняется. Ждём проверку совместимости по ELO."
	elif compatible<needed:
		hint="Ждём игроков подходящего рейтинга." if ru else "Waiting for rating-compatible players."
	else:
		hint="Подбор состава и принятие приглашений." if ru else "Assembling teams and checking invitations."
	if age>0 and compatible>=0 and not cancelling: hint="Проверка %d мин. назад · "%age+hint
	_caption(controls["hint"],hint)
	var state_ink:=Color("#ffb568") if cancelling or queued<needed or (compatible>=0 and compatible<needed) else Color("#79e4b2") if compatible>=needed else Color("#b3b3b3")
	var compatible_label: Label=controls["compatible"]
	var live_label: Label=controls["live"]
	var hint_label: Label=controls["hint"]
	_tint(compatible_label,state_ink)
	_tint(hint_label,state_ink)
	_tint(live_label,Color("#ffb568") if cancelling else Color("#79e4b2"))
	_caption(controls["slots_value"],("%d / %d" %[mini(compatible,needed),needed]) if compatible>=0 else "Нужно: %d"%needed)
	var slots: Array=controls["slots"]
	var styles: Array=controls["slot_styles"]
	for i in range(slots.size()):
		var cell: Panel=slots[i]
		cell.visible=i<needed
		if not cell.visible: continue
		# This is a count of eligible candidates, never a reserved lobby.
		var state:=3 if compatible<0 else 1 if i<compatible else 2 if queued<needed else 0
		if int(cell.get_meta("pool_state",-1))!=state:
			cell.add_theme_stylebox_override("panel",styles[state])
			cell.set_meta("pool_state",state)
	bar.max_value=float(maxi(1,limit))
	var target:=clampi(waited,0,maxi(0,limit))
	var first:=not bar.has_meta("target")
	if first or int(bar.get_meta("target",-1))!=target or not animate or cancelling:
		_stop_motion(bar,"motion")
		bar.set_meta("target",target)
		# Rebuilding the page must not restart or fake the settled wait.
		if first or not animate or cancelling or target<float(bar.value):
			bar.value=float(target)
		else:
			var motion:=bar.create_tween()
			motion.tween_property(bar,"value",float(target),0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			bar.set_meta("motion",motion)

# Original synthesized notification: three rising notes, a bass impact and
# harmonic tail. Independent of music, assets and gameplay random numbers.
static func _match_found_chime() -> AudioStreamWAV:
	if _found_chime!=null: return _found_chime
	const RATE:=24000
	var samples:=PackedByteArray()
	var count:=roundi(RATE*0.96)
	samples.resize(count*2)
	var starts: Array[float]=[0.0,0.14,0.30]
	var lengths: Array[float]=[0.24,0.27,0.65]
	var notes: Array[float]=[440.0,587.33,783.99]
	for i in range(count):
		var t:=float(i)/RATE
		var signal_value:=0.0
		for j in range(notes.size()):
			var age:=t-starts[j]
			if age<0.0 or age>=lengths[j]: continue
			var envelope:=minf(age/0.012,1.0)*pow(1.0-age/lengths[j],1.7)
			var phase:=TAU*notes[j]*age
			signal_value+=envelope*(sin(phase)*0.24+sin(phase*2.0)*0.055+sin(phase*3.0)*0.025)
		var impact:=minf(t/0.008,1.0)*exp(-t*16.0)
		signal_value+=sin(TAU*(95.0*t-22.0*t*t))*impact*0.24
		samples.encode_s16(i*2,roundi(clampf(signal_value,-0.9,0.9)*32767.0))
	_found_chime=AudioStreamWAV.new()
	_found_chime.format=AudioStreamWAV.FORMAT_16_BITS
	_found_chime.mix_rate=RATE
	_found_chime.data=samples
	return _found_chime

# Optional user-provided recording. Keep it outside saves and the launcher
# installation; no network request or third-party download during matchmaking.
const MATCH_FOUND_CUSTOM_PATH := "user://faceit-match-found.mp3"
const MATCH_FOUND_PACKAGED_PATH := "res://assets/audio/faceit-match-found.mp3"

static func _match_found_stream() -> AudioStream:
	if FileAccess.file_exists(MATCH_FOUND_CUSTOM_PATH):
		var file:=FileAccess.open(MATCH_FOUND_CUSTOM_PATH,FileAccess.READ)
		if file!=null:
			var size:=file.get_length()
			if size>0 and size<=5*1024*1024:
				var bytes:=file.get_buffer(size)
				var custom:=AudioStreamMP3.load_from_buffer(bytes)
				if custom!=null: return custom
	if ResourceLoader.exists(MATCH_FOUND_PACKAGED_PATH,"AudioStream"):
		var packaged:=ResourceLoader.load(MATCH_FOUND_PACKAGED_PATH,"AudioStream") as AudioStream
		if packaged!=null: return packaged
	return _match_found_chime()

# Fade linear amplitude rather than dB, preserving the recording's attack
# while avoiding an audible cut when the acceptance window closes.
const FOUND_VOLUME_DB := -5.0
const FOUND_FADE_IN := 0.18
const FOUND_FADE_OUT := 0.45
const FOUND_TAIL := 0.55

static func _found_gain(player: AudioStreamPlayer, gain: float) -> void:
	player.volume_db=linear_to_db(maxf(gain,0.0001))

static func stop_match_found(host: Node) -> void:
	var player:=host.get_node_or_null("FaceitMatchFoundAudio") as AudioStreamPlayer
	if player==null or player.is_queued_for_deletion(): return
	if player.has_meta("closing"): return
	player.set_meta("closing",true)
	_stop_motion(player,"envelope")
	if not player.playing:
		player.queue_free()
		return
	var release:=player.create_tween()
	release.tween_method(func(gain: float): _found_gain(player,gain),db_to_linear(player.volume_db),0.0,FOUND_FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	release.tween_callback(player.stop)
	release.tween_callback(player.queue_free)
	player.set_meta("envelope",release)

static func play_match_found(host: Node) -> void:
	if DisplayServer.get_name()=="headless" or not host.is_inside_tree(): return
	# A fresh offer replaces a previous alert, including one still fading out.
	var previous:=host.get_node_or_null("FaceitMatchFoundAudio") as AudioStreamPlayer
	if previous!=null:
		_stop_motion(previous,"envelope")
		previous.stop()
		host.remove_child(previous)
		previous.queue_free()
	if AudioServer.is_bus_mute(0) or AudioServer.get_bus_volume_db(0)<=-79.0: return
	var player:=AudioStreamPlayer.new()
	player.name="FaceitMatchFoundAudio"
	player.bus=&"Master"
	player.stream=_match_found_stream()
	player.volume_db=-80.0
	host.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	var peak:=db_to_linear(FOUND_VOLUME_DB)
	var duration:=player.stream.get_length()
	var attack:=minf(FOUND_FADE_IN,duration*0.25) if duration>0.0 else FOUND_FADE_IN
	var tail:=minf(FOUND_TAIL,duration*0.40)
	var envelope:=player.create_tween()
	envelope.tween_method(func(gain: float): _found_gain(player,gain),0.0,peak,attack).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if duration>0.0:
		envelope.tween_interval(maxf(0.0,duration-attack-tail))
		envelope.tween_method(func(gain: float): _found_gain(player,gain),peak,0.0,tail).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	player.set_meta("envelope",envelope)

static func animate_match_offer(frame: PanelContainer) -> void:
	var style:=frame.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if style==null: return
	var resting:=style.border_color
	style.border_color=ORANGE.lightened(0.35)
	frame.add_theme_stylebox_override("panel",style)
	frame.modulate.a=0.72
	var motion:=frame.create_tween().set_parallel(true)
	motion.tween_property(frame,"modulate:a",1.0,0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(style,"border_color",resting,0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func _transition_label(parent: Control, caption: String, font_size: int, tint: Color) -> Label:
	var label:=Label.new()
	label.text=caption
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label

# The real lobby already exists. This non-interactive transition never delays
# the lobby controller, changes game time or intercepts clicks.
static func animate_lobby_entry(host: Control, map_name: String, ru: bool) -> void:
	var prior:=host.get_node_or_null("FaceitLobbyTransition")
	if prior!=null:
		host.remove_child(prior)
		prior.queue_free()
	var layer:=CanvasLayer.new()
	layer.name="FaceitLobbyTransition"
	layer.layer=90
	host.add_child(layer)
	var veil:=ColorRect.new()
	veil.color=Color(0.045,0.045,0.045,0.92)
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel:=PanelContainer.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",skin(Color("#202020"),ORANGE,8,22,true))
	center.add_child(panel)
	var content:=VBoxContainer.new()
	content.mouse_filter=Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation",8)
	panel.add_child(content)
	_transition_label(content,"FACEIT  /  CS2  /  5V5",13,ORANGE)
	_transition_label(content,"ЛОББИ ГОТОВО" if ru else "LOBBY READY",32,INK)
	if not map_name.is_empty():
		_transition_label(content,map_name.to_upper(),18,Color("#ffad77"))
	_transition_label(content,"СОГЛАСУЙ ПОЗИЦИИ" if ru else "AGREE YOUR POSITIONS",12,MUTED)
	var line:=ColorRect.new()
	line.color=ORANGE
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y=3
	content.add_child(line)
	panel.modulate.a=0.25
	var motion:=layer.create_tween()
	motion.tween_property(panel,"modulate:a",1.0,0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_interval(0.16)
	motion.tween_property(veil,"modulate:a",0.0,0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.tween_callback(layer.queue_free)

# Full-width portrait; art and border never intercept the profile click.
static func player_field(tile: Control, portrait_image: Texture2D) -> void:
	var field := TextureRect.new()
	field.texture=portrait_image
	field.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	field.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tile.add_child(field)
	artwork(field,Treatment.PLAYER,8)

static func portrait(parent: Control,texture: Texture2D,min_height: float,action: Callable,own: bool,caption: String) -> Button:
	var button:=Button.new()
	button.name="FaceitPartyPortrait"
	button.custom_minimum_size=Vector2(min_height,min_height)
	button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	button.clip_contents=true
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.tooltip_text=caption
	button.pressed.connect(action)
	for state in ["normal","hover","pressed","disabled","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	parent.add_child(button)
	# Keep the face visible on wide cards without stretching the image.
	var crop:=AspectRatioContainer.new()
	crop.ratio=float(texture.get_width())/maxf(1.0,texture.get_height()) if texture!=null else 1.0
	crop.stretch_mode=AspectRatioContainer.STRETCH_COVER
	crop.alignment_vertical=AspectRatioContainer.ALIGNMENT_BEGIN
	crop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(crop)
	crop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image(crop,texture)
	var frame:=Panel.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var paint:=func(active: bool):
		var outline:=skin(Color.TRANSPARENT,ORANGE if active else Color("#365155") if own else Color("#595959"),5,0)
		outline.draw_center=false
		outline.set_border_width_all(2 if active or own else 1)
		frame.add_theme_stylebox_override("panel",outline)
	button.mouse_entered.connect(func(): paint.call(true))
	button.mouse_exited.connect(func(): paint.call(button.has_focus()))
	button.focus_entered.connect(func(): paint.call(true))
	button.focus_exited.connect(func(): paint.call(button.is_hovered()))
	paint.call(false)
	return button

static func invite_icon() -> Texture2D:
	if _invite!=null: return _invite
	var svg: String='<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64"><circle cx="32" cy="32" r="30" fill="#27282e" stroke="#383a42"/><path d="M20 32H44M32 20V44" fill="none" stroke="white" stroke-width="2.5" stroke-linecap="round"/></svg>'
	var image:=Image.new()
	if image.load_svg_from_string(svg)==OK: _invite=ImageTexture.create_from_image(image)
	return _invite

static func _image(parent: Control,texture: Texture2D) -> TextureRect:
	var rect:=TextureRect.new()
	rect.texture=texture
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect

static func map_card(parent: Control,map_name: String,texture: Texture2D,action: Callable,ru: bool,compact: bool=false) -> Button:
	var button:=Button.new()
	button.name="FaceitMap_"+map_name
	button.set_meta("map_name",map_name)
	button.custom_minimum_size=Vector2(100,86) if compact else Vector2(105,152)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.toggle_mode=true
	button.clip_contents=true
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.tooltip_text=("Предпочесть карту " if ru else "Prefer map ")+map_name
	button.pressed.connect(action)
	for state in ["normal","hover","pressed","disabled","hover_pressed","focus"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	parent.add_child(button)
	var picture:=_image(button,texture)
	button.set_meta("picture",picture)
	artwork(picture,Treatment.MAP)
	var frame:=Panel.new()
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.set_meta("frame",frame)
	var name_label:=Label.new()
	name_label.text=map_name.capitalize() if compact else map_name
	name_label.add_theme_font_override("font",SiteArt.BOLD)
	name_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size",21 if compact else 19)
	name_label.add_theme_color_override("font_color",INK)
	button.add_child(name_label)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_label.offset_left=17 if compact else 12
	name_label.offset_top=-51 if compact else -62
	name_label.offset_bottom=-16 if compact else -31
	var tag:=Label.new()
	tag.name="MapPreference"
	tag.visible=not compact
	tag.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	tag.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size",15)
	button.add_child(tag)
	tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tag.offset_left=12
	tag.offset_top=-31
	tag.offset_bottom=-7
	button.set_meta("tag",tag)
	var check := Label.new()
	check.name="SelectedMapCheck"
	check.mouse_filter=Control.MOUSE_FILTER_IGNORE
	check.text="✓"
	check.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	check.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	check.add_theme_color_override("font_color",Color("#111215"))
	check.add_theme_font_size_override("font_size",19)
	check.add_theme_stylebox_override("normal",skin(Color("#ff671e"),ORANGE,16,0))
	button.add_child(check)
	check.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	check.offset_left=-43
	check.offset_right=-11
	check.offset_top=10
	check.offset_bottom=42
	button.set_meta("ru",ru)
	button.mouse_entered.connect(func(): paint_map(button,button.button_pressed))
	button.mouse_exited.connect(func(): paint_map(button,button.button_pressed,false))
	button.focus_entered.connect(func(): paint_map(button,button.button_pressed))
	button.focus_exited.connect(func(): paint_map(button,button.button_pressed))
	paint_map(button,false)
	return button

static func paint_map(button: Button,selected: bool,allow_hover: bool=true) -> void:
	var hover:=allow_hover and button.is_hovered() and not button.disabled
	var emphasis:=selected or hover or button.has_focus()
	var outline:=skin(Color.TRANSPARENT,ORANGE if emphasis else Color("#ffffff14"),9,0)
	outline.draw_center=false
	outline.set_border_width_all(2 if emphasis else 1)
	if selected: outline.set_border_width_all(3)
	var frame:=button.get_meta("frame") as Panel
	frame.add_theme_stylebox_override("panel",outline)
	var picture:=button.get_meta("picture") as TextureRect
	picture.modulate=Color(1.0,1.0,1.0,0.72) if button.disabled else Color.WHITE if hover or selected else Color(0.76,0.76,0.76,1.0)
	var tag:=button.get_meta("tag") as Label
	var ru:=bool(button.get_meta("ru",true))
	button.get_node("SelectedMapCheck").visible=selected
	tag.text=("Выбрана" if ru else "✓ SELECTED") if selected else ("ВЫБРАТЬ" if ru else "SELECT")
	tag.add_theme_color_override("font_color",Color("#ffb187") if selected else MUTED)
