extends "res://apartment_preview/room/kit.gd"

const TowerVisuals := preload("res://apartment_preview/modules/tower_realism/tower_visuals.gd")
## Local X is the user's right; Z is the depth from the wall toward the chair.
## A 17-inch, 5:4 LCD, veneered chipboard, mismatched second-hand PC parts.
const Upgrades=preload("res://apartment_preview/room/setup_art.gd")
var gear:Dictionary={}
var curved:Upgrades.Curved
const Tower:=preload("res://apartment_preview/tiers/high/pc/tower.gd")
var tower:Tower
var top_case:=false
const Keymap := preload("res://apartment_preview/room/keymap.gd")
const InputAssets := preload("res://apartment_preview/room/input_assets.gd")
const CHARCOAL := Color("292b2d")
const WIRE := Color("272625")
const CREAM := Color("ccc4a6")
const PAPER := Color("dfd6bf")
const BRASS := Color("b6975c")
const TABLE := 0.755
const DESK_POSE := Vector3(.04, 0, 1.075)

const INPUT_KEYS := ["W","A","S","D"]
const KEY_AXIS := Vector3(-.049,-.9988,0)
const HINGE_Z := .004
var _button_axis := RIGHT
var _button_pivot := Vector3.ZERO
var _last_buttons := Vector4.ZERO
var _last_click := 0.0

const DeskArt := preload("res://apartment_preview/room/models/desk_realism.gd")
var _desk_art_before: Dictionary = {}
var _desk_art_scene: PackedScene
var _desk_art_capture := false

# Transaction boundaries wrap strictly the replaced static desk geometry. All
# collision/marker creation, RNG draws and dynamic material code still execute.
func _desk_art_begin(key: String) -> void:
	assert(not _desk_art_capture and _desk_art_scene == null)
	_desk_art_scene = DeskArt.asset(key)
	_desk_art_resume()

func _desk_art_resume() -> void:
	if _desk_art_scene == null: return
	assert(not _desk_art_capture)
	_desk_art_before = _batches
	_batches = {}
	_desk_art_capture = true

func _desk_art_pause() -> void:
	if not _desk_art_capture: return
	var shadow_batches := _batches
	_batches = _desk_art_before
	_desk_art_before = {}
	_desk_art_capture = false
	# The old mesh's AO cards remain valid because contact positions are exact.
	for id in ["ao", "ao_round"]:
		if not shadow_batches.has(id): continue
		var src: Batch = shadow_batches[id]
		var dst: Batch = _batch(id)
		var first := dst.points.size()
		dst.points.append_array(src.points)
		dst.normals.append_array(src.normals)
		dst.tangents.append_array(src.tangents)
		dst.colors.append_array(src.colors)
		dst.coords.append_array(src.coords)
		for i in src.indices: dst.indices.append(first+i)

func _desk_art_finish() -> void:
	_desk_art_pause()
	if _desk_art_scene == null: return
	var art := _desk_art_scene.instantiate() as Node3D
	assert(art != null)
	art.name = "DeskRealism"
	art.transform = _place
	root.add_child(art)
	if gear.get("desk")==4:
		_desk_art_volt(art)
	var cradle := art.find_child("PCCradle", true, false) as Node3D
	if cradle != null: cradle.visible = not top_case and not moving_parts.has("Tower")
	_desk_art_scene = null


const LEAD_ANCHOR := Vector3(.470,.761,.756)
const LEAD_PLUG := Vector3(.515,.771,.766)
var moving_parts: Dictionary = {}
var desk_light: SpotLight3D
var desk_bounce: OmniLight3D
var _stationary: Node3D
var _parts_before: Dictionary

# Use the original independently powered Volt shader on the imported composite
# surface, but feed it the new physical PBR maps. Do not replace the other
# desk surfaces or mutate the globally cached GLB/StandardMaterial3D resource.
func _desk_art_volt(art: Node3D) -> void:
	var circuit := mats.finish_material("volt_carbon") as ShaderMaterial
	for node in art.find_children("*", "MeshInstance3D", true, false):
		var item := node as MeshInstance3D
		if item.mesh == null: continue
		for i in item.mesh.get_surface_count():
			var source := item.mesh.surface_get_material(i) as StandardMaterial3D
			if source == null: continue
			var label := source.resource_name.to_lower()
			if not label.contains("carbon") or not label.contains("composite"): continue
			circuit.set_shader_parameter("use_surface_pbr", true)
			circuit.set_shader_parameter("pbr_albedo", source.albedo_texture)
			circuit.set_shader_parameter("pbr_color_factor", source.albedo_color)
			circuit.set_shader_parameter("pbr_roughness_factor", source.roughness)
			circuit.set_shader_parameter("use_roughness_map", source.roughness_texture != null)
			circuit.set_shader_parameter("pbr_roughness", source.roughness_texture)
			circuit.set_shader_parameter("roughness_channel", int(source.roughness_texture_channel))
			circuit.set_shader_parameter("use_normal_map", source.normal_enabled and source.normal_texture != null)
			circuit.set_shader_parameter("pbr_normal", source.normal_texture)
			circuit.set_shader_parameter("normal_depth", source.normal_scale)
			circuit.set_shader_parameter("pbr_metallic_factor", source.metallic)
			circuit.set_shader_parameter("use_metallic_map", source.metallic_texture != null)
			circuit.set_shader_parameter("pbr_metallic", source.metallic_texture)
			circuit.set_shader_parameter("metallic_channel", int(source.metallic_texture_channel))
			item.set_surface_override_material(i, circuit)

# Keep all static furniture batched, splitting only the physical inputs and
# the desktop cursor. Their vertices are already in the room coordinate frame.
func _moving_begin(label: String) -> void:
	assert(_stationary == null)
	_stationary = root
	root = Node3D.new()
	root.name = label
	_stationary.add_child(root)
	moving_parts[label] = root
	_parts_before = _batches
	_batches = {}

func _moving_end() -> void:
	_flush(root.name)
	_batches = _parts_before
	_parts_before = {}
	root = _stationary
	_stationary = null

func set_key_weights(weights: Vector4) -> void:
	if weights == _last_buttons: return
	for i in 4:
		if weights[i] != _last_buttons[i] and moving_parts.has(INPUT_KEYS[i]):
			moving_parts[INPUT_KEYS[i]].position = KEY_AXIS*(.0032*clampf(weights[i],0,1))
	_last_buttons = weights

func set_mouse_down(weight: float) -> void:
	var w := clampf(weight,0,1)
	if w == _last_click or not moving_parts.has("LeftClick"): return
	# Hinge under the palm, 1.4 mm travel under the pad of the index finger.
	var twist := Basis(_button_axis,-.07003*w)
	moving_parts["LeftClick"].transform = Transform3D(twist,_button_pivot-twist*_button_pivot)
	_last_click = w

func set_mouse_shift(offset: Vector3) -> void:
	if not moving_parts.has("Mouse"):
		return
	var motion := Vector3(clampf(offset.x,-.007,.007),0,clampf(offset.z,-.007,.007))
	if moving_parts["Mouse"].position == motion: return
	moving_parts["Mouse"].position = motion
	# Fix one end of the flexible lead and translate the other by exactly
	# the mouse offset. A rank-one deformation avoids rebuilding the mesh.
	var span := LEAD_PLUG-LEAD_ANCHOR
	var coeff := span/span.length_squared()
	var flex := Basis(RIGHT+motion*coeff.x,UP+motion*coeff.y,FRONT+motion*coeff.z)
	if moving_parts.has("MouseCord"):moving_parts["MouseCord"].transform = Transform3D(flex,LEAD_ANCHOR-flex*LEAD_ANCHOR)
	set_pointer_uv(Vector2(.65-motion.z*21.6,.44+motion.x*17.9))

func set_pointer_uv(uv:Vector2) -> void:
	if curved and moving_parts.has("Cursor"):
		moving_parts.Cursor.position=curved.cursor(uv)
		return
	if gear.has("monitor") and moving_parts.has("Cursor"):
		var extent:=monitor_size()
		var cursor:=uv.clamp(Vector2(.03,.04),Vector2(.94,.94))
		moving_parts.Cursor.position=Vector3(0,(.5-cursor.y)*extent.y,(.5-cursor.x)*extent.x)
		return
	if moving_parts.has("Cursor"):
		var st := uv.clamp(Vector2(.04,.04),Vector2(.94,.94))
		moving_parts["Cursor"].position = Vector3(0,(.5-st.y)*.2696,(.5-st.x)*.337)

func monitor_size() -> Vector2:
	return Upgrades.SIZES[gear.monitor]

func _fit_tower() -> void:
	if not top_case:
		_tower()
		return
	tower=Tower.new()
	tower.assemble(root,mats,"StudioTower",47803)
	moving_parts["Tower"]=tower.root
	if gear.get("case")==1:moving_parts["CaseGlow"]=tower.root.get_node("CaseGlow")
	if tower.case_light:moving_parts["CaseLight"]=tower.case_light
	moving_parts["PowerSwitch"]=tower.power_switch

