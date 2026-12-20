extends "res://apartment_preview/room/kit.gd"

## A 2.64 m family wall unit. The bookcase, TV opening and double wardrobe
## share the same carcass, but the timber alignment changes at every joint.
const VAR := Color("f0d7b4")
const DARK := Color("a88b70")
const BRASS := Color("b59563")
const PHENOLIC := Color("43332b")
const CHARCOAL := Color("292b2d")
const ALMOND := Color("d8c8a9")
const CLOTH := Color("536471")
const PALETTE := [
	Color("5a6b69"),Color("78542d"),Color("b66547"),Color("7d5e45"),Color("9a825e"),
	Color("5d463e"),Color("b9a887"),Color("6d3e2e"),Color("626052"),Color("2b444c")
]

func populate() -> void:
	push(Vector3(3.851,0,1.671),Basis(UP,-PI*.5))
	_frame()
	_shelves()
	_radio()
	_tv()
	_boxes()
	pop()

func _uv(x: int,y: int,w: int,h: int) -> Rect2:
	return Rect2(float(x)/2048.0,float(y)/1280.0,float(w)/2048.0,float(h)/1280.0)

func _frame() -> void:
	# Splayed legs and a recessed lower plinth keep it off the parquet.
	for x in [-1.24,-.58,.499,1.246]:
		for z in [.086,.388]:
			box(Vector3(x,.054,z),Vector3(.069,.108,.063),"walnut",DARK,.003)
			box(Vector3(x,.011,z),Vector3(.066,.019,.058),"iron",BRASS,.002)
			shade(Vector3(x,.0015,z),.168,.147,.38,true)
	box(Vector3(0,.082,.23),Vector3(2.49,.067,.335),"walnut",DARK,.004)
	box(Vector3(0,.132,.231),Vector3(2.63,.045,.455),"walnut",VAR,.003,1.18)
	for x in [-1.301,-.532,.462,1.301]:
		box(Vector3(x,1.112,.230),Vector3(.027,1.962,.444),"walnut",VAR,.0025,1.14)
		box(Vector3(x,1.112,.451),Vector3(.031,1.962,.011),"walnut",DARK,.0025)
	# Separate backs avoid a single repeated grain over the entire piece.
	var widths := [Vector2(-.916,.746),Vector2(-.035,.967),Vector2(.882,.816)]
	for pair: Vector2 in widths:
		box(Vector3(pair.x,1.067,.021),Vector3(pair.y,1.873,.022),"walnut",Color("988470"),0,2.1)
		box(Vector3(pair.x,1.778,.233),Vector3(pair.y,.035,.437),"walnut",VAR,.002,1.14)
		box(Vector3(pair.x,1.781,.449),Vector3(pair.y,.021,.014),"walnut",DARK,.002)
		box(Vector3(pair.x,1.922,.432),Vector3(pair.y,.263,.018),"rubber",Color("40332b"))
		for i in 2:
			var s := float(i)*2.0-1.0
			_door(Vector3(pair.x+s*pair.y*.25,1.929,.448),Vector2(pair.y*.5-.006,.266),s,false,true)
	box(Vector3(0,2.080,.232),Vector3(2.641,.039,.461),"walnut",VAR,.003)
	box(Vector3(0,2.076,.465),Vector3(2.646,.029,.009),"walnut",DARK,.002)
	# Book and TV cabinets share a low line. An old wardrobe fills the third bay.
	for q in 2:
		var pair: Vector2 = widths[q]
		box(Vector3(pair.x,.617,.232),Vector3(pair.y,.037,.459),"walnut",VAR,.002)
		box(Vector3(pair.x,.373,.435),Vector3(pair.y,.455,.027),"rubber",Color("473527"))
		for i in 2:
			var sign_value := float(i)*2.0-1.0
			_door(Vector3(pair.x+sign_value*pair.y*.25,.376,.452),Vector2(pair.y*.5-.007,.432),sign_value)
	box(Vector3(.882,.955,.424),Vector3(.813,1.616,.029),"rubber",Color("3c3028"))
	for i in 2:
		var s := float(i)*2.0-1.0
		_door(Vector3(.882+s*.204,.956,.449),Vector2(.397,1.591),s,true)
	# Niche ceilings cast darker near-stationary short contact shadows.
	shade(Vector3(-.918,.636,.215),.705,.412,.24)
	shade(Vector3(-.025,.636,.236),.913,.424,.31)
	shade(Vector3(0,.0013,.232),2.92,.723,.51)
	collider("Family_wall_unit",Vector3(0,1.057,.248),Vector3(2.642,2.114,.488))

