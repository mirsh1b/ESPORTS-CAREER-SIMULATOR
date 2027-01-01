extends "res://apartment_preview/room/tower_parts.gd"

const TowerVisuals := preload("res://apartment_preview/modules/tower_realism/tower_visuals.gd")
## Original second-hand micro-ATX build. X is longitudinal (front at +X),
## Y points up from the feet, Z points through the removable left side.
const Mainboard := preload("res://apartment_preview/room/motherboard.gd")
const ALLOY := Color("ceccbe")
const DARK_PLATE := Color("9b9e9c")
const HOT := Color("b84932")
const SAND := Color("e6d9b8")

var motherboard := Mainboard.new()
var cover_node: Node3D
var innards: Node3D

func populate() -> void:
	var cradle := root
	var realistic_shell:=TowerVisuals.attach_legacy(root,"OldCasework")
	_shell(realistic_shell)
	_flush("Casework")
	cover_node = Node3D.new()
	cover_node.name = "LeftCover"
	cradle.add_child(cover_node)
	root = cover_node
	if not TowerVisuals.attach_legacy(root,"OldLeftCover"):
		_cover()
		_flush("LeftCover")
	innards = Node3D.new()
	innards.name="Machine"
	cradle.add_child(innards)
	root=innards
	motherboard.assemble(root,mats,"PCB",711)
	_psu()
	_rear_slots()
	_rack(TowerVisuals.attach_legacy(root,"OldMachine"))
	_plugs()
	_harness()
	_front_headers()
	_flush("DriveCage")
	root=cradle

func set_cover_pose(body: Transform3D,cover: Transform3D,time: float) -> void:
	cover_node.transform = body.affine_inverse()*cover
	# Stamped steel is opaque. Don't submit the detailed electronics or
	# turn the hidden rotor while the lid is seated in both grooves.
	innards.visible = time>1.514

func advance_fans(dt: float) -> void:
	if innards.visible: motherboard.advance_fan(dt)

func _shell(realistic_shell:=false) -> void:
	if realistic_shell:
		block(-181,211,0.,3.,386.,184.,DARK_PLATE,"zinc",.8)
	else:
		# Doubled-over perimeter flange, rolled channels and threaded rivets.
		block(0,211,-91.5,364.,387.,3.,ZINC,"zinc",1.)
		block(0,403,0.,365.,3.,184.,ALLOY,"zinc",1.)
		block(0,20,0.,365.,4.,184.,ZINC,"zinc",1.)
		block(-181,211,0.,3.,386.,184.,DARK_PLATE,"zinc",.8)
		block(171,211,0.,2.2,386.,184.,STEEL,"zinc",.8)
		# The stamped rails and folded lip catch a narrow daylight reflection.
		for side in [-1,1]:
			block(side*124.,22.35,-4.,11.5,.76,125.,DARK_PLATE,"zinc",.34)
			for edge in [-1,1]:
				block(side*124.+edge*5.2,22.94,-4.,.93,.55,124.,ALLOY,"zinc",.25)
		for x in [-142.,128.]:
			for z in [-73.,73.]:
				cylinder(mm(x,22.,z),mm(x,22.77,z),.008,"zinc",DARK_PLATE,14,.0077)
				bolt(x,22.93,z,3.8,UP,STEEL)
		for s in [-1,1]:
			var y:float=211.+s*187.5
			block(0,y,89.,364.,10.4,2.,ZINC,"zinc",.58)
			block(0,y-s*4.83,84.5,361.,1.26,9.3,DARK_PLATE,"zinc",.35)
			block(0,y+s*4.88,90.23,362.,.91,.73,WARM,"iron")
			for x in [-168,-134,-47,53,162]:
				bolt(x,y,90.,2.51,FRONT,Color("d4d0c2"))
			for j in 4:
				var x:=float(j)*79.-124.
				block(x,y,90.32,14.7,3.8,.72,SLOT,"iron")
				block(x-.4,y+s*1.77,90.79,14.2,.92,.6,ALLOY,"zinc")
			var x := 175.*float(s)-4.
			block(x,211,89.3,9.,369.,2.4,ZINC,"zinc",.55)
			for y0 in [56.,109.,218.,314.,372.]:
				bolt(x,y0,90.5,2.4,FRONT,DARK_PLATE)
		# Top panel has two rolled channels and broad pressed ridges.
		for s in [-1,1]:
			block(-5,404.76,75.*s,322.,.72,3.71,Color("acaa9d"),"zinc",.31)
			block(-4,22.58,67.*s,292.,1.36,6.4,DARK_PLATE,"zinc",.62)
	# Rear surface: I/O border, PCI slots, power switch and plug. These
	# components remain visible from outside when the rear turns toward us.
	for y in [52.,78.,105.]:
		block(-182.87,y,3.,.84,16.9,112.,ALLOY,"zinc",.33)
		block(-183.53,y+7.82,3.,1.93,1.24,109.,STEEL,"zinc",.55)
		for j in 8:
			var z:=48.-j*12.23
			block(-183.44,y,z,.47,8.,7.1,OLD_GRILL,"iron")
			block(-183.62,y+4.2,z,.94,1.,7.8,ZINC,"zinc",.32)
		bolt(-183.5,y,65.,2.74,-RIGHT)
	# The blue monitor lead terminates on the graphics card's bracket.
	# Unlike the three empty slots below, it is not a blanking plate.
	block(-182.88,137.,-13.,1.,20.2,106.,ALLOY,"zinc",.46)
	block(-183.7,146.,-13.,1.29,1.62,104.,STEEL,"zinc",.58)
	block(-183.57,132.,5.,1.2,11.56,35.,DARK_PLATE,"metal",.35)
	for i in 5:
		block(-183.45,136.59,-24.-7.8*i,.44,12.2,2.1,OLD_GRILL,"iron")
	bolt(-183.48,137.,35.,2.23,-RIGHT)
	_io_shield()
	sticker(Vector3(-182.82,235,29),86.,87.,INTAKE,FRONT,-UP,Color("c4c6be"))
	sticker(Vector3(-182.86,352,32),88.,67.,INTAKE,FRONT,-UP,Color("e9ebe3"))
	block(-184,353,-49,3.4,31.,34.,INK,"pc_cable",1.)
	block(-186,353,-49,3.4,20.,27.,BLACK,"plastic",1.)
	block(-184,391,-48,2.8,12.,21.,BLACK,"plastic",.96)
	block(-186,391,-48,2.9,9.,18.,Color("b55841"),"plastic",.72)
	for y in [53.,376.]:
		bolt(-183.,y,83.,3.2,-RIGHT)
	# Tapered plug claddings for the three cables at the back.
	block(-187,132,5.,9.2,12.,30.,BLUE,"plastic",1.3)
	for z in [-11.,21.]:
		cylinder(mm(-194,132,z),mm(-182.5,132,z),.0025,"metal",ALLOY,6)
	block(-186,206,-52,7.,10.,14.,BLACK,"pc_cable",.96)
	for p in [Vector3(-187,353,-49),Vector3(-191,132,5),Vector3(-189,206,-52)]:
		cylinder(p*.001,p*.001-RIGHT*.018,.0064,"pc_cable",BLACK,10,.0045)
		for j in 3:
			var base:Vector3=p*.001-RIGHT*(.006+j*.0024)
			cylinder(base,base-RIGHT*.001,.00656-j*.00024,"pc_cable",Color("3c3a36"),8)

