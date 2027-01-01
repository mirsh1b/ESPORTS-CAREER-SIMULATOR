extends "res://apartment_preview/tiers/middle/meshkit.gd"

const Occlusion := preload("res://apartment_preview/shell/occlusion.gd")
const P := preload("res://apartment_preview/tiers/middle/plan.gd")
const IVORY := Color("ddd8c9")
const HALL_BONE := Color("d2cabe")
const MILK := Color("e1e1d5")
const TEAL := Color("5b7777")
const TEAL_DARK := Color("4a6364")
const OAK := Color("b89570")
const REVEAL := Color("d2cec0")
const GROUT := Color("8a8980")
const PVC := Color("cccac0")
const IRON := Color("4c5352")
const METAL := Color("a8a99d")
const RUBBER := Color("535857")
var install_preview_windows := false
var _shape_id := 0

func populate() -> void:
	assert(P.area_upper_bound()<=P.AREA_LIMIT)
	_floor()
	_paint_shell()
	_partitions()
	_finish_edges()
	if install_preview_windows:
		_window(P.WINDOW_ROOM,"Living",.57)
		_window(P.WINDOW_KITCHEN,"Galley",.58)
	_doorways()
	_radiator(2.255)
	_radiator(4.195)
	_accent()

func _floor() -> void:
	box(Vector3(P.WIDTH*.5,-.064,P.DEPTH*.5),Vector3(P.WIDTH,.121,P.DEPTH),"void",GROUT)
	collider("Floor",Vector3(P.WIDTH*.5,-.071,P.DEPTH*.5),Vector3(P.WIDTH,.142,P.DEPTH))
	# Match the opaque visual slab, not the slightly thicker collider.
	Occlusion.add_wall(root,Transform3D(Basis.IDENTITY,Vector3(P.WIDTH*.5,-.064,P.DEPTH*.5)),Vector3(P.WIDTH,.121,P.DEPTH))
	# Wide, staggered matt oak boards, not the old herringbone parquet.
	var x := P.WALL
	var row := 0
	while x<P.ROOM_DIVIDER-.035:
		var width := minf(.176,P.ROOM_DIVIDER-.035-x)
		if width<.012:break
		var z:=P.WALL
		var first:=true
		while z<P.DEPTH-P.WALL:
			var length:=rng.randf_range(.71,1.10)
			if first:length=.445+.175*cos(1.618*row)
			length=minf(length,P.DEPTH-P.WALL-z)
			if length<.020:break
			var grain:=Color("b8a489").lerp(Color("cab69a"),rng.randf_range(.24,.69))
			var c := Vector3(x+width*.5,.00025,z+length*.5)
			box(c-UP*.0038,Vector3(width-.00156,.0039,length-.00123),"floor_oak",grain,.00076,.92)
			# Physical UV scale, long stave direction under the same world-length profile.
			var dx:=rng.randf_range(.004,.73)
			var dy:=rng.randf_range(.001,.80)
			panel(c,RIGHT*(width-.00183),FRONT*(length-.0019),"floor_oak",grain,
				Rect2(dx,dy,width/.24,length/1.53))
			z+=length
			first=false
		x+=width
		row+=1
	_tiles(Rect2(3.076,.13,2.514,2.298),Color("c5c6b8"),.591)
	_tiles(Rect2(3.076,2.428,1.012,1.747),Color("b8b4a7"),.557)
	_tiles(Rect2(4.185,2.572,1.400,1.593),Color("a9ada6"),.438)
	# Slim steel inlay over the expansion joint, flush with the floor.
	box(Vector3(P.ROOM_DIVIDER,.0015,3.51),Vector3(.020,.0030,.922),"steel",Color("99978a"),.00065)
	box(Vector3(4.142,.0015,3.379),Vector3(.020,.0030,.807),"steel",Color("a8a799"),.00068)
	box(Vector3(3.569,.0015,2.451),Vector3(.891,.0030,.020),"steel",Color("9d9a8f"),.00067)

