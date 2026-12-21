## Original wet-room geometry, designed around the real folding entrance.
## No new game state is implied by fittings which were static in E.
extends RefCounted
const Craft:=preload("res://apartment_preview/kitchen/craft.gd")
var c:Craft
var n:Node3D
const LIP:=Vector3(4.791,.826,3.856)

func build(parent:Node3D,craft:Craft):
	c=craft
	n=c.part(parent,"WetRoom")
	_clad()
	_vanity()
	_shower()
	_wc()
	_accents()

func _clad():
	# Honed stone panels with narrow recessed seams. Shower cuts are
	# modeled against the portal and remain inside the given footprint.
	for x in [4.625,5.133,5.641]:
		for j in 3:
			c.box(n,Vector3(x,.465+.605*j,2.503),Vector3(.504,.602,.015),"hi_quartz",.002)
	for z in [2.78,3.314,3.848]:
		for j in 4:
			c.box(n,Vector3(5.994,.327+.596*j,z),Vector3(.013,.593,.530),"hi_stone",.002)
	c.box(n,Vector3(5.178,2.605,3.831),Vector3(1.620,.044,.310),"hi_ceiling",.003)
	c.box(n,Vector3(5.180,2.579,3.670),Vector3(1.455,.013,.018),"hi_frame",.002)
	c.box(n,Vector3(5.180,2.571,3.670),Vector3(1.421,.006,.008),"hi_diffuser",.001)

func _vanity():
	c.collider(n,Vector3(4.778,.501,3.892),Vector3(.580,.583,.380),"Vanity")
	c.box(n,Vector3(4.778,.519,3.895),Vector3(.580,.542,.382),"hi_walnut",.017,Basis.IDENTITY,2)
	for y in [.447,.695]:
		c.box(n,Vector3(4.778,y,3.698),Vector3(.538,.198,.023),"hi_walnut",.014,Basis.IDENTITY,2)
		c.box(n,Vector3(4.778,y+.071,3.684),Vector3(.445,.008,.008),"hi_bronze",.002)
	for at:Vector3 in [Vector3(4.516,.806,3.883),Vector3(5.049,.806,3.883)]:
		c.box(n,at,Vector3(.062,.039,.368),"hi_quartz",.006,Basis.IDENTITY,2)
	for at:Vector3 in [Vector3(4.783,.806,3.703),Vector3(4.783,.806,4.070)]:
		c.box(n,at,Vector3(.486,.039,.077),"hi_quartz",.006,Basis.IDENTITY,2)
	_shell_bowl(LIP,Vector2(.251,.157),Vector2(.201,.126),.113)
	c.cyl(n,LIP+Vector3(0,-.112,.008),.024,.005,"hi_nickel",26)
	c.cyl(n,LIP+Vector3(0,-.109,.008),.013,.002,"hi_shade",24)
	var tap:=Vector3(4.795,.841,4.015)
	c.cyl(n,tap,.024,.021,"hi_nickel",21)
	c.tube(n,[tap,tap+Vector3(0,.122,0),tap+Vector3(0,.140,-.015),
		tap+Vector3(0,.136,-.075),tap+Vector3(0,.112,-.087)],.0103,"hi_nickel",12)
	c.rod(n,tap+Vector3(.019,.087,0),tap+Vector3(.061,.098,0),.0062,"hi_nickel",10)
	var m:=Vector3(4.799,1.481,4.072)
	c.box(n,m,Vector3(.623,.814,.037),"hi_frame",.046,Basis.IDENTITY,4)
	c.box(n,m-Vector3.BACK*.023,Vector3(.566,.755,.012),"hi_nickel",.039,Basis.IDENTITY,3)
	preload("res://apartment_preview/shell/mirror.gd").mount(n,m-Vector3.BACK*.031,Vector2(.548,.723),PI)
	for delta:float in [-.298,.298]:
		c.box(n,m+Vector3(delta,.002,-.026),Vector3(.009,.710,.005),"hi_diffuser",.0022)

func _shell_bowl(center:Vector3,rim:Vector2,basin:Vector2,depth:float):
	var old:Array[Vector3]=[]
	for i in 49:
		var theta:=TAU*float(i)/48.
		var q:=Vector2(cos(theta),sin(theta))
		var p:Array[Vector3]=[
			center+Vector3(q.x*rim.x,-.012,q.y*rim.y),
			center+Vector3(q.x*(rim.x-.009),0.,q.y*(rim.y-.008)),
			center+Vector3(q.x*basin.x,-depth*.64,q.y*basin.y),
			center+Vector3(q.x*basin.x*.42,-depth,q.y*basin.y*.42)]
		if not old.is_empty():
			for j in 3:
				c.quad(n,old[j],p[j],p[j+1],old[j+1],"hi_hard_white")
			c.triangle(n,center-Vector3.UP*depth,old[3],p[3],"hi_hard_white")
		old=p

