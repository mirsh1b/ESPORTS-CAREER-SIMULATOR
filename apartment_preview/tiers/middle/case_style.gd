extends "res://apartment_preview/room/tower_hardware.gd"
## Separate conventional 2018тАУ2021 midrange hardware, not the old
## beige case painted charcoal; original pull and place motion preserved.
const SHEET := Color("555954")
const TRIM := Color("737874")
const INK_DARK := Color("3b413e")
const PCB := Color("386759")
const BRASS := Color("b69a63")
const CABLE := Color("4c4a43")
const CREAM_TEXT := Color("acb49f")
var _rad_fans:Array[Node3D]=[]
var _fan_angle:=0.

func populate() -> void:
	var cradle:=root
	var realistic_shell:=TowerVisuals.attach_legacy(root,"MiddleCasework")
	_modern_chassis(realistic_shell)
	_flush("MiddleChassis")
	cover_node=Node3D.new()
	cover_node.name="LeftCover"
	cradle.add_child(cover_node)
	root=cover_node
	if not TowerVisuals.attach_legacy(root,"MiddleLeftCover"):
		_modern_panel()
		_flush("MiddleSide")
	innards=Node3D.new()
	innards.name="Machine"
	cradle.add_child(innards)
	root=innards
	_mid_board()
	_mid_graphics()
	_power_supply()
	_wiring()
	_flush("MiddleHardware")
	root=cradle

func advance_fans(dt:float) -> void:
	if not innards.visible:return
	_fan_angle=fposmod(_fan_angle+TAU*13.4*maxf(dt,0.),TAU)
	for i in _rad_fans.size():
		var a:=_rad_fans[i]
		var axis:Vector3=a.get_meta("axis",Vector3.BACK)
		a.basis=Basis(axis,_fan_angle*(.92+.19*i))

func _modern_chassis(realistic_shell:=false) -> void:
	if realistic_shell:
		block(-181,211,0.,3.,386.,184.,TRIM,"middle_shaft",.91)
	else:
		# Two folded rails, top grille plate and no decorative RGB.
		block(0,211,-91.5,364.,387.,3.,SHEET,"middle_shaft",1.04)
		block(0,403,0.,365.,3.,184.,TRIM,"middle_shaft",.81)
		block(0,20,0.,365.,4.,184.,SHEET,"middle_shaft",.93)
		block(-181,211,0.,3.,386.,184.,TRIM,"middle_shaft",.91)
		for x in [-175.,172.]:
			block(x,214,89.3,9.3,368.,2.8,SHEET,"middle_shaft",.62)
		for f in [-1,1]:
			var y:=211.+187.4*float(f)
			block(0,y,89.,364.,10.4,2.1,TRIM,"middle_shaft",.62)
			block(0,y-.8*float(f),83.5,361.,2.,9.1,SHEET,"middle_shaft",.46)
			for j in 7:
				var x:=-145.+float(j)*47.
				block(x,y,90.13,13.2,3.8,.65,INK_DARK,"middle_abs",.25)
				block(x+.8,y+1.68*float(f),90.64,11.4,.74,.57,TRIM,"middle_shaft",.25)
	for y in [68.,97.,127.,153.]:
		block(-182.65,y,18.3,.82,17.4,105.5,TRIM,"middle_shaft",.44)
		for i in 8:
			var z:=-24.+11.5*float(i)
			block(-183.14,y,z,.39,3.7,7.63,INK_DARK,"middle_abs",.13)
	# Rear ventilation, recessed I/O and thick low-voltage plug shape.
	block(-182.33,229.9,-59.,.68,129.1,26.8,TRIM,"middle_shaft",.43)
	for j in 6:
		var y:=180.43+float(j)*18.4
		block(-183.07,y,-62.2,1.05,13.1,12.7,INK_DARK,"middle_abs",.25)
		block(-183.78,y-.41,-59.2,.66,9.8,2.41,Color("667a9a"),"middle_abs",.21)
	ring(mm(-183.26,317.73,5.),-RIGHT,.049,.0017,"middle_shaft",TRIM,32,8)
	for n in 13:
		var v:=(float(n)-6.)*.137
		var span:=sqrt(1.-v*v)*.0929
		panel(mm(-183.81,317.73+50.*v,5.0),FRONT*span,-UP*.0011,"middle_ink",INK_DARK)
	for y in [50.,365.]:
		bolt(-183.19,y,78.2,2.12,-RIGHT,TRIM)
	if not realistic_shell:
		for i in 11:
			var x:=-125.+float(i)*18.9
			block(x,404.72,17.,10.0,.75,87.0,INK_DARK,"middle_abs",.25)
			block(x+3.1,405.22,17.,.98,.49,87.,SHEET,"middle_shaft",.21)

