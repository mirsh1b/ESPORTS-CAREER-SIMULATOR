extends RefCounted
## Winter entry dressing. The parka, cuffs and scarf are separate draped
## surfaces with stitched hems, a hanging zipper and small raised pockets.
const Batch := preload("res://apartment_preview/shell/batch.gd")
const R := Vector3.RIGHT
const U := Vector3.UP
const D := Vector3.BACK
var g: Batch

func build(batch: Batch) -> void:
	g = batch
	for swatch in [
		["quilt","50626d"],["cuff","303b44"],["scarf","945346"],
		["edging","d7b884"],["coir","846646"],["denim","525970"],
		["suede","815e4c"]
	]:
		var mat := g.materials["cotton"].duplicate() as StandardMaterial3D
		mat.resource_name = "finish/"+swatch[0]
		mat.albedo_color = Color.html(swatch[1])
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		g.materials[swatch[0]] = mat
	g.begin("CoatRack")
	_rack()
	_coat()
	_scarf()
	_cap()
	_umbrella()
	_shoes()
	_mat()
	g.flush()

func _rack() -> void:
	g.collision(Vector3(4.139,1.057,4.689),Vector3(.279,2.104,.590),Basis.IDENTITY,"CoatRack")
	# Flat slat-backed hall tree and a crown shelf for gloves.
	for j in 5:
		var z := 4.472+float(j)*.109
		g.rounded_box(Vector3(4.028,1.134,z),Vector3(.020,1.602,.097),.004,"cupboard",Basis.IDENTITY,2)
		for y: float in [.443,1.831]:
			g.tube(Vector3(4.038,y,z),Vector3(4.040,y,z),.004,"steel_old",7)
	g.box(Vector3(4.055,1.771,4.69),Vector3(.036,.103,.562),"edge_wood")
	g.box(Vector3(4.137,1.942,4.69),Vector3(.244,.027,.577),"beech")
	g.box(Vector3(4.258,1.942,4.69),Vector3(.009,.028,.577),"walnut")
	g.feather(Vector3(4.001,1.927,4.398),Vector3(4.001,1.927,4.982),-U*.180,.40)
	for side: float in [-1.,1.]:
		var p := Vector3(4.026,1.79,4.69+.235*side)
		g.bar(p,p+Vector3(.174,.132,0),.014,.018,"brass_worn")
		g.box(p+U*.04,Vector3(.011,.177,.019),"brass_worn")
	for z: float in [4.485,4.699,4.911]:
		var peg := Vector3(4.078,1.756,z)
		g.rounded_box(peg,Vector3(.017,.077,.034),.006,"brass_worn")
		g.line([peg,peg+R*.053-U*.011,peg+R*.078,peg+R*.086+U*.029],.007,"brass")
		g.oval(peg+R*.086+U*.031,Vector3.ONE*.021,"brass",10)
		g.tube(peg-R*.002+U*.026,peg+R*.012+U*.026,.004,"steel_old",8)
	for side: float in [-1.,1.]:
		var p := Vector3(4.148,.008,4.69+.270*side)
		g.box(p+U*.166,Vector3(.248,.324,.022),"edge_wood")
		g.box(p+U*.034-R*.006,Vector3(.196,.061,.031),"walnut")
	g.box(Vector3(4.148,.335,4.69),Vector3(.26,.021,.583),"cupboard")
	for i in 5:
		g.box(Vector3(4.047+.05*i,.073,4.69),Vector3(.038,.013,.532),"walnut")
	g.feather(Vector3(4.001,.001,4.401),Vector3(4.001,.001,4.979),R*.379,.56)

func _parka_pos(t: float, angle: float) -> Vector3:
	var h := .880+.842*t
	var w := .182 + .036*pow(1.-t,1.5) + .043*exp(-pow((t-.815)/.086,2))
	var shoulder := 1.-.633*smoothstep(.842,1.,t)
	var width := w*shoulder
	var padding := .066+.021*pow(absf(sin(PI*(t*7+.035*sin(angle*3.1)))),.43)
	var depth := padding*(.912+.081*cos(angle*8.)+.111*sin(7.*angle-.35+t*3.))+ .006*sin(t*4.5)
	var x := 4.135+depth*cos(angle)+.013*sin(t*4.5)
	# The side near the switch hangs less loosely. Its right sleeve
	# has slipped behind the padded body instead of hanging in the aisle.
	var fold := (1.-smoothstep(.72,.975,t))*smoothstep(-.30,.98,sin(angle))
	var z := 4.700+width*sin(angle)+.007*t+.005*cos(t*PI*3.)-.032*fold
	var y := h+.014*cos(angle*2.7+.3)*pow(1.-t,.7) - .043*t*sin(angle)*sin(angle)
	return Vector3(x,y,z)

