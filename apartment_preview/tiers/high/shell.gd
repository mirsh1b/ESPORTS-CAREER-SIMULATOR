## Architecture of the 15th-floor apartment, 6.00 x 4.10 metres inside
## the interior envelope. X east, +Y up, north-facing glazing at z=0.
## The city is a separate module; this file never touches a career save.
extends Node3D
const Occlusion:=preload("res://apartment_preview/shell/occlusion.gd")
const Craft:=preload("res://apartment_preview/kitchen/craft.gd")
const Finishes:=preload("res://apartment_preview/tiers/high/finishes.gd")
const Vent:=preload("res://apartment_preview/tiers/high/vent.gd")
const HistoricPalette:=preload("res://apartment_preview/shell/palette.gd")
const BathFold:=preload("res://apartment_preview/tiers/high/bath_fold.gd")
const WetRoom:=preload("res://apartment_preview/tiers/high/wet_room.gd")
const BAY:=Rect2(.14,.038,2.92,2.442)
const SILL:=.820
const HEAD:=2.230
const H:=2.640
const WIDTH:=6.0
const DEPTH:=4.1
var c:Craft
var masonry:Node3D
var fittings:Node3D
var floor_detail:Node3D

func _ready():
	c=Craft.new()
	Finishes.install(c)
	masonry=c.part(self,"Masonry")
	fittings=c.part(self,"ArchitecturalDetails")
	floor_detail=c.part(self,"Underfoot")
	_envelope()
	_flooring()
	_windows()
	_thresholds()
	_architecture()
	WetRoom.new().build(self,c)
	c.bake()

func owns_exterior_windows()->bool:
	return true

func _solid(id:String,at:Vector3,size:Vector3,material:String="hi_warm_wall",rounding:float=0.):
	c.box(masonry,at,size,material,rounding)
	c.collider(masonry,at,size,id)
	Occlusion.add_wall(masonry,Transform3D(Basis.IDENTITY,at),size)

func _north(a:float,b:float,bottom:float=0.,top:float=H):
	if b<=a or top<=bottom:
		return
	_solid("NorthWall",Vector3((a+b)*.5,(bottom+top)*.5,-.090),Vector3(b-a,top-bottom,.180))

func _envelope():
	_solid("Slab",Vector3(WIDTH*.5,-.057,DEPTH*.5),Vector3(WIDTH+.27,.114,DEPTH+.27),"hi_slate")
	_solid("Ceiling",Vector3(WIDTH*.5,H+.052,DEPTH*.5),Vector3(WIDTH+.232,.104,DEPTH+.197),"hi_ceiling")
	_solid("WestWall",Vector3(-.085,H*.5,DEPTH*.5),Vector3(.17,H,DEPTH+.16))
	_solid("EastWall",Vector3(WIDTH+.087,H*.5,DEPTH*.5),Vector3(.174,H,DEPTH+.16))
	_solid("SouthWall",Vector3(1.663,H*.5,DEPTH+.083),Vector3(3.326,H,.166))
	_solid("SouthWall",Vector3(5.098,H*.5,DEPTH+.083),Vector3(1.804,H,.166))
	_solid("EntranceLintel",Vector3(3.761,2.427,DEPTH+.083),Vector3(.866,.426,.166))
	_north(0.,BAY.position.x)
	_north(BAY.end.x,3.70)
	_north(5.30,WIDTH)
	_north(3.70,5.30,0.,SILL)
	_north(3.70,5.30,HEAD,H)
	_north(BAY.position.x,BAY.end.x,0.,BAY.position.y)
	_north(BAY.position.x,BAY.end.x,BAY.end.y,H)
	c.collider(masonry,Vector3(1.60,1.26,-.144),Vector3(BAY.size.x,BAY.size.y,.027),"WindowOutsideGuard")
	_solid("RoomSwitchPier",Vector3(3.539,1.32,1.252),Vector3(.078,2.64,2.504),"hi_concrete",.002)
	# Thin, acoustic wet-room partition with a real folded opening.
	_solid("BathroomNorth",Vector3(5.18,1.32,2.468),Vector3(1.64,2.64,.064),"hi_concrete")
	_solid("BathroomEnd",Vector3(4.402,1.32,2.668),Vector3(.084,2.64,.302),"hi_concrete")
	_solid("BathroomFar",Vector3(4.402,1.32,3.828),Vector3(.084,2.64,.544),"hi_concrete")
	_solid("BathroomLintel",Vector3(4.402,2.365,3.186),Vector3(.084,.550,.732),"hi_concrete")
	# Low matte reveals, doors may open but the physical room never loses
	# its outside boundary. Window vents remain independently interactive.
	c.collider(masonry,Vector3(4.5,(HEAD+SILL)*.5,-.144),Vector3(1.60,HEAD-SILL,.027),"WindowOutsideGuard")