func _modern_panel() -> void:
	# Removable matte steel lid with pressed perimeter and actual slots.
	# Counted through-holes, not a grille texture under the player's hand.
	var vent:=Rect2(-119.,126.,132.,134.)
	var xs:=[-182.,vent.position.x,vent.end.x,182.]
	var ys:=[.5,vent.position.y,vent.end.y,385.5]
	for yi in 3:
		for xi in 3:
			if xi==1 and yi==1:continue
			var x0:float=xs[xi]
			var x1:float=xs[xi+1]
			var y0:float=ys[yi]
			var y1:float=ys[yi+1]
			block((x0+x1)*.5,(y0+y1)*.5,0.,x1-x0,y1-y0,1.8,SHEET,"middle_shaft")
	for i in 16:
		var pitch:=vent.size.y/16.
		var y:=vent.position.y+(float(i)+.5)*pitch
		var w:=92.+14.*cos((float(i)-7.5)*.11)
		punched(vent.get_center().x,y,0.,vent.size.x,pitch,w,2.48,1.8,Color("727873"),.16)
	for v in [-1,1]:
		var f:=float(v)
		block(180.*f,193,-2.36,1.76,381.,4.7,TRIM,"middle_shaft",.61)
		block(0,193.+190.8*f,-2.23,357.,1.78,4.6,SHEET,"middle_shaft",.59)
		for n in 5:
			var x:=-132.+float(n)*64.
			block(x,193.+188.*f,-3.39,12.1,5.1,2.34,TRIM,"middle_shaft",.49)
	# Thin, dark dust guard between the true slots and the mainboard.
	var c:=vent.get_center()
	panel(mm(c.x,c.y,-5.12),-RIGHT*.127,-UP*.133,"middle_cloth",Color("757b71"))
	for i in 16:
		var x:=c.x-58.+7.8*float(i)
		block(x,c.y,-5.49,.62,120.,.68,INK_DARK,"middle_shaft",.22)
	for i in 18:
		var y:=c.y-59.+6.96*float(i)
		block(c.x,y,-5.81,119.3,.62,.65,TRIM,"middle_shaft",.20)
	block(-139.,299.,1.28,27.,47.2,.89,INK_DARK,"middle_abs",.45)
	block(-141.8,299.,1.72,5.29,42.71,1.08,TRIM,"middle_shaft",.43)

func _mid_board() -> void:
	# Permanent FR4 board, tall heatsink and socket stack. Color and
	# materials respond independently to window/daylight.
	block(-12.,224.,-82.,278.,261.,2.11,PCB,"board",.85)
	block(-22.,226.,-79.84,252.,237.,1.26,Color("599077"),"board",.47)
	for i in 11:
		var y:=112.+19.3*float(i)
		wire([Vector3(-137.,y,-78.8),Vector3(-88.,y+6.,-78.8),Vector3(-29.,y+21.,-78.8),
			Vector3(44.,y+23.2,-78.8),Vector3(119.,y+29.,-78.8)],.142,Color("759786"),1,"middle_shaft",5)
	for x in [-136.,112.]:
		for y in [103.,343.]:
			bolt(x,y,-80.0,2.35,FRONT,TRIM)
	for i in 4:
		var x:=49.+11.4*float(i)
		block(x,249.,-69.2,7.43,126.,21.9,INK_DARK,"middle_abs",.48)
		for end in [-1,1]:
			block(x,249.+58.*float(end),-57.9,7.41,8.2,4.3,Color("728379"),"middle_abs",.62)
		if i%2==0:
			block(x,249.,-54.3,5.1,118.,11.3,Color("586858"),"middle_abs",.67)
			block(x,249.,-48.5,4.66,110.,1.32,TRIM,"middle_shaft",.21)
	for x in [-119.,-98.,-77.,-55.,-32.]:
		for y in [320.,338.]:
			cylinder(mm(x,y,-79.2),mm(x,y,-69.3),.0042,"middle_abs",Color("647e67"),13)
			cylinder(mm(x,y,-69.15),mm(x,y,-68.8),.0038,"middle_shaft",TRIM,13)
	# Tower cooler made of individual fins and two heatpipe loops.
	for n in 21:
		var z:=-70.+3.05*float(n)
		block(-58.,257.,z,89.,89.,.88,TRIM if n%3==0 else SHEET,"middle_shaft",.40)
	for x in [-91.,-76.,-42.,-27.]:
		wire([Vector3(x,224,-64),Vector3(x,218,-32),Vector3(x,222,-5),
			Vector3(x,294,-5),Vector3(x,300,-38),Vector3(x,295,-64)],1.9,Color("9d8e69"),4,"middle_shaft",8)
	_rotor(Vector3(-58.,257.,-3.8),FRONT,47.)
	for y in [116.,166.,194.]:
		block(-18.,y,-73.5,220.,6.1,16.9,INK_DARK,"middle_abs",.48)

