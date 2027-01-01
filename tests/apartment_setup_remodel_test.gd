extends SceneTree
# Asset-only functional regression suite; no career, save, room or simulation.
const Station=preload("res://apartment_preview/tiers/high/pc/station.gd")
const BaseDesk=preload("res://apartment_preview/room/desk.gd")
const BaseChair=preload("res://apartment_preview/room/chair.gd")
const MiddleDesk=preload("res://apartment_preview/tiers/middle/workstation.gd")
const MiddleChair=preload("res://apartment_preview/tiers/middle/chair_style.gd")
const FULL=["monitor","mouse","keyboard","chair","desk","case","cpu","gpu","ram","ssd","board","power","cooling"]
var checks=0
var failed=0
var signatures:Dictionary={}
func _initialize():call_deferred("_run")
func check(v:bool,msg:String):
	checks+=1
	if not v:
		failed+=1
		printerr("FAIL ",msg)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func basis(v:Basis)->Array:return [vec(v.x),vec(v.y),vec(v.z)]
func tf(v:Transform3D)->Array:return [basis(v.basis),vec(v.origin)]
func signature(f:Station)->Dictionary:
	var a=f.get_monitor_anchor()
	var p=f._desk.moving_parts
	var r={"monitor_center":vec(a.center),"monitor_size":[a.size.x,a.size.y],"case_center":vec(f.get_case_center()),"grip_closed":vec(f.get_case_pose(0.).right),"grip_open":vec(f.get_case_pose(f.OPEN_TIME).right),"body_transform":tf(f.global_transform),"seat_center":vec(f._chair.root.get_node("Swivel/Seat_centre").global_position)}
	var nodes={}
	for k in p:
		if p[k] is Node3D:nodes[k]=tf(p[k].global_transform)
	r["parts"]=nodes
	return r