func _coat() -> void:
	var rows := []
	for i in 36:
		var row := PackedVector3Array()
		for j in 36:
			row.append(_parka_pos(i/35.,TAU*j/36.))
		rows.append(row)
	g.surface("quilt").skin(rows,true,false)
	# Rib-knit hem, piped panels and a zipper placket.
	for k in 6:
		var points := PackedVector3Array()
		for j in 37:
			points.append(_parka_pos(float(k+1)/7.,TAU*j/36.))
		g.line(points,.0025,"cuff",5)
	for sign_side: float in [-1.,1.]:
		var zip := PackedVector3Array()
		for j in 39:
			zip.append(_parka_pos(j/38.,sign_side*.070)+R*.006)
		g.line(zip,.006,"cuff",6)
		var pocket := PackedVector3Array()
		for j in 12:
			var t := j/11.
			pocket.append(_parka_pos(.165+.163*t,sign_side*(.527+.295*t))+R*.011)
		g.line(pocket,.0083,"cuff",7)
		g.line(pocket,.0035,"steel_old",6)
		var pull := pocket[-1]+R*.007
		g.tube(pull,pull-U*.028,.003,"steel",7)
	var zipper := PackedVector3Array()
	for i in 62:
		var p := _parka_pos(i/61.,0.)+R*.007
		zipper.append(p)
		g.box(p,Vector3(.004,.006,.012),"steel_old")
	g.line(zipper,.0028,"brass_worn",6)
	var slider := zipper[47]
	g.rounded_box(slider+R*.007,Vector3(.013,.023,.016),.0025,"brass_worn")
	g.line([slider+R*.014,slider+R*.016-U*.03-D*.007,
		slider+R*.016-U*.034+D*.007,slider+R*.014],.0025,"brass",5)

	for side: float in [-1.,1.]:
		_sleeve(side)
	# Doubled rolled nylon rim around a hollow collar and hanger.
	var collar := Vector3(4.127,1.685,4.703)
	g.rim(collar,[Vector4(.137,.224,-.070,.061),Vector4(.178,.302,-.039,.078),
		Vector4(.164,.286,.011,.078),Vector4(.151,.265,.038,.071),
		Vector4(.123,.244,.045,.059),Vector4(.108,.214,.038,.050)],"quilt",6,Basis(R,-.041))
	g.rim(collar,[Vector4(.129,.247,.037,.060),Vector4(.109,.222,.043,.052),
		Vector4(.084,.185,.021,.040),Vector4(.071,.155,-.008,.034)],"cuff",6)
	g.line(g.ring(collar+U*.035,R*.071,D*.129,30),.005,"quilt")
	g.line([collar-R*.019+U*.031,collar+Vector3(-.007,.085,0),collar+Vector3(.017,.086,0),
		collar+Vector3(.018,.035,0)],.005,"ebony",7)
	g.feather(Vector3(4.040,.922,4.419),Vector3(4.040,.922,4.971),-U*.256,.24)

## Bias-cut sleeves return into the shoulder loft: no intersection sphere at
## the visible cuff or the shoulder. The forearm twists under its own weight.
func _sleeve_point(t: float, angle: float, side: float) -> Vector3:
	var curve := smoothstep(.700,1.,t)
	var tuck := smoothstep(.885,1.,t)
	var xc := 4.141+.061*pow(1.-t,1.51)+.012*sin(t*TAU+side) - tuck*.009
	var zc := 4.700+side*(.195+.029*sin(PI*t)-.084*curve)
	if side>0.:
		var under := 1.-smoothstep(.60,.945,t)
		xc-=.063*under
		zc-=.055*under
	var yc := .975+.651*t+.026*side*(1.-curve)+.048*curve
	var radius := .051+.022*t+.005*sin(14.*t)+.007*pow(absf(sin(PI*5*t)),.34)
	radius *= 1.-.56*tuck
	var wrinkle := .039*sin(angle*7.+t*PI)+.030*sin(3.*angle+t*40.)
	var fold := radius*(1.+wrinkle)
	return Vector3(xc+fold*cos(angle),yc-.029*curve*side*sin(angle),
		zc+fold*.826*sin(angle))

