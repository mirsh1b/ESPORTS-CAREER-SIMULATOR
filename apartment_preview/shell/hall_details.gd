extends RefCounted
## Low-voltage entry phone, post and everyday objects. Fixed decoration only:
## the main door leads nowhere and does not create an exterior game scene.

const Batch := preload("res://apartment_preview/shell/batch.gd")
const R := Vector3.RIGHT
const U := Vector3.UP
const D := Vector3.BACK
var g: Batch

func build(batch: Batch) -> void:
	g = batch
	g.begin("HallFittings")
	_intercom()
	_letters()
	_keys()
	_service_box()
	g.flush()

func _intercom() -> void:
	var c := Vector3(5.156,1.411,4.963)
	g.rounded_box(c,Vector3(.048,.238,.115),.012,"ivory")
	g.box(c-R*.018,Vector3(.016,.203,.099),"milk")
	g.box(c-R*.025,Vector3(.004,.189,.014),"jamb_dark")
	g.feather(c+Vector3(.022,-.12,-.058),c+Vector3(.022,-.12,.058),-U*.083,.32)
	g.feather(c+Vector3(.022,-.12,-.058),c+Vector3(.022,.12,-.058),-D*.066,.20)
	var h := c+Vector3(-.064,0,-.021)
	g.rounded_box(h,Vector3(.031,.180,.041),.013,"enamel")
	g.rounded_box(h+R*.009,Vector3(.018,.158,.036),.008,"ivory")
	for side: float in [-1.,1.]:
		var grip := h+Vector3(.016,.088*side,0)
		var rot := Basis(D,.166*side)
		g.rounded_box(grip,Vector3(.052,.059,.046),.017,"enamel",rot)
		g.rounded_box(grip+R*.016,Vector3(.030,.052,.044),.012,"ivory",rot)
		for j in 3:
			g.tube(grip+Vector3(-.021,(j-1)*.008,-.013),grip+Vector3(-.021,(j-1)*.008,.013),.0014,"steel_old",6)
	var button := c+Vector3(-.026,.018,.028)
	g.tube(button,button-R*.008,.0135,"sage_stripe",16)
	g.tube(button-R*.007,button-R*.0115,.011,"mint",14)
	g.tube(button+Vector3(0,.039,0),button+Vector3(-.006,.039,0),.0032,"carmine",7)
	for i in 5:
		g.box(button+Vector3(-.002,-.081+.007*i,0),Vector3(.003,.0024,.019),"cocoa")
	var base := h+Vector3(.018,-.111,-.002)
	var lead := PackedVector3Array()
	lead.append(base)
	for i in 161:
		var t := float(i)/160.
		var a := TAU*20.*t
		var point := base+Vector3(-.017*sin(PI*t),-.011-.293*sin(PI*t),.073*t)
		point += R*.006*cos(a) + Vector3(0,.006*sin(PI*t),.006*cos(PI*t))*sin(a)
		lead.append(point)
	lead.append(c+Vector3(-.018,-.109,.033))
	g.line(lead,.0019,"ivory",6)
	g.line([c+R*.015+U*.105,c+R*.015+U*.176,c+Vector3(.015,.194,.019),
		c+Vector3(.015,.194,.181),c+Vector3(.015,.215,.198),
		c+R*.015+U*.416+D*.198],.0035,"jamb_dark",7)
	for y in [1.672,1.739]:
		g.box(Vector3(5.171,y,5.161),Vector3(.013,.005,.015),"ivory")

