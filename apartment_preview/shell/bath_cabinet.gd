extends RefCounted

const Batch := preload("res://apartment_preview/shell/batch.gd")
const Mirror := preload("res://apartment_preview/shell/mirror.gd")
const U := Vector3.UP
const R := Vector3.RIGHT
const D := Vector3.BACK
var g: Batch

func build(batch: Batch, host: Node3D) -> void:
	g = batch
	g.begin("MedicineCabinet")
	var c := Mirror.CENTER
	g.rounded_box(c+Vector3(0,0,-.076),Vector3(.504,.727,.120),.013,"paint")
	g.rounded_box(c-D*.013,Vector3(.482,.688,.022),.008,"ivory")
	for sign_edge: float in [-1.,1.]:
		g.box(c+Vector3(.216*sign_edge,0,-.0005),Vector3(.012,.651,.006),"steel")
		g.box(c+Vector3(0,.320*sign_edge,-.0005),Vector3(.430,.010,.006),"steel")
		g.box(c+Vector3(-.233,.219*sign_edge,0),Vector3(.016,.052,.009),"steel_old")
	var knob := c+Vector3(.229,-.240,.013)
	g.tube(knob-D*.017,knob+D*.004,.007,"brass_worn")
	g.oval(knob+D*.005,Vector3(.024,.024,.021),"ivory",10)
	g.feather(c+Vector3(-.249,-.366,-.134),c+Vector3(.249,-.366,-.134),-U*.108,.34)
	for sign_side: float in [-1.,1.]:
		var start := c+Vector3(.251*sign_side,-.362,-.134)
		g.feather(start,start+U*.72,R*.073*sign_side,.22)
	# Age shows at the bottom of the silvered edge.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1312
	for i in 16:
		var x := -.21+rng.randf_range(.001,.080)
		var y := -.315+rng.randf_range(.001,.005)
		var d := rng.randf_range(.001,.0035)
		g.oval(c+Vector3(x,y,.00050),Vector3(d*1.7,d,.00057),"steel_old",6)
	var shelf := c+Vector3(0,-.428,-.010)
	g.rounded_box(shelf,Vector3(.532,.021,.252),.008,"enamel")
	for sx: float in [-1.,1.]:
		g.bar(shelf+R*.198*sx-U*.097-D*.116,shelf+R*.198*sx-U*.010+D*.092,.018,.012,"steel")
		g.box(shelf+Vector3(.198*sx,-.058,-.116),Vector3(.019,.112,.014),"steel")
	_cup(shelf+Vector3(.173,.011,.068))
	_brush(shelf+Vector3(-.163,.011,.061))
	_toothpaste(shelf+Vector3(.039,.011,.052))
	g.flush()
	host.add_child(Mirror.new())

func _cup(c: Vector3) -> void:
	g.tube(c,c+U*.094,.027,"pale_blue",18,.035)
	g.tube(c+U*.091,c+U*.096,.036,"ceramic",20)
	g.tube(c+U*.096,c+U*.097,.030,"steel_old",20)
	for i in 13:
		var radial := Vector3(cos(TAU*i/13.),0,sin(TAU*i/13.))
		g.tube(c+radial*.027+U*.008,c+radial*.032+U*.073,.0023,"pale_blue",6)
	for spec in [[-.24,.08,"carmine"],[.11,-.19,"jade"]]:
		var rot := Basis(D,spec[0])*Basis(R,spec[1])
		var pivot := c+Vector3(-.054*spec[0],.088,-.050*spec[1])
		g.rounded_box(pivot+rot.y*.040,Vector3(.011,.103,.007),.0025,spec[2],rot,2)
		g.box(pivot+rot.y*.082+rot.z*.0046,Vector3(.009,.027,.005),"ivory",rot)
		for i in 5:
			g.box(pivot+rot.y*(.072+.005*i)+rot.z*.009,Vector3(.009,.0036,.007),
				"enamel" if i%2 else "pale_blue",rot)
	g.spot(c+U*.001,R*.052,D*.046,.46)

func _toothpaste(c: Vector3) -> void:
	g.tube(c,c+U*.024,.014,"cobalt",12)
	g.tube(c+U*.024,c+U*.036,.013,"enamel",12,.019)
	g.rim(c,[
		Vector4(.039,.034,.036,.014),Vector4(.040,.034,.046,.016),
		Vector4(.045,.024,.102,.011),Vector4(.053,.010,.145,.004),
		Vector4(.054,.002,.157,.0008)
	],"enamel",4)
	g.box(c+U*.157,Vector3(.055,.007,.003),"steel")
	g.box(c+Vector3(0,.066,.0165),Vector3(.019,.036,.002),"carmine",Basis(D,.39))

func _brush(c: Vector3) -> void:
	g.tube(c,c+U*.048,.017,"walnut",14,.012)
	g.tube(c+U*.045,c+U*.058,.014,"brass",16)
	g.tube(c+U*.056,c+U*.088,.013,"wool",18,.021)
	g.oval(c+U*.088,Vector3(.042,.022,.041),"canvas",14)
	for i in 12:
		var v := Vector3(cos(TAU*i/12.),0,sin(TAU*i/12.))
		g.tube(c+U*.059+v*.011,c+U*.089+v*.020,.0017,"wheat",5)
	g.tube(c+R*.074,c+R*.074+U*.032,.035,"enamel",20)
	g.tube(c+R*.074+U*.032,c+R*.074+U*.045,.037,"cobalt",20)
	g.tube(c+R*.074+U*.045,c+R*.074+U*.0456,.024,"ivory",20)