func _sleeve(side: float) -> void:
	var arm := []
	for i in 31:
		var ring := PackedVector3Array()
		for j in 18:
			ring.append(_sleeve_point(i/30.,TAU*j/18.,side))
		arm.append(ring)
	g.surface("quilt").skin(arm,true,false)
	for i in [6,12,18,24]:
		var piping: PackedVector3Array = arm[i].duplicate()
		piping.append(piping[0])
		g.line(piping,.00165,"cuff",5)
	var cuff := Vector3(4.202+.012*sin(side),.974+.026*side,4.70+side*.195)
	if side>0.:cuff-=Vector3(.063,0.,.055)
	g.tube(cuff-U*.045,cuff+U*.013,.045,"cuff",17,.055)
	g.tube(cuff-U*.047,cuff-U*.044,.035,"ebony",15)
	for k in 4:
		g.tube(cuff-U*(.014+.008*k),cuff-U*(.011+.008*k),.048,"quilt",16)
	if side > 0.:
		var patch := []
		for i in 9:
			var row := PackedVector3Array()
			for j in 7:
				var p := _sleeve_point(.581+i*.017,.12+j*.132,side)
				row.append(p+R*.004+D*.002)
			patch.append(row)
		g.surface("cuff").skin(patch,false,false)
		# Worn reflective tab and pull on the pocket.
		g.line(patch[7],.0024,"heather",7)
		var slider: Vector3 = patch[7][-1]+R*.003
		g.line([slider,slider+R*.003-U*.015,slider-U*.024],.0022,"steel_old",6)

func _scarf() -> void:
	var rows := []
	for i in 47:
		var t := float(i)/46.
		var mid := 1.811-.610*t
		var row := PackedVector3Array()
		for j in 13:
			var u := float(j)/12.
			var width := .038+.072*smoothstep(.00,.38,t)
			var px := 4.158+.104*smoothstep(.0,.27,t)+.008*cos(u*17.+4*t)+.005*t*sin(t*7.)
			var py := mid-.016*(u-.5)+.008*t*cos(7.*u)
			var pz := 4.491+(u-.5)*width+.010*sin(6.*t)+.016*sin(t*PI)
			row.append(Vector3(px,py,pz))
		rows.append(row)
	for i in 46:
		var material := "edging" if i in [3,20,22,32,33,38,40,41] else "scarf"
		g.surface(material).skin([rows[i],rows[i+1]],false,true)
	for j in 13:
		var p: Vector3 = rows[-1][j]
		g.line([p,p+Vector3(.002,-.018,.002),p+Vector3(.003,-.042+.007*sin(float(j)),.008*cos(float(j)))],
			.0027,"scarf" if j%2 else "edging",6)

func _cap() -> void:
	var cap := Vector3(4.123,1.965,4.847)
	g.rim(cap,[Vector4(.169,.219,0,.074),Vector4(.177,.225,.025,.085),
		Vector4(.165,.214,.063,.080),Vector4(.154,.187,.076,.073),
		Vector4(.123,.160,.093,.055),Vector4(.015,.018,.104,.007)],"heather",5)
	g.rim(cap,[Vector4(.177,.226,-.005,.082),Vector4(.182,.231,.009,.086),
		Vector4(.183,.229,.027,.086),Vector4(.176,.223,.032,.082)],"denim",5)
	g.oval(cap+U*.104,Vector3(.023,.011,.023),"denim",8)
	g.rounded_box(Vector3(4.14,1.979,4.562),Vector3(.159,.033,.216),.016,"wool",Basis(U,.11))
	g.rounded_box(Vector3(4.163,2.017,4.572),Vector3(.162,.048,.207),.019,"suede",Basis(U,-.23))