func _fit_display() -> void:
	if gear.has("monitor"):Upgrades.screen(self,gear.monitor)
	else:
		_lcd()
		_cursor()

func _fit_accessories() -> void:
	var tournament:bool=gear.get("desk")==3
	if tournament and not gear.has("secondary"):
		Upgrades.Tournament.accessories(self)
		return
	if gear.has("secondary"):
		var half_width:=.276
		if gear.has("monitor"):half_width=monitor_size().x*.5
		Upgrades.Mount.secondary(self,gear.secondary,half_width)
	if gear.get("desk")==1:
		Upgrades.Starter.accessories(self)
		return
	if gear.get("desk")==2:
		Upgrades.Mono.accessories(self)
		return
	if gear.get("desk")==4:
		Upgrades.Mount.accessories(self)
		Upgrades.Volt.accessories(self)
		return
	if gear.has("secondary") or gear.get("monitor",0)>=2:
		Upgrades.Mount.accessories(self)
		if tournament or gear.get("secondary")==1:return
	else:
		_speakers()
		_lamp()
	_notes()

func _input_base_profile() -> String:
	return "starter"

func _fit_inputs() -> void:
	var keyboard_asset := InputAssets.read("keyboard", int(gear.get("keyboard", 0)), ["KeyboardStatic", "W", "A", "S", "D"], _input_base_profile())
	if keyboard_asset.is_empty():
		if gear.has("keyboard"):Upgrades.keyboard(self,gear.keyboard,Keymap.KEYS)
		else:_keyboard()
	else:
		# Separate only keyboard solids. Preserve existing animated cap nodes and their old geometry.
		var previous_batches := _batches
		_batches = {}
		if gear.has("keyboard"):Upgrades.keyboard(self,gear.keyboard,Keymap.KEYS)
		else:_keyboard()
		_flush("KeyboardStatic")
		_batches = previous_batches
		InputAssets.install(self, keyboard_asset, {"KeyboardStatic":root, "W":moving_parts.get("W"), "A":moving_parts.get("A"), "S":moving_parts.get("S"), "D":moving_parts.get("D")})
	_mouse()
	if gear.has("mouse"):Upgrades.mouse(self,gear.mouse)
	var mouse_labels := ["Mouse", "LeftClick"]
	if gear.has("mouse"):mouse_labels.append("MouseTrim")
	var mouse_asset := InputAssets.read("mouse", int(gear.get("mouse", 0)), mouse_labels, _input_base_profile())
	InputAssets.install(self, mouse_asset, {"Mouse":moving_parts.get("Mouse"), "LeftClick":moving_parts.get("LeftClick"), "MouseTrim":moving_parts.get("MouseTrim")})

func populate() -> void:
	gear=Upgrades.read(root)
	push(DESK_POSE,Basis(UP,PI*.5))
	if gear.has("desk"):Upgrades.desk(self,gear.desk)
	else:
		_desk_art_begin("00_high" if top_case else "00_low")
		_carcass()
		_desk_art_finish()
	_fit_tower()
	_fit_display()
	_fit_inputs()
	_fit_accessories()
	_wires()
	marker("LCD_center",Vector3(0,1.002,.212))
	marker("Key_cluster",Vector3(-.144,.789,.53))
	marker("Mouse_rest",Vector3(.302,.789,.525))
	pop()

func _decal(x: int,y: int,w: int,h: int) -> Rect2:
	return Rect2(float(x)/2048.0,float(y)/2048.0,float(w)/2048.0,float(h)/2048.0)

func _casing(x: int,y: int,w: int,h: int) -> Rect2:
	return Rect2(float(x+2)/2048.,float(y+2)/1536.,float(w-4)/2048.,float(h-4)/1536.)

func _hardware_label(x: int,y: int,w: int,h: int) -> Rect2:
	return Rect2(float(x+2)/1536.0,float(y+2)/1024.0,float(w-4)/1536.0,float(h-4)/1024.0)

func _carcass() -> void:
	box(Vector3(0,.736,.3475),Vector3(1.50,.038,.695),"walnut",Color("d9b891"),.0038,.91)
	# Top UV per object: the varnish polish, ring marks and rubbed corners are unique.
	panel(Vector3(0,.75517,.3475),RIGHT*1.494,FRONT*.689,"worktop")
	box(Vector3(0,.740,.6952),Vector3(1.484,.012,.0015),"walnut",Color("dac3a5"),.00066)
	box(Vector3(0,.724,.695),Vector3(1.486,.00135,.00068),"rubber",Color("57382a"))
	# Old veneer separates in irregular little islands on the rounded
	# front. The top furniture/collision plane remains exactly .75517.
	for i in 32:
		# The six D draws in their original order keep the later keyboard
		# die exactly registered to the player's contact pose.
		var chip := rng.randf_range(.0015,.018)
		var xx := rng.randf_range(-.714,.714)
		var yy := rng.randf_range(.726,.749)
		var tint := Color("bd8c62").lerp(Color("d8b68d"),rng.randf())
		var lean := rng.randf_range(-.001,.001)
		var tall := rng.randf_range(.0004,.0015)
		var rough := PackedVector3Array()
		for j in 3:
			var v := float(j)/2.
			for k in 6:
				var u := float(k)/5.
				var f := 0.21+0.79*sin(u*PI)
				var h := tall*f*(.87+.13*cos(u*18.+float(i)*.97))
				var edge := .000318*sin(.825*float(i)+19.4*u)+lean*(u-.5)
				rough.append(Vector3(xx+(u-.5)*chip,yy+(1.-2.*v)*h*.5+edge,.69617+.00006*f))
		drape(rough,6,"paper",tint)
		var inset := Vector3(xx+chip*.04,yy-tall*.17,.69628)
		panel(inset,RIGHT*(chip*.49)+UP*.00019,-UP*(tall*.14),"paper",tint.darkened(.24))
	for x in [-.706,-.412,.427,.705]:
		box(Vector3(x,.377,.34),Vector3(.023,.68,.59),"walnut",Color("e5d7c6"),.0016,1.45)
		for z in [.091,.596]:
			cylinder(Vector3(x,.003,z),Vector3(x,.041,z),.018,"rubber",Color("4a3830"),12)
			shade(Vector3(x,.0018,z),.085,.085,.38,true)
		for y in [.094,.667]:
			cylinder(Vector3(x,y,.635),Vector3(x,y,.6365),.004,"iron",Color("66513c"),9)
	box(Vector3(0,.545,.062),Vector3(.997,.299,.019),"walnut",Color("b19b7c"),.001,1.31)
	box(Vector3(-.559,.377,.056),Vector3(.294,.68,.019),"walnut",Color("b8a286"))
	box(Vector3(-.559,.369,.613),Vector3(.283,.657,.024),"rubber",Color("342821"))
	for i in 3:
		var y := .165+float(i)*.22
		var z := .641+(.009 if i==1 else 0.0)
		var c := [Color("c0b79e"),Color("e7d5bb"),WHITE][i] as Color
		box(Vector3(-.559,y,z),Vector3(.278,.212,.026),"walnut",c,.002,1.64)
		for sign_value in [-1,1]:
			var x: float = -.559+.065*sign_value
			cylinder(Vector3(x,y+.027,z+.013),Vector3(x,y+.027,z+.033),.009,"metal",BRASS,16,.006)
		box(Vector3(-.559,y+.027,z+.034),Vector3(.146,.016,.014),"enamel",Color("523b29"),.004)
		box(Vector3(-.559,y+.029,z+.0411),Vector3(.127,.002,.001),"metal",BRASS)
		if i==2:
			cylinder(Vector3(-.456,y+.022,z+.013),Vector3(-.456,y+.022,z+.017),.012,"metal",Color("c6bda8"),18)
			box(Vector3(-.456,y+.022,z+.0171),Vector3(.002,.011,.0006),"rubber",CHARCOAL)
	box(Vector3(.565,.052,.343),Vector3(.291,.025,.589),"walnut",Color("c9b8a4"),.002)
	box(Vector3(.565,.656,.355),Vector3(.281,.019,.548),"walnut",Color("ddd5be"),.003)
	box(Vector3(.567,.685,.324),Vector3(.237,.034,.318),"paper",Color("aa9067"),.002)
	box(Vector3(.567,.684,.484),Vector3(.216,.028,.002),"paper",PAPER)
	shade(Vector3(0,.00115,.353),1.68,.862,.22)
	shade(Vector3(-.559,.00165,.343),.418,.778,.41)
	shade(Vector3(.564,.00165,.343),.396,.792,.45)
	collider("Writing_surface",Vector3(0,.731,.3475),Vector3(1.50,.048,.695))
	collider("Drawers",Vector3(-.56,.354,.357),Vector3(.321,.708,.65))
	collider("System_unit_bay",Vector3(.568,.352,.339),Vector3(.30,.704,.60))
	collider("Rear_panel", Vector3(.006,.533,.072),Vector3(.819,.34,.026))