const OLD_GRILL := Color("343738")
func _io_shield() -> void:
	# Punch-outs match the five port stacks on the board inside. Soft,
	# faded colour on the two legacy peripherals and three audio jacks.
	block(-182.87,216.,-61.5,.9,136.,43.,ZINC,"zinc",.39)
	for i in 3:
		var col:Color=[Color("b67c88"),Color("89a266"),Color("7c96b4")][i]
		var y:=161.+7.*i
		cylinder(mm(-183.,y,-66.),mm(-184.65,y,-66.),.00324,"pc_cable",col,14)
		cylinder(mm(-184.5,y,-66.),mm(-184.77,y,-66.),.0019,"pc_cable",INK,12)
		ring(mm(-184.76,y,-66.),RIGHT,.002,.00027,"metal",Color("a09276"),12,4)
	for i in 2:
		var z:float=-73.+i*12.
		cylinder(mm(-183.,265.,z),mm(-184.,265.,z),.00567,"metal",ALLOY,16)
		cylinder(mm(-184.,265.,z),mm(-184.42,265.,z),.00517,"pc_cable",Color("84946c") if i else Color("9686a7"),16)
		for j in 6:
			var theta:float=TAU*(j+.5)/6.
			var dy:=265.+sin(theta)*3.25
			var dz:=z+cos(theta)*3.25
			cylinder(mm(-184.4,dy,dz),mm(-184.52,dy,dz),.00062,"pc_cable",INK,6)
		block(-184.47,265.,z,.14,3.8,1.14,INK,"pc_cable")
	block(-183.66,241.,-65.4,.85,16.,15.,STEEL,"metal",.36)
	block(-184.03,241.,-65.4,.53,12.67,11.86,INK,"pc_cable",.23)
	block(-184.32,241.,-59.6,.38,6.,3.2,INK,"pc_cable")
	for i in 8:
		block(-184.51,236.92+i*1.14,-69.84,.5,.5,2.1,GOLD,"metal")
	for y in [190.,212.]:
		for z in [-68.,-54.5]:
			# One port is occupied by a black cable.
			if y>200. and z>-60.: continue
			block(-183.7,y,z,1.15,15.2,7.36,STEEL,"metal",.41)
			block(-184.23,y,z,.54,13.3,5.45,INK,"pc_cable",.21)
			block(-184.45,y,z+.98,.71,11.6,1.83,Color("c5beaa"),"plastic",.16)

func _front_headers() -> void:
	# Hidden tails from the front headphone / data panel run behind the
	# drive cage. Both are clipped to the floor, off the fan intake.
	block(168.38,204.,5.,3.24,32.4,31.8,BOARD,"pc_cable",.58)
	block(169.21,257.6,-4.5,1.82,17.1,140.,BOARD,"pc_cable",.27)
	for z in [-69.1,-61.1]:
		block(164.8,257.1,z,7.54,8.05,7.18,INK,"pc_cable",.66)
	for i in 2:
		var z:float=-69.1+i*8.
		var x:float=-86.+i*23.
		var y:float=29.1+i*5.2
		var tint:=Color("51504b") if i else Color("353737")
		wire([Vector3(162.,257.1,z),Vector3(137.,254.,z),Vector3(109.,218.,z-1.6),
			Vector3(99.,142.,z-3.),Vector3(87.,61.,z-2.8),Vector3(74.,y+6.,z),
			Vector3(43.,y+.1,z),Vector3(-10.,y,z),Vector3(x+25.,y-1.6,z+8.),
			Vector3(x+11.,28.4,-49.4),Vector3(x+3.7,30.,-43.1),
			Vector3(x,36.3,-43.6),Vector3(x,41.0,-48.9),Vector3(x,42.,-55.),
			Vector3(x,42.,-60.)],1.93,tint,4)
		block(x,42.,-74.4,13.3,6.1,7.42,BLUE if i else SLOT,"plastic",.44)
		block(x,42.,-65.,12.51,5.6,12.2,INK,"pc_cable",.51)
		block(x,42.,-59.44,6.,4.83,2.14,tint,"pc_cable",.44)
		for pin in 5:
			block(x-4.9+pin*2.42,42.71,-58.96,1.14,.91,.58,GOLD,"metal")
	block(23.,24.16,-65.,6.6,4.4,17.,DARK_PLATE,"zinc",.87)
	block(23.,31.46,-73.7,6.65,13.4,1.84,ALLOY,"zinc",.52)
	block(23.,37.62,-65.1,6.65,1.66,18.9,ALLOY,"zinc",.56)