func _flooring():
	var rng:=RandomNumberGenerator.new()
	rng.seed=18059
	for i in 7:
		var shade:=c.materials["hi_oak"].duplicate() as StandardMaterial3D
		shade.albedo_color=Color.from_hsv(.082+rng.randf_range(-.012,.013),.065+rng.randf_range(-.015,.021),rng.randf_range(.53,.65))
		shade.roughness=.63
		c.materials["oak_variant_%d"%i]=shade
	for row in 15:
		var x0:=row*3.50/15.
		var x1:=(row+1)*3.50/15.
		var shifts:Array[float]=[0.,.619+float(row%3)*.338,2.241+float(row%3)*.342,DEPTH]
		for piece in range(1,shifts.size()):
			var zz:=.5*(shifts[piece]+shifts[piece-1])
			c.box(floor_detail,Vector3((x0+x1)*.5,.00035,zz),
				Vector3(x1-x0-.00105,.001,shifts[piece]-shifts[piece-1]-.0011),"oak_variant_%d"%rng.randi_range(0,6))
	# Lapped, large ceramic slabs meet timber in a recessed bronze seam.
	_tile_region(3.50,WIDTH,0.,2.443,.72,.68,"hi_stone")
	_tile_region(3.50,4.31,2.449,DEPTH,.583,.682,"hi_stone")
	_tile_region(4.41,WIDTH,2.502,DEPTH,.532,.411,"hi_quartz")
	c.box(fittings,Vector3(3.497,.0013,2.05),Vector3(.008,.0029,4.1),"hi_bronze")
	c.box(fittings,Vector3(4.378,.0034,3.189),Vector3(.050,.0065,.746),"hi_bronze",.001)
	# Thin shadow-gap skirts, not white floating outlines.
	for x in [.015,5.987]:
		c.box(fittings,Vector3(x,.037,2.05),Vector3(.029,.074,4.10),"hi_jamb")
	for part:Vector2 in [Vector2(0.,3.18),Vector2(4.19,6.)]:
		c.box(fittings,Vector3((part.x+part.y)*.5,.037,4.086),Vector3(part.y-part.x,.074,.028),"hi_jamb")
	for part:Vector2 in [Vector2(0.,.14),Vector2(3.06,3.70),Vector2(5.30,6.)]:
		c.box(fittings,Vector3((part.x+part.y)*.5,.037,.015),Vector3(part.y-part.x,.074,.030),"hi_jamb")

func _tile_region(x0:float,x1:float,z0:float,z1:float,ds:float,dt:float,tint:String):
	for ix in ceili((x1-x0)/ds):
		var a:=x0+ix*ds
		var b:=minf(a+ds,x1)
		for iz in ceili((z1-z0)/dt):
			var k:=z0+iz*dt
			var w:=minf(k+dt,z1)
			c.box(floor_detail,Vector3((a+b)*.5,.0004,(k+w)*.5),Vector3(b-a-.0025,.0011,w-k-.0025),tint)

func _windows():
	var palette:=HistoricPalette.make()
	palette["door_paint"]=c.materials.hi_frame
	palette["ivory"]=c.materials.hi_jamb
	palette["jamb_dark"]=c.materials.hi_slate
	palette["brass"]=c.materials.hi_bronze
	palette["steel_old"]=c.materials.hi_nickel
	palette["rubber"]=c.materials.hi_rubber
	_panorama(palette)
	_glazed(3.70,5.30,.565,"kitchen",palette)