func _tiles(rect:Rect2,k:Color,tile:float) -> void:
	box(Vector3(rect.get_center().x,-.004,rect.get_center().y),
		Vector3(rect.size.x,.005,rect.size.y),"void",GROUT)
	var z:=rect.position.y
	var row := 0
	while z<rect.end.y-.011:
		var d:=minf(rect.end.y-z,tile)
		var x:=rect.position.x
		var skew:=tile*.5 if row%3==1 else tile
		while x<rect.end.x-.012:
			var w:=minf(rect.end.x-x,skew)
			if w<.009:break
			var s:=Color(k).lerp(Color("acaca0"),rng.randf_range(.03,.24))
			var middle:=Vector3(x+w*.5,.0011,z+d*.5)
			box(middle-UP*.003,Vector3(w-.00215,.0048,d-.00215),"porcelain",s,.00086,.8)
			panel(middle,RIGHT*(w-.00235),FRONT*(d-.00243),"porcelain",s,
				Rect2(rng.randf(),rng.randf(),w/.62,d/.62))
			skew=tile
			x+=w
		z+=d;row+=1

func _part(c:Vector3,s:Vector3,tint:Color,label:String="Wall") -> void:
	if minf(s.x,minf(s.y,s.z))<=.001:return
	box(c,s,"paint",tint,.00182,1.)
	_shape_id+=1
	collider(label+str(_shape_id),c,s)
	Occlusion.add_wall(root,Transform3D(Basis.IDENTITY,c),s)

func _facade(a:float,b:float,y0:float,y1:float,k:Color) -> void:
	_part(Vector3((a+b)*.5,(y0+y1)*.5,P.WALL*.5),Vector3(b-a,y1-y0,P.WALL),k,"Facade")

func _paint_shell() -> void:
	var a:=P.WINDOW_ROOM
	var b:=P.WINDOW_KITCHEN
	_facade(0.,a.x,0.,P.CEILING,IVORY)
	_facade(a.y,b.x,0.,P.CEILING,MILK)
	_facade(b.y,P.WIDTH,0.,P.CEILING,MILK)
	for span in [a,b]:
		_facade(span.x,span.y,.0,P.WINDOW_SILL,MILK)
		_facade(span.x,span.y,P.WINDOW_HEAD,P.CEILING,IVORY)
	_part(Vector3(P.WALL*.5,P.CEILING*.5,P.DEPTH*.5),Vector3(P.WALL,P.CEILING,P.DEPTH),IVORY,"West")
	_part(Vector3(P.WIDTH-P.WALL*.5,P.CEILING*.5,P.DEPTH*.5),Vector3(P.WALL,P.CEILING,P.DEPTH),MILK,"East")
	var s:=P.DOOR_ENTRY
	var back:=P.DEPTH-P.WALL*.5
	_part(Vector3(s.x*.5,P.CEILING*.5,back),Vector3(s.x,P.CEILING,P.WALL),IVORY,"South")
	_part(Vector3((s.y+P.WIDTH)*.5,P.CEILING*.5,back),Vector3(P.WIDTH-s.y,P.CEILING,P.WALL),HALL_BONE,"South")
	_part(Vector3((s.x+s.y)*.5,(P.DOOR_HEAD+P.CEILING)*.5,back),
		Vector3(s.y-s.x,P.CEILING-P.DOOR_HEAD,P.WALL),HALL_BONE,"EntryLintel")
	# Stairwell door is a boundary body; the separate TierDoor controls selection.
	collider("EntranceClosed",Vector3(s.x+(s.y-s.x)*.5,P.DOOR_HEAD*.5,back),
		Vector3(s.y-s.x,P.DOOR_HEAD,.044))
	box(Vector3(P.WIDTH*.5,P.CEILING+.052,P.DEPTH*.5),Vector3(P.WIDTH,.104,P.DEPTH),"paint",MILK,.004)
	collider("Ceiling",Vector3(P.WIDTH*.5,P.CEILING+.063,P.DEPTH*.5),Vector3(P.WIDTH,.126,P.DEPTH))
	Occlusion.add_wall(root,Transform3D(Basis.IDENTITY,Vector3(P.WIDTH*.5,P.CEILING+.052,P.DEPTH*.5)),Vector3(P.WIDTH-.02,.104,P.DEPTH-.02))

func _slice_x(x:float,lo:float,hi:float,y0:float,y1:float,k:Color) -> void:
	_part(Vector3(x,(y0+y1)*.5,(lo+hi)*.5),Vector3(.096,y1-y0,hi-lo),k,"PartitionX")