const LID_SKIN := Color("bdbaa9")
const LID_INSIDE := Color("c2beb0")
const LID_THICK := 1.8
const LID_GRILLES := [Rect2(-118.,143.,118.,96.),Rect2(62.,78.,69.,89.)]

func _cover_wall(rect: Rect2) -> void:
	var c := rect.get_center()
	var plate := Rect2(rect.position.x/192.,-rect.end.y/192.,rect.size.x/192.,rect.size.y/192.)
	panel(mm(c.x,c.y,LID_THICK*.5),RIGHT*rect.size.x*.001,-UP*rect.size.y*.001,"case_powder",LID_SKIN,plate)
	panel(mm(c.x,c.y,-LID_THICK*.5),-RIGHT*rect.size.x*.001,-UP*rect.size.y*.001,"zinc",LID_INSIDE,plate)

func _cover_perforations(zone: Rect2, is_round: bool) -> void:
	# Punch through the sheet with the actual retained rolled edges.
	# The second row group is staggered, not a grille printed on the lid.
	var c := zone.get_center()
	var rows := 13
	var pitch := zone.size.y/float(rows)
	for j in rows:
		var y := (float(j)-.5*float(rows-1))*pitch
		var r := 45.0
		var span := 2.*sqrt(maxf(6.,r*r-y*y))
		if not is_round:
			span = 53.91+2.35*sin(.75*float(j))
		var slot_h := 2.71 if is_round else 2.23
		punched(c.x,c.y+y,0.,zone.size.x,pitch,span,slot_h,LID_THICK,Color("9e9d8d"),.068)
	# A repaired dust screen stays with the lid. Both faces remain
	# readable when the lid is removed. Four narrow folded rails hold
	# the mesh off the cut edges; there is no opaque slab behind it.
	var shield := zone.grow(-1.30)
	var woven := shield.grow(-3.03)
	for sign_y in [-1,1]:
		var f := float(sign_y)
		var yy := c.y+shield.size.y*.476*f
		block(c.x,yy,-5.63,shield.size.x,2.7,1.68,Color("a7a28e"),"zinc",.43)
		block(c.x,yy-f*.83,-6.381,shield.size.x*.966,.66,.55,Color("827b62"),"iron",.15)
		for sign_x in [-1,1]:
			bolt(c.x+shield.size.x*.443*float(sign_x),yy,-6.32,1.49,-FRONT,Color("a4a092"))
	for sign_x in [-1,1]:
		var f:=float(sign_x)
		var xx:=c.x+shield.size.x*.473*f
		block(xx,c.y,-5.63,2.66,shield.size.y*.912,1.65,Color("a09e8f"),"zinc",.41)
		block(xx-f*.94,c.y,-6.36,.74,shield.size.y*.897,.49,Color("817d6e"),"iron",.14)
	# Lips collect irregular grey dust, and the centre tension of the
	# filter pulls a little toward the panel rather than standing proud.
	var vertices := PackedVector3Array()
	var dust := PackedColorArray()
	for j in 17:
		var v:=float(j)/16.
		for i in 21:
			var u:=float(i)/20.
			var xy:=woven.position+woven.size*Vector2(u,1.-v)
			var belly:=sin(u*PI)*sin(v*PI)*.37
			var cloud:=.204+.106*sin(14.*u+7.*v)+.068*cos(9.*v-4.*u)+.062*cos(sin(v*6.)*3.+u*31.)
			cloud += .194*sqrt(pow(2.*u-1.,4.)+pow(2.*v-1.,4.))
			var tint:=Color("515450").lerp(Color("969386"),clampf(cloud,.05,.79))
			vertices.append(mm(xy.x,xy.y,-5.49+belly))
			dust.append(tint)
	drape(vertices,21,"chair_twill",Color("6d6c61"),Rect2(0,0,.46,.41),false,dust)
	# Screen strands cross with an alternating height. Readable under the
	# window's grazing light even at a close, oblique angle.
	for ix in 15:
		var x := lerpf(woven.position.x+.8,woven.end.x-.8,float(ix)/14.)
		var wire_x := PackedVector3Array()
		for iy in 17:
			var y:=lerpf(woven.position.y+.81,woven.end.y-.81,float(iy)/16.)
			wire_x.append(Vector3(x,y,-5.81+.104*cos(float(iy+ix)*PI)))
		wire(wire_x,.157,Color("858076").lerp(Color("67695e"),.6+.3*sin(float(ix)*1.855)),1,"zinc",5)
	for iy in 17:
		var y:=lerpf(woven.position.y+.81,woven.end.y-.81,float(iy)/16.)
		var wire_y := PackedVector3Array()
		for ix in 15:
			var x:=lerpf(woven.position.x+.8,woven.end.x-.8,float(ix)/14.)
			wire_y.append(Vector3(x,y,-5.81+.104*cos(float(iy+ix+1)*PI)))
		wire(wire_y,.139,Color("7c7b6e").lerp(Color("747269"),.57+.32*cos(float(iy)*.612)),1,"zinc",5)

