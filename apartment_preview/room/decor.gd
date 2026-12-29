extends "res://apartment_preview/room/kit.gd"

## Paper, school books, an old router and the family landscape print. All wall
## artwork here is original, including the club mark repeated on the mouse mat.
const BRASS := Color("a18453")
const PINE := Color("f5ddb3")
const AGED_PAPER := Color("cec3a7")
const CABLE := Color("c2bc9f")

func populate() -> void:
	push(Vector3(0,0,1.075),Basis(UP,PI*.5))
	# The desk-mounted light wall occupies the old shelf and pinboard.
	var setup:=preload("res://apartment_preview/room/setup_art.gd").read(root)
	var desk:int=setup.get("desk",0)
	if desk in [1,2]:
		var tint:=Color("e7e4dc") if desk==1 else Color("bebec2")
		if desk==1:preload("res://apartment_preview/room/starter_setup.gd").wall(self,setup)
		else:panel(Vector3(.015,1.31,.0012),RIGHT*2.114,-UP*2.49,"mono_wall",tint)
		pop()
		push(Vector3(0,0,.0012))
		panel(Vector3(.53,1.31,0),RIGHT*1.06,-UP*2.49,"mono_wall",tint)
		var curtain:=mats.get_surface("drape")
		curtain.albedo_texture=null
		curtain.albedo_color=Color("dfded9") if desk==1 else Color("696970")
	elif desk not in [3,4]:
		_wall_shelf()
		_desktop_notes()
	pop()
	push(Vector3(0,0,2.495),Basis(UP,PI*.5))
	if desk!=1:_poster()
	pop()
	push(Vector3(.001,0,4.528),Basis(UP,PI*.5))
	_landscape()
	pop()
	push(Vector3(1.545,0,5.50),Basis(UP,PI))
	_sconce()
	pop()

func _paper(x:int, y:int, width:int, height:int) -> Rect2:
	return Rect2(float(x)/2048.0, float(y)/1536.0, float(width)/2048.0, float(height)/1536.0)

func _wall_shelf() -> void:
	var y := 1.641
	box(Vector3(0,y,.102),Vector3(1.178,.026,.197),"walnut",PINE,.003,1.67)
	box(Vector3(0,y,.201),Vector3(1.175,.017,.004),"walnut",Color("d4a675"),.00065)
	for s in [-1,1]:
		var x := .485*float(s)
		box(Vector3(x,y-.092,.016),Vector3(.027,.171,.011),"iron",Color("847765"),.001)
		box(Vector3(x,y-.019,.108),Vector3(.027,.009,.178),"iron",Color("8e836f"),.001)
		cylinder(Vector3(x,y-.141,.019),Vector3(x,y-.023,.160),.005,"metal",Color("8c8169"),9)
		for j in 2:
			cylinder(Vector3(x,y-.152+.089*j,.021),Vector3(x,y-.152+.089*j,.023),
				.004,"metal",Color("b1a184"),10)
	# Tilt a few books against the left bookend.
	box(Vector3(-.562,y+.084,.112),Vector3(.009,.162,.135),"iron",Color("5d6562"),.002)
	box(Vector3(-.451,y+.016,.112),Vector3(.226,.004,.135),"iron",Color("5d6562"))
	var pos := -.554
	for k in 8:
		var w := rng.randf_range(.017,.036)
		var h := rng.randf_range(.165,.23)
		var d := rng.randf_range(.127,.151)
		var cover := Color("8c5541").lerp(Color("445566"),rng.randf())
		if k==7:
			pos += .049
		push(Vector3(pos+w*.5,y+.018,.097+rng.randf_range(-.005,.014)),
			Basis(FRONT,.213 if k==7 else 0.0))
		box(Vector3(0,h*.5,0),Vector3(w,h,d),"paper",cover,.0012)
		panel(Vector3(0,h+.0001,0),RIGHT*(w-.004),FRONT*(d-.006),"paper",AGED_PAPER)
		panel(Vector3(0,h*.5,d*.5+.0004),RIGHT*(w-.0015),-UP*(h-.003),"books",
			WHITE,Rect2(((k+5)*64+2)/2048.0,.003,60.0/2048.0,762.0/1280.0))
		pop()
		pos += w+.002
	# A pile of slim plastic CD jewel cases with old handwritten tape labels.
	for i in 5:
		push(Vector3(-.129,y+.019+i*.012,.102),Basis(UP,.044*cos(float(i)*3.1)))
		box(Vector3.ZERO,Vector3(.147,.011,.133),"plastic",Color("494d48"),.0009)
		box(Vector3(0,.002,0),Vector3(.145,.006,.136),"plastic",Color("a7a894"))
		if i==1 or i==3:
			panel(Vector3(0,0,.0683),RIGHT*.119,-UP*.008,"print",WHITE,
				Rect2(.002,.921,.369,.064))
		if i==4:
			cylinder(UP*.0058,UP*.0068,.057,"metal",Color("afb3ac"),25)
			cylinder(UP*.0068,UP*.0076,.013,"rubber",Color("3c4447"),17)
		pop()
	_router(y+.013)
	collider("Wall_shelf",Vector3(0,y,.105),Vector3(1.18,.03,.203))

