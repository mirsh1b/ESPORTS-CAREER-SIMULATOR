extends RefCounted

## T1. Coordinates are in the same frame as the keyboard and mouse contacts.
const Audio:=preload("res://apartment_preview/room/starter_audio.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const BLACK:=Color("171820")
const RUBBER:=Color("282831")
const STEEL:=Color("a7a9b0")
const RED:=Color("b51320")
const CORD:=Vector3(.401,.756,.072)

# Strokes in the local tangent plane. The fabric shows through the open
# counters and between letters, even when viewed up close.
const STITCHES:={
	"I":[[1,0,7,0],[4,0,4,8],[1,8,7,8]],
	"N":[[0,8,0,0,8,8,8,0]],
	"B":[[0,0,6,0,8,1,8,3,6,4,0,4,6,4,8,5,8,7,6,8,0,8,0,0]],
	"O":[[2,0,6,0,8,2,8,6,6,8,2,8,0,6,0,2,2,0]],
	"X":[[0,0,8,8],[0,8,8,0]],
	"R":[[0,8,0,0,7,0,8,1,8,3,7,4,0,4],[4,4,8,8]],
	"A":[[0,8,4,0,8,8],[2,5,6,5]],
	"C":[[8,0,1,0,0,1,0,7,1,8,8,8]],
	"E":[[8,0,0,0,0,8,8,8],[0,4,7,4]],
	"H":[[0,0,0,8],[8,0,8,8],[0,4,8,4]],
	"Y":[[0,0,4,4,8,0],[4,4,4,8]],
	"P":[[0,8,0,0,7,0,8,1,8,3,7,4,0,4]]
}

static func embroidery(d,p:Vector3,right:Vector3,down:Vector3,label:String,unit:float,curve:=0.) -> void:
	var center:=(label.length()-1)*5.75+4.
	var normal:=down.cross(right)
	for i in label.length():
		var red:=label=="HYPER" or i==2
		var tint:=Color("ec273b") if red else Color("dce0e7")
		# Follow the cushion's arc with a tangent plane for each letter.
		var x:=(i*11.5-center+4.)*unit
		var tangent:=(right+normal*(2.*curve*x)).normalized()
		var base:=p+right*x+normal*(curve*x*x)-tangent*(2.4*unit)-down*(4.*unit)
		for path:Array in STITCHES[label[i]]:
			_stroke(d,base,tangent,down,path,tint,unit,1.65)

static func _stroke(d,p:Vector3,x:Vector3,y:Vector3,path:Array,tint:Color,unit:float,width:float) -> void:
	var normal:=y.cross(x)
	var last:=p
	for j in range(0,path.size(),2):
		var pos:Vector3=p+unit*(x*(path[j]-.4*path[j+1])+y*path[j+1])
		if j>0:
			var dir:=(pos-last).normalized()
			d.panel((last+pos)*.5,pos-last+dir*unit*.65,dir.cross(normal)*unit*width,"starter_thread",tint)
		last=pos

# Soft occlusion baked into the stationary furniture vertices. Material and
# room lighting stay live, with no additional shadow maps or per-frame updates.
static func _shade_top(d,x:float,z:float) -> float:
	var occlusion:=.37*exp(-z*10.)
	var mat:=Vector2(absf(x-.008)-.4,absf(z-.494)-.177).max(Vector2.ZERO)
	occlusion+=.32*exp(-mat.length()*74.)
	if d.top_case:
		var footprint:=Vector2(absf(x-.594)-.126,maxf(.29-z,0.)).max(Vector2.ZERO)
		occlusion+=.49*exp(-footprint.length()*12.)
	if not d.gear.has("secondary") and d.gear.get("monitor",0)<2:
		occlusion+=.27*exp(-Vector2(x+.7,z-.22).length_squared()*71.)
		occlusion+=.23*exp(-Vector2(x+.49,z-.21).length_squared()*65.)
		occlusion+=.18*exp(-Vector2(x-.377,z-.2).length_squared()*82.)
	if d.gear.has("monitor"):
		occlusion+=.19*exp(-Vector2(x*2.,(z-.24)*5.).length_squared()*2.)
	return minf(.75,occlusion)

static func top(d,p:Vector3,width:float) -> void:
	d.box(p,Vector3(width,.038,.695),"starter_maple",Color("af875c"),.005)
	# Edge-glued strips. Grain is continuous along each stave and the side
	# bevel catches a separate highlight from the window.
	for j in 10:
		var x:=-width*.5+.005
		for i in 3:
			var length:=width*.5-.005-x if i==2 else .38+.135*((i+2*j)%3)
			var hue:=float((j*7+i*3)%11)/10.
			var tint:=Color("d4b28e").lerp(Color("c09b75"),hue)
			var pts:=PackedVector3Array()
			var colors:=PackedColorArray()
			var rows:=ceili(length/.022)
			for k in rows+1:
				var px:=x+length*(1.-float(k)/rows)
				for m in 5:
					var z:=.005+(j+m*.25)*.0685
					pts.append(Vector3(px,.75517,z))
					var joint:=.05 if k==0 or k==rows or m==0 or m==4 else 0.
					colors.append(tint.darkened(_shade_top(d,px,z)+joint))
			d.drape(pts,5,"starter_maple",tint,Rect2(.137*i+.054*j,.123*j,.27,length*2.08),false,colors)
			x+=length
	# End grain and a narrow shadow line at the underside of the glued slab.
	for j in 10:
		var tint:=Color("e9be8e").darkened(.026*((j*7)%4))
		for s:float in [-1.,1.]:
			d.panel(Vector3(s*(width*.5+.0001),.736,.03925+j*.0685),-Z*s*.0685,-Y*.028,"starter_maple",tint,Rect2(j*.12,.02,.28,.14))
	d.panel(Vector3(0,.736,.6951),Y*.028,X*(width-.01),"starter_maple",Color("a87e59"),Rect2(0,0,.1,3.8))
	d.box(Vector3(0,.714,.348),Vector3(width-.055,.007,.639),"starter_maple",Color("c89b73"),.003)
	d.shade(Vector3(0,.0013,.345),width+.21,.91,.34)
	if d.top_case:d.shade(Vector3(.594,.75564,.49),.324,.537,.57)

	_wear(d)

static func _wear(d) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=739
	var grain:=Color("966a46")
	var core:=Color("dfbd8d")
	# A broken coffee ring, with a second imprint where the mug slid.
	for offset:float in [0.,.004]:
		var center:=Vector3(-.606+offset,.75537+offset*.02,.512+offset*.4)
		for j in 64:
			var a:=TAU*j/64.
			if sin(a*3.1+offset*540.)<-.66 or rng.randf()<.12:continue
			var axis:=X*cos(a)+Z*sin(a)
			var tint:=grain.lerp(Color("b6956d"),rng.randf()*.62+offset*70.)
			d.panel(center+axis*.041,axis*rng.randf_range(.0011,.0031),Y.cross(-axis)*.0042,"starter_satin",tint)
	for i in 23:
		var side:float=-1. if i%3 else 1.
		var p:=Vector3(rng.randf_range(.49,.738)*side,.75543,rng.randf_range(.369,.655))
		var along:=Basis(Y,rng.randf_range(-.55,.55))*X
		var cut:=along*rng.randf_range(.013,.109)
		d.panel(p,cut,along.cross(Y)*.00085,"starter_satin",grain)
		d.panel(p+Z*.001,cut*.83,along.cross(Y)*.00065,"starter_satin",core)
	# Chips follow the front bevel and break through the edge band.
	for x:float in [-.79,-.755,-.602,-.382,-.329,-.101,.246,.481,.711,.781]:
		var span:=rng.randf_range(.014,.061)
		for i in 12:
			var strength:=sin((i+.5)*PI/12.)
			var dx:=x+span*((i+.5)/12.-.5)
			var depth:=strength*rng.randf_range(.003,.012)
			var edge:=Vector3(dx,.7498,.69531)
			d.panel(edge-Y*depth*.5,X*span*.085,-Y*depth,"starter_satin",Color("694630"))
			d.panel(edge-Y*depth*.32+Z*.00019,X*span*.085,-Y*depth*.64,"starter_satin",core.darkened(.13*rng.randf()))
			d.panel(Vector3(dx,.75539,.69-depth*.31),X*span*.085,Z*depth*.62,"starter_satin",grain)
			d.panel(Vector3(dx,.75258,.69254),X*span*.085,(Z-Y)*.0051,"starter_satin",core)

static func foot(d,x:float) -> void:
	for z:float in [.083,.601]:
		var leg:=Vector3(x,.36,z)
		d.shade(Vector3(x,.0015,z),.122,.118,.59)
		d.box(leg,Vector3(.045,.706,.045),"starter_satin",Color("534f49"),.002)
		d.box(Vector3(x,.009,z),Vector3(.048,.018,.048),"rubber",BLACK,.003)
		d.collider("GamingLeg",leg,Vector3(.045,.72,.045))
	d.box(Vector3(x,.69,.342),Vector3(.044,.04,.52),"starter_satin",Color("534f49"),.002)

static func wall(d,gear:Dictionary) -> void:
	var tint:=Color("e6e3db")
	var pts:=PackedVector3Array()
	var colors:=PackedColorArray()
	var tower:bool=gear.has("case")
	for j in 53:
		var y:=2.555-2.49*j/52.
		for i in 49:
			var x:=-1.042+2.114*i/48.
			var dark:=.32*exp(-absf(y-.735)*12.)*(1.-smoothstep(.77,.94,absf(x)))
			dark+=.34*(1.-smoothstep(.08,.75,y))*(1.-smoothstep(.76,1.,absf(x)))
			dark+=.24*exp(-maxf(0.,1.072-x)*8.)
			if tower:
				var dst:=Vector2(absf(x-.61)-.105,absf(y-1.)-.18).max(Vector2.ZERO)
				dark+=.27*exp(-dst.length()*9.)
			dark+=.15*exp(-Vector2(x*2.,(y-1.)*3.4).length_squared())
			pts.append(Vector3(x,y,.0012))
			colors.append(tint.darkened(minf(.64,dark)))
	d.drape(pts,49,"starter_plaster",tint,Rect2(0,0,3.8,4.4),false,colors)

static func mount(d,p:Vector3,turn:=Basis.IDENTITY,secondary:=false,real_visual:=false) -> void:
	var depth:=.101 if secondary else .081
	var foot:=Vector3(p.x,.755,p.z)-turn.z*depth
	# A compact, straight foot leaves the switch to its left accessible.
	# Only the neck and VESA joint follow the angled portrait panel.
	if secondary:
		var rail:bool=d.gear.get("desk")==3
		foot=Vector3(clampf(foot.x,-.482,-.398),.758 if rail else .755,.193 if rail else .147)
	d.marker("StarterSideStand" if secondary else "StarterMonitorStand",foot)
	d.push(foot,Basis.IDENTITY if secondary else turn)
	var width:=.126 if secondary else .197
	var length:=.094 if secondary else .115
	d.shade(Y*.00054,width+.048,length+.029,.62)
	var real:=preload("res://apartment_preview/room/monitor_assets.gd")
	if secondary and real.side_base_available():
		real.add(d,"side_stand_base",Vector3.ZERO)
		var rise:=p.y-foot.y
		real.span(d,"side_stand_post",Vector3.ZERO,Y*rise)
		var joint:=p-foot-turn.z*.075
		real.span(d,"side_joint",Y*rise,joint)
		real.span(d,"side_joint",joint,p-foot-turn.z*.05)
	elif not real_visual:
		d.box(Y*.005,Vector3(width,.010,length),"rubber",BLACK,.004)
		d.box(Y*.011,Vector3(width-.006,.008,length-.006),"starter_satin",RUBBER,.004)
		var rise:=p.y-foot.y
		d.box(Y*rise*.5,Vector3(.047,rise,.031),"starter_satin",RUBBER,.004)
		d.box(Y*.021,Vector3(.059,.021,.042),"rubber",BLACK,.003)
		if secondary:
			var joint:=p-foot-turn.z*.075
			d.cylinder(Y*rise,joint,.016,"metal",BLACK,18)
			d.cylinder(joint,p-foot-turn.z*.05,.021,"plastic",BLACK,20)
		else:d.cylinder(Y*rise-Z*.011,Y*rise+Z*(depth-.05),.021,"plastic",BLACK,20)
	d.pop()
	var cable_start:=p-turn.z*.037+turn.x*.067
	if real_visual:cable_start=p-turn.z*.050+turn.x*.031-Y*.0919
	elif secondary and real.side_base_available():cable_start=p-turn.z*.046-turn.x*(.464*9./16.*.31)-Y*.050
	d.tube([cable_start,foot+Y*.114-Z*.023,foot+Y*.012-Z*.048,
			Vector3(foot.x,.758,foot.z-.063),Vector3(foot.x+.017,.758,.098),
			Vector3(foot.x+.086,.758,.073),CORD],.0024,"rubber",BLACK,8,4)

static func accessories(d) -> void:
	_pinboard(d)
	_mat(d)
	_lamp(d)
	var crowded:bool=d.gear.has("secondary") or d.gear.get("monitor",0)>=2
	if not crowded:
		Audio.speaker(d,Vector3(-.704,.755,.229),.32,CORD)
		Audio.speaker(d,Vector3(.369,.755,.198),-.23,CORD)
	_microphone(d,crowded)

# Cork noticeboard and taped panorama sit behind the portrait monitor.
static func _pinboard(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("cork_board_starter",Vector3(-.169,1.576,.012))],Callable(_native_pinboard).bind(d),["metal","rubber","ridge_print","plastic"])