func _cover() -> void:
	# Real through holes, two surfaces of the same flat sheet and a zinc
	# cut edge. Preserve the D exterior size, grip points and motion.
	var xs := PackedFloat32Array([-182.,182.])
	var ys := PackedFloat32Array([.5,385.5])
	for zone: Rect2 in LID_GRILLES:
		xs.append(zone.position.x); xs.append(zone.end.x)
		ys.append(zone.position.y); ys.append(zone.end.y)
	xs.sort(); ys.sort()
	for j in range(1,ys.size()):
		for i in range(1,xs.size()):
			var c := Rect2(xs[i-1],ys[j-1],xs[i]-xs[i-1],ys[j]-ys[j-1])
			var in_vent := false
			for zone: Rect2 in LID_GRILLES:
				if zone.has_point(c.get_center()): in_vent = true
			if not in_vent: _cover_wall(c)
	_cover_perforations(LID_GRILLES[0],true)
	_cover_perforations(LID_GRILLES[1],false)
	# Edge folds turn inward so they can rest on the floor without flexing.
	for s in [-1,1]:
		var f := float(s)
		var x := 180.*f
		block(x,193,-2.36,1.76,381.,4.7,ZINC,"zinc",.64)
		block(x*.984,193,-4.32,6.4,376.,.9,DARK_PLATE,"zinc",.32)
		var y := 193.+f*190.8
		block(0,y,-2.23,357.,1.78,4.6,ZINC,"zinc",.58)
		for j in 4:
			var xr := j*79.-124.
			block(xr,y-f*3.,-4.1,13.,5.2,.97,ALLOY,"zinc",.31)
			block(xr+6.01,y-f*3.,-2.85,1.23,5.08,3.54,Color("786f62"),"zinc",.49)
		# Thin, integrally pressed return with a burnished ridge.
		block(f*181.04,193,0.,1.67,384.3,LID_THICK,Color("aaa89b"),"zinc",.48)
		block(0,193.+192.074*f,0.,362.54,1.19,LID_THICK,Color("b1ad98"),"zinc",.46)
	# Soft frame (less than 0.7 mm deep), short rolled rear thumb slot.
	for x in [-157.,157.]:
		block(x,193.,1.01,4.54,307.1,.94,Color("b4b1a1"),"case_powder",.42)
	for y in [37.4,348.6]:
		block(0,y,1.02,315.,4.54,.94,Color("b5b2a1"),"case_powder",.42)
	block(-127.,300.,1.11,29.,61.,.74,DARK_PLATE,"case_powder",.35)
	block(-120.2,300.,1.48,11.,55.,1.57,Color("b6b2a0"),"case_powder",.66)
	block(-115.5,300.,1.74,2.56,52.4,1.17,Color("969587"),"zinc",.41)
	for i in 10:
		var y := 278.+float(i)*4.78
		block(-121.4,y,2.20,7.53,.54,.52,Color("7c7a6e"),"iron",.21)
	# Raincoat chips / cleaned thumbprint, local to the handle and lower foot.
	for j in 35:
		var a := rng.randf_range(-PI,PI)
		var r := rng.randf_range(.15,1.)
		var x := -128.+cos(a)*19.*r
		var y := 300.+sin(a)*39.*r
		if x>-141.7 and x<-109. and y>269.2 and y<330.8: continue
		var shade := Color("aaa492").lerp(Color("ddd7be"),rng.randf_range(.16,.68))
		panel(mm(x,y,1.001),RIGHT*rng.randf_range(.0015,.0085)+UP*.00023,
			-UP*rng.randf_range(.00018,.00058),"zinc",shade)
	# The repaired-in-2011 tape is on the interior clear of both filters.
	panel(mm(47.,273.5,-1.035),-RIGHT*.0711,-UP*.0254,"workshop",Color("b9b099"),
		Rect2(833./1536.,18./1024.,687./1536.,240./1024.))
	_service_stub()
	for j in 16:
		var x := rng.randf_range(-139.,142.)
		var y := rng.randf_range(42.,346.)
		if LID_GRILLES[0].grow(3.).has_point(Vector2(x,y)) or LID_GRILLES[1].grow(3.).has_point(Vector2(x,y)): continue
		panel(mm(x,y,-1.04),-RIGHT*rng.randf_range(.001,.024)+UP*.004,-UP*rng.randf_range(.0002,.00068),
			"iron",Color("a7a28f").lerp(WARM,rng.randf()))

func _service_stub() -> void:
	var p:=PackedVector3Array()
	var tones:=PackedColorArray()
	var label:=Rect2(1436./2048.,17./2048.,359./2048.,218./2048.)
	var base:=mm(72.,59.,-1.42)
	var width:=.055
	var d:=.0334
	for j in 9:
		var v:=float(j)/8.
		for i in 12:
			var u:=float(i)/11.
			var peel:=pow(u,7.)*pow(v,4.)
			var crease:=.000179*sin(3.1*u+4.*v)
			var curl:=Vector3(-.0018*peel,0.,-.0034*peel+crease)
			var offset:=Vector3(width*(u-.5),d*(v-.5),0.)
			if j==8: offset.y+=.00036*sin(1.95*i)
			p.append(base+offset.rotated(FRONT,.068)+curl)
			tones.append(Color("f9ecc7").lerp(Color("ac9f85"),peel*.6+float(i==0)*.10))
	drape(p,12,"print",WHITE,label,false,tones)
	# Faded glue on the sheet, just visible under the turned corner.
	panel(base+FRONT*.00038,RIGHT*.0558+UP*.0037,UP*.034-RIGHT*.0023,"paper",Color("a5977b"))