func _umbrella() -> void:
	var tip := Vector3(4.075,.012,5.245)
	var axis := Vector3(.075,1.,-.033).normalized()
	g.tube(tip,tip+axis*.716,.008,"steel_old",10)
	g.tube(tip+axis*.068,tip+axis*.532,.013,"denim",15,.039)
	g.tube(tip+axis*.526,tip+axis*.627,.038,"denim",15,.017)
	g.tube(tip+axis*.338,tip+axis*.37,.034,"navy",14)
	g.tube(tip+axis*.682,tip+axis*.742,.012,"walnut",14)
	var arc := PackedVector3Array()
	for i in 13:
		arc.append(tip+axis*.742+Vector3(.046*(1-cos(i*PI/12)),.046*sin(i*PI/12),0))
	arc.append(arc[-1]-U*.034)
	g.line(arc,.012,"walnut",9)
	g.oval(arc[-1],Vector3.ONE*.023,"brass_worn")
	g.collision(tip+U*.355,Vector3(.114,.82,.133),Basis.IDENTITY,"Umbrella")

# Cross sections from heel to toe, in millimetres. Columns are lengthwise
# position, half-width, canvas upper height and leather upper height.
const LAST := [
	Vector4(-123,1,21,24),Vector4(-121,16,46,52),Vector4(-112,33,59,68),
	Vector4(-89,42,61,73),Vector4(-68,43,60,78),Vector4(-45,40,67,81),
	Vector4(-24,38,77,83),Vector4(-8,39,80,87),Vector4(9,43,75,78),
	Vector4(27,46,67,72),Vector4(44,48,62,68),Vector4(61,49,56,62),
	Vector4(75,48,54,60),Vector4(94,45,52,59),Vector4(108,40,50,56),
	Vector4(120,32,46,52),Vector4(128,18,40,44),Vector4(131,1,24,27)
]

func _sole(o: Transform3D, side: float, height: float, scale_by: float) -> PackedVector3Array:
	var outline := PackedVector3Array()
	for sign_z: float in [1.,-1.]:
		for i in LAST.size():
			var v: Vector4 = LAST[i if sign_z>0. else LAST.size()-i-1]
			var inner := 4.*side*exp(-pow((v.x+22.)/32.,2))
			var toe := 4.*smoothstep(80.,128.,v.x)
			outline.append(o*(Vector3(v.x*scale_by,height+toe,inner+v.y*sign_z*scale_by)*.001))
	return outline

func _upper(o: Transform3D, side: float, winter: bool) -> void:
	var shape := []
	for cell: Vector4 in LAST:
		var section := PackedVector3Array()
		var inner := 4.*side*exp(-pow((cell.x+22.)/32.,2))
		var high := cell.w if winter else cell.z
		var bottom := 19. if winter else 15.
		for j in 17:
			var a := PI*j/16.
			var y := bottom + (high-bottom)*pow(maxf(0.,sin(a)),.76)
			section.append(o*(Vector3(cell.x,y,inner+cell.y*.985*cos(a))*.001))
		shape.append(section)
	var skin := "suede" if winter else "denim"
	if winter:
		g.surface(skin).skin(shape,false,false)
	else:
		g.surface(skin).skin(shape.slice(0,13),false,false)
		g.surface("ivory").skin(shape.slice(12),false,false)
	var toe: PackedVector3Array = shape[12].duplicate()
	g.line(toe,.0016,"rubber" if winter else "navy",6)
	var axle := o*Vector3(-.065,0,0)
	var cuff_h := .141 if winter else .082
	var style := "suede" if winter else "denim"
	g.rim(axle,[Vector4(.115,.082,.046,.039),Vector4(.112,.084,cuff_h-.024,.039),
		Vector4(.108,.082,cuff_h-.009,.039),Vector4(.099,.077,cuff_h,.037),
		Vector4(.082,.064,cuff_h+.001,.030)],style,6,o.basis)
	g.rim(axle,[Vector4(.095,.074,cuff_h-.002,.036),Vector4(.081,.064,cuff_h+.003,.029),
		Vector4(.071,.058,cuff_h-.012,.028),Vector4(.063,.048,cuff_h-.043,.023)],
		"rubber",5,o.basis)
	g.oval(axle+U*(cuff_h-.020),Vector3(.080,.017,.065),"ebony",10,o.basis)
	var tab := o*Vector3(-.115,cuff_h-.004,0)
	g.line([tab-U*.02,tab+Vector3(-.002,.013,0),tab+Vector3(.011,.013,0),tab+R*.009-U*.009],
		.003,"wool" if winter else "heather",6)
	_lace(o,winter)