func _tower() -> void:
	# Case front faces the room, under the right pedestal. A small battered mATX case.
	var desk_root := root
	var desktop_batches := _batches
	root = Node3D.new()
	root.name = "Tower"
	desk_root.add_child(root)
	moving_parts["Tower"] = root
	_batches = {}
	push(Vector3(.566,.0645,.546))
	if not TowerVisuals.attach_legacy(root,"OldBezel",Vector3(.400,.0645,.509)):
		for x in [-.073,.073]:
			for z in [-.328,-.058]:
				cylinder(Vector3(x,0,z),Vector3(x,.019,z),.014,"rubber",CHARCOAL,12)
		box(Vector3(0,.211,-.001),Vector3(.19,.392,.034),"plastic",Color("c3baa0"),.008)
	panel(Vector3(0,.211,.01624),RIGHT*.1736,-UP*.375,"hardware",WHITE,_casing(8,8,688,1484))
	for i in range(2):
		var y := .364-.047*i
		box(Vector3(0,y,.016),Vector3(.161,.045,.009),"rubber",Color("4c4a43"),.001)
		box(Vector3(0,y,.021),Vector3(.154,.041,.005),"plastic",CREAM if i>0 else Color("626059"),.002)
		panel(Vector3(0,y,.02372),RIGHT*.149,-UP*.036,"hardware",WHITE,_casing(716+i*408,1424,396,99))
		if i == 0: _drawer(y)
	_front_io()
	# Recess, brushed bezel and a separately sprung power cap. The pivot
	# coordinates are shared with the seated player's index fingertip.
	var power := Vector3(0,.197,.016)
	cylinder(power,power+FRONT*.004,.023,"rubber",Color("3c3934"),32)
	ring(power+FRONT*.004,FRONT,.0208,.0018,"metal",Color("9f9275"),32,7)
	_moving_begin("PowerSwitch")
	cylinder(power,power+FRONT*.0084,.0178,"plastic",Color("9c927c"),36,.0171)
	cylinder(power+FRONT*.0084,power+FRONT*.00861,.0169,"plastic",Color("b1a991"),36)
	var symbol := PackedVector3Array()
	for q in 19:
		var theta := lerpf(.616,TAU-.616,float(q)/18.)
		symbol.append(power+Vector3(sin(theta)*.0061,cos(theta)*.0061,.00868))
	tube(symbol,.00039,"rubber",Color("514f43"),5)
	cylinder(power+Vector3(0,.001,.00868),power+Vector3(0,.008,.00868),.00042,"rubber",Color("514f43"),6)
	_moving_end()
	box(Vector3(-.045,.197,.017),Vector3(.005,.012,.003),"case_led",Color("294332"))
	box(Vector3(.045,.197,.017),Vector3(.005,.012,.003),"hdd",Color("492c21"))
	_louvres()
	panel(Vector3(-.06,.146,.0166),RIGHT*.032,-UP*.028,"print",WHITE,_decal(1170,790,269,217))
	panel(Vector3(.06,.146,.0166),RIGHT*.030,-UP*.023,"print",WHITE,_decal(1468,793,297,208))
	pop()
	_flush("Bezel")
	root=desk_root
	_batches=desktop_batches

# Fine moulding dimensions at the front of the computer are in mm.
func _stamp(a:Vector2, b:Vector2, depth:float, width:float, ink:Color) -> void:
	var mid := (a+b)*.5
	push(Vector3(mid.x,mid.y,depth)*.001,Basis(FRONT,(b-a).angle()))
	box(Vector3.ZERO,Vector3(a.distance_to(b)+.21*width,width,.163)*.001,"plastic",ink)
	pop()

func _drawer(y:float) -> void:
	# A recessed tray seam, worn format mark, eject switch and manual hole.
	box(Vector3(-.006,y+.005,.024),Vector3(.127,.018,.002),"rubber",CHARCOAL,.0005)
	box(Vector3(-.006,y+.005,.025),Vector3(.124,.015,.0012),"plastic",Color("62645e"),.00029)
	var ink:=Color("b1aca1")
	push(Vector3(-.057,y+.005,0))
	for dx in [-5.,5.]:
		var points:=PackedVector2Array([Vector2(-1.6,-2.),Vector2(-1.6,2.),Vector2(.58,2.),
			Vector2(1.7,.975),Vector2(1.7,-.975),Vector2(.58,-2.),Vector2(-1.6,-2.)])
		for i in points.size()-1:
			_stamp(points[i]+Vector2(dx,0),points[i+1]+Vector2(dx,0),25.648,.53,ink)
	for s in [-1.,1.]:
		_stamp(Vector2(s*1.93,2.),Vector2(s*.08,-2.),25.648,.55,ink)
	pop()
	box(Vector3(.057,y-.012,.024),Vector3(.023,.0068,.0014),"rubber",CHARCOAL,.00033)
	box(Vector3(.057,y-.012,.025),Vector3(.0219,.0055,.002),"plastic",Color("8a8872"),.0005)
	push(Vector3(.057,y-.012,0))
	for i in 4:
		var w := .57+.5*i
		_stamp(Vector2(-w,1.54-i*.44),Vector2(w,1.54-i*.44),26.05,.46,CHARCOAL)
	_stamp(Vector2(-2.2,-1.),Vector2(2.2,-1.),26.05,.57,CHARCOAL)
	pop()
	box(Vector3(-.059,y-.01,.0242),Vector3(.0066,.00284,.0014),"rubber",CHARCOAL,.0002)
	box(Vector3(-.059,y-.01,.025),Vector3(.006,.002,.001),"drive_led",Color("31533b"),.00024)
	cylinder(Vector3(.034,y-.011,.0236),Vector3(.034,y-.011,.0243),.001,"rubber",CHARCOAL,12)
	ring(Vector3(.034,y-.011,.0244),FRONT,.001,.00017,"plastic",Color("706d62"),12,4)

func _connector(x:float) -> void:
	# Dark cavity behind the folded steel shell and a separate contact tongue.
	push(Vector3(x,.264,0))
	box(Vector3(0,0,.0202),Vector3(.0147,.00692,.0028),"rubber",Color("1a1b1a"))
	for sign_y in [-1.,1.]:
		box(Vector3(0,.00256*sign_y,.0218),Vector3(.01345,.00048,.0031),
			"metal",Color("c4bcb0"),.000086)
		box(Vector3(.00651*sign_y,0,.0218),Vector3(.00045,.00539,.0031),
			"metal",Color("ada89c"),.000092)
		for edge in [-.0034,.0034]:
			box(Vector3(edge,.00224*sign_y,.02242),Vector3(.00137,.00021,.0015),
				"metal",Color("a7a5a1"),.000047)
	box(Vector3(0,.00118,.02191),Vector3(.01172,.00165,.00253),
		"plastic",Color("bdb7a1"),.0002)
	for dx in [-.0035,-.001,.001,.0035]:
		box(Vector3(dx,.000305,.02206),Vector3(.00084,.00019,.002036),
			"metal",Color("ca9844"))
	pop()

func _audio_jack(x:float, is_mic:bool) -> void:
	push(Vector3(x,.264,0))
	# Rounded but hollow socket: the back of the bore stays dark when
	# viewed obliquely; its plated spring is set behind the coloured collar.
	var coat := Color("bd766f") if is_mic else Color("84ae85")
	var profile:=PackedVector2Array([Vector2(.00488,.0217),Vector2(.00497,.02255),
		Vector2(.00485,.0232),Vector2(.00446,.02343),Vector2(.00272,.02343),
		Vector2(.00241,.02323),Vector2(.00232,.02234)])
	lathe(Vector3.ZERO,profile,"plastic",coat,20,Basis(RIGHT,PI*.5))
	cylinder(FRONT*.02188,FRONT*.02215,.00236,"rubber",Color("181819"),16)
	ring(FRONT*.02265,FRONT,.0021,.00031,"metal",Color("a89879"),18,6)
	var ink:=Color("b5b2a1")
	push(Vector3(0,.00935,0))
	if is_mic:
		box(Vector3(0,.00063,.02204),Vector3(.00162,.0034,.000164),"plastic",ink)
		_stamp(Vector2(-1.7,.46),Vector2(-1.7,-.9),22.04,.47,ink)
		_stamp(Vector2(1.7,.46),Vector2(1.7,-.9),22.04,.47,ink)
		for s in [-1.,1.]:
			_stamp(Vector2(s*1.7,-.9),Vector2(s*.52,-1.7),22.04,.47,ink)
		_stamp(Vector2(-.52,-1.7),Vector2(.52,-1.7),22.04,.47,ink)
		_stamp(Vector2(0,-1.65),Vector2(0,-2.61),22.04,.48,ink)
		_stamp(Vector2(-1.3,-2.58),Vector2(1.3,-2.58),22.04,.53,ink)
	else:
		var last:=Vector2(-2.33,-.74)
		for i in 9:
			var next:=Vector2(-2.33,0).rotated(-PI*i/8.)
			_stamp(last,next,22.04,.47,ink)
			last=next
		_stamp(last,Vector2(2.33,-.74),22.04,.47,ink)
		for s in [-1.,1.]:
			box(Vector3(s*.00187,-.0012,.02204),Vector3(.00119,.00231,.000163),"plastic",ink)
	pop()
	pop()