func _psu() -> void:
	# Rectangular supply at the top, like a modest late-2000s OEM enclosure.
	# Compressed isolation strip at the rear and the folded shelf below the
	# supply: 32 mm deep, clear of the fan guard even at its widest point.
	block(-179.,354.5,0.,1.16,84.,152.,INK,"pc_cable",.33)
	block(-163.66,310.22,0.,32.,1.72,154.6,ALLOY,"zinc",.35)
	block(-178.72,304.5,0.,1.84,11.44,154.6,DARK_PLATE,"zinc",.38)
	for z in [-68.,68.]:
		bolt(-177.86,304.4,z,2.38,RIGHT)
	# Two rubber-backed strips buffer the cover above the supply.
	for x in [-168.,-51.]:
		block(x,399.72,0.,12.5,3.54,140.,DARK_PLATE,"zinc",.57)
	block(-107.,354.5,0.,143.,87.,155.,Color("ddd8c9"),"zinc",1.93)
	block(-107.,395.6,78.,141.,3.7,1.9,ALLOY,"zinc",.49)
	block(-107.,312.1,78.,142.,2.22,1.3,DARK_PLATE,"zinc",.49)
	sticker(Vector3(-107.,354.8,77.82),118.,61.3,PSU,RIGHT,-UP,Color("e9e9e0"))
	for x in [-171.,-43.]:
		for y in [318.,391.]:bolt(x,y,77.76,2.47)
	for i in 5:
		block(-164.+i*25.,318.,78.,15.4,2.59,.66,OLD_GRILL,"iron")
		block(-164.+i*25.,319.45,78.2,15.4,.84,.83,SAND,"iron")
	sticker(Vector3(-35.06,355,-22.),89.,62.,INTAKE,-FRONT,-UP,Color("c3bab0"))
	cylinder(mm(-36,340,50),mm(-31,340,50),.0133,"pc_cable",INK,18)
	cylinder(mm(-31,340,50),mm(-29,340,50),.0103,"pc_cable",OLD_GRILL,18)
	# The intake faces down over the CPU; a real pressed fan guard.
	var o:=mm(-107.,310.46,0.)
	cylinder(o,o-UP*.0014,.037,"pc_cable",Color("25292d"),32)
	for i in 5:
		ring(o-UP*.00192,UP,.006+.00641*i,.00056,"metal",STEEL,22,4)
	for i in 4:
		var v:=RIGHT.rotated(UP,TAU*i/4.)
		cylinder(o,o+v*.039,.0009,"metal",STEEL,6)

func _rear_slots() -> void:
	# Rear fan grille, no transparent texture on the sheet metal.
	sticker(Vector3(-179.,222.,29.),87.,85.,INTAKE,-FRONT,-UP,Color("bbbbaf"))
	for y in [52.,78.,105.]:
		block(-179.,y,2.,1.34,17.,111.,ALLOY,"zinc")
		block(-177.9,y,-13.,1.,9.,69.,OLD_GRILL,"iron")
		for k in 6:
			block(-177.,y,-43.+11.24*k,.93,12.,1.91,ZINC,"zinc")
		bolt(-177.8,y,47.,2.43,RIGHT)
	# Fold the upright back to the rear sheet. The edge lip faces away
	# from the cable bundle and seats under the supply's support ledge.
	block(-178.68,165.75,81.89,1.88,287.6,11.53,STEEL,"zinc",.33)
	block(-168.04,165.75,76.3,23.08,287.6,1.68,ZINC,"zinc",.31)
	block(-157.19,165.75,72.32,1.57,287.6,8.43,DARK_PLATE,"zinc",.36)
	for y in [53.,153.,282.]:
		cylinder(mm(-177.87,y,82.5),mm(-177.09,y,82.5),.0026,"zinc",ALLOY,10,.0021)
	for i in 9:
		var y:=62.+27.8*i
		block(-164.,y,77.54,8.2,12.41,.84,DARK_PLATE,"iron")
		bolt(-164.,y,78.,2.15)

func _rack(realistic_cage:=false) -> void:
	# Front optical cage, its unsupported lip, control ribbon and label.
	block(97.,363.,0.,148.,42.,146.,Color("d7d4cb"),"zinc",1.53)
	sticker(Vector3(94.,384.22,2.),118.,62.,DVD,RIGHT,FRONT)
	sticker(Vector3(93.,363.,73.23),69.,31.3,DVD)
	block(22.,361.,-17.,2.46,16.,92.,OLD_GRILL,"pc_cable")
	# A folded keeper lines up with the odd silver drive rescued from the
	# previous tower. The bay below really is empty, with daylight between
	# its screw slots instead of a line of extra floating fasteners.
	if not realistic_cage:
		for side: int in [-1,1]:
			push(Vector3.ZERO,Basis(UP,PI if side<0 else 0.))
			_optical_plate(float(side))
			_disk_plate(float(side))
			pop()
	block(131.,268.,0.,80.,2.65,150.,DARK_PLATE,"zinc",.51)
	block(131.,72.,0.,80.,2.38,112.,ALLOY,"zinc",.59)
	# The side plates frame the label; motherboard video-board end x16.
	block(96.,132.,0.,145.,24.,100.,Color("454849"),"iron",1.3)
	block(96.,143.,0.,144.3,3.3,98.,Color("cecbc1"),"zinc",1.23)
	sticker(Vector3(92.,144.87,0.),112.,76.7,DISK,RIGHT,FRONT)
	for x in [31.,102.,160.]:
		for z in [-44.,44.]:
			bolt(x,144.76,z,2.39,UP)
	sticker(Vector3(69.,132.,50.22),72.,10.35,Rect2(1100,222,548,76))
	block(22.7,128.,-12.,3.,10.,62.,BLACK,"pc_cable")
	# Visible empty bays have an inner face, rolled runners and a front grille.
	sticker(Vector3(169.1,151.,2.),90.,125.,HONEYCOMB,FRONT,-UP)

