extends RefCounted

## Power, boot and cursor control for the physical workstation.
const Desk := preload("res://apartment_preview/room/desk.gd")
const Remote:=preload("res://apartment_preview/room/rgb_remote.gd")
const BUTTON := Vector3(.611,.2615,.509)
const BOOT_SECONDS := 2.45
const PUSH := .060
const HOLD := .087
const RELEASE := .180
const POWER_LEDS := ["case_led","lcd_led","keyboard_led","drive_led","hdd"]
const INPUT_LAYERS := ["Firmware","Starting","Desktop","Meter","Cursor"]

var boot_rate:=1.0
var state := "off"
var working := false
var overlay := false
var _room: Node3D
var _desk: Desk
var _light: Node
var _age := 0.0
var _press := RELEASE
var _output := -1.0
var _leds := {}
var _parts := {}
var remote:Remote

func fit(host: Node3D, desk: Desk) -> void:
	_room = host
	_desk = desk
	_parts = desk.moving_parts
	remote=_parts.get("RGBRemote")
	if remote:remote.changed.connect(_sync_rgb)
	const SPEED:=[0.,1.,1.5,2.,3.]
	boot_rate=1.+.21*SPEED[desk.gear.get("ssd",0)]+.09*SPEED[desk.gear.get("cpu",0)]
	for id in POWER_LEDS+["display","post","start","meter_ink"]:
		_leds[id] = _desk.mats.get_surface(id)
	_off()

func _lamp_room() -> Node:
	if not is_instance_valid(_light):
		var node:Node=_room.get_parent()
		while node!=null:
			_light=node.get_node_or_null("Lighting")
			if is_instance_valid(_light):break
			node=node.get_parent()
	return _light

func _output_level(value: float) -> void:
	if _output==value: return
	_output=value
	var lamp := _lamp_room()
	if lamp and lamp.has_method("set_monitor_output"):
		lamp.call("set_monitor_output",value)

func _led(id: String, strength: float) -> void:
	var mat := _leds[id] as StandardMaterial3D
	if mat.emission_energy_multiplier!=strength:
		mat.emission_energy_multiplier=strength

func _lighting(enabled:bool) -> void:
	if remote:remote.powered=enabled
	_apply_rgb(enabled and (not remote or remote.enabled))
	_glass_reflection(false)
	if _parts.has("Portrait"):_parts.Portrait.visible=false

func _sync_rgb() -> void:
	_apply_rgb(remote.powered and remote.enabled)

# Never touch the LCD, desktop, fan motors or task lamp from the remote.
func _apply_rgb(enabled:bool) -> void:
	_desk.mats.power_lights(enabled)
	for key in ["CaseGlow","CaseLight","EdgeLights","DeskWash","Underlight","BiasLight"]:
		if _parts.has(key):_parts[key].visible=enabled

func _off() -> void:
	_lighting(false)
	state = "off"
	working = false
	overlay = false
	for layer in INPUT_LAYERS:
		_parts[layer].visible=false
	for id: String in _leds:
		_led(id,0.)
	_output_level(0.)

func set_browser_texture(texture:Texture2D) -> void:
	var lcd:=_leds.display as StandardMaterial3D
	lcd.albedo_texture=texture
	lcd.emission_texture=texture
	if _desk.gear.get("case")==1 and _desk.gear.get("monitor")==1:
		var pane:=_desk.mats.finish_material("starter_smoke") as ShaderMaterial
		pane.set_shader_parameter("browser",texture)

func set_side_texture(texture:Texture2D) -> void:
	if _parts.has("Portrait"):
		_desk.mats.get_surface("browser_side").albedo_texture=texture

func _glass_reflection(visible:bool) -> void:
	if _desk.gear.get("case")!=1 or _desk.gear.get("monitor")!=1:return
	var pane:=_desk.mats.finish_material("starter_smoke") as ShaderMaterial
	pane.set_shader_parameter("screen_lit",float(visible))

func set_working(value: bool) -> void:
	working = value and state=="on"
	_parts["Cursor"].visible=working and not overlay
	if not working and state=="on": _led("hdd",.0)

func set_overlay(active: bool) -> void:
	# A work overlay owns its own pointer. Never leave a second arrow
	# on the physical LCD beneath it or after an interrupted return.
	overlay = active and state=="on"
	_parts["Cursor"].visible = working and not overlay