func _front_io() -> void:
	var graphite:=Color("555650")
	box(Vector3(0,.265,.01526),Vector3(.166,.035,.0091),"rubber",Color("3b3d3c"),.0029)
	# Build the bezel around each aperture, not black rectangles on top.
	box(Vector3(.02718,.265,.0198),Vector3(.11164,.035,.0044),"plastic",graphite,.00131)
	box(Vector3(-.05554,.27498,.01991),Vector3(.05492,.01504,.00413),"plastic",graphite,.00081)
	box(Vector3(-.05554,.25402,.01991),Vector3(.05492,.01304,.00413),"plastic",graphite,.00081)
	for r in [Vector2(-83.,-62.36),Vector2(-47.64,-43.36)]:
		box(Vector3((r.x+r.y)*.0005,.264,.0196),Vector3((r.y-r.x)*.001,.00867,.00492),
			"plastic",graphite,.00036)
	for x in [-.055,-.036]:_connector(x)
	# A worn, common socket mark in the centre of the paired insert.
	push(Vector3(-.0455,.274,0.))
	var chalk:=Color("b3ae9f")
	_stamp(Vector2(-4.83,0),Vector2(4.5,0),22.018,.47,chalk)
	_stamp(Vector2(-2.87,0.),Vector2(-1.33,1.85),22.018,.48,chalk)
	_stamp(Vector2(-1.33,1.85),Vector2(.57,1.85),22.018,.48,chalk)
	_stamp(Vector2(-1.43,0.),Vector2(.22,-1.89),22.018,.47,chalk)
	_stamp(Vector2(.22,-1.89),Vector2(2.1,-1.89),22.018,.47,chalk)
	for side in [1.,-1.]:
		_stamp(Vector2(3.21,side*.96),Vector2(4.64,0.),22.018,.5,chalk)
	cylinder(Vector3(-.00467,0.,.02192),Vector3(-.00467,0.,.022092),.00084,"plastic",chalk,8)
	cylinder(Vector3(.00056,.00185,.02192),Vector3(.00056,.00185,.022092),.00065,"plastic",chalk,8)
	box(Vector3(.00211,-.00189,.02203),Vector3(.00131,.00131,.00016),"plastic",chalk)
	pop()
	_audio_jack(.032,false)
	_audio_jack(.051,true)

func _louvres() -> void:
	# Low horizontal slats cast down onto an inset mesh; the two darker
	# supports are behind the vanes rather than painted over them.
	box(Vector3(0,.0831,.01625),Vector3(.143,.079,.00085),"rubber",Color("282724"))
	for s in [-1.,1.]:
		box(Vector3(s*.044,.0831,.01714),Vector3(.0025,.074,.00106),"plastic",Color("8f8878"))
		box(Vector3(s*.0703,.0831,.01721),Vector3(.0046,.080,.0037),"plastic",Color("baae97"),.00073)
	for i in 13:
		var y:=.0459+.0062*i
		push(Vector3(0,y,.01794),Basis(RIGHT,-.21))
		box(Vector3.ZERO,Vector3(.137,.00313,.00306),"plastic",Color("c4bba4"),.00043)
		pop()

func _lcd() -> void:
	var real_monitor:=preload("res://apartment_preview/room/monitor_assets.gd").add(self,"primary_0",Vector3(0,1.002,.212))
	if not real_monitor:
		var fascia := Color("454849")
		var rear := Color("272929")
		# Ribbed rubber ring under the moulding. Four pressure pads protect
		# the veneer and make the raised injection seam legible in side light.
		ellipsoid(Vector3(0,.757,.174),Vector3(.108,.00187,.077), "rubber",Color("2d2b28"),36,8)
		for s in [-1,1]:
			var sign_x := float(s)
			for z in [.135,.214]:
				ellipsoid(Vector3(.066*sign_x,.75657,z),Vector3(.014,.00135,.010),"rubber",Color("4a4741"),14,6)
		# Flat oval base and pivot.
		ellipsoid(Vector3(0,.764,.174),Vector3(.121,.009,.085),"plastic",rear,40,9)
		ellipsoid(Vector3(0,.771,.171),Vector3(.108,.009,.075),"plastic",fascia,32,8)
		box(Vector3(0,.845,.142),Vector3(.086,.145,.05),"plastic",rear,.011)
		box(Vector3(0,.806,.1167),Vector3(.055,.078,.00165),"plastic",Color("383a38"),.00065)
		cylinder(Vector3(-.078,.943,.137),Vector3(.078,.943,.137),.026,"plastic",rear,22)
		for s in [-1,1]:
			var sign_x := float(s)
			cylinder(Vector3(.077*sign_x,.943,.137),Vector3(.0795*sign_x,.943,.137),.018,
				"rubber",Color("535654"),20,.0168)
			cylinder(Vector3(.0795*sign_x,.943,.137),Vector3(.0811*sign_x,.943,.137),.0079,
				"iron",Color("5c5b53"),14)
			box(Vector3(.08118*sign_x,.943,.137),Vector3(.00016,.0112,.0014),"rubber",Color("2b2c29"))
		box(Vector3(0,1.001,.148),Vector3(.329,.266,.080),"plastic",rear,.014)
		# Two injection mouldings with a starter seam just behind the bezel.
		# Vents are actual gaps above a recessed unlit baffle, not dark decals.
		box(Vector3(0,.9857,.181),Vector3(.386,.3035,.047),"plastic",rear,.008)
		# Black inner return encloses the badge side entirely. Only the
		# upper vents are pierced; the left/right case seam cannot show wall.
		box(Vector3(0,1.1386,.1741),Vector3(.378,.0089,.0319),"plastic",rear,.00139)
		box(Vector3(0,1.1442,.1751),Vector3(.380,.0074,.0339),"rubber",Color("202223"),.00135)
		for t in [-1,1]:
			var f := float(t)
			box(Vector3(.1851*f,1.14055,.1777),Vector3(.0148,.01261,.0307),"plastic",fascia,.0012)
		box(Vector3(0,1.1515,.1901),Vector3(.381,.018,.0092),"plastic",fascia,.00136)
		box(Vector3(0,1.1515,.1576),Vector3(.381,.018,.0088),"plastic",rear,.00136)
		for s in [-1,1]:
			var sign_x := float(s)
			box(Vector3(sign_x*.1804,1.1516,.1732),Vector3(.0209,.0189,.028),"plastic",rear,.0024)
			box(Vector3(sign_x*.19209,1.011,.16811),Vector3(.00126,.253,.0101),"plastic",fascia,.0005)
		for i in 27:
			var xx := (float(i)-13.)*.01249
			var vent_tone := Color("3c3e3d").darkened(.035*cos(float(i)*.67))
			box(Vector3(xx,1.1512,.1742),Vector3(.0078,.0189,.0307),"plastic",vent_tone,.00155)
		# Four separate front mouldings sit proud of the LCD surface.
		box(Vector3(0,1.1455,.204),Vector3(.386,.026,.027),"plastic",fascia,.004)
		box(Vector3(0,.8515,.204),Vector3(.386,.036,.027),"plastic",fascia,.004)
		for x in [-.1815,.1815]:
			box(Vector3(x,1.001,.204),Vector3(.023,.278,.0265),"plastic",fascia,.0036)
		panel(Vector3(0,.8515,.217635),RIGHT*.377,-UP*.0275,"hardware",WHITE,_casing(716,1230,1320,105))
		panel(Vector3(0,1.1455,.217635),RIGHT*.377,-UP*.0175,"hardware",WHITE,_casing(716,1340,1320,76))
		for i in 2:
			var x := -.1815+.363*i
			panel(Vector3(x,1.001,.217395),RIGHT*.0153,-UP*.270,"hardware",WHITE,_casing(1612+i*103,465,88,720))
		box(Vector3(0,1.002,.207),Vector3(.35,.287,.009),"rubber",Color("15191c"),.001)
	# A matte, slightly marked dark TN panel remains in place when off.
	panel(Vector3(0,1.002,.21178),RIGHT*.337,-UP*.2696,"lcd_black")
	for progress in [["Firmware","post"],["Starting","start"],["Desktop","display"]]:
		_moving_begin(progress[0])
		panel(Vector3(0,1.002,.212),RIGHT*.337,-UP*.2696,progress[1])
		_moving_end()
	_moving_begin("Meter")
	var y_meter := 1.002-(470.-384.)*.2696/768.
	for i in 5:
		var tint := Color("628caa").lerp(Color("d9edf1"),float(i)/4)
		panel(Vector3((i-2)*.00345,y_meter,.21228),RIGHT*.00298,-UP*.00271,"meter_ink",tint)
	_moving_end()
	panel(Vector3(-.136,.853,.21787),RIGHT*.079,-UP*.021,"print",Color("c9cbc8"),_decal(4,700,386,144))
	# Controls are seated beneath apertures, each with a bevel and a lip.
	panel(Vector3(.112,.8507,.21799),RIGHT*.103,-UP*.01717,"workshop_ink",Color("e3e1d2"))
	if not real_monitor:
		for i in 4:
			var xx := .079+i*.0173
			box(Vector3(xx,.8399,.2173),Vector3(.0143,.00485,.0032),"rubber",Color("171917"),.0007)
			var switched := Color("656764").lerp(Color("909187"),.28+.17*cos(float(i)*2.1))
			box(Vector3(xx,.84001,.219),Vector3(.0106,.0032,.0027),"plastic",switched,.00073)
			panel(Vector3(xx,.84086,.22050),RIGHT*.0081,-UP*.00048,"plastic",Color("91918a"))
		cylinder(Vector3(.166,.8445,.217),Vector3(.166,.8445,.2197),.0077,"plastic",CHARCOAL,22)
		ring(Vector3(.166,.8445,.21939),FRONT,.0069,.00045,"metal",Color("77796c"),20,5)
	cylinder(Vector3(.166,.8445,.21975),Vector3(.166,.8445,.22031),.00202,"lcd_led",Color("334c35"),16)
	if not real_monitor:_lcd_back()
	# A bent sticky note on the left corner of the casing.
	push(Vector3(-.149,.851,.219),Basis(FRONT,.068))
	var notes := PackedVector3Array()
	for i in 9:
		var t := float(i)/8
		for j in 5:
			var u := float(j)/4
			notes.append(Vector3((u-.5)*.064,-t*.062,t*t*.014+u*u*t*.003))
	drape(notes,5,"print",WHITE,_decal(1187,1067,464,429))
	pop()
	shade(Vector3(0,.7556,.174),.282,.197,.31,true)
	collider("Monitor",Vector3(0,.982,.17),Vector3(.382,.354,.083))