static func _native_pinboard(d) -> void:
	var oak:=Color("98684b")
	var ivory:=Color("fff1cd")
	var origin:=Vector3(-.169,1.576,.012)
	d.push(origin)
	for s:float in [-1.,1.]:
		d.box(Vector3(s*.409,0,-.031),Vector3(.028,.252,.04),"metal",RUBBER,.002)
	d.box(Vector3.ZERO,Vector3(1.047,.376,.022),"walnut",oak,.004)
	d.box(Z*.011,Vector3(1.032,.361,.003),"starter_plaster",Color("875438"),.001)
	d.push(Vector3(-.133,0,.014),Basis(Z,.023))
	d.box(Vector3.ZERO,Vector3(.699,.325,.001),"rubber",ivory)
	d.panel(Z*.00065,X*.679,-Y*.304,"ridge_print")
	for s:float in [-1.,1.]:
		for v:float in [-1.,1.]:
			d.push(Vector3(.329*s,.151*v,.001),Basis(Z,-s*v*.64))
			d.box(Vector3.ZERO,Vector3(.069,.018,.0007),"rubber",Color("dcc39c"))
			d.pop()
	d.pop()
	for i in 2:
		d.push(Vector3(.311+.052*i,.037-.089*i,.014+.005*i),Basis(Z,.11-.31*i))
		d.box(Vector3.ZERO,Vector3(.214,.163,.001),"rubber",ivory if i==0 else Color("f6ce80"))
		for j in 5:
			var start:=Vector3(-.08,.046-j*.022,.00068)
			var width:=.048+.025*((j*3+i)%5)
			d.panel(start+X*.5*width,X*width,-Y*(.007 if j==0 else .002),"rubber",RED if j==0 else RUBBER)
			d.panel(start-X*.009,X*.005,-Y*.005,"rubber",RED)
		var pin:=Vector3(.008,.066,.0008)
		d.cylinder(pin,pin+Z*.009,.005,"metal",STEEL,10)
		d.ellipsoid(pin+Z*.01,Vector3.ONE*.008,"plastic",RED,12,6)
		d.pop()
	d.pop()