func _rotor(c:Vector3,axis:Vector3,r:float) -> void:
	# A separately rotating fan. Both case and player mount share rigid
	# coordinates; the fan never spins while off or hidden.
	var p:=mm(c.x,c.y,c.z)
	var k:=r*.001
	ring(p,axis,k,.00318,"middle_abs",Color("57625a"),31,7)
	var old:=root
	var old_batches:=_batches
	_batches={}
	var rotor:=Node3D.new()
	rotor.name="MiddleFan"+str(_rad_fans.size())
	rotor.position=p
	rotor.set_meta("axis",axis)
	root.add_child(rotor)
	root=rotor
	_rad_fans.append(rotor)
	var axes:=_ring_basis(axis)
	cylinder(-axis*.002,axis*.005,k*.276,"middle_abs",INK_DARK,24)
	for j in 9:
		push(Vector3.ZERO,Basis(axis,TAU*float(j)/9.)*axes)
		var anchors:=PackedVector3Array()
		for t in 9:
			var f:=float(t)/8.
			var rad:=k*lerpf(.28,.92,f)
			var theta:=.1+.48*f
			anchors.append(Vector3(rad*cos(theta),.0027*(1.-f),rad*sin(theta)))
			anchors.append(Vector3(rad*cos(theta+.40),-.0017*(1.-f),rad*sin(theta+.40)))
		drape(anchors,2,"middle_abs",Color("68756c"))
		pop()
	_flush("MiddleFan")
	root=old
	_batches=old_batches

func _mid_graphics() -> void:
	# Long two-slot card with actual projecting cooler and two axial
	# fans on the suction face. Meaningfully unlike the old single slot.
	block(-53.,152.,-18.,235.,25.,112.,Color("4a5e54"),"board",.93)
	block(-54.,140.,3.,231.,23.,126.,INK_DARK,"middle_abs",1.24)
	for x in [-113.,-13.]:
		_rotor(Vector3(x,127.5,5.4),-UP,41.5)
	block(-50.,146.2,68.8,216.,12.2,4.93,Color("59645b"),"middle_shaft",.77)
	for i in 27:
		var x:=-147.+7.22*float(i)
		block(x,144.3,71.5,2.8,4.9,1.77,INK_DARK,"middle_abs",.23)
	block(33.,158.9,44.,15.,12.,16.8,TRIM,"middle_abs",.65)
	for y in [126.,147.]:
		block(-174.2,y,16.,8.06,17.3,102.2,TRIM,"middle_shaft",.60)

func _power_supply() -> void:
	# Bottom shroud, SSD tray and mounting holes. Ventilation is below
	# the GPU instead of the starter computer's top-mounted supply.
	block(-4.,52.,3.,339.,61.,169.,SHEET,"middle_shaft",.97)
	block(-4.,82.,6.,339.,3.6,167.,Color("7d8580"),"middle_shaft",.51)
	for i in 17:
		var x:=25.+7.2*float(i)
		block(x,84.34,16.,4.15,1.06,111.7,INK_DARK,"middle_abs",.51)
	block(-113.,43.2,80.8,108.,36.,.78,Color("737870"),"middle_abs",.59)
	for j in 8:
		block(-145.+7.7*float(j),43.6,81.29,3.94,1.8,.72,CREAM_TEXT,"middle_shaft",.21)
	block(91.,99.,-76.3,117.,60.,9.3,INK_DARK,"middle_abs",.61)
	block(96.,102.9,-71.06,92.,42.,.79,Color("6b7771"),"middle_shaft",.38)

func _wiring() -> void:
	# Cable channels preserve access to the board. Tone identifies
	# insulation without relying on novelty RGB accent lighting.
	for j in 7:
		var k:=float(j)-3.
		var f:=Vector3(-93.+3.17*k,82.,-29.-2.15*k)
		wire([f,Vector3(-94.+3.13*k,95.,-19.-2.1*k),Vector3(-47.+3.14*k,101.,45.+1.9*k),
			Vector3(13.+3.13*k,109.,37.+1.91*k),Vector3(28.+3.12*k,126.,36.+1.9*k),
			Vector3(36.+k,158.,43.+k)],1.17,CABLE.lerp(Color("69695b"),.09*float(j)),5,"pc_cable",7)
	for j in 5:
		var k:=float(j)-2.
		wire([Vector3(120.+k*3.,78.,-60.),Vector3(114.+k*2.7,113.,-58.),
			Vector3(132.+k*2.8,179.,-55.),Vector3(131.+k*2.8,288.,-60.),
			Vector3(123.+k*2.3,321.,-66.)],1.22,CABLE,4,"pc_cable",7)
	for y in [136.,231.,291.]:
		block(124.,y,-65.,17.9,3.7,9.8,INK_DARK,"middle_abs",.46)
