extends RefCounted
## Painted double casements, high ventilator, catch plates and cast iron
## radiators. The glass itself is deliberately non-shadowing; frames are not.

const Batch := preload("res://apartment_preview/shell/batch.gd")
const Vent := preload("res://apartment_preview/shell/vent.gd")
const WinterGlass:=preload("res://apartment_preview/shell/glazing.gd")
const SILL := .82
const HEAD := 2.23

var g: Batch
var host:Node3D

func build(batch: Batch, root:Node3D) -> void:
	g = batch
	host=root
	g.begin("RoomWindows")
	_window(1.10,2.80,.61,.030)
	_heating(1.95,1.10,12,2.911)
	# The side returns of both curtains stay gathered outside the glazing
	# even when the centre moves. Keep the standing camera out of those
	# folds at the wardrobe corner without blocking the sill or the pull.
	for anchor:float in [.927,2.987]:
		g.collision(Vector3(anchor,1.17,.229),Vector3(.158,2.136,.056),
			Basis.IDENTITY,"CurtainReturn")
	g.flush()
	g.begin("KitchenWindows")
	_window(4.50,6.10,.565)
	_heating(5.28,1.12,12,6.185)
	g.flush()

func _window(left: float, right: float, divide: float, overhang:=.0, variant_zone:="") -> void:
	var width := right-left
	var mid := (left+right)*.5
	var cross := left+width*divide
	var transom := 1.825
	var up := Vector3.UP
	var depth := Vector3.BACK
	# The living room has a broader, rounded pine sill under the sheers.
	# The leading edge and its collision follow the same overhang so the
	# eye stays clear of a pleat even when walking flush along the wall.
	var lip:=.140+overhang
	g.box(Vector3(mid,SILL+.007,.006+overhang*.5),Vector3(width+.112,.038,.268+overhang),"door_paint")
	g.box(Vector3(mid,SILL-.013,lip-.028),Vector3(width+.112,.014,.042),"jamb_dark")
	g.tube(Vector3(left-.056,SILL+.011,lip-.003),Vector3(right+.056,SILL+.011,lip-.003),.004,"door_paint")
	g.collision(Vector3(mid,SILL,lip*.5),Vector3(width+.112,.057,lip),Basis.IDENTITY,"Sill")
	g.feather(Vector3(left-.055,SILL-.019,.001),Vector3(right+.055,SILL-.019,.001),-up*.14,.38)

	# Window block is sunk into a real 250 mm deep reveal.
	for x in [left,right]:
		var inward := 1. if x == left else -1.
		g.box(Vector3(x+inward*.004,(SILL+HEAD)*.5,-.076),Vector3(.008,HEAD-SILL,.152),"plaster")
		g.box(Vector3(x+inward*.029,(SILL+HEAD)*.5,-.133),Vector3(.050,HEAD-SILL,.145),"jamb_dark")
		g.box(Vector3(x+inward*.029,(SILL+HEAD)*.5,-.061),Vector3(.045,HEAD-SILL,.007),"door_paint")
		g.feather(Vector3(x+inward*.009,SILL,-.059),Vector3(x+inward*.009,HEAD,-.059),depth*.059,.28)
		g.feather(Vector3(x+inward*.009,SILL,-.059),Vector3(x+inward*.009,SILL,0),up*.08,.31)
	for h: float in [SILL+.040,HEAD-.023]:
		g.box(Vector3(mid,h,-.127),Vector3(width-.106,.046,.128),"door_paint")
		g.box(Vector3(mid,h,-.059),Vector3(width-.104,.034,.007),"ivory")
	g.box(Vector3(mid,HEAD-.003,-.041),Vector3(width-.010,.006,.082),"plaster")
	g.box(Vector3(cross,(HEAD+SILL)*.5,-.135),Vector3(.055,HEAD-SILL-.086,.139),"jamb_dark")
	g.box(Vector3((right+cross)*.5,transom,-.135),Vector3(right-cross-.051,.044,.138),"jamb_dark")
	g.box(Vector3(mid,SILL+.039,-.055),Vector3(width-.109,.020,.034),"paint")
	_pane(left+.047,cross-.010,SILL+.049,HEAD-.045,true)
	_pane(cross+.011,right-.047,SILL+.049,transom-.013,false)
	var vent:=Vent.new()
	var key:= ("room" if left<2. else "kitchen") if variant_zone.is_empty() else variant_zone
	vent.configure(key,cross+.011,right-.047,g.materials,not variant_zone.is_empty())
	host.add_child(vent)
	_catch(Vector3(cross-.034,1.38,-.029),1.)
	_catch(Vector3(cross+.037,1.314,-.029),-1.)
	for y: float in [.992,1.748,2.113]:
		var origin := Vector3(right-.045,y,-.023)
		g.tube(origin-up*.038,origin+up*.038,.006,"door_paint",8)
	for y: float in [1.01,2.09]:
		var origin := Vector3(left+.044,y,-.023)
		g.tube(origin-up*.042,origin+up*.042,.007,"door_paint",8)
		g.oval(origin+up*.043,Vector3(.016,.011,.016),"brass_worn",8)
	# Cool window-side bounce shades on the outer sash.
	g.feather(Vector3(left+.061,.8466,-.031),Vector3(right-.061,.8466,-.031),depth*.054,.31)
	_worn_sill(left,right,lip,cross)