static func mouse(d) -> void:
	# Two thumb switches and rubber grip ribs follow the moving mouse shell.
	for z in [-.013,.002]:
		var edge:Vector3=d._mouse_point(-1.11,z)
		d.push(edge,Basis(Z,-.45))
		d.box(Vector3.ZERO,Vector3(.004,.006,.013),"starter_satin",Color("595d6b"),.0016)
		d.pop()
	for side:float in [-1.,1.]:
		for i in 10:
			var z:=.005+i*.0026
			var a:Vector3=d._mouse_point(side*1.16,z)
			var b:Vector3=d._mouse_point(side*1.51,z+.004)
			d.cylinder(a,b,.00064,"rubber",Color("444851"),6)
		d.ring(Vector3(side*.0036,.026,-.026),X,.0075,.00076,"tournament_light",RED,24,6)
		var arc:=PackedVector3Array()
		for j in 15:
			arc.append(d._mouse_point(side*(.65+j*.057),.006)+Y*.0005)
		d.tube(arc,.00072,"starter_satin",Color("777b83"),6)
	var dpi:Vector3=d._mouse_point(0.,-.006)
	d.box(dpi,Vector3(.009,.002,.012),"rubber",BLACK,.0009)
	d.box(dpi+Y*.001,Vector3(.007,.003,.01),"starter_satin",Color("64656d"),.0014)
	for i in 3:
		d.panel(dpi+Vector3(0,.00258,(i-1)*.002),X*.004,Z*.0008,"rubber",BLACK)
	for s:float in [-1.,1.]:
		var stripe:=PackedVector3Array()
		for j in 9:
			stripe.append(d._mouse_point(s*(.19-j*.019),.021+j*.001)+Y*.00042)
		d.tube(stripe,.00088,"tournament_light",Color("d72932"),6)