func _lcd_back() -> void:
	# Two captive VGA thumbscrews and recessed AC. Actual plug geometry
	# terminates the cables, rather than passing into smooth plastic.
	var power := Vector3(-.053,.937,.107)
	var vga := Vector3(.044,.937,.107)
	box(Vector3(-.004,.944,.108),Vector3(.144,.046,.0063),"rubber",Color("252624"),.00160)
	panel(Vector3(-.004,.949,.1046),-RIGHT*.113,-UP*.021,"workshop",Color("c6c1af"),
		_hardware_label(831,291,689,164))
	box(power,Vector3(.034,.019,.0137),"plastic",Color("393938"),.0029)
	box(power-FRONT*.0042,Vector3(.027,.014,.0069),"plastic",Color("5c5952"),.0026)
	for i in 6:
		box(power+Vector3(0,-.013-i*.0018,-.003),Vector3(.0115-float(i)*.00115,.00137,.0081),
			"rubber",Color("4a4640"),.00041)
	box(vga,Vector3(.041,.019,.0116),"metal",Color("979c96"),.0023)
	box(vga-FRONT*.0089,Vector3(.033,.016,.0185),"plastic",Color("425e84"),.0029)
	for t in [-1,1]:
		var dx := .021*float(t)
		cylinder(vga+Vector3(dx,0,-.014),vga+Vector3(dx,0,-.003),.00375,
			"metal",Color("a7a29a"),12,.00315)
		for j in 8:
			var a := TAU*float(j)/8.
			var ridge := Vector3(cos(a),sin(a),0)*.00345
			cylinder(vga+Vector3(dx,0,-.014)+ridge,vga+Vector3(dx,0,-.009)+ridge,.00049,
				"rubber",Color("6b6960"),5)
	# Faded repair-shop number and 17-inch analogue TFT identification.
	panel(Vector3(-.018,1.049,.10768),-RIGHT*.104,-UP*.059,"workshop",Color("cbc6b1"),
		_hardware_label(12,12,780,445))
	for s in [-1,1]:
		var xx := .149*float(s)
		cylinder(Vector3(xx,1.093,.112),Vector3(xx,1.093,.1108),.0036,
			"rubber",Color("242422"),12)
		cylinder(Vector3(xx,1.093,.1108),Vector3(xx,1.093,.1097),.0021,
			"iron",Color("85837a"),12,.00175)
		panel(Vector3(xx,1.093,.10959),-RIGHT*.0027,-UP*.00058,"rubber",Color("41413d"))

func _cursor() -> void:
	# Pixel-shaped arrow in the LCD plane. No extra GUI layer, no OS capture.
	_moving_begin("Cursor")
	var scanlines := [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16]
	var pixel := .00039
	for j in 22:
		var start: float = 0.0 if j<17 else 7+(j-17)/2.0
		var stop: float = float(scanlines[j]) if j<16 else (11.0 if j==16 else start+4.0)
		var left := int(start)
		var right := int(stop)
		for i in range(left,right):
			var edge := i==left or i==right-1 or (j==15 and i>10) or (j==16 and i<8) or j==21
			var tint := Color("14202b") if edge else Color("f3f5ef")
			var c := Vector3((i+.5)*pixel,1.002-(j+.5)*pixel,.21237)
			panel(c,RIGHT*pixel,-UP*pixel,"cursor",tint)
	_moving_end()
	set_pointer_uv(Vector2(.65,.44))

func _keyboard() -> void:
	push(Vector3(-.035,.7685,.528),Basis(RIGHT,.049))
	box(Vector3(0,-.003,0),Vector3(.447,.012,.156),"rubber",Color("665f51"),.003)
	box(Vector3(0,.002,0),Vector3(.449,.014,.157),"plastic",Color("cdc3a6"),.003)
	panel(UP*.00915,RIGHT*.442,FRONT*.150,"hardware",WHITE,_casing(710,5,1330,452))
	box(Vector3(-.001,.009,0),Vector3(.430,.0013,.126),"rubber",Color("474238"))
	var letters := { "W":Vector2(-8.35,-.24), "A":Vector2(-9.10,.76),
		"S":Vector2(-8.10,.76), "D":Vector2(-7.10,.76) }
	for row: Array in Keymap.KEYS:
		var movable := false
		for label: String in letters:
			if Vector2(row[0],row[1]).is_equal_approx(letters[label]):
				_moving_begin(label)
				movable = true
				break
		var x := float(row[0])*.0187
		var z := float(row[1])*.0192
		var w := .0187*float(row[2])-.0017
		var d := .0192*float(row[3])-.0017
		var tint := Color("969181") if row[8] else Color("c4bea8")
		var y := .0147+rng.randf_range(-.00024,.00024)
		box(Vector3(x,y,z),Vector3(w,.0105,d),"plastic",tint,.0017)
		var region := Rect2(row[4]/2048.0,row[5]/640.0,row[6]/2048.0,row[7]/640.0)
		panel(Vector3(x,y+.00533,z),RIGHT*(w-.0028),FRONT*(d-.0028),"keytops",WHITE,region)
		if movable: _moving_end()
	box(Vector3(.174,.0098,-.052),Vector3(.078,.003,.024),"plastic",Color("c8c0a6"),.001)
	panel(Vector3(.173,.0114,-.048),RIGHT*.065,FRONT*.008,"print",WHITE,_decal(405,888,349,59))
	for i in 3:
		box(Vector3(.150+i*.022,.01185,-.057),Vector3(.004,.0007,.0025),
			"rubber" if i else "keyboard_led",Color("635e4c") if i else Color("37553b"))
	panel(Vector3(-.191,.00939,-.0701),RIGHT*.039,FRONT*.0096,"print",WHITE,_decal(24,903,288,92))
	# Thumb bumps for touch typing on the two home keys.
	for x in [-.114,-.058]:
		box(Vector3(x,.02023,.018),Vector3(.0042,.00052,.001),"plastic",Color("b4a98e"))
	pop()

# The top is one continuous lobe at the palm, with two distinct pieces at
# the nose. Only the left flap follows the first-person click. Ridges, the
# cavity under it, wheel and cable relief are fixed to the mouse body.
func _mouse_point(arc: float, z: float, drop := 0.0) -> Vector3:
	var t := .5+z/.106
	var p := sin(PI*clampf(t,.025,.99998))
	if gear.get("mouse")==1:
		# Wider rear palm, dished thumb flank and separate low button noses.
		var waist:=exp(-pow((t-.38)*7.,2.))
		var width:=.0335*pow(p,.27)*(1.-.093*waist+.05*t)
		var height:=(.019+.013*t)*pow(p,.42)
		var lean:=.0014*sin(arc)*cos(arc)*p
		return Vector3(sin(arc)*width,.008+cos(arc)*height+lean-drop,z)
	var x := sin(arc)*.031*pow(p,.36)*(.971+.063*sin(t*PI*3.0))
	var y := .008+cos(arc)*(.0188+.012*t)*pow(p,.32)
	return Vector3(x,y-drop,z)