func _one(id:String,gear:Dictionary,furniture:int):
	var host=Node3D.new();root.add_child(host);host.set_meta("pc_setup",gear);host.set_meta("tier_id",&"middle" if furniture==1 else (&"high" if furniture==2 else &"starter"))
	var f=Station.new();f.fixture_frame=Transform3D.IDENTITY
	if furniture==0:f.fit_furniture(BaseDesk.new(),BaseChair.new())
	if furniture==1:f.fit_furniture(MiddleDesk.new(),MiddleChair.new())
	host.add_child(f);f.set_physics_process(false)
	var p=f._desk.moving_parts
	check(f.get_pc_state()=="off",id+" initial off")
	for key in ["W","A","S","D","Mouse","LeftClick","PowerSwitch","Firmware","Starting","Desktop","Meter","Cursor","Tower"]:
		check(p.has(key),id+" canonical part "+key)
	if not p.has("Desktop") or not p.has("Mouse"):host.free();return
	# Assert that installed model groups actually loaded rather than silently falling back.
	check(host.find_child("DeskRealism",true,false)!=null,id+" desk visual loaded")
	check(host.find_child("BlenderTowerVisuals",true,false)!=null,id+" tower visual loaded")
	check(host.find_child("RealMonitor_*",true,false)!=null,id+" monitor visual loaded")
	check(host.find_child("KeyboardStatic_Photoreal_*",true,false)!=null,id+" keyboard visual loaded")
	for key in ["W","A","S","D","Mouse","LeftClick"]:
		check(p[key].find_child(key+"_Photoreal_*",true,false)!=null,id+" loaded moving visual "+key)
	if gear.get("chair",0)==0:
		check(host.find_child("Blender_RunningGear",true,false)!=null,id+" base chair visual loaded")
	else:
		check(host.find_child("Remodeled_*",true,false)!=null,id+" gaming chair visual loaded")
	signatures[id]=signature(f)
	check(p.has("Portrait")==gear.has("secondary"),id+" portrait")
	check(p.has("RGBRemote")==(gear.get("desk")==4),id+" premium remote")
	check(not p.Desktop.visible,id+" screen off")
	check(f.apt_interact(null,"power_desk"),id+" power button")
	f.advance_pc(.06);check(p.PowerSwitch.position.x<-.001,id+" power press")
	f.advance_pc(3.);check(f.get_pc_state()=="on" and p.Desktop.visible,id+" boot desktop")
	check(p.PowerSwitch.position.is_zero_approx(),id+" power release")
	if p.has("Portrait"):check(p.Portrait.visible,id+" portrait power")
	var tex:=ImageTexture.create_from_image(Image.create(32,18,false,Image.FORMAT_RGB8))
	f.set_browser_texture(tex);check(f.get_desktop_texture()==tex,id+" actual texture")
	var texture2:=ImageTexture.create_from_image(Image.create(18,32,false,Image.FORMAT_RGB8))
	f.set_side_texture(texture2)
	if p.has("Portrait"):check(f._mats.get_surface("browser_side").albedo_texture==texture2,id+" independent portrait")
	check(f.get_desktop_texture()==tex,id+" main texture retained")
	f.set_pc_working(true);check(p.Cursor.visible,id+" cursor on")
	f.set_monitor_overlay(true);check(not p.Cursor.visible,id+" cursor overlay suppress")
	f.set_monitor_overlay(false);check(p.Cursor.visible,id+" cursor overlay restore")
	f.set_pointer_uv(Vector2(.25,.5));var cursor=p.Cursor.position
	f.set_pointer_uv(Vector2(.75,.5));check(cursor.distance_to(p.Cursor.position)>.02,id+" cursor position")
	f.set_key_weights(Vector4.ONE)
	for key in ["W","A","S","D"]:check(p[key].position.y<-.001,id+" actual press "+key)
	f.set_key_weights(Vector4.ZERO)
	for key in ["W","A","S","D"]:check(p[key].position.is_zero_approx(),id+" actual release "+key)
	var click_before=p.LeftClick.transform;f.set_mouse_down(1.);check(not p.LeftClick.transform.is_equal_approx(click_before),id+" mouse click")
	f.set_mouse_down(0.);check(p.LeftClick.transform.is_equal_approx(click_before),id+" mouse release")
	f.set_mouse_shift(Vector3(.006,0.,-.005));check(p.Mouse.position.distance_to(Vector3(.006,0.,-.005))<.0001,id+" mouse translation")
	f.set_mouse_shift(Vector3.ZERO);check(p.Mouse.position.is_zero_approx(),id+" mouse return")
	var fans=f._desk.tower.rotors;check(not fans.is_empty(),id+" fan count")
	var old=[]
	for node in fans:old.append(node.basis)
	f._desk.tower.animate_fans(1.,.04)
	for i in fans.size():check(not fans[i].basis.is_equal_approx(old[i]),id+" rotate fan")
	var hinge=f._desk.tower.panel_hinge;var closed=hinge.transform
	f.set_case_open(true);check(not hinge.transform.is_equal_approx(closed),id+" panel hinge opens")
	check(f.get_case_state().opened,id+" opened state")
	f.set_case_open(false);check(hinge.transform.is_equal_approx(closed),id+" panel hinge closes")
	var seat=f._chair.root.get_node("Swivel/Seat_centre").global_position
	f.set_seated_weight(1.);check(not f._chair.root.get_node("Swivel/Seat_centre").global_position.is_equal_approx(seat),id+" seated marker")
	f.set_seated_weight(0.);check(f._chair.root.get_node("Swivel/Seat_centre").global_position.is_equal_approx(seat),id+" seat returns")
	f.set_pc_power(false);check(not p.Desktop.visible and not p.Cursor.visible,id+" shutdown")
	if p.has("Portrait"):check(not p.Portrait.visible,id+" portrait shutdown")
	for key in ["CaseGlow","CaseLight","EdgeLights","DeskWash","Underlight","BiasLight"]:
		if p.has(key):check(not p[key].visible,id+" circuit shutdown "+key)
	host.free();print("FIXTURE_TEST ",id)
func _run():
	var args=OS.get_cmdline_user_args()
	_one("base-high",{},2)
	for t in range(1,5):
		var g={}
		for k in FULL:g[k]=t
		if t==4:g.secondary=t
		_one("matched-%d"%t,g,0)
		if t<4:
			g.secondary=5-t
			_one("matched-%d-secondary"%t,g,0)
	for i in 12:
		var g={}
		for j in FULL.size():g[FULL[j]]=(i+j*3)%5
		for k in g.keys():
			if g[k]==0:g.erase(k)
		if i%2==0:g.secondary=(i%4)+1
		_one("mixed-%02d"%i,g,i%3)
	if args.size()>0:
		var out=FileAccess.open(args[0],FileAccess.WRITE);out.store_string(JSON.stringify(signatures,"\t"));out.close()
	print("WORKSPACE QA checks=",checks," failed=",failed)
	quit(1 if failed>0 else 0)