func _door(center: Vector3, size: Vector2, side: float, tall := false, overhead := false) -> void:
	var color := VAR.lerp(Color("ebbe9b"),rng.randf()*.8)
	var w := size.x
	var h := size.y
	push(center)
	box(Vector3.ZERO,Vector3(w,h,.024),"walnut",color,.0029,1.32 if not tall else .95)
	box(Vector3(0,0,.012),Vector3(w-.041,h-.041,.004),"walnut",DARK,.001)
	box(Vector3(0,0,.0145),Vector3(w-.051,h-.051,.0045),"walnut",color,.0018,1.01)
	# Raised strips around the bookmatched veneer.
	for s in [-1,1]:
		var f := float(s)
		box(Vector3(f*(w*.5-.031),0,.017),Vector3(.006,h-.056,.005),"walnut",VAR,.0012)
		box(Vector3(0,f*(h*.5-.031),.017),Vector3(w-.060,.006,.005),"walnut",VAR,.0012)
	if tall:
		var x := -side*(w*.5-.053)
		for y in [-.156,.009]:
			cylinder(Vector3(x,y,.017),Vector3(x,y,.042),.011,"metal",BRASS,16,.008)
		box(Vector3(x,-.073,.043),Vector3(.018,.19,.015),"enamel",PHENOLIC,.004)
		box(Vector3(x,-.073,.0507),Vector3(.004,.158,.001),"metal",BRASS)
		if side>0:
			cylinder(Vector3(x,.097,.016),Vector3(x,.097,.019),.013,"metal",BRASS,14)
			box(Vector3(x,.097,.020),Vector3(.003,.011,.002),"rubber",CHARCOAL)
	else:
		var x := -side*(w*.5-.052)
		var y := (h*.5-.057)*(-1 if overhead else 1)
		cylinder(Vector3(x,y,.016),Vector3(x,y,.035),.009,"metal",BRASS,12)
		ellipsoid(Vector3(x,y,.037),Vector3(.013,.013,.008),"enamel",PHENOLIC,14,7)
		cylinder(Vector3(x,y,.044),Vector3(x,y,.046),.004,"metal",BRASS,10)
	pop()

## A cloth-bound volume with recessed pages, individual board edges and a printed spine.
func _book(pos: Vector3, width: float, height: float, depth: float, title: int, turn := 0.0) -> void:
	push(pos,Basis(FRONT,turn))
	var c: Color = PALETTE[title%PALETTE.size()]
	box(Vector3(0,height*.5,0),Vector3(width-.003,height-.005,depth-.006),"paper",ALMOND.lerp(Color("9a825f"),rng.randf()*.36))
	for x in [-1,1]:
		box(Vector3(float(x)*(width*.5-.0009),height*.5,.0002),Vector3(.0019,height,depth),"paper",c)
	box(Vector3(0,height*.5,depth*.5),Vector3(width,height,.0036),"paper",c)
	panel(Vector3(0,height*.5,depth*.5+.002),RIGHT*(width-.0011),-UP*(height-.0018),
		"books",WHITE,_uv(title*64+2,3,60,762))
	pop()