func _mouse_skin(left: bool, shell: Color) -> void:
	var top := PackedVector3Array()
	var nose := PackedVector3Array()
	var inside := PackedVector3Array()
	var seam := PackedVector3Array()
	var side := 1.0 if left else -1.0
	for j in 17:
		var v := float(j)/16
		var z := lerpf(-.0525,HINGE_Z-.00048,v)
		var away := .00055+.00370*(1.0-smoothstep(.008,.012,absf(z+.026)))
		var edge := asin(away/_mouse_point(PI*.5,z).x)
		for i in 13:
			var u := float(i)/12
			var arc := lerpf(-PI*.5,-edge,u) if left else lerpf(edge,PI*.5,u)
			var p := _mouse_point(arc,z)
			top.append(p)
			if j==0: nose.append(p)
			if j==16: seam.append(p)
			if (i==12 and left) or (i==0 and not left):
				inside.append(p)
	drape(top,13,"plastic",shell)
	# Roll the visible open edges down over a dark seam.
	var rail := PackedVector3Array()
	for i in 3:
		var f := float(i)/2
		for point in nose:
			rail.append(point-UP*(.006*(1-f))-FRONT*(.00068*sin(PI*f)))
	drape(rail,13,"plastic",shell.darkened(.10))
	var lip := PackedVector3Array()
	for p in inside:
		if left: lip.append(p)
		lip.append(p-UP*.0013+RIGHT*.00012*side)
		if not left: lip.append(p)
	drape(lip,2,"plastic",shell.darkened(.21))
	var edge_strip := seam.duplicate()
	for p in seam: edge_strip.append(p-UP*.0011)
	drape(edge_strip,13,"plastic",shell.darkened(.19))

func _mouse() -> void:
	if gear.get("desk") not in [1,2,3,4]:
		_base_mousepad()
	_moving_begin("Mouse")
	push(Vector3(.302,.75898,.525),Basis(UP,-.13))
	var dark := Color("191b22") if gear.get("mouse")==1 else Color("4a473f")
	var shell := Color("d2c7af")
	if gear.has("mouse"):
		shell=[Color.WHITE,Color("393d48"),Color("22242a"),Color("262637"),Color("e7ebff")][gear.mouse]
	var mould := PackedVector3Array()
	for j in 29:
		var z := lerpf(-.0525,.053,.5-.5*cos(PI*j/28.))
		for k in 13:
			var angle := PI*(.5+k/12.)
			var p := _mouse_point(angle,z)
			mould.append(Vector3(p.x*.988,.00805+cos(angle)*.00794,z))
	drape(mould,13,"rubber",dark)
	var body := PackedVector3Array()
	var under := PackedVector3Array()
	for j in 19:
		var v := float(j)/18.
		for i in 21:
			var u := (float(i)/20-.5)*PI
			body.append(_mouse_point(u,lerpf(HINGE_Z+.00035,.053,1.-pow(1.-v,1.64))))
			under.append(_mouse_point(u,lerpf(-.052,HINGE_Z+.001,v),.00455*(1-v)+.0007))
	drape(body,21,"plastic",shell)
	drape(under,21,"rubber",dark)
	_mouse_skin(false,shell.darkened(.018))
	cylinder(Vector3(-.0038,.026,-.026),Vector3(.0038,.026,-.026),.0081,"rubber",CHARCOAL,24)
	for i in 10:
		var a := PI*i/10
		cylinder(Vector3(-.0038,.026+sin(a)*.008,-.026+cos(a)*.008),
			Vector3(.0038,.026+sin(a)*.008,-.026+cos(a)*.008),.00036,"rubber",Color("766e5f"),5)
	if gear.get("mouse") not in [2,4]:cylinder(Vector3(0,.011,-.049),Vector3(0,.011,-.056),.0032,"rubber",dark,10,.0022)
	shade(Vector3(0,.00048,0),.087,.129,.45,true)
	_moving_end()
	_moving_begin("LeftClick")
	_button_axis = _place.basis.x
	_button_pivot = _place*Vector3(0,.0325,HINGE_Z)
	_mouse_skin(true,shell)
	_moving_end()
	# The pivot above is in the common rest frame. This makes the hinge a
	# child of the sliding shell so that a click and a drag can overlap.
	moving_parts["LeftClick"].reparent(moving_parts["Mouse"],false)
	pop()

func _speakers() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	var specs: Array = []
	for side: int in [-1,1]:
		var suffix := "_L" if side < 0 else "_R"
		specs.append(remodel.specification("speaker_vintage"+suffix,Vector3(side*0.303,TABLE,0.166),Basis(UP,-0.13*side)))
	remodel.replace(self,specs,Callable(self,"_native_speakers"),["case_led","print"])

func _native_speakers() -> void:
	for side in [-1,1]:
		var origin := Vector3(float(side)*.303,TABLE,.166)
		var face:=Color("a39f8e")
		push(origin,Basis(UP,-.13*side))
		box(Vector3(0,.078,0),Vector3(.087,.156,.096),"plastic",Color("959180"),.007)
		box(Vector3(0,.077,.0475),Vector3(.083,.147,.009),"plastic",face,.003)
		panel(Vector3(0,.077,.05216),RIGHT*.074,-UP*.137,"hardware",WHITE,
			_casing(718 if side<0 else 1140,469,410,747))
		_speaker_voice(.0948,.0302,side)
		if side < 0:
			# Small bass reflex duct below the active diaphragm.
			var bore := _ring_basis(FRONT)
			lathe(Vector3(0,.0396,.05224),[Vector2(.0141,0.),Vector2(.01482,.00214),
				Vector2(.0135,.00414),Vector2(.01124,.00425),Vector2(.0091,.00323),
				Vector2(.00811,.00131),Vector2(.0076,.00039),Vector2(0,.00028)],
				"plastic",Color("494942"),26,bore)
			cylinder(Vector3(0,.0396,.05276),Vector3(0,.0396,.05318),.00768,
				"speaker_cone",Color("252521"),20)
		if side > 0:
			cylinder(Vector3(0,.036,.051),Vector3(0,.036,.065),.011,"plastic",Color("4e4b46"),18)
			for i in 22:
				var a := PI*.24+TAU*float(i)/22.
				var q := Vector3(cos(a)*.01082,.036+sin(a)*.01082,.06187)
				cylinder(q-FRONT*.0046,q+FRONT*.00241,.00048,"rubber",Color("635f52"),6)
			box(Vector3(.001,.043,.065),Vector3(.0015,.006,.001),"enamel",CREAM)
			cylinder(Vector3(-.022,.033,.052),Vector3(-.022,.033,.053),.0014,"case_led",Color("353e34"),8)
			panel(Vector3(0,.016,.05251),RIGHT*.053,-UP*.008,"print",WHITE,_decal(808,925,315,51))
		panel(Vector3(0,.139,.05251),RIGHT*.039,-UP*.01,"print",WHITE,_decal(803,801,171,56))
		shade(Vector3(0,.00062,0),.128,.134,.43)
		pop()

func _speaker_voice(y: float,r: float,side: int) -> void:
	var pose := _ring_basis(FRONT)
	var c := Vector3(0,y,.05185)
	# Roll surround, paper cone and its separate dust cap behind an old
	# protective cage. Reflectance differs instead of colouring one piece.
	lathe(c,[Vector2(r+.00388,.00062),Vector2(r+.00403,.00378),Vector2(r+.00271,.00611),
		Vector2(r+.00108,.00681),Vector2(r-.00030,.00693),Vector2(r-.0011,.00598)],
		"plastic",Color("454640"),34,pose)
	ring(c+FRONT*.00525,FRONT,r*.908,.0022,"rubber",Color("474943"),36,8)
	lathe(c,[Vector2(r*.846,.00520),Vector2(r*.771,.00465),Vector2(r*.697,.00410),
		Vector2(r*.555,.00373),Vector2(r*.42,.00225),Vector2(r*.343,.00155)],
		"speaker_cone",Color("535650"),36,pose)
	ellipsoid(c+FRONT*.00215,Vector3(r*.348,.00284,r*.344),"speaker_cone",Color("484a44"),22,9,pose)
	# Real narrow cavities remain between the slats. A tiny sag gives
	# the grille the same second-hand feel as the housing, without dirt.
	for i in range(-5,6):
		var t := float(i)*.157
		var w := .994*r*sqrt(1.-t*t)
		var a := y+r*t
		var lift := .06138+.00028*cos(float(i)*.82)
		var shade := Color("55544d").lerp(Color("716d5f"),.31+sin(float(i+side)*1.13)*.26)
		tube([Vector3(-w,a,lift-.00062),Vector3(-w*.54,a,lift),Vector3(w*.18,a+.00021,lift+.00015),
			Vector3(w,a,lift-.00057)],.00074,"plastic",shade,7,5)
	for i in [-2,0,2]:
		var xx := .01137*float(i)
		var len := sqrt(maxf(.0,r*r-xx*xx))*.961
		tube([Vector3(xx,y-len,.05915),Vector3(xx,y,.06067),Vector3(xx,y+len,.05926)],
			.00058,"speaker_cone",Color("4a4b43"),6,4)