func _slice_z(z:float,lo:float,hi:float,y0:float,y1:float,k:Color) -> void:
	_part(Vector3((lo+hi)*.5,(y0+y1)*.5,z),Vector3(hi-lo,y1-y0,.097),k,"PartitionZ")

func _partitions() -> void:
	var d:=P.DOOR_ROOM
	_slice_x(P.ROOM_DIVIDER,.13,d.x,.0,P.CEILING,IVORY)
	_slice_x(P.ROOM_DIVIDER,d.x,d.y,P.DOOR_HEAD,P.CEILING,IVORY)
	_slice_x(P.ROOM_DIVIDER,d.y,P.DEPTH-P.WALL,.0,P.CEILING,IVORY)
	d=P.DOOR_BATH
	_slice_x(P.BATH_SIDE,P.BATH_FRONT,d.x,.0,P.CEILING,MILK)
	_slice_x(P.BATH_SIDE,d.x,d.y,P.DOOR_HEAD,P.CEILING,MILK)
	_slice_x(P.BATH_SIDE,d.y,P.DEPTH-P.WALL,.0,P.CEILING,MILK)
	_slice_z(P.BATH_FRONT,P.BATH_SIDE,P.WIDTH-P.WALL,.0,P.CEILING,MILK)
	d=P.DOOR_KITCHEN
	_slice_z(P.KITCHEN_END,3.026,d.x,.0,P.CEILING,MILK)
	_slice_z(P.KITCHEN_END,d.x,d.y,P.DOOR_HEAD,P.CEILING,MILK)
	_slice_z(P.KITCHEN_END,d.y,P.BATH_SIDE,.0,P.CEILING,MILK)

func _skirt(a:Vector2,b:Vector2,internal:Vector3,k:Color) -> void:
	var d:=Vector3(b.x-a.x,0,b.y-a.y)
	var p:=Vector3((a.x+b.x)*.5,.034,(a.y+b.y)*.5)+internal*.010
	if d.length()<.05:return
	var z:=d.normalized()
	push(p,Basis(UP.cross(z),UP,z))
	box(Vector3.ZERO,Vector3(.018,.066,d.length()),"oak",k,.0031,1.1)
	box(Vector3(0,.034,0),Vector3(.013,.005,d.length()-.006),"oak",k.lightened(.064),.0011)
	pop()

func _finish_edges() -> void:
	var w:=P.WALL
	var rd:=P.ROOM_DIVIDER-.05
	_skirt(Vector2(w,w),Vector2(w,P.DEPTH-w),RIGHT,OAK)
	_skirt(Vector2(w,w),Vector2(rd,w),FRONT,OAK)
	_skirt(Vector2(w,P.DEPTH-w),Vector2(rd,P.DEPTH-w),-FRONT,OAK)
	_skirt(Vector2(rd,w),Vector2(rd,P.DOOR_ROOM.x),-RIGHT,OAK)
	_skirt(Vector2(rd,P.DOOR_ROOM.y),Vector2(rd,P.DEPTH-w),-RIGHT,OAK)
	_skirt(Vector2(P.ROOM_DIVIDER+.05,w),Vector2(P.WIDTH-w,w),FRONT,Color("d4cbb8"))
	_skirt(Vector2(P.WIDTH-w,w),Vector2(P.WIDTH-w,P.BATH_FRONT-.05),-RIGHT,Color("cdc8b5"))
	_skirt(Vector2(P.ROOM_DIVIDER+.05,w),Vector2(P.ROOM_DIVIDER+.05,P.DOOR_ROOM.x),RIGHT,Color("d0c4ae"))
	_skirt(Vector2(P.BATH_SIDE-.051,P.BATH_FRONT+.054),Vector2(P.BATH_SIDE-.051,P.DOOR_BATH.x),-RIGHT,Color("c5bdac"))
	_skirt(Vector2(P.BATH_SIDE-.051,P.DOOR_BATH.y),Vector2(P.BATH_SIDE-.051,P.DEPTH-w),-RIGHT,Color("c5bdac"))
	# Small ceiling shadow reveal, not a high-contrast frame over the view.
	var mist:=Color("c2beb1")
	box(Vector3(w+.011,P.CEILING-.016,P.DEPTH*.5),Vector3(.017,.033,P.DEPTH-2*w),"paint",mist,.002,1.)
	box(Vector3(P.WIDTH-w-.011,P.CEILING-.016,P.DEPTH*.5),Vector3(.017,.033,P.DEPTH-2*w),"paint",mist,.002,1.)
	box(Vector3(P.WIDTH*.5,P.CEILING-.016,w+.011),Vector3(P.WIDTH-2*w,.030,.018),"paint",mist,.002,1.)