func _router(y: float) -> void:
	# Two external antennas and a pair of loosely dressed cables, no brand imitation.
	push(Vector3(.411,y,.099),Basis(UP,-.033))
	var white_abs := Color("d6cfb2")
	var dark := Color("474944")
	box(Vector3(0,.018,0),Vector3(.200,.032,.124),"plastic",white_abs,.007)
	box(Vector3(0,.017,.059),Vector3(.181,.013,.008),"black_glass",dark,.002)
	for i in 8:
		var xx := -.073+.017*i
		box(Vector3(xx,.017,.0638),Vector3(.006,.003,.001),
			"green" if i in [0,1,5] else "rubber", Color("6c955b") if i in [0,1,5] else dark)
	for i in 13:
		box(Vector3(-.076+.012*i,.0341,-.013),Vector3(.003,.0008,.042),"rubber",Color("82806d"))
	for s in [-1,1]:
		var a := Vector3(.081*s,.021,-.054)
		var b := a+Vector3(.026*s,.156,.006)
		cylinder(a-FRONT*.012,a+FRONT*.002,.007,"metal",BRASS,8)
		cylinder(a,b,.0067,"plastic",white_abs,10,.0031)
		ellipsoid(b,Vector3(.0031,.0031,.0031),"plastic",white_abs,8,4)
	pop()
	for j in 2:
		var x := .609+float(j)*.017
		var tint := CABLE if j==0 else Color("423e35")
		tube([Vector3(.448-j*.043,y+.014,.032),Vector3(x-.021,y+.021,.018),
			Vector3(x+.012,y-.012,.016),Vector3(x,y-.117,.021),Vector3(x-.007,y-.389,.019),
			Vector3(x+.011,y-.645,.015),Vector3(x+.016,.804,.016),Vector3(x,.762,.049),
			Vector3(.525,.758,.044),Vector3(.402,.762,.061)],.0024,"rubber",tint,6,3)
	for j in 2:
		box(Vector3(.617,1.07+j*.339,.022),Vector3(.039,.008,.009),"plastic",CABLE,.002)

func _pinned_card(c:Vector3,w:float,h:float,region:Rect2,tilt:float,tone:=WHITE) -> void:
	push(c,Basis(FRONT,tilt))
	box(Vector3.ZERO,Vector3(w,h,.0015),"paper",tone)
	panel(FRONT*.00091,RIGHT*(w-.008),-UP*(h-.01),"poster",WHITE,region)
	cylinder(Vector3(0,h*.424,0),Vector3(0,h*.424,.006),.0025,"metal",BRASS,10)
	ellipsoid(Vector3(0,h*.424,.008),Vector3(.0056,.0056,.004),"enamel",Color("964133"),10,5)
	pop()

func _desktop_notes() -> void:
	# A postcard from the tram network, snapshots and a ticket, pinned above the monitor.
	_pinned_card(Vector3(-.108,1.388,.007),.231,.194,_paper(1048,5,994,822),.021,AGED_PAPER)
	_pinned_card(Vector3(.156,1.369,.008),.151,.110,_paper(1692,869,347,242),-.089,Color("d9d4c3"))
	_pinned_card(Vector3(.293,1.334,.012),.144,.103,_paper(1048,1155,542,348),.061,Color("eee3cb"))
	_pinned_card(Vector3(.284,1.425,.015),.118,.053,_paper(1051,869,600,241),-.094,AGED_PAPER)