func _panorama(palette:Dictionary):
	var group:=c.part(fittings,"PanoramaRoom")
	var edges:=[.163,1.117,2.079,3.037]
	for x:float in edges:
		c.box(group,Vector3(x,1.259,-.079),Vector3(.046,2.442,.148),"hi_frame",.002)
		c.box(group,Vector3(x-.016,1.259,-.004),Vector3(.004,2.438,.005),"hi_bronze")
	for y:float in [.061,2.457]:
		c.box(group,Vector3(1.6,y,-.079),Vector3(2.92,.046,.15),"hi_frame",.002)
	for i in 2:
		_lite(group,edges[i]+.023,edges[i+1]-.023,.084,2.434)
	# Keep the geared opening leaf in the right bay, with a fixed transom above.
	for y:float in [1.827,2.195]:
		c.box(group,Vector3(2.558,y,-.09),Vector3(.916,.044,.146),"hi_frame",.002)
	_lite(group,2.102,3.014,.084,1.805)
	_lite(group,2.102,3.014,2.217,2.434)
	var sash:=Vent.new()
	sash.configure("room",2.09,3.012,palette)
	add_child(sash)

func _glazed(a:float,b:float,divide:float,id:String,palette:Dictionary):
	var group:=c.part(fittings,"Panorama"+id.capitalize())
	var mid:=(a+b)*.5
	var cross:=lerpf(a,b,divide)
	# Recessed aluminium frames, low sill caps and deep stone reveals.
	for x in [a+.023,b-.023]:
		c.box(group,Vector3(x,(HEAD+SILL)*.5,-.098),Vector3(.048,HEAD-SILL,.147),"hi_frame",.0022)
		c.box(group,Vector3(x+(.026 if x<mid else -.026),(HEAD+SILL)*.5,-.019),
			Vector3(.011,HEAD-SILL,.027),"hi_bronze",.0013)
	for y in [SILL+.023,HEAD-.023]:
		c.box(group,Vector3(mid,y,-.089),Vector3(b-a,.045,.147),"hi_frame",.0022)
	c.box(group,Vector3(cross,(HEAD+SILL)*.5,-.098),Vector3(.047,HEAD-SILL-.057,.147),"hi_frame",.0021)
	c.box(group,Vector3((b+cross)*.5,1.827,-.093),Vector3(b-cross-.047,.044,.138),"hi_frame",.0021)
	c.box(group,Vector3(mid,SILL+.001,.021),Vector3(b-a+.074,.038,.292),"hi_quartz",.005, Basis.IDENTITY,2)
	c.collider(group,Vector3(mid,SILL,.080),Vector3(b-a+.067,.052,.161),"StoneWindowSill")
	c.box(group,Vector3(mid,SILL-.030,.151),Vector3(b-a+.057,.011,.013),"hi_bronze",.0015)
	_lite(group,a+.041,cross-.025,SILL+.049,HEAD-.044)
	_lite(group,cross+.026,b-.041,SILL+.049,1.805)
	var sash:=Vent.new()
	var offset:=0. if id=="room" else -.80
	sash.position.x=offset
	sash.configure(id,cross+.011-offset,b-.047-offset,palette)
	add_child(sash)
	# The heating convector is integrated into the wall band. No floor
	# unit beneath the handles or in the reach of the hanging panels.
	c.box(group,Vector3(mid,.579,.027),Vector3((b-a)*.64,.303,.066),"hi_jamb",.005)
	for i in 28:
		c.box(group,Vector3(mid+(i-13.5)*.032,.675,.063),Vector3(.015,.052,.003),"hi_shade",.001)
	c.box(group,Vector3(mid,.716,.066),Vector3((b-a)*.63,.011,.012),"hi_bronze",.001)

func _lite(group:Node3D,a:float,b:float,y0:float,y1:float):
	var sheet:=MeshInstance3D.new()
	var pane:=BoxMesh.new()
	pane.size=Vector3(b-a,y1-y0,.007)
	sheet.mesh=pane
	sheet.material_override=c.materials.hi_tint
	sheet.position=Vector3((a+b)*.5,(y0+y1)*.5,-.133)
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(sheet)