func _lace(o: Transform3D, winter: bool) -> void:
	var path := [Vector2(.058,.059),Vector2(.041,.065),Vector2(.023,.071),
		Vector2(.007,.078),Vector2(-.008,.083)]
	if winter:
		path = [Vector2(.058,.065),Vector2(.041,.071),Vector2(.023,.076),Vector2(.007,.084),
			Vector2(-.002,.095),Vector2(-.005,.111),Vector2(-.008,.128)]
	var last := path.size()-1
	var lace := "wheat" if winter else "ivory"
	var panel := []
	var eye := []
	for row in path.size():
		var p: Vector2 = path[row]
		var local_row := PackedVector3Array()
		var tangent := (path[mini(row+1,last)] as Vector2)-(path[maxi(row-1,0)] as Vector2)
		var n := o.basis*Vector3(tangent.y,-tangent.x,0).normalized()
		for j in 9:
			var side := (j-4)*.25
			var width := .028-.007*row/last
			local_row.append(o*Vector3(p.x,p.y,width*side) - n*side*side*.006)
		panel.append(local_row)
		var ends := PackedVector3Array()
		for idx in [1,7]:
			var anchor := local_row[idx]
			g.tube(anchor-n*.002,anchor+n*.001,.0035,"brass_worn" if winter else "steel_old",7)
			ends.append(anchor+n*.002)
		eye.append(ends)
	g.surface("wool" if winter else "navy").skin(panel,false,false)
	for k in last:
		for j in 2:
			var a: Vector3 = eye[k][j]
			var b: Vector3 = eye[k+1][1-j]
			var m: Vector3 = (panel[k][4]+panel[k+1][4])*.5
			var rise := (m-(a+b)*.5).normalized()
			g.line([a,m+rise*(.002+.003*j),b],.0018,lace,5)
	var tie: Vector3 = panel[-1][4]+Vector3(.003,.004,0)
	for j in 2:
		var direction := o.basis.z*(1. if j>0 else -1.)
		g.line([eye[-1][j],tie,tie+direction*.019+U*.003,tie+R*.019+direction*.040-U*.003,
			tie+R*.015+direction*.037-U*.017,tie+direction*.012-U*.009,tie,
			tie+direction*.035-U*.008,tie+direction*.042-U*.033],.0016,lace,6)

func _shoes() -> void:
	for winter in [false,true]:
		for side: float in [-1.,1.]:
			var z := (4.818 if winter else 4.564)+.061*side
			var base := Vector3((4.159 if winter else 4.144)+.007*side,.080,z)
			var o := Transform3D(Basis(U,-.064*side+.008),base)
			var outsole := "rubber" if winter else "ivory"
			var welt := "brass_worn" if winter else "bordeaux"
			var h := 22. if winter else 18.
			var sole := [_sole(o,side,0.,.980),_sole(o,side,2.,1.011),
				_sole(o,side,h-4.,1.024),_sole(o,side,h-2.,1.027),_sole(o,side,h,.986)]
			g.surface(outsole).skin(sole,true,true)
			var trim := _sole(o,side,h-5.,1.024)
			trim.append(trim[0])
			g.line(trim,.0012,welt,5)
			_upper(o,side,winter)

func _mat() -> void:
	var o := Vector3(4.605,.005,5.080)
	g.rounded_box(o,Vector3(.847,.010,.579),.0049,"rubber")
	g.rounded_box(o+U*.005,Vector3(.820,.011,.548),.005,"coir")
	for i in 45:
		var z := float(i-22)*.012
		g.tube(o+Vector3(-.398,.005,z),o+Vector3(.398,.005,z),.0065,
			"wool" if abs(i-22) in [5,17,18,21] else "coir",6)
	for i in 4:
		var side := 1. if i<2 else -1.
		g.box(o+R*side*(.357+.019*float(i%2))+U*.007,Vector3(.008,.010,.524),"wool")
	for z in [-.29,.29]:
		var axis := D*signf(z)
		g.feather(o+Vector3(-.411,-.004,z),o+Vector3(.411,-.004,z),axis*.035,.4)