func _letters() -> void:
	var c := Vector3(5.108,.858,4.986)
	g.rounded_box(c,Vector3(.143,.023,.488),.005,"cupboard")
	g.box(c+Vector3(-.071,-.001,0),Vector3(.004,.024,.487),"walnut")
	g.collision(c,Vector3(.143,.033,.488),Basis.IDENTITY,"LetterShelf")
	for side: float in [-1.,1.]:
		var p := c+D*.189*side
		g.box(p+R*.061-U*.074,Vector3(.014,.127,.025),"brass_worn")
		g.bar(p+R*.057-U*.120,p-R*.044-U*.019,.012,.017,"steel_old")
	g.feather(c+R*.070-D*.243-U*.015,c+R*.070+D*.243-U*.015,-U*.232,.34)
	for i in 4:
		var p := c+Vector3(.008,.015+.004*i,.095+.004*cos(float(i)))
		var rot := Basis(U,-.049+.039*float(i))
		g.box(p,Vector3(.107,.003,.209),"milk" if i%2 else "wheat",rot)
		if i == 3:
			for j in 3:
				g.box(p+rot.x*(.004*j-.031)+U*.002,
					Vector3(.001,.0007,.073+.018*j),"khaki",rot)
			g.box(p-rot.x*.029+rot.z*.079+U*.0026,Vector3(.031,.001,.024),"mint",rot)
			g.box(p-rot.x*.029+rot.z*.079+U*.0035,Vector3(.019,.0008,.018),"jade",rot)
	var bowl := c+Vector3(0,.012,-.103)
	g.rim(bowl,[
		Vector4(.077,.086,0,.033),Vector4(.104,.118,.016,.047),
		Vector4(.104,.117,.022,.046),Vector4(.096,.107,.023,.046),
		Vector4(.075,.082,.005,.033),Vector4(.001,.001,.004,.0002)
	],"ceramic",6)
	for i in 6:
		var o := bowl+Vector3(.018*cos(TAU*i/6),.007+.001*i,.028*sin(TAU*i/6))
		g.tube(o,o+U*.002,.010+.002*(i%2),"brass" if i%2 else "steel",10)

func _keys() -> void:
	var c := Vector3(5.160,1.330,4.725)
	g.rounded_box(c,Vector3(.032,.070,.108),.006,"edge_wood")
	for s: float in [-1.,1.]:
		var pin := c-D*.025*s
		g.tube(pin-R*.01,pin-R*.042,.003,"steel")
		g.oval(pin-R*.043,Vector3.ONE*.010,"brass",8)
	var p := c+Vector3(-.032,-.018,.025)
	g.line(g.ring(p,D*.019,U*.019,24),.0017,"chrome",5)
	for sign_key: float in [-1.,1.]:
		var k := p+D*.009*sign_key-U*.025
		var dir := Vector3(.066,-1.,.207*sign_key).normalized()
		var color := "steel" if sign_key > 0 else "brass"
		g.tube(k-R*.004,k+R*.004,.009,color,12)
		g.bar(k,k+dir*.043,.004,.005,color)
		for i in 3:
			var tooth := k+dir*(.028+.006*i)
			g.tube(tooth,tooth+D*sign_key*(.004+.002*i),.0015,color,5)
	var fob := p-R*.006-U*.040
	g.oval(fob,Vector3(.006,.030,.023),"cobalt",12)
	g.oval(fob-R*.003,Vector3(.003,.021,.015),"pale_blue",10)

func _service_box() -> void:
	# Several generations of wiring, all contained within the apartment.
	var box := Vector3(4.036,2.095,2.936)
	g.rounded_box(box,Vector3(.074,.312,.441),.017,"jamb_dark")
	g.rounded_box(box+R*.027,Vector3(.041,.294,.427),.010,"paint")
	g.rounded_box(box+R*.045+D*.092,Vector3(.012,.148,.156),.005,"rubber")
	g.box(box+R*.052+D*.092,Vector3(.004,.122,.132),"steel_old")
	g.box(box+R*.055+D*.092+U*.011,Vector3(.003,.044,.104),"iron")
	for i in 6:
		var dial := box+R*.058+D*(.054+.015*i)+U*.011
		g.box(dial,Vector3(.003,.024,.010),"ivory" if i else "carmine")
	for i in 5:
		g.box(box+R*.047-D*.065-U*(.055+.013*i),Vector3(.006,.004,.164),"khaki")
	var p := box+R*.049-D*.179+U*.052
	g.tube(p,p+R*.010,.016,"steel")
	g.box(p+R*.011,Vector3(.003,.014,.005),"iron",Basis(R,.44))
	g.feather(box+Vector3(-.034,-.157,-.219),box+Vector3(-.034,-.157,.219),-U*.132,.36)
	for z in [2.78,2.83,3.04]:
		g.tube(Vector3(4.03,2.25,z),Vector3(4.03,2.47,z),.009,"ivory",8)
		g.box(Vector3(4.028,2.383,z),Vector3(.032,.012,.026),"steel_old")