func _window(span:Vector2,label:String,split:float) -> void:
	var width:=span.y-span.x
	var sill:=P.WINDOW_SILL
	var head:=P.WINDOW_HEAD
	var height:=head-sill
	var x:=(span.x+span.y)*.5
	var yc:=(sill+head)*.5
	var z:=.074
	# Deep modern replacement jamb, white uPVC on steel subframe,
	# seals and two real glass layers. No outdoor pavement in this scene.
	box(Vector3(x,sill-.003,.124),Vector3(width+.112,.040,.252),"stone",REVEAL,.0056)
	box(Vector3(x,sill+.022,z),Vector3(width,.042,.083),"abs",PVC,.0039)
	box(Vector3(x,head-.023,z),Vector3(width,.046,.083),"abs",PVC,.0039)
	for xx in [span.x+.022,span.y-.022]:
		box(Vector3(xx,yc,z),Vector3(.045,height-.071,.085),"abs",PVC,.0045)
		box(Vector3(xx,yc,.115),Vector3(.011,height-.102,.0042),"rubber",RUBBER,.00153)
	for yy in [sill+.044,head-.046]:
		box(Vector3(x,yy,.116),Vector3(width-.084,.011,.0037),"rubber",RUBBER,.00113)
	var mx:=lerpf(span.x,span.y,split)
	box(Vector3(mx,yc,z),Vector3(.054,height-.071,.089),"abs",PVC.darkened(.045),.0043)
	box(Vector3(mx+.02,yc,.118),Vector3(.0098,height-.085,.0045),"rubber",RUBBER,.0012)
	var bays:=[Vector2(span.x+.046,mx-.027),Vector2(mx+.029,span.y-.043)]
	for k in 2:
		var bay:Vector2=bays[k]
		var mid:float=(bay.x+bay.y)*.5
		var p := Vector3(mid,yc,.100)
		panel(p,RIGHT*(bay.y-bay.x),-UP*(height-.093),"glazing")
		panel(p-FRONT*.018,RIGHT*(bay.y-bay.x),-UP*(height-.093),"glazing",Color(.87,.947,.976,.43))
		# Silver spacer runs continuously, with corner gasket hidden in profile.
		box(Vector3(mid,sill+.056,.104),Vector3(bay.y-bay.x,.0066,.012),"steel",METAL,.0011)
		box(Vector3(mid,head-.053,.104),Vector3(bay.y-bay.x,.0066,.012),"steel",METAL,.0011)
		# A fixed safety barrier exists slightly outside the opening even
		# when the interior tilt sash is animated; the window isn't a door.
		collider(label+"FallBarrier"+str(k),Vector3(mid,yc,.046),Vector3(bay.y-bay.x,height-.075,.020))
	var yrail:=1.428
	box(Vector3((bays[1].x+bays[1].y)*.5,yrail,.102),Vector3(bays[1].y-bays[1].x,.037,.057),"abs",PVC,.0032)
	var hx:=float(bays[1].y)-.145
	box(Vector3(hx,1.397,.151),Vector3(.031,.029,.018),"abs",PVC,.0031)
	tube([Vector3(hx,1.397,.159),Vector3(hx,1.398,.184),Vector3(hx-.067,1.398,.184)],
		.0081,"abs",PVC,9,5)
	for yy in [1.50,2.136]:
		box(Vector3(mx+.029,yy,.129),Vector3(.028,.036,.021),"steel",METAL,.0034)
	# The range indicator and handle are setup paths for local E interactions.
	marker(label+"_WindowHandle",Vector3(hx-.036,1.397,.184))