static func _mat(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("mat_starter",Vector3(.008,.757,.494))],Callable(_native_mat).bind(d),["starter_thread"])

static func _native_mat(d) -> void:
	var p:=Vector3(.008,.757,.494)
	d.shade(p-Y*.0014,.856,.404,.58)
	# These contacts sit above the fabric instead of disappearing into the wood.
	var surface:=.75917
	d.shade(Vector3(.303,surface,.528),.111,.16,.66,true)
	d.shade(Vector3(.303,surface+.00005,.528),.084,.127,.64,true)
	d.shade(Vector3(-.036,surface,.531),.534,.217,.59)
	d.shade(Vector3(-.036,surface+.00005,.531),.48,.183,.73)
	# Follow the stitched edge with the fabric and rubber backing.
	var seam:=PackedVector3Array()
	var backing:=PackedVector3Array()
	var face=d._batch("starter_felt")
	var start:int=face.points.size()
	var origin:Vector3=d._place*(p+Y*.00195)
	var normal:Vector3=d._place.basis*Y
	var tangent:Vector3=d._place.basis*X
	var tint:=Color("434a5c")
	face.add(origin,normal,tangent,Vector2(1.6,.72),tint)
	for i in 4:
		var a:=i*PI*.5
		var c:=Vector3(signf(cos(a+.7))*.38,0,signf(sin(a+.7))*.158)
		for j in 10:
			var t:=a+PI*j/18.
			var q:=c+.02*Vector3(cos(t),0,sin(t))
			seam.append(p+q+Y*.00195)
			face.add(origin+d._place.basis*q,normal,tangent,Vector2(1.6,.72)+Vector2(q.x,q.z)*4.,tint)
			var n:=i*10+j
			face.tri(start,start+n+1,start+(n+1)%40+1)
	seam.append(seam[0])
	for point in seam:backing.append(point-Y*.0037)
	backing.append_array(seam)
	d.drape(backing,seam.size(),"rubber",BLACK,Rect2(0,0,1,1),true)
	d.tube(seam,.00132,"starter_thread",Color("272936"),8)
	var mark:=p+Vector3(.297,.00235,.126)
	embroidery(d,mark,X,Z,"HYPER",.0014)
	var cross_mark:=mark+X*.043
	_stroke(d,cross_mark,X,Z,[-17,-11,-7,-7,0,-1,6,6,9,13],Color("dde4ef"),.0012,2.1)
	_stroke(d,cross_mark,X,Z,[-20,12,-7,5,0,0,6,-6,9,-12],Color("e9eef4"),.0012,2.6)