func _pane(x0: float, x1: float, y0: float, y1: float, left_leaf: bool) -> void:
	var w := x1-x0
	var h := y1-y0
	var x := (x0+x1)*.5
	var y := (y0+y1)*.5
	var inner := -.046 if left_leaf else -.043
	for z: float in [inner,-.188]:
		var paint := "door_paint" if z > -.10 else "ivory"
		for sign_side: float in [-1.,1.]:
			var px := x+sign_side*(w*.5-.0225)
			var py := y+sign_side*(h*.5-.021)
			g.box(Vector3(px,y,z),Vector3(.045,h,.032),paint)
			g.box(Vector3(x,py,z),Vector3(w-.09,.042,.032),paint)
			g.box(Vector3(px-sign_side*.026,y,z),Vector3(.009,h-.083,.015),"jamb_dark")
			g.box(Vector3(x,py-sign_side*.024,z),Vector3(w-.108,.009,.017),"jamb_dark")
			if z > -.1:
				g.tube(Vector3(px-sign_side*.019,y0+.042,z+.016),
					Vector3(px-sign_side*.019,y1-.042,z+.016),.0025,"door_paint",6)
				g.tube(Vector3(x0+.045,py-sign_side*.018,z+.016),
					Vector3(x1-.045,py-sign_side*.018,z+.016),.0025,"door_paint",6)
	# A single optical layer for clarity, and a separate collision envelope.
	WinterGlass.add(g,Vector3(x0+.05,y0+.046,inner),Vector3(x1-.05,y1-.046,inner),
		roundi(x0*1000.))

# Old paint near a working catch is rubbed smooth. At the sill corners it
# comes off in little islands. Limit this to existing opaque finishes.
func _worn_sill(left:float,right:float,lip:float,cross:float) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=177+absi(roundi(left*461.))
	var up:=Vector3.UP
	var depth:=Vector3.BACK
	var x:=Vector3.RIGHT
	var top:=SILL+.02631
	for s:float in [-1.,1.]:
		var origin:=(left if s<0. else right)
		# Thin old shrinkage seam, disappearing into the plaster return.
		var a:=Vector3(origin-.021*s,top,lip-.012)
		var b:=a-depth*.033+x*.0012*s
		var c:=b-depth*.046-x*.0016*s
		var d:=c-depth*.038+x*.0005*s
		var line:=g.surface("jamb_dark")
		line.quad(a,b,b+x*.0021,a+x*.0031,up)
		line.quad(b,c,c+x*.0013,b+x*.0021,up)
		line.quad(c,d,d+x*.00037,c+x*.0013,up)
		var short:=b-depth*.027-x*s*.009
		line.quad(b,c.lerp(b,.74),short,short+depth*.0016,up)
		for j in 17:
			var width:=rng.randf_range(.0016,.011)
			var radius:=rng.randf_range(.0004,.0032)
			var chip:=Vector3(origin-s*rng.randf_range(-.033,.209),top,lip-rng.randf_range(.011,.026))
			var m:=g.surface("ivory" if j%4 else "jamb_dark")
			m.quad(chip-x*width,chip-depth*radius,chip+x*width*.75,chip+depth*radius*.46,up)
		for j in 8:
			var chip:=Vector3(origin-s*rng.randf_range(.014,.285),SILL+.012,lip+.0003)
			var w:=x*rng.randf_range(.0013,.013)
			var h:=up*rng.randf_range(.0007,.0034)
			line.quad(chip-w,chip-h,chip+w,chip+h*.76,depth)
		for j in 13:
			var xx:=cross+.032*s+rng.randf_range(-.012,.013)
			var yy:=(1.38 if s<0. else 1.314)+rng.randf_range(-.086,.082)
			if absf(yy-(1.38 if s<0. else 1.314))<.037:continue
			var edge:=Vector3(xx,yy,(-.03 if s<0. else -.027)+.00031)
			var w:=x*rng.randf_range(.0004,.0024)
			var h:=up*rng.randf_range(.00073,.00475)
			line.quad(edge-w,edge-h,edge+w*.55,edge+h,depth)
	# Chips along the front edge rather than a noisy pattern over the pine.
	for j in 14:
		var chip:=Vector3(rng.randf_range(left+.3,right-.28),top,lip-.009)
		var w:=x*rng.randf_range(.0011,.005)
		var h:=depth*rng.randf_range(.0007,.0025)
		g.surface("ivory").quad(chip-w,chip-h,chip+w,chip+h*.35,up)