func _lamp() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(self,[remodel.specification("lamp_low",Vector3(-.609,TABLE,0.166))],Callable(self,"_native_lamp"),["bulb","lamp_lining"])

func _native_lamp() -> void:
	# Weighted metal base, ageing enamel, a flex neck and a rolled/rimmed reflector.
	var green := Color("33534a")
	var grey := Color("8c8778")
	var c := Vector3(-.609,TABLE,.166)
	var arm := PackedVector3Array([c+UP*.026,c+UP*.155,c+Vector3(.003,.302,-.039),
		c+Vector3(.033,.438,-.055),c+Vector3(.097,.499,-.042),c+Vector3(.152,.505,-.016)])
	lathe(c,[Vector2(.081,.001),Vector2(.082,.010),Vector2(.079,.016),Vector2(.066,.022),
		Vector2(.039,.028),Vector2(.027,.031),Vector2(.001,.031)],"enamel",green,32)
	cylinder(c+UP*.029,c+UP*.062,.019,"enamel",green,20,.014)
	box(c+Vector3(0,.025,.048),Vector3(.019,.011,.029),"rubber",CHARCOAL,.003)
	_moving_begin("Rocker")
	box(c+Vector3(0,.031,.048),Vector3(.012,.006,.016),"plastic",Color("baada0"),.001)
	_moving_end()
	tube(arm,.0094,"iron",grey,12,6)
	var path := smooth_path(arm,13)
	for i in range(5,path.size()-1):
		var dir := path[i].direction_to(path[i+1])
		cylinder(path[i]-dir*.001,path[i]+dir*.001,.00999,"metal",Color("534f44"),10,-1,false)
	var socket := arm[-1]
	var axis := Vector3(.187,-.91,.37).normalized()
	var pose := _ring_basis(-axis)
	var rim := socket+axis*.147
	box(socket,Vector3(.042,.04,.043),"enamel",green,.008)
	lathe(rim,[Vector2(.105,0),Vector2(.105,.005),Vector2(.095,.029),Vector2(.074,.076),
		Vector2(.056,.095),Vector2(.038,.106),Vector2(.032,.114),Vector2(.028,.158),Vector2(.001,.158)],
		"enamel",green,40,pose)
	lathe(rim,[Vector2(0,.104),Vector2(.038,.101),Vector2(.054,.092),Vector2(.072,.072),
		Vector2(.092,.029),Vector2(.103,.002)],"lamp_lining",Color("dedabc"),40,pose)
	ring(rim,-axis,.1045,.0029,"enamel",Color("36594b"),36,8)
	ellipsoid(rim-axis*.032,Vector3(.029,.044,.029),"bulb",Color("fff1dd"),20,12,pose)
	shade(c+UP*.00067,.209,.204,.43,true)
	var spot := SpotLight3D.new()
	desk_light = spot
	spot.name = "DeskLamp"
	root.add_child(spot)
	spot.position = _place*(rim+axis*.021)
	var facing := _place*Vector3(-.387,TABLE,.486)
	spot.look_at(facing,UP)
	spot.light_color = Color("ffd8a4")
	spot.light_energy = 1.06
	spot.spot_angle = 52.0
	spot.spot_range = 1.32
	spot.spot_attenuation = 1.42
	spot.spot_angle_attenuation = 1.1
	spot.shadow_enabled = true
	spot.shadow_bias = .028
	spot.shadow_normal_bias = .30
	spot.shadow_blur = 1.35
	spot.light_size = .029
	# Local one-bounce approximation, diffuse only. The warm patch on the
	# worktop reflects onto the wall and dies with this lamp, never the sun.
	desk_bounce = OmniLight3D.new()
	desk_bounce.name = "VeneerBounce"
	desk_bounce.position = Vector3(.39,.97,1.52)
	desk_bounce.light_color = Color("ffc88e")
	desk_bounce.light_energy = .108
	desk_bounce.light_specular = .0
	desk_bounce.omni_range = 1.07
	desk_bounce.omni_attenuation = .31
	desk_bounce.shadow_enabled = false
	root.add_child(desk_bounce)

func set_lamp(on: bool) -> void:
	if not is_instance_valid(desk_light):
		return
	desk_light.visible = on
	desk_bounce.visible = on
	if gear.get("desk")==2:
		mats.get_surface("mono_led").emission_energy_multiplier=1.35 if on else 0.
		mats.finish_material("mono_frost").set_shader_parameter("lamp",float(on))
	if moving_parts.has("ShelfLight"):
		moving_parts.ShelfLight.visible=on
		mats.finish_material("volt_wall").set_shader_parameter("shelf",float(on))
	var bulb:=.64 if gear.get("desk")==4 else 2.4
	mats.get_surface("bulb").emission_energy_multiplier = bulb if on else 0.0
	mats.get_surface("lamp_lining").emission_energy_multiplier = .42 if on else 0.0
	# A latching push switch sinks to its second stable position when toggled.
	moving_parts["Rocker"].position = Vector3.ZERO if on else Vector3.DOWN*.003

func _notes() -> void:
	# The school exercise book rests on the upper used textbook, freeing
	# the front edge of the desk for the hand bracing the player's weight.
	push(Vector3(-.438,TABLE+(.02104 if gear.has("secondary") else .03704),.318),Basis(UP,.082))
	box(Vector3(0,.002,0),Vector3(.161,.003,.204),"paper",Color("526d6d"),.00065)
	box(Vector3(.001,.005,0),Vector3(.157,.005,.201),"paper",PAPER,.00067)
	panel(Vector3(.001,.00763,.0005),RIGHT*.156,FRONT*.199,"print",WHITE,_decal(803,3,584,746))
	box(Vector3(-.078,.005,0),Vector3(.0035,.0074,.203),"paper",Color("557e76"),.001)
	shade(Vector3(0,.00034,0),.194,.25,.37)
	# Chewed old ballpoint, lying at the outer edge.
	push(Vector3(.064,.012,.007),Basis(UP,.089))
	cylinder(Vector3(0,0,-.055),Vector3(0,0,.060),.0039,"plastic",Color("496679"),12)
	cylinder(Vector3(0,0,-.071),Vector3(0,0,-.055),.0008,"metal",Color("bbb39c"),12,.004)
	cylinder(Vector3(0,0,.041),Vector3(0,0,.065),.0042,"plastic",Color("354155"),12)
	box(Vector3(0,.0042,.048),Vector3(.003,.001,.031),"metal",Color("aca793"))
	pop()
	pop()
	# Stained ceramic mug, with a physically modelled opening, tea and handle.
	push(Vector3(-.589,TABLE,.470 if gear.has("secondary") else .402),Basis(UP,-.54))
	var enamel := Color("c2d0b8")
	lathe(Vector3.ZERO,[Vector2(.031,.001),Vector2(.036,.004),Vector2(.039,.012),
		Vector2(.042,.088),Vector2(.042,.092),Vector2(.040,.093),Vector2(.038,.092),
		Vector2(.036,.022),Vector2(.034,.009),Vector2(0,.009)],"ceramic",enamel,40)
	ring(Vector3(0,.091,0),UP,.0407,.00175,"enamel",Color("386467"),38,6)
	for i in 2:
		ring(Vector3(0,.022+.006*i,0),UP,.0397,.00076,"enamel",Color("547676"),34,6)
	# Dark amber tea below a slightly raised meniscus. Its bright rim is a
	# bevel catching the real lamp, never a white painted line.
	lathe(Vector3.ZERO,[Vector2(.03742,.063),Vector2(.0374,.0657),Vector2(.0368,.06542),
		Vector2(.0359,.06476),Vector2(.0348,.06465),Vector2(0,.06465)],
		"tea",Color("753f1b"),44)
	var strand := PackedVector3Array([Vector3(.003,.060,.019),
		Vector3(.006,.078,.031),Vector3(.008,.088,.0345),
		Vector3(.0088,.0922,.0364),Vector3(.0095,.0946,.0382),
		Vector3(.0106,.095,.0404),Vector3(.0112,.0938,.0423),
		Vector3(.0118,.0911,.0435),Vector3(.0122,.086,.0437),
		Vector3(.0125,.080,.0434),Vector3(.012,.073,.0426)])
	tube(strand,.00038,"paper",Color("d4bd96"),6,2)
	# Stapled, slightly curled paper tag. It has a separate underside for
	# the occasional reverse angle and does not intersect the cup wall.
	push(Vector3(.012,.073,.0426),Basis(UP,.24)*Basis(FRONT,.057))
	var tag := PackedVector3Array()
	for j in 7:
		var v := float(j)/6.
		for i in 5:
			var u := float(i)/4.
			var x := (u-.5)*(.0145+.006*smoothstep(.0,.115,v))
			tag.append(Vector3(x,-.0224*v,.0023*v*v+.00061*sin(u*PI)))
	drape(tag,5,"print",WHITE,_decal(1712,1070,272,296))
	for q in tag.size(): tag[q]-=FRONT*.00038
	tag.reverse()
	drape(tag,5,"paper",PAPER)
	cylinder(Vector3(-.0021,-.002,.00085),Vector3(.0021,-.002,.00085),.00026,"metal",Color("a69d86"),6)
	pop()
	tube([Vector3(-.039,.078,0),Vector3(-.062,.076,0),Vector3(-.070,.053,0),
		Vector3(-.061,.030,0),Vector3(-.037,.024,0)],.0052,"ceramic",enamel,9,5)
	shade(Vector3(0,.00035,0),.103,.108,.41,true)
	pop()
	# A curling thermal receipt. Its edited print is fictional, never a real person's data.
	push(Vector3(-.589,TABLE,.58),Basis(UP,.21))
	var slip := PackedVector3Array()
	for i in 18:
		var t := float(i)/17
		for j in 5:
			var u := float(j)/4
			var y := .0013+.00072*sin(t*16.0)+.009*pow(t,9.0)+.003*pow(1-t,6.0)+u*u*.0011
			slip.append(Vector3((u-.5)*.068,y,(t-.5)*.136))
	drape(slip,5,"print",WHITE,_decal(1433,2,369,710))
	shade(Vector3(0,.00033,0),.092,.157,.18)
	pop()
	# A used radio-engineering text and street atlas under the bend of the lamp.
	for k in (1 if gear.has("secondary") else 2):
		push(Vector3(-.438,TABLE+.019*k,.305),Basis(UP,.12 if k==1 else -.03))
		var color := Color("596e6b") if k==1 else Color("994b34")
		box(Vector3(0,.008,0),Vector3(.157,.016,.206),"paper",PAPER,.0014)
		box(Vector3(0,.017,0),Vector3(.16,.002,.209),"paper",color,.00042)
		box(Vector3(-.078,.009,0),Vector3(.004,.018,.21),"paper",color,.001)
		panel(Vector3(0,.01817,0),RIGHT*.159,FRONT*.208,"print",WHITE,
			_decal(4 if k==1 else 588,1074,550,768))
		if k==0:
			shade(Vector3(0,.0004,0),.199,.263,.4)
		pop()