func _optical_plate(side:float) -> void:
	const GAUGE:=1.36
	# Front face of the sheet at z=75.68, including 0.35 mm dishing.
	# Clamp on opposite side is mirrored about the long axis.
	for i in 4:
		var x:=(54.875+i*32.75)*side
		punched(x,287.25,75.,32.75,34.5,23.5,11.8,GAUGE,ALLOY,-.41)
		punched(x,336.,75.,32.75,15.,23.5,6.1,GAUGE,ALLOY,-.22)
	for i in 3:
		var x:=(38.5+(i+.5)*(131./3.))*side
		var span:=4.63 if i==1 else 12.22
		punched(x,316.5,75.,131./3.,24.,span,4.63,GAUGE,ALLOY,-.49)
		punched(x,361.5,75.,131./3.,36.,span,4.63,GAUGE,ALLOY,-.46)
		if i!=1:
			var offset:=(-1.22 if i==0 else .9)*side
			var p:=mm(x+offset,361.5,75.08)
			# Thin, yellowed zinc washer underneath a blued cross-head.
			cylinder(p,p+FRONT*.00081,.00404,"metal",Color("d8cea4"),12,.00398)
			bolt(x+offset,361.5,75.89,3.39,FRONT,Color("858a87"))
			if side>0.:
				for notch in 3:
					var v:=FRONT.cross(UP).rotated(FRONT,notch*.48-.12)
					panel(p+v*.00536+FRONT*.00069,v*.0024,-FRONT.cross(v)*.00031,
						"metal",Color("d9d3be"))
	block(104.*side,388.75,75.,131.,18.5,GAUGE,ALLOY,"zinc")
	# Seamed rails feed into the front slots. Creases are explicit, not
	# UV-darkened bars, to pick up travelling highlights while turning.
	for line in [273.,306.,329.1,387.8]:
		block(104.*side,line,75.5,119.,3.13,1.71,Color("c4c6bf"),"zinc",.763)
		block(104.*side,line-1.11,76.,115.,.76,.7,ALLOY,"zinc",.26)
	for edge in [38.5,169.5]:
		block(edge*side,334.,72.55,1.26,128.,6.24,ALLOY,"zinc",.56)
		block(edge*side,334.,75.37,1.84,127.,1.43,Color("e0e0d7"),"zinc",.63)
	block(104.*side,270.2,69.8,131.,1.38,11.51,ALLOY,"zinc",.62)
	block(104.*side,341.,69.34,130.,1.84,11.45,STEEL,"zinc",.81)
	block(104.*side,397.5,71.,130.,1.1,8.48,ALLOY,"zinc",.48)

func _disk_plate(side:float) -> void:
	const Z:=53.86
	const STOCK:=1.54
	# A four-drive front stack. Empty positions use punched slots; only
	# the occupied 3.5-inch bay has screws, centred on its actual body.
	for col in [96.,155.]:
		var x:float=col*side
		for row in 5:
			var h:=72.5+row*38.5
			punched(x,h+11.,Z,22.,22.,12.45,5.1,STOCK,ALLOY,-.27)
			punched(x,h+30.25,Z,22.,16.5,5.,5.,STOCK,ALLOY,-.41)
		for edge in [-10.8,10.8]:
			var e:float=x+edge
			block(e,168.75,Z-1.25,1.12,192.5,3.96,STEEL,"zinc",.52)
		for y in [101.,203.,234.]:
			# Small diagonal scratches from sliding the carriage.
			var shift:=rng.randf_range(-4.,2.)
			panel(mm(x+shift,y,Z+.916),mm(7.23,.84,0),mm(.01,-.43,0),"iron",DARK_PLATE)
			panel(mm(x+shift,y-.29,Z+.916),mm(6.18,.773,0),mm(.01,-.31,0),"metal",WARM)
		# Single drive; the lower locating ear carries most of its weight.
		var sleeve:=mm(x-.78*side,123.22,49.29)
		cylinder(sleeve,sleeve+FRONT*.0054,.0032,"iron",DARK_PLATE,10)
		cylinder(sleeve+FRONT*.00476,sleeve+FRONT*.0061,.00453,"metal",STEEL,14,.00421)
		bolt(x-.78*side,123.22,55.38,3.68,FRONT,Color("8b8b81"))
	for i in 5:
		var y:=87.5+i*38.5
		block(125.5*side,y,Z,37.22,8.3,1.54,ZINC,"zinc",.57)
		block(125.5*side,y-3.1,Z-2.6,37.22,1.72,6.27,STEEL,"zinc",.62)
		block(125.5*side,y+.16,Z+.74,30.23,1.92,1.1,Color("ddd8c9"),"zinc",.45)
	block(85.*side,169.,Z-3.34,1.61,192.5,8.02,ALLOY,"zinc",.64)
	block(167.*side,169.,Z-4.11,4.32,192.5,9.3,DARK_PLATE,"zinc",.72)
	block(124.*side,119.24,Z-4.21,78.,1.36,8.15,STEEL,"zinc",.58)
	block(124.*side,119.83,Z-.36,76.,1.78,1.84,ALLOY,"zinc",.69)

func _plugs() -> void:
	# Worn service mark on the rim, intentionally not a prominent UI label.
	panel(mm(105.,373.1,75.94),RIGHT*.042+UP*.00086,-UP*.0088+RIGHT*.00025,
		"print",Color("d4cda9"),Rect2(1445./2048.,184./2048.,248./2048.,49./2048.))
	block(18.64,359.,-33.,5.1,9.28,22.,BLACK,"pc_cable")
	block(18.64,359.,9.,5.1,9.28,17.,HOT,"pc_cable")
	block(18.3,128.,-30.,6.95,9.04,22.,BLACK,"pc_cable")
	block(18.3,128.,-1.,6.95,9.04,14.,Color("a53a31"),"pc_cable")
	_sata_housing(359.,9.,Color("b3432d"))
	_sata_housing(128.,-1.,Color("923c32"))
	# Metal shield over front-panel switch header.
	block(163.,204.,5.,8.2,29.,29.,Color("3c4647"),"pc_cable")
	block(157.,204.,5.,6.7,11.,17.,Color("8e8f91"),"zinc")

const LOOM_COLORS := [
	Color("c85c35"),Color("c86037"),Color("414044"),Color("a83f2d"),
	Color("353339"),Color("a04337"),Color("4b4846"),Color("927750"),
	Color("86608b"),Color("d89e36"),Color("d8a43e"),Color("ba5c32"),
	Color("b45433"),Color("c8703d"),Color("33496a"),Color("363435"),
	Color("647645"),Color("383433"),Color("454040"),Color("38383a"),
	Color("a83f2d"),Color("963b2d"),Color("a3402d"),Color("42413b")]
const DRIVE_COLORS := [Color("c89536"),Color("393537"),Color("433e37"),Color("953b35")]