func _catch(o: Vector3, direction: float) -> void:
	var z:=Vector3.BACK
	g.rounded_box(o,Vector3(.032,.081,.008),.0035,"brass_worn")
	g.tube(o+z*.0039,o+z*.0051,.0135,"ebony",20)
	g.tube(o+z*.0051,o+z*.0087,.0132,"brass",20,.0109)
	g.tube(o+z*.0087,o+z*.0094,.0106,"brass_worn",18)
	# A bent, tapering casting, not two intersecting tubes. The larger end
	# has a half-turn of polished brass, with the old lacquer in the joint.
	var profiles:=[Vector4(.0,.008,.0084,.0084),Vector4(.0,.0145,.0081,.0081),
		Vector4(.0004,.022,.008,.008),Vector4(.0019,.0265,.008,.008),
		Vector4(.005,.0303,.0081,.0081),Vector4(.009,.0328,.0081,.0081),
		Vector4(.014,.0339,.008,.008),Vector4(.022,.0345,.0074,.0076),
		Vector4(.033,.0352,.0078,.0071),Vector4(.045,.036,.0091,.0076),
		Vector4(.056,.0367,.011,.0081),Vector4(.064,.0372,.0116,.0083),
		Vector4(.069,.0376,.0113,.0081),Vector4(.073,.0378,.0095,.0067),
		Vector4(.076,.0379,.0054,.0042),Vector4(.077,.0379,.00032,.00032)]
	var loops:=[]
	var side:=Vector3.RIGHT*direction
	for j in profiles.size():
		var a:Vector4=profiles[maxi(0,j-1)]
		var b:Vector4=profiles[mini(profiles.size()-1,j+1)]
		var v:Vector4=profiles[j]
		var p:=o+side*v.x+z*v.y
		var axis:=(side*(b.x-a.x)+z*(b.y-a.y)).normalized()
		var thick:=Vector3.UP.cross(axis)
		var loop:=PackedVector3Array()
		for k in 20:
			var angle:=TAU*k/20.
			loop.append(p+Vector3.UP*v.z*cos(angle)+thick*v.w*sin(angle))
		loops.append(loop)
	g.surface("brass").skin(loops,true,false)
	g.tube(o+side*.0768+z*.0379,o+side*.0771+z*.0379,.00072,"brass",10)
	for sign_y: float in [-1.,1.]:
		var p := o+Vector3(0,.032*sign_y,.004)
		var tilt:=Basis(z,.34*direction*sign_y)
		g.tube(p,p+z*.0005,.00405,"ebony",16)
		g.tube(p+z*.0005,p+z*.0014,.00381,"steel_old",16,.00308)
		g.box(p+z*.00151,Vector3(.0057,.00081,.00024),"ebony",tilt)