func activity(value: float) -> void:
	if working: _led("hdd",1.94*clampf(value,0.,1.))

func push_switch() -> bool:
	if _press<RELEASE: return false
	_press=.0
	power(state=="off")
	return true

func power(enabled: bool) -> void:
	if enabled==(state!="off"): return
	_age=0.
	var lamp := _lamp_room()
	if lamp and lamp.has_method("set_pc_power"):
		lamp.call("set_pc_power",enabled)
	if enabled:
		state="boot"
		_lighting(true)
		_led("case_led",1.55)
		_boot_frame(0.)
	else:
		_off()

func ticking() -> bool:
	return _press<RELEASE or state=="boot"

func advance(delta: float) -> void:
	if _press<RELEASE:
		_press=minf(_press+delta,RELEASE)
		var weight := smoothstep(.0,PUSH,_press)*(1.-smoothstep(HOLD,RELEASE,_press))
		_parts["PowerSwitch"].position=Vector3.LEFT*(.003*weight)
	if state!="boot": return
	_age+=delta*boot_rate
	if _age+.00001>=BOOT_SECONDS:
		state="on"
		_parts["Firmware"].visible=false
		_parts["Starting"].visible=false
		_parts["Meter"].visible=false
		_parts["Desktop"].visible=true
		_glass_reflection(true)
		if _parts.has("Portrait"):_parts.Portrait.visible=true
		_parts["Cursor"].visible=false
		_screen("display",1.13,1.,Color.WHITE)
		_screen("post",.0,.0,Color.WHITE)
		_screen("start",.0,.0,Color.WHITE)
		_led("meter_ink",.0)
		_led("keyboard_led",1.12)
		_led("drive_led",0.)
		_led("lcd_led",1.26)
		_led("hdd",0.)
		_output_level(1.)
	else:
		_boot_frame(_age)

func _screen(id: String,energy: float,coverage: float,temperature:Color) -> void:
	# Gradual rise of the cold-cathode backlight: the printed diffuse
	# desktop must not pop into view just because its layer becomes visible.
	# Use the same browser image through the WORK handoff.
	var mat := _leds[id] as StandardMaterial3D
	var tint := .220*coverage
	mat.albedo_color = Color(tint,tint,tint)
	mat.emission = temperature
	_led(id,energy)

func _pulse(at: float, start: float, end: float) -> float:
	return smoothstep(start,start+.025,at)*(1.-smoothstep(end-.034,end,at))

func _boot_frame(t: float) -> void:
	# CRT-era POST, a very brief loss of sync and the OS splash. All are
	# authored textures on the physical LCD. There is no overlay or timer HUD.
	var post := smoothstep(.27,.40,t)*(1.-smoothstep(.88,.96,t))
	var run := smoothstep(.99,1.10,t)*(1.-smoothstep(1.95,2.105,t))
	var wallpaper := smoothstep(2.115,BOOT_SECONDS,t)
	_parts["Firmware"].visible=post>.001
	_parts["Starting"].visible=run>.001
	_parts["Meter"].visible=run>.001
	_parts["Desktop"].visible=wallpaper>.001
	_parts["Meter"].position=Vector3(0,0,lerpf(.022,-.022,smoothstep(1.05,2.,t)))
	var ccfl := Color("f4e3e1").lerp(Color.WHITE,smoothstep(.33,1.77,t))
	_screen("post",post*1.17,post,ccfl)
	_screen("start",run*1.21,run,ccfl)
	_led("meter_ink",run*1.38)
	_screen("display",wallpaper*1.13,wallpaper,Color.WHITE)
	_led("drive_led",_pulse(t,.055,.284)*1.03)
	_led("lcd_led",smoothstep(.190,.316,t)*1.26)
	_led("keyboard_led",maxf(_pulse(t,.119,.242),smoothstep(.852,.93,t))*1.12)
	var disk := _pulse(t,.06,.215)+_pulse(t,.46,.551)+_pulse(t,.67,.842)
	disk += _pulse(t,.969,1.165)+_pulse(t,1.244,1.387)+_pulse(t,1.446,1.503)
	disk += _pulse(t,1.549,1.774)+_pulse(t,1.941,2.073)+_pulse(t,2.15,2.397)
	_led("hdd",disk*1.68)
	_output_level(.084*post+.132*run+wallpaper)