func _wires() -> void:
	var grommet := Vector3(.401,.756,.072)
	cylinder(grommet,grommet+UP*.0034,.025,"rubber",Color("393938"),18)
	ring(grommet+UP*.003,UP,.024,.002,"plastic",Color("494743"),24,7)
	# Cables keep a small clearance above the varnish before falling through the grommet.
	var starter:bool=gear.get("desk")==1
	if gear.get("mouse") not in [2,4]:
		_moving_begin("MouseCord")
		tube([Vector3(.309,.771,.475),Vector3(.311,.765,.455),Vector3(.319,.761,.430)],
			.00175,"rubber",WIRE if starter else Color("655f56"),7,4)
		_moving_end()
		tube([Vector3(.319,.761,.430),Vector3(.346,.762 if starter else .758,.377),
			Vector3(.395,.762 if starter else .758,.357),Vector3(.439 if starter else .385,.758,.275),Vector3(.446 if starter else .411,.766,.176),
			Vector3(.412,.783,.096),grommet],.00175,"rubber",WIRE if starter else Color("655f56"),6,5)
	if gear.get("keyboard") not in [2,4]:
		tube([Vector3(.112,.773,.452),Vector3(.115,.762 if starter else .759,.416),Vector3(.124,.762 if starter else .758,.368),
			Vector3(.262,.758,.328),Vector3(.337,.763,.296),Vector3(.385,.764,.205),
			Vector3(.386,.773,.109),grommet],.0021,"rubber",WIRE if starter else Color("6d665d"),6,4)
	if gear.get("monitor")==4 and gear.get("desk")==4:
		# The white pedestal and flush slot feed a hidden tray under the rear edge.
		box(Vector3(.203,.759,.057),Vector3(.428,.009,.040),"case_powder",Upgrades.Volt.PEARL,.004)
		box(Vector3(.203,.764,.052),Vector3(.385,.001,.002),"metal",Color("a5a9b5"))
	elif gear.get("monitor")==1:
		tube([Vector3(-.044,.976,.26),Vector3(-.055,.938,.208),Vector3(-.038,.78,.142),Vector3(.046,.76,.10),grommet],.003,"rubber",WIRE,8,6)
	elif gear.get("monitor")==4:
		# Route the cable inside the pedestal, then through the rear channel.
		tube([Vector3(0,.766,.091),Vector3(.057,.761,.053),Vector3(.283,.762,.048),grommet],.003,"rubber",WIRE,7,5)
	elif gear.get("desk")==2 and gear.get("monitor")==2:
		tube([Vector3(-.045,.92,.122),Vector3(-.045,.788,.117),Vector3(-.007,.763,.069),
			Vector3(.134,.761,.046),Vector3(.344,.761,.047),grommet],.005,"pc_cable",WIRE,10,4)
	else:
		for i in 2:
			var x := .097*i-.053
			var strain := Vector3(x,.922,.101 if i==0 else .094)
			tube([strain,Vector3(x,.891,.097),Vector3(x,.858,.087),Vector3(x+.071,.795,.057),
				Vector3(.194,.762,.048+i*.017),Vector3(.311,.758,.059+i*.013),
				Vector3(.37,.765,.068),grommet],.0032,"rubber",WIRE,7,5)
	if gear.get("desk") not in [1,2,4]:
		tube([Vector3(-.598,.769,.092),Vector3(-.532,.758,.064),Vector3(-.359,.758,.044),
			Vector3(.069,.759,.034),Vector3(.338,.759,.023),grommet],.0024,"rubber",WIRE,6,4)
		for x in [-.303,.303]:
			tube([Vector3(x,.788,.12),Vector3(x-.023,.758,.094),Vector3(x*.66,.758,.052),
				Vector3(.222,.758,.021),Vector3(.354,.764,.054),grommet],.0017,"rubber",WIRE,6,4)
	# The runs continuing through the guides are skinned to the actual case.
	for i in [1,2]:
		var z:float=[.0,.542,.486][i]
		tube([Vector3(.401,.718,.072),Vector3(.402,.710,.033+i*.008),
			Vector3(.424,.699,-.003),Vector3(1.075-z-.074,.693,-.012),
			Vector3(1.075-z,.689,-.012),Vector3(1.075-z,.665,-.012)],
			.00321 if i==1 else .00218,"rubber",WIRE,7,4)
	if gear.get("desk") in [2,3,4]:
		Upgrades.Mono.cable_box(self)
		return
	tube([Vector3(.401,.718,.072),Vector3(.362,.577,.116),
		Vector3(.32,.273,.114),Vector3(.35,.168,.088),Vector3(.393,.13,.06)],
		.00311,"rubber",WIRE,7,4)
	tube([Vector3(.393,.13,.06),Vector3(.413,.186,.018),Vector3(.450,.338,-.011),
		Vector3(.476,.547,-.007),Vector3(.531,.693,-.003),Vector3(.63,.691,-.012),
		Vector3(.651,.665,-.012)],.00356,"rubber",WIRE,7,4)
	_floor_strip()
	# Existing plugs and their cable routes remain on their exact contacts.
	for i in 3:
		var x := .14+i*.053
		cylinder(Vector3(x,.047,.172),Vector3(x,.08,.172),.016,"rubber",WIRE,12,.013)
		tube([Vector3(x,.068,.172),Vector3(x,.084,.144),Vector3(x+.05,.054,.107),
			Vector3(.315,.034,.045),Vector3(.393,.13,.06)],.0037,"rubber",WIRE,6,4)

func _base_mousepad() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(self,[remodel.specification("mat_base",Vector3(.308,.757,.529))],Callable(self,"_native_base_mousepad"),["print"])

func _native_base_mousepad() -> void:
	box(Vector3(.308,.757,.529),Vector3(.228,.0036,.203),"rubber",Color("33302d"),.0016)
	panel(Vector3(.308,.75892,.529),RIGHT*.2275,FRONT*.2025,"print",WHITE,_decal(2,2,764,636))

func _floor_strip() -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(self,[remodel.specification("floor_strip_vintage",Vector3.ZERO)],Callable(self,"_native_floor_strip"),["amber"])

func _native_floor_strip() -> void:
	box(Vector3(.227,.026,.172),Vector3(.267,.043,.067),"plastic",Color("a99d85"),.004)
	shade(Vector3(.227,.0017,.172),.317,.107,.38)
	for i in 4:
		var x := .14+i*.053
		cylinder(Vector3(x,.045,.172),Vector3(x,.048,.172),.02,"rubber",Color("6e6555"),16)
		cylinder(Vector3(x,.048,.172),Vector3(x,.0488,.172),.018,"plastic",Color("a39a88"),16)
		if i==3:
			for dx in [-.006,.006]:
				cylinder(Vector3(x+dx,.048,.172),Vector3(x+dx,.049,.172),.0025,"rubber",WIRE,8)
	box(Vector3(.329,.048,.172),Vector3(.019,.005,.028),"amber",Color("8b3c23"),.001)