func _row(left: float, length: float, y: float, nominal_height: float, start: int, depth := .274) -> void:
	var limit := left+length
	var x := left
	var i := 0
	while x<limit-.017 and i<28:
		var w := minf(limit-x,rng.randf_range(.017,.041))
		var h := nominal_height*rng.randf_range(.81,1.071)
		var d := h*rng.randf_range(.63,.78)
		var z := depth+rng.randf_range(-.022,.014)
		_book(Vector3(x+w*.5,y,z),w,h,d,(start+i)%32)
		x += w+rng.randf_range(.0004,.0025)
		i += 1

func _shelves() -> void:
	for y in [.989,1.358]:
		box(Vector3(-.915,y,.209),Vector3(.737,.025,.365),"walnut",VAR,.002)
		box(Vector3(-.915,y,.393),Vector3(.738,.024,.008),"walnut",DARK,.002)
	for x in [-1.278,-.555]:
		for i in range(4):
			for j in 2:
				cylinder(Vector3(x,.768+i*.244,.107+j*.268),Vector3(x,.768+i*.244,.11+j*.268),
					.003,"metal",BRASS,8)
	box(Vector3(-.035,1.329,.223),Vector3(.964,.026,.389),"walnut",VAR,.002)
	box(Vector3(-.035,1.329,.42),Vector3(.966,.027,.009),"walnut",DARK,.002)
	_row(-1.28,.411,.636,.282,0)
	_book(Vector3(-.790,.641,.242),.033,.239,.181,10,.274)
	for i in 5:
		var y := .636+.031*i
		_book(Vector3(-.768,y+.016,.268),.029,.206,.15,(11+i)%32,-PI*.5)
	_row(-.511,.384,1.344,.272,14)
	_book(Vector3(-.061,1.348,.252),.037,.25,.185,26,.17)
	_book(Vector3(-.024,1.349,.232),.03,.236,.166,28,.171)
	_row(.251,.196,1.344,.307,20,.282)
	# One small carved memory box and a glass-coloured vase in the top left niche.
	for y in [1.416,1.451]:
		box(Vector3(-.713,y,.258),Vector3(.235,.034,.169),"walnut",Color("dda673"),.004)
	box(Vector3(-.713,1.390,.258),Vector3(.238,.037,.175),"walnut",DARK,.004)
	box(Vector3(-.713,1.474,.258),Vector3(.243,.017,.177),"walnut",VAR,.004)
	box(Vector3(-.713,1.445,.347),Vector3(.032,.039,.008),"metal",BRASS,.002)
	lathe(Vector3(-1.116,1.371,.236),[Vector2(.044,0),Vector2(.061,.007),Vector2(.066,.023),
		Vector2(.079,.067),Vector2(.078,.103),Vector2(.066,.144),Vector2(.046,.179),
		Vector2(.039,.207),Vector2(.045,.222),Vector2(.045,.228),Vector2(.038,.229),Vector2(.031,.187)],
		"enamel",Color("896653"),27)
	for y in [1.444,1.465,1.474]:
		ring(Vector3(-1.116,y,.236),UP,.079,.0019,"enamel",Color("c4ae77"),30,5)
	for i in 6:
		var x := -1.116+rng.randf_range(-.076,.086)
		var z := .237+rng.randf_range(-.028,.051)
		var y := 1.664+rng.randf_range(-.015,.031)
		var a := Vector3(-1.116,1.556,.236)
		var p := Vector3(x,y,z)
		cylinder(a,p,.0016,"paper",Color("bca073"),5)
		var direction := a.direction_to(p)
		for j in 7:
			var pos := p+direction*j*.0063+RIGHT*.0035*(1.0 if j%2==0 else -1.0)
			ellipsoid(pos,Vector3(.0046,.0095,.0048),"paper",Color("c3a479"),6,4,Basis(FRONT,.29 if j%2==0 else -.29))
	shade(Vector3(-1.116,1.3716,.236),.177,.172,.31,true)
	shade(Vector3(-.94,1.0021,.222),.653,.293,.27)