## A section carried around a centreline. The whole bundle turns together
## instead of six unrelated straight chords cutting through one another at
## each bend. A controlled twist lays the conductors flat at the plug.
func _frames(stations:PackedVector3Array,up:Vector3,exit_up:Vector3,steps:int) -> Array[Transform3D]:
	var path:=smooth_path(stations,steps)
	var frames:Array[Transform3D]=[]
	var lengths:=PackedFloat32Array([0.])
	for i in path.size():
		var dir:=path[maxi(i-1,0)].direction_to(path[mini(i+1,path.size()-1)])
		up=(up-dir*up.dot(dir)).normalized()
		var lateral:=dir.cross(up)
		frames.append(Transform3D(Basis(lateral,up,-dir),path[i]))
		if i>0:lengths.append(lengths[i-1]+path[i-1].distance_to(path[i]))
	var forward:=-frames[-1].basis.z
	var target:=(exit_up-forward*exit_up.dot(forward)).normalized()
	var twist:=up.signed_angle_to(target,forward)
	for i in frames.size():
		var f:=frames[i]
		var along:=lengths[i]/lengths[-1]
		f.basis=f.basis.rotated(-f.basis.z,twist*smoothstep(.031,.908,along))
		frames[i]=f
	return frames

func _harness() -> void:
	# Two keyed rows of twelve on the upright socket. At the grommet
	# neighbouring terminal pairs share a lane in a four-by-six pack.
	var main:=_frames([Vector3(-30.8,340.,50.),Vector3(-18.,340.,50.),
		Vector3(1.,312.,55.),Vector3(11.,280.,53.),Vector3(24.,252.,39.),
		Vector3(42.,232.,24.),Vector3(58.,216.,3.),Vector3(63.,213.,-26.),
		Vector3(63.,213.,-54.4)],UP,UP,4)
	for i in 24:
		var col:Color=LOOM_COLORS[i]
		var side:=1.0 if i>11 else -1.0
		var row:=i%12
		var front:=Vector3(side*(.5+row%2)*2.42,(floori(float(row)*.5)-2.5)*2.42,0.)
		var rear:=Vector3(side*2.27,190.+row*4.18-213.,0.)
		var line:=PackedVector3Array()
		for j in main.size():
			var u:=float(j)/(main.size()-1)
			var spread:=smoothstep(.611,.954,u)
			var pt:=front.lerp(rear,spread)
			line.append(main[j]*pt)
		wire(line,.98,col,1,"pc_cable",5)
	# Two old ties clamp the loom; the clipped nylon tail is still visible.
	_cinch(main[8].origin,-main[8].basis.z,8.86,Color("d6cbac"))
	_cinch(main[16].origin,-main[16].basis.z,8.85,Color("49443b"))
	# Separate circuits for the optical and hard disks. Their flat exit
	# planes match the connector mouths. The lower run slips past the
	# edge of the video card; its amber lead sits inside the upper loop.
	var dvd:=_frames([Vector3(-30.,340.,43.1),Vector3(-22.,340.,43.1),
		Vector3(-10.,353.,26.),Vector3(-6.,372.,2.),Vector3(-3.,368.,-23.),
		Vector3(5.,359.,-33.),Vector3(17.,359.,-33.)],UP,FRONT,5)
	var hard:=_frames([Vector3(-30.,340.,56.9),Vector3(-21.,340.,56.9),
		Vector3(-11.,323.,68.),Vector3(5.,288.,69.),Vector3(32.,244.,55.),
		Vector3(49.,211.,43.),Vector3(57.,174.,34.),Vector3(61.,141.,65.),
		Vector3(39.,92.,60.),Vector3(3.,78.,18.),Vector3(-13.,93.,-20.),
		Vector3(-5.,119.,-30.),Vector3(15.7,128.,-30.)],UP,FRONT,4)
	for j in 4:
		var shift:=float(j)-1.5
		var col:Color=DRIVE_COLORS[j]
		for seq in [dvd,hard]:
			var strand:=PackedVector3Array()
			for i in seq.size():
				var pitch:=lerpf(2.34,4.,smoothstep(.789,.986,float(i)/(seq.size()-1)))
				strand.append(seq[i]*Vector3(0.,pitch*shift,0.))
			wire(strand,1.015,col,1)
	# Insulated, flat SATA ribbons. The shallow ridges run the length
	# of each ribbon, including through the twist at the socket.
	_ribbon([Vector3(17.,359.,9.),Vector3(-4.,357.,7.),Vector3(-16.,335.,1.),
		Vector3(-5.,290.,12.),Vector3(30.,227.,4.),Vector3(49.,174.,-20.),
		Vector3(53.,150.,-53.),Vector3(53.,132.,-64.)],Color("b44636"))
	_ribbon([Vector3(16.,128.,-1.),Vector3(-5.,125.,0.),Vector3(-18.,97.,9.),
		Vector3(-3.,65.,36.),Vector3(26.,55.,27.),Vector3(50.,76.,-22.),
		Vector3(53.,103.,-55.),Vector3(53.,117.,-64.)],Color("aa4031"))
	for y in [117.,132.]:
		block(53.,y,-66.83,6.6,13.,8.12,Color("97392c"),"pc_cable",.56)
		block(56.56,y,-66.43,.67,7.,6.1,STEEL,"metal")
	# Front-panel tails. Each coupled pair finishes at its own two-pin
	# header under the card. The extra length hangs in a shallow loop,
	# clearing the stamped ribs of the drive cage.
	var tails:=_frames([Vector3(155.,204.,5.),Vector3(129.,193.,18.),
		Vector3(89.,183.,33.),Vector3(74.,167.,44.),Vector3(73.,136.,67.),
		Vector3(73.,108.,68.),Vector3(59.,63.,50.),Vector3(43.,43.,-15.),
		Vector3(22.8,39.8,-41.),Vector3(20.15,44.,-62.)],UP,RIGHT,4)
	for i in 6:
		var k:=float(i)-2.5
		var x:=4.1+(i%2)*2.1+float(floori(i/2.))*15.
		var col:Color=[Color("668b7f"),SAND,Color("9b514b"),INK,Color("b3a568"),SAND][i]
		var strand:=PackedVector3Array()
		for j in tails.size():
			var t:=float(j)/(tails.size()-1)
			var offset:=lerpf(k*1.63,x-20.15,smoothstep(.772,.944,t))
			var loc:=tails[j]*Vector3(0.,offset,0.)
			strand.append(loc.lerp(Vector3(x,loc.y,loc.z),smoothstep(.862,1.,t)))
		wire(strand,.625,col,1,"pc_cable",5)
		block(x,44.,-65.4,1.89,3.98,9.2,INK,"pc_cable",.2)
	_dust()