func _heating(center: float, width: float, count: int, rise: float, full := true) -> void:
	var step := width/count
	var left := center-width*.5
	var right := center+width*.5
	g.collision(Vector3(center,.386,.088),Vector3(width,.574,.127),Basis.IDENTITY,"Radiator")
	g.feather(Vector3(left,.0018,.012),Vector3(right,.0018,.012),Vector3.BACK*.223,.55)
	for i in count:
		var x := left+step*(float(i)+.5)
		var origin := Vector3(x,0,.086)
		# Two hollow ribs meet the wider cast shoulders at each manifold.
		for sign_z: float in [-1.,1.]:
			var rib := origin+Vector3.BACK*.039*sign_z
			g.rim(rib,[
				Vector4(.077,.048,.149,.019), Vector4(.075,.048,.178,.018),
				Vector4(.053,.038,.234,.015), Vector4(.048,.038,.391,.015),
				Vector4(.053,.038,.543,.015), Vector4(.075,.047,.600,.019),
				Vector4(.077,.048,.622,.019)
			],"radiator",3)
		g.box(origin+Vector3.UP*.39,Vector3(.014,.455,.079),"radiator_joint")
		for height: float in [.151,.623]:
			var p := origin+Vector3.UP*height
			g.rounded_box(p,Vector3(step*.853,.090,.120),.027,"radiator",Basis.IDENTITY,3)
			g.tube(p-Vector3.RIGHT*step*.51,p+Vector3.RIGHT*step*.51,.031,"radiator_joint")
		# Tiny dark seam between individual radiator sections.
		if i < count-1:
			var seam := Vector3(x+step*.5,.146,.119)
			g.feather(seam,seam+Vector3.UP*.48,Vector3.LEFT*.025,.10)
	for h: float in [.151,.623]:
		var stop := Vector3(left,h,.086)
		g.tube(stop+Vector3.RIGHT*.012,stop-Vector3.RIGHT*.018,.028,"radiator",6)
		g.tube(stop-Vector3.RIGHT*.018,stop-Vector3.RIGHT*.023,.016,"jamb_dark")
		g.tube(Vector3(right-.008,h,.086),Vector3(rise,h,.086),.013,"radiator",10)
		g.tube(Vector3(right-.003,h,.086),Vector3(right+.023,h,.086),.022,"radiator_joint",6)
		var tap := Vector3(lerpf(right,rise,.60),h,.086)
		g.tube(tap-Vector3.RIGHT*.018,tap+Vector3.RIGHT*.018,.021,"brass_worn",8)
		if h > .50 and full:
			g.tube(tap,tap+Vector3.UP*.043,.008,"brass_worn",8)
			g.tube(tap+Vector3.UP*.04,tap+Vector3.UP*.059,.023,"ivory",10)
			g.tube(tap+Vector3.UP*.06,tap+Vector3.UP*.061,.007,"rust",8)
	var pipe_z := .086
	var pipe := Vector3(rise,0,pipe_z)
	var top := 2.50 if full else .623
	g.tube(pipe,pipe+Vector3.UP*top,.0165,"paint",12)
	for h: float in [.151,.623]:
		g.tube(pipe+Vector3.UP*(h-.026),pipe+Vector3.UP*(h+.023),.022,"radiator_joint",10)
	for h: float in [0.,top]:
		if not full and h > 0.:
			continue
		var m := 1. if h == 0. else -1.
		g.tube(pipe+Vector3.UP*h,pipe+Vector3.UP*(h+.014*m),.041,"jamb_dark",16)
		g.tube(pipe+Vector3.UP*h,pipe+Vector3.UP*(h+.029*m),.023,"radiator",12)
	if full:
		for h: float in [1.13,2.18]:
			var clamp := pipe+Vector3.UP*h
			g.tube(clamp-Vector3.UP*.012,clamp+Vector3.UP*.012,.020,"steel_old",12)
			g.tube(clamp,clamp+Vector3.FORWARD*.086,.007,"steel_old",8)
			g.tube(clamp+Vector3.FORWARD*.086,clamp+Vector3.FORWARD*.080,.023,"steel_old",12)
			g.spot(clamp+Vector3.FORWARD*.084,Vector3.RIGHT*.06,Vector3.UP*.06,.36)
