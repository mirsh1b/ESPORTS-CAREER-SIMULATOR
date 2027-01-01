extends SceneTree
# Original floor PC's real extraction/turn/lid cycle, with no career load.
const BaseDesk=preload("res://apartment_preview/room/desk.gd")
const BaseChair=preload("res://apartment_preview/room/chair.gd")
const Palette=preload("res://apartment_preview/room/surfaces.gd")
const Computer=preload("res://apartment_preview/room/old_pc.gd")
const CaseMotion=preload("res://apartment_preview/room/case_motion.gd")
const MiddleDesk=preload("res://apartment_preview/tiers/middle/workstation.gd")
const MiddleChair=preload("res://apartment_preview/tiers/middle/chair_style.gd")
const MiddleMats=preload("res://apartment_preview/tiers/middle/workstation_materials.gd")
const MiddleCase=preload("res://apartment_preview/tiers/middle/case_style.gd")
var checks:=0
var failures:=0
var result:Dictionary={}
func _initialize():call_deferred("_run")
func ck(ok:bool,msg:String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",msg)
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func basis(v:Basis)->Array:return [vec(v.x),vec(v.y),vec(v.z)]
func tf(v:Transform3D)->Array:return [basis(v.basis),vec(v.origin)]
func test(mid:bool):
	var id:="middle" if mid else "starter"
	var host:=Node3D.new();root.add_child(host);host.set_meta("pc_setup",{})
	var desk:Variant=MiddleDesk.new() if mid else BaseDesk.new()
	var chair:Variant=MiddleChair.new() if mid else BaseChair.new()
	var mats:Variant=MiddleMats.new() if mid else Palette.new()
	mats.prepare();desk.assemble(host,mats,"WritingDesk",5014)
	var pc:=Computer.new();pc.fit(host,desk)
	var motion:=CaseMotion.new()
	if mid:motion._art=MiddleCase.new()
	motion.fit(host,desk)
	chair.assemble(host,mats,"OfficeChair",9917)
	mats.finish()
	var parts:Dictionary=desk.moving_parts
	ck(pc.state=="off",id+" initial off")
	ck(pc.push_switch(),id+" power switch")
	pc.advance(.06);ck(parts.PowerSwitch.position.x<-.001,id+" power travel")
	pc.advance(3.);ck(pc.state=="on" and parts.Desktop.visible,id+" screen on")
	ck(parts.PowerSwitch.position.is_zero_approx(),id+" switch release")
	var closed=motion.state()
	ck(motion.toggle(),id+" extract")
	ck(not motion.toggle(),id+" block while moving")
	var path:Array=[]
	for i in 35:
		motion.advance(.07,true)
		var a=motion.state()
		var e=motion.sample(a.time)
		ck(a.body_transform.is_equal_approx(e.body_transform),id+" actual body sample")
		ck(a.cover_transform.is_equal_approx(e.cover_transform),id+" actual lid sample")
		path.append([tf(a.body_transform),tf(a.cover_transform),vec(a.left),vec(a.right)])
	var opened=motion.state()
	ck(opened.opened and not opened.moving and is_equal_approx(opened.flat,1.),id+" fully opened")
	ck(motion.toggle(),id+" return")
	for i in 35:motion.advance(.07,true)
	var end=motion.state()
	ck(not end.opened and not end.moving,id+" returned")
	ck(closed.body_transform.is_equal_approx(end.body_transform) and closed.cover_transform.is_equal_approx(end.cover_transform),id+" exact restore")
	pc.power(false);ck(not parts.Desktop.visible,id+" shutdown")
	result[id]=path
	host.free()
func _run():
	test(false);test(true)
	var args=OS.get_cmdline_user_args()
	if args.size()>0:
		var file=FileAccess.open(args[0],FileAccess.WRITE);file.store_string(JSON.stringify(result,"\t"));file.close()
	print("LEGACY CASE QA checks=",checks," failed=",failures)
	quit(1 if failures>0 else 0)