# Keep the real switch by the back-left corner, independent of PC power.
static func _lamp(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("lamp_starter",Vector3.ZERO)],Callable(_native_lamp).bind(d),["bulb","lamp_lining"])
	d.tube([Vector3(.544,1.483,.012),Vector3(.661,1.32,.014),Vector3(.633,.758,.013),CORD],.002,"rubber",RUBBER,7,5)

static func _native_lamp(d) -> void:
	var p:=Vector3(-.609,.755,.214)
	d.cylinder(p,p+Y*.026,.026,"metal",BLACK,24)
	d._moving_begin("Rocker")
	d.cylinder(p+Y*.025,p+Y*.034,.021,"metal",STEEL,24)
	d.ring(p+Y*.034,Y,.013,.001,"bulb",Color.WHITE,24,6)
	d._moving_end()
	var head:=Vector3(.544,1.483,.012)
	d.cylinder(head,head+Z*.046,.048,"metal",STEEL,28,.022)
	var end:=head+Vector3(-.009,.095,.044)
	d.lathe(end,[Vector2(.016,-.095),Vector2(.019,-.082),Vector2(.028,-.071),
		Vector2(.043,-.043),Vector2(.053,-.012),Vector2(.055,0),Vector2(.052,.002),Vector2(.048,-.008)],"metal",Color("b8bcc3"),48)
	d.ring(end-Y*.078,Y,.022,.002,"starter_satin",BLACK,32,8)
	d.ring(head+Z*.008,Z,.044,.002,"metal",STEEL,36,6)
	d.ring(end,Y,.055,.0018,"metal",STEEL,36,6)
	d.cylinder(end,end+Y*.001,.050,"lamp_lining",Color("ffefdd"),28)

	var spot:=SpotLight3D.new()
	d.root.add_child(spot)
	d.desk_light=spot
	var from:Vector3=d._place*(end+Z*.118)
	spot.transform=Transform3D(Basis.looking_at(d._place*Vector3(0,.78,.47)-from,Y),from)
	spot.spot_angle=65.
	spot.spot_range=1.98
	spot.light_color=Color("ffdfbd")
	spot.light_energy=.84
	spot.light_size=.13
	spot.shadow_enabled=RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.has_feature("mobile")
	spot.shadow_bias=.013
	spot.shadow_normal_bias=.34
	spot.shadow_blur=1.55
	spot.light_specular=.36
	var bounce:=OmniLight3D.new()
	d.root.add_child(bounce)
	d.desk_bounce=bounce
	bounce.position=d._place*Vector3(.44,1.59,.195)
	bounce.omni_range=1.48
	bounce.omni_attenuation=1.46
	bounce.light_specular=.13
	bounce.light_color=Color("ffdaaf")
	bounce.light_energy=.43