func _poster() -> void:
	push(Vector3(.008,1.485,.006),Basis(FRONT,-.016))
	var p := PackedVector3Array()
	var colors := PackedColorArray()
	for j in 31:
		var v := float(j)/30
		for i in 23:
			var u := float(i)/22
			var x := (u-.5)*.545
			var y := (.5-v)*.797
			var curl := .0013*sin(u*12.7+v*1.7)
			curl += .019*pow(v,11)*(.42+.68*absf(sin(u*6.4+.27)))
			curl += .004*pow(absf(u*2.0-1.0),9.0)
			var pitch := .0016*exp(-absf(u-.5)*70)+.0016*exp(-absf(v-.5)*72)
			var c := clampf(.93+pitch*18,0,1)
			p.append(Vector3(x,y,.002+curl+pitch))
			colors.append(Color(c,c*.975,c*.929))
	drape(p,23,"poster",WHITE,_paper(3,3,1001,1441),false,colors)
	for dx in [-.232,.232]:
		cylinder(Vector3(dx,.343,.005),Vector3(dx,.343,.011),.0046,"metal",BRASS,10)
		ellipsoid(Vector3(dx,.343,.012),Vector3(.006,.006,.003),"enamel",Color("863821"),12,5)
	pop()

func _landscape() -> void:
	# Deep stepped moulding and a narrow brass slip frame around the autumn river print.
	var width := .779
	var height := .498
	var y := 1.441
	var dark := Color("ae8c67")
	var gold := Color("c1a05f")
	box(Vector3(0,y,.015),Vector3(width,height,.022),"walnut",dark,.004)
	panel(Vector3(0,y,.0263),RIGHT*(width-.073),-UP*(height-.071),"landscape")
	for s in [-1,1]:
		var sign_value := float(s)
		var x := sign_value*width*.5
		var q := y+sign_value*height*.5
		box(Vector3(x,y,.033),Vector3(.026,height+.026,.027),"walnut",dark,.006)
		box(Vector3(0,q,.033),Vector3(width,.026,.027),"walnut",dark,.006)
		box(Vector3(x-sign_value*.023,y,.031),Vector3(.025,height-.026,.025),"walnut",PINE,.004)
		box(Vector3(0,q-sign_value*.023,.031),Vector3(width-.026,.025,.025),"walnut",PINE,.004)
		box(Vector3(x-sign_value*.036,y,.034),Vector3(.005,height-.060,.006),"metal",gold,.0015)
		box(Vector3(0,q-sign_value*.036,.034),Vector3(width-.063,.005,.006),"metal",gold,.0015)

func _sconce() -> void:
	# Separate opal shade; the room lighting owns the switch and light source.
	var paint := Color("cac1a2")
	var base := Vector3(0,1.133,.033)
	cylinder(base-FRONT*.029,base,.074,"metal",BRASS,26,.064)
	cylinder(base,base+FRONT*.019,.052,"enamel",Color("83603d"),24,.042)
	tube([base+FRONT*.015,base+FRONT*.129,base+Vector3(0,.029,.183),
		base+Vector3(0,.100,.187)],.011,"metal",BRASS,10,5)
	var shade_base := base+Vector3(0,.089,.187)
	lathe(shade_base,[Vector2(.029,0),Vector2(.037,.013),Vector2(.062,.025),Vector2(.081,.061),
		Vector2(.079,.124),Vector2(.073,.159),Vector2(.079,.179),Vector2(.074,.184),
		Vector2(.067,.169),Vector2(.063,.141)],"opal",paint,30)
	ring(shade_base+UP*.024,UP,.054,.003,"metal",BRASS,26,6)
	ring(shade_base+UP*.179,UP,.077,.0025,"metal",BRASS,30,6)
	tube([base,Vector3(-.018,1.004,.012),Vector3(.008,.863,.015),
		Vector3(-.028,.727,.012),Vector3(-.012,.471,.014),Vector3(.032,.414,.022)],.003,"rubber",CABLE,6,4)
	box(Vector3(.037,.392,.024),Vector3(.081,.081,.034),"plastic",Color("c4b79a"),.004)
	cylinder(Vector3(.037,.392,.041),Vector3(.037,.392,.061),.024,"rubber",Color("aaa089"),16)