func _shower():
	c.box(n,Vector3(5.548,.024,2.924),Vector3(.870,.046,.832),"hi_quartz",.006)
	c.box(n,Vector3(5.549,.036,3.330),Vector3(.874,.071,.037),"hi_ceramic_edge",.006)
	c.box(n,Vector3(5.884,.054,2.909),Vector3(.099,.007,.641),"hi_frame",.003)
	for i in 19:
		c.box(n,Vector3(5.884,.059,2.621+i*.032),Vector3(.075,.002,.003),"hi_nickel",.001)
	# Fixed glass wing. A 52 cm gap remains to enter; there is no
	# invisible blocking pane across the open entrance.
	var glass:=c.part(n,"ClearShowerWing",Vector3(5.123,1.041,2.794))
	c.box(glass,Vector3.ZERO,Vector3(.013,1.922,.573),"hi_shower_glass",.006)
	c.collider(glass,Vector3.ZERO,Vector3(.022,1.98,.579),"ShowerWing")
	for p:Vector3 in [Vector3(5.123,1.039,2.521),Vector3(5.123,1.041,3.083)]:
		c.box(n,p,Vector3(.035,1.983,.029),"hi_frame",.003)
	c.box(n,Vector3(5.123,2.021,2.794),Vector3(.033,.023,.585),"hi_frame",.002)
	c.box(n,Vector3(5.672,1.067,2.522),Vector3(.172,.092,.019),"hi_frame",.009)
	for x in [5.627,5.714]:
		c.cyl(n,Vector3(x,1.067,2.542),.028,.027,"hi_bronze",24,Basis(Vector3.RIGHT,PI*.5))
		c.box(n,Vector3(x+.014,1.075,2.559),Vector3(.016,.004,.002),"hi_diffuser",.001)
	c.tube(n,[Vector3(5.701,1.025,2.557),Vector3(5.701,.714,2.569),
		Vector3(5.677,.603,2.613),Vector3(5.619,.655,2.638),
		Vector3(5.602,1.584,2.564)],.0064,"hi_nickel",10)
	c.rod(n,Vector3(5.568,1.204,2.551),Vector3(5.568,1.942,2.551),.014,"hi_nickel",18)
	c.tube(n,[Vector3(5.668,2.264,2.534),Vector3(5.668,2.263,2.754),Vector3(5.665,2.231,2.789)],.011,"hi_nickel",16)
	c.cyl(n,Vector3(5.666,2.222,2.787),.102,.018,"hi_frame",34)
	c.cyl(n,Vector3(5.666,2.210,2.787),.094,.005,"hi_nickel",32)
	for ring:float in [.024,.048,.070]:
		for j in 13:
			var a:=TAU*j/13.
			c.cyl(n,Vector3(5.666+ring*cos(a),2.205,2.787+ring*sin(a)),.0021,.003,"hi_rubber",7)

func _wc():
	# Compact wall-hung ceramic with visible bowl, seat and actuator.
	var base:=Vector3(5.608,.526,3.771)
	c.collider(n,Vector3(5.608,.322,3.792),Vector3(.428,.580,.538),"Toilet")
	c.turned(n,Vector3(5.608,.265,3.805),[
		Vector2(.111,0),Vector2(.156,.030),Vector2(.171,.104),Vector2(.187,.192),
		Vector2(.163,.237)],"hi_hard_white",32,{},Basis.from_scale(Vector3(1,1,1.43)))
	_shell_bowl(base,Vector2(.169,.234),Vector2(.139,.201),.179)
	c.loop(n,base+Vector3.UP*.009,Vector2(.162,.221),Vector2(.010,.008),"hi_hard_white",42,7)
	c.box(n,Vector3(5.638,.433,3.993),Vector3(.383,.201,.151),"hi_hard_white",.020,Basis.IDENTITY,3)
	c.box(n,Vector3(5.638,1.08,4.082),Vector3(.17,.103,.015),"hi_bronze",.015,Basis.IDENTITY,2)
	for j in [-1,1]:
		c.box(n,Vector3(5.638+j*.034,1.079,4.071),Vector3(.058,.059,.006),"hi_frame",.014,Basis.IDENTITY,3)

func _accents():
	# Textile weight hangs away from the hand envelope of the folded door.
	c.rod(n,Vector3(4.483,1.257,2.563),Vector3(4.874,1.257,2.563),.009,"hi_bronze",14)
	for i in 7:
		var x:=4.533+.037*i
		var sway:=sin(i*1.41)
		c.box(n,Vector3(x,1.077+.015*sway,2.574+.006*sway),
			Vector3(.043,.348+.024*sway,.036),"hi_canvas",.011,Basis.IDENTITY,2)
	var pump:=Vector3(4.563,.834,3.970)
	c.turned(n,pump,[Vector2(.027,0),Vector2(.032,.009),Vector2(.032,.106),
		Vector2(.022,.114),Vector2(.018,.114)],"hi_felt",24)
	c.rod(n,pump+Vector3(0,.127,0),pump+Vector3(.036,.127,0),.006,"hi_bronze",13)