func _door_trim_x(x:float,d:Vector2,k:Color) -> void:
	var half:=.066
	for z in [d.x+.014,d.y-.014]:
		box(Vector3(x,1.048,z),Vector3(half*2,2.095,.030),"oak",k,.0041)
		for s in [-1,1]:
			box(Vector3(x+.067*float(s),1.054,z),Vector3(.016,2.115,.069),"oak",k,.0041)
	box(Vector3(x,P.DOOR_HEAD-.007,(d.x+d.y)*.5),Vector3(half*2,.031,d.y-d.x-.05),
		"oak",k,.0031)

func _doorways() -> void:
	_door_trim_x(P.ROOM_DIVIDER,P.DOOR_ROOM,Color("c3a17c"))
	_door_trim_x(P.BATH_SIDE,P.DOOR_BATH,Color("b6a48c"))
	var d:=P.DOOR_ENTRY
	var x:=(d.x+d.y)*.5
	for xx in [d.x,d.y]:
		box(Vector3(xx,1.04,P.DEPTH-.116),Vector3(.062,2.092,.078),"steel",IRON,.005)
	box(Vector3(x,P.DOOR_HEAD-.02,P.DEPTH-.116),Vector3(d.y-d.x,.052,.082),"steel",IRON,.0041)
	box(Vector3(x,1.035,P.DEPTH-.104),Vector3(d.y-d.x-.066,2.059,.064),"laminate",Color("555954"),.008)
	var z:=P.DEPTH-.145
	panel(Vector3(x,1.039,z),-RIGHT*.738,-UP*1.988,"laminate",Color("676b60"))
	var handle:=Vector3(x-.272,1.019,z-.020)
	box(handle+FRONT*.016,Vector3(.034,.144,.012),"steel",IRON,.0043)
	tube([handle+FRONT*.006,handle-FRONT*.024,
		handle+Vector3(.117,0,-.024)],.009,"steel",METAL,13,5)
	cylinder(Vector3(x,1.433,z),Vector3(x,1.433,z-.007),.009,"chrome",METAL,16)
	marker("FrontDoorTarget",Vector3(x-.272,1.019,z-.03))

func _radiator(x:float) -> void:
	var z:=.238
	var y:=.342
	box(Vector3(x,y,z),Vector3(.772,.428,.109),"paint",Color("dcdacf"),.011)
	box(Vector3(x,y,z+.055),Vector3(.750,.399,.018),"paint",Color("d0d2c8"),.007)
	for i in 27:
		var xx:=x-.360+float(i)*.02769
		box(Vector3(xx,y,z+.065),Vector3(.012,.380,.0047),"paint",Color("bdc0b7"),.0029)
	for i in 24:
		var xx:=x-.343+float(i)*.02982
		box(Vector3(xx,y+.215,z),Vector3(.0132,.0014,.062),"void",Color("6d716c"),.00034)
	tube([Vector3(x-.325,.221,z),Vector3(x-.409,.219,z),Vector3(x-.436,.173,z-.027),
		Vector3(x-.436,.061,z-.075),Vector3(x-.436,.025,z-.091)],.014,"paint",Color("d1cec0"),10,4)
	cylinder(Vector3(x+.385,.463,z),Vector3(x+.439,.463,z),.015,"chrome",Color("aaa89d"),14)
	cylinder(Vector3(x+.438,.463,z),Vector3(x+.470,.463,z),.022,"abs",Color("b5b4ab"),14,.018)
	shade(Vector3(x,.002,z+.026),.98,.314,.28)
	collider("ConvectingRadiator",Vector3(x,.342,.245),Vector3(.774,.429,.113))

func _accent() -> void:
	# Two different signature surfaces: mineral teal beside the upholstered
	# headboard and oiled oak at the desk. No all-wall colour replacement.
	panel(Vector3(2.979,1.328,2.10),FRONT*1.63,-UP*2.568,"paint",Color("718983"))
	panel(Vector3(.1335,1.32,2.139),-FRONT*4.012,-UP*2.51,"paint",Color("738666"))
	var base:=2.761
	for i in 11:
		var z:=base+float(i)*.081
		box(Vector3(.156,1.302,z),Vector3(.039,2.454,.044),"oak",OAK.lerp(Color("c3a17e"),.54+.34*sin(float(i)*.79)),.0039)