func _radio() -> void:
	# Bakelite case, woven grille, old wavelength indication and two knobs.
	push(Vector3(-.925,1.002,.225),Basis(UP,-.037))
	var black := Color("34332d")
	box(Vector3(0,.124,0),Vector3(.535,.238,.15),"walnut",Color("caa77c"),.009)
	box(Vector3(0,.122,.074),Vector3(.516,.219,.009),"plastic",black,.003)
	box(Vector3(-.093,.125,.081),Vector3(.301,.193,.007),"cotton",Color("9b8764"),.002,3.8)
	for i in 26:
		box(Vector3(-.238+i*.0117,.125,.085),Vector3(.0026,.189,.002),"iron",Color("564936"))
	for y in [.048,.093,.138,.183]:
		box(Vector3(-.094,y,.0855),Vector3(.29,.001,.002),"cotton",Color("a19473"))
	panel(Vector3(.157,.176,.080),RIGHT*.175,-UP*.046,"books",WHITE,_uv(2,794,1020,204))
	panel(Vector3(.171,.121,.080),RIGHT*.099,-UP*.027,"books",WHITE,_uv(1046,798,557,190))
	for x in [.111,.202]:
		cylinder(Vector3(x,.061,.078),Vector3(x,.061,.092),.027,"metal",BRASS,24)
		cylinder(Vector3(x,.061,.09),Vector3(x,.061,.107),.023,"plastic",Color("c4b598"),20,.021)
		box(Vector3(x,.074,.107),Vector3(.003,.014,.002),"iron",PHENOLIC)
	for i in 6:
		box(Vector3(-.145+.035*i,.246,.033),Vector3(.029,.013,.046),"plastic",
			Color("a59071") if i!=2 else Color("62483c"),.002)
	for x in [-.206,.206]:
		cylinder(Vector3(x,.001,0),Vector3(x,.013,0),.018,"rubber",black,12)
	pop()

func _tv() -> void:
	# Not a second game station. This old CRT is off; its glass has a physical bulge.
	push(Vector3(-.071,.636,.227))
	var abs_dark := Color("373b3b")
	var surround := Color("171b1c")
	var tuner := Color("4a4b48")
	box(Vector3(0,.040,.026),Vector3(.502,.073,.309),"plastic",abs_dark,.005)
	box(Vector3(0,.041,.18),Vector3(.483,.057,.006),"rubber",surround,.001)
	box(Vector3(-.074,.042,.183),Vector3(.224,.033,.004),"plastic",tuner,.001)
	panel(Vector3(-.075,.042,.1855),RIGHT*.093,-UP*.019,"books",WHITE,_uv(1635,1146,403,125))
	for i in 5:
		box(Vector3(.095+i*.025,.038,.187),Vector3(.016,.011,.008),"plastic",Color("73736b"),.001)
	# A wide case, tapered rear, chin with engraved lettering and a ventilation strip.
	box(Vector3(0,.330,-.050),Vector3(.485,.375,.235),"plastic",Color("2b3030"),.051)
	box(Vector3(0,.327,.072),Vector3(.646,.486,.212),"plastic",abs_dark,.027)
	box(Vector3(-.036,.336,.179),Vector3(.544,.417,.027),"rubber",surround,.013)
	var glass := PackedVector3Array()
	var colors := PackedColorArray()
	for j in 25:
		var v := float(j)/12.0-1.0
		for i in 33:
			var u := float(i)/16.0-1.0
			var x := -.037+.255*u*(1-.025*pow(v,8))
			var y := .338-.191*v*(1-.031*pow(u,8))
			var z := .195+.018*(1-u*u)*(1-v*v)
			glass.append(Vector3(x,y,z))
			colors.append(Color("324048").lerp(Color("162330"),clampf(.42+.40*v+.17*u*u,0,1)))
	drape(glass,33,"black_glass",WHITE,FULL,false,colors)
	for j in 21:
		box(Vector3(.260,.310+j*.0107,.18),Vector3(.064,.0036,.003),"rubber",surround)
	panel(Vector3(.258,.268,.180),RIGHT*.075,-UP*.032,"books",WHITE,_uv(1638,797,400,194))
	for k in 6:
		box(Vector3(.241+.036*(k%2),.225-floori(k*.5)*.021,.18),
			Vector3(.03,.012,.007),"plastic",tuner,.0016)
	cylinder(Vector3(.262,.138,.179),Vector3(.262,.138,.185),.014,"rubber",surround,16)
	cylinder(Vector3(.293,.139,.179),Vector3(.293,.139,.183),.003,"enamel",Color("713429"),9)
	for i in 24:
		box(Vector3(-.224+i*.018,.5704,.036),Vector3(.006,.001,.069),"rubber",surround)
	# Stored VHS recordings stand next to the TV.
	for k in 4:
		var x := .365+k*.035
		box(Vector3(x,.108,.057),Vector3(.032,.21,.132),"plastic",Color("383638"),.002)
		panel(Vector3(x,.106,.1234),UP*.153,RIGHT*.024,"books",WHITE,_uv(k*511+2,1027,493,91))
	# Short aerial. Tilted natural rubber tip; no animated feature.
	cylinder(Vector3(.019,.571,-.01),Vector3(.019,.595,-.01),.039,"rubber",surround,18,.024)
	for sign_value in [-1,1]:
		var s := float(sign_value)
		var to := Vector3(.019+s*.169,.684,-.064)
		cylinder(Vector3(.019,.585,-.01),to,.0035,"metal",Color("96978f"),10,.0021)
		ellipsoid(to,Vector3(.005,.005,.005),"rubber",CHARCOAL,8,5)
	pop()