func _cinch(c:Vector3,dir:Vector3,r:float,hue:Color) -> void:
	var axis:=dir.normalized()
	var a:=c*.001
	var outward:=(FRONT-axis*axis.z).normalized()
	var x:=axis.cross(outward)
	var pos:=a+(r+.68)*.001*outward
	for shift in [-1,0,1]:
		ring(a+axis*shift*.00107,axis,r*.001,.00067,"pc_cable",hue,18,5)
	push(pos,Basis(x,axis,outward))
	block(0.,0.,0.,5.6,4.2,2.1,hue,"pc_cable",.37)
	block(.41,0.,1.02,2.8,3.2,.43,hue.darkened(.21),"pc_cable")
	block(4.,0.,.49,5.1,3.1,.69,hue,"pc_cable",.17)
	pop()

func _ribbon(controls: PackedVector3Array, col: Color) -> void:
	var path:=smooth_path(controls,5)
	var axis:=FRONT
	var axes:=PackedVector3Array()
	var forward:=PackedVector3Array()
	for i in path.size():
		var dir:=path[maxi(i-1,0)].direction_to(path[mini(i+1,path.size()-1)])
		axis=(axis-dir*axis.dot(dir)).normalized()
		axes.append(axis)
		forward.append(dir)
	# Gradually rotate about the transported tangent to meet the
	# vertical socket; never flip the wide axis in a turn.
	var finish:=forward[-1]
	var aim:=(UP-finish*finish.y).normalized()
	if aim.dot(axis)<0.: aim=-aim
	var twist:=axis.signed_angle_to(aim,finish)
	# The jacket has a real, continuous cross-section. Its rounded edges and
	# two fine longitudinal ribs survive the half twist into the board plugs.
	const SECTION:=[
		Vector2(4.10,0.),Vector2(4.03,.61),Vector2(3.69,.99),
		Vector2(3.33,1.04),Vector2(3.17,.92),Vector2(1.09,.92),
		Vector2(.89,1.01),Vector2(-.84,1.01),Vector2(-1.07,.92),
		Vector2(-3.16,.92),Vector2(-3.34,1.04),Vector2(-3.70,.99),
		Vector2(-4.03,.61),Vector2(-4.1,0.),Vector2(-4.03,-.61),
		Vector2(-3.64,-.98),Vector2(-3.02,-.98),
		Vector2(1.68,-.96),Vector2(3.64,-.98),Vector2(4.03,-.61)
	]
	var body:=_batch("pc_cable")
	var stride:=SECTION.size()+1
	for i in path.size():
		var v:=float(i)/(path.size()-1)
		var side:=axes[i].rotated(forward[i],smoothstep(.06,.97,v)*twist)
		var cross:=side.cross(forward[i])
		for j in stride:
			var k:=j%SECTION.size()
			var q:Vector2=SECTION[k]
			var edge:Vector2=SECTION[(k+1)%SECTION.size()]-SECTION[k-1]
			var n:=_place.basis*(side*edge.y-cross*edge.x).normalized()
			var tangent:=n.cross(_place.basis*forward[i]).normalized()
			var c:=col
			if k in [1,2,3]:
				c=col.lightened(.055)
			elif k in [4,5,8,9]:
				c=col.darkened(.115)
			var p:=path[i]+q.x*side+q.y*cross
			body.add(_place*(p*.001),n,tangent,Vector2(float(j)/SECTION.size(),v),c)
			if i>0 and j>0:
				var end:=body.points.size()-1
				body.face(end-stride-1,end-stride,end,end-1)

func _sata_housing(y:float,z:float,ink:Color) -> void:
	# Two distinctly keyed plugs from different batches, with a folded
	# spring latch and flexible relief moulded around the ribbon ends.
	block(13.45,y,z,6.45,7.2,12.58,ink,"pc_cable",.54)
	block(9.30,y,z,2.54,4.88,10.06,ink.darkened(.09),"pc_cable",.25)
	for k in 3:
		block(8.61+float(k)*1.01,y,z, .51,5.21,10.41,ink,"pc_cable",.19)
	block(14.55,y+3.81,z,5.94,.5,6.98,STEEL,"metal",.12)
	block(11.9,y+4.13,z,.88,1.31,6.18,STEEL,"metal",.11)
	block(12.54,y+4.73,z,2.16,.53,6.86,STEEL,"metal",.13)
	for side in [-1,1]:
		block(14.15,y-1.10,z+6.32*side,3.54,2.9,.45,ink.darkened(.16),"pc_cable",.18)

func _dust() -> void:
	# A little lint in corners of the pan, not uniform noise on the PCB.
	for j in 31:
		var x:=rng.randf_range(-161.,156.)
		var z:=rng.randf_range(-62.,61.)
		if j%2==0:x=-rng.randf_range(131.,164.)
		var run:=rng.randf_range(2.,11.)
		var hue:=Color("8b8477").lerp(Color("b2a68e"),rng.randf())
		panel(mm(x,22.17,z),mm(run,0,.4),mm(-.6,0,rng.randf_range(.33,1.2)),"paper",hue)
		if j%4==0:
			wire([Vector3(x,22.29,z),Vector3(x+3.,22.71,z-2.),
				Vector3(x+6.,22.46,z+.94),Vector3(x+run+5.,22.29,z+.64)],.22,hue,2,"paper",4)