static func _microphone(d,crowded:bool) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	var foot:=Vector3(-.49,.7552,.536) if crowded else Vector3(-.342,.759,.401)
	remodel.replace(d,[remodel.specification("microphone_starter",foot)],Callable(_native_microphone).bind(d,crowded))
	d.tube([foot+Y*.007-Z*.028,foot-Z*.061+Y*.002,foot-Z*.087-X*.014+Y*.001,
			Vector3(foot.x-.047,.757,.223),Vector3(foot.x-.038,.757,.143),
			Vector3(-.343,.757,.085),Vector3(-.175,.757,.071),CORD],.0017,"rubber",BLACK,7,6)

static func _native_microphone(d,crowded:bool) -> void:
	var foot:=Vector3(-.49,.7552,.536) if crowded else Vector3(-.342,.759,.401)
	d.moving_parts.DeskMicrophone=d.marker("DeskMicrophone",foot)
	d.shade(foot+Y*.00028,.094,.093,.65,true)
	d.cylinder(foot,foot+Y*.006,.039,"rubber",BLACK,32)
	d.cylinder(foot+Y*.006,foot+Y*.016,.039,"starter_satin",RUBBER,32,.029)
	d.box(foot+Vector3(0,.017,.021),Vector3(.015,.004,.009),"rubber",BLACK,.001)
	d.box(foot+Vector3(0,.019,.022),Vector3(.008,.0006,.002),"starter_satin",RED)
	d.cylinder(foot+Y*.014,foot+Y*.039,.011,"rubber",BLACK,16,.007)
	var head:=foot+Vector3(.025,.176,.027)
	var axis:=Vector3(.55,.38,.72).normalized()
	d.tube([foot+Y*.035,foot+Y*.113,head-axis*.024,head],.005,"starter_satin",RUBBER,12,6)
	d.cylinder(head-axis*.026,head,.009,"plastic",BLACK,18,.013)
	d.ring(head-axis*.015,axis,.011,.001,"metal",STEEL,18,6)
	d.ellipsoid(head,Vector3(.018,.021,.019),"rubber",Color("303037"),20,14)