func _boxes() -> void:
	# Lightweight storage above the wardrobe, carefully below a 2.5 m ceiling.
	for i in 2:
		push(Vector3(-1.03+.416*i,2.100,.224),Basis(UP,-.039 if i==0 else .024))
		var h := .211 if i==0 else .163
		var c := Color("a17c55") if i else Color("b99164")
		box(Vector3(0,h*.5,0),Vector3(.365,h,.314),"paper",c,.0015)
		box(Vector3(0,h-.006,0),Vector3(.375,.028,.320),"paper",c.lightened(.025),.002)
		box(Vector3(.102,h*.5,.159),Vector3(.044,h,.003),"plastic",Color("b08c5d"))
		box(Vector3(.102,h+.009,0),Vector3(.044,.002,.318),"plastic",Color("b08c5d"))
		panel(Vector3(-.057,h*.46,.1577),RIGHT*.184,-UP*.045,"books",WHITE,
			_uv(2 if i==0 else 811,1143,772,131))
		shade(Vector3(0,.00036,0),.427,.361,.30)
		pop()
	push(Vector3(.685,2.100,.227),Basis(UP,.044))
	box(Vector3(0,.113,0),Vector3(.733,.211,.366),"cotton",Color("454d56"),.054,2.0)
	box(Vector3(0,.124,0),Vector3(.727,.014,.372),"rubber",CHARCOAL,.006)
	for x in [-.243,.243]:
		box(Vector3(x,.111,0),Vector3(.047,.214,.371),"rubber",Color("513e2e"),.008)
		box(Vector3(x,.107,.186),Vector3(.052,.039,.005),"metal",BRASS,.001)
		box(Vector3(x,.107,.190),Vector3(.041,.025,.005),"rubber",PHENOLIC)
	tube([Vector3(-.086,.096,.181),Vector3(-.076,.098,.224),Vector3(.076,.098,.224),
		Vector3(.086,.096,.181)],.008,"rubber",PHENOLIC,8,3)
	shade(Vector3(0,.00044,0),.876,.422,.31)
	pop()