func _thresholds():
	var trim:=c.part(fittings,"EntryPortal")
	c.box(trim,Vector3(3.761,1.05,4.105),Vector3(.848,2.088,.053),"hi_walnut",.007)
	c.collider(trim,Vector3(3.761,1.05,4.105),Vector3(.862,2.10,.058),"ClosedEntry")
	for x in [3.336,4.187]:
		c.box(trim,Vector3(x,1.062,4.078),Vector3(.044,2.124,.082),"hi_frame",.004)
	c.box(trim,Vector3(3.761,2.118,4.078),Vector3(.894,.055,.084),"hi_frame",.004)
	# Concealed latch and thumb turn, quiet touchpoints instead of a
	# chrome spotlight. Exterior door remains a closed prop.
	c.box(trim,Vector3(4.058,1.041,4.070),Vector3(.049,.188,.014),"hi_bronze",.008)
	c.rod(trim,Vector3(4.060,1.055,4.047),Vector3(3.924,1.055,4.047),.012,"hi_bronze",12)
	c.cyl(trim,Vector3(4.060,.994,4.065),.018,.016,"hi_knurl",20,Basis(Vector3.RIGHT,PI*.5))
	c.cyl(trim,Vector3(3.766,1.560,4.070),.008,.012,"hi_nickel",16,Basis(Vector3.RIGHT,PI*.5))
	for z in [2.817,3.563]:
		c.box(trim,Vector3(4.371,1.063,z),Vector3(.136,2.127,.047),"hi_frame",.0026)
	c.box(trim,Vector3(4.371,2.101,3.190),Vector3(.136,.072,.784),"hi_frame",.0026)
	var fold:=BathFold.new()
	fold.position=Vector3(-.843,0.,-.699)
	fold.finishes={
		"ivory":c.materials.hi_bronze,"paint":c.materials.hi_jamb,
		"door_paint":c.materials.hi_walnut,"jamb_dark":c.materials.hi_frame,
		"steel_old":c.materials.hi_nickel
	}
	add_child(fold)

func _architecture():
	# Dark bronze channels are recessed into stepped ceiling wings;
	# lighting itself is set by the separate photographic light module.
	for dims:Array in [
		[Vector3(.21,2.604,2.07),Vector3(.410,.071,4.10),Vector3(.418,2.568,2.08),Vector3(.016,.017,3.72)],
		[Vector3(4.75,2.597,.179),Vector3(2.50,.086,.371),Vector3(4.75,2.557,.366),Vector3(2.29,.013,.012)],
		[Vector3(5.828,2.59,1.310),Vector3(.344,.1,2.22),Vector3(5.646,2.545,1.310),Vector3(.014,.017,1.96)]
	]:
		c.box(fittings,dims[0],dims[1],"hi_ceiling",.006)
		c.box(fittings,dims[2],dims[3],"hi_frame",.0015)
		var inner:Vector3=Vector3(maxf(.008,dims[3].x-.004),.003,maxf(.005,dims[3].z-.004))
		c.box(fittings,dims[2]-Vector3.UP*.009,inner,"hi_diffuser",.0009)
	# The slender bronze/leather-acoustic wall on the west is kept flush
	# enough that the new workstation and bed preserve their rig anchors.
	c.box(fittings,Vector3(.015,1.313,1.07),Vector3(.026,2.536,2.17),"hi_felt",.008)
	for col in 24:
		var z:=.060+.090*col
		c.box(fittings,Vector3(.036,1.309,z),Vector3(.020,2.524,.046),"hi_walnut",.004)
	# Mirror lining ties the foyer to the room without a fake wide shot.
	# Its separately placed bronze channels read correctly in all lighting.
	c.box(fittings,Vector3(2.84,1.558,4.087),Vector3(.67,1.38,.022),"hi_frame",.012,Basis.IDENTITY,2)
	preload("res://apartment_preview/shell/mirror.gd").mount(self,Vector3(2.84,1.558,4.074),Vector2(.602,1.31),PI)
