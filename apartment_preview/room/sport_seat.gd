extends RefCounted
## Sewn bucket on the existing gas lift. All vertices stay in swivel space.
const UP:=Vector3.UP
const SIDE:=Vector3.RIGHT
const REAR:=Vector3.BACK
const TRIM:=Color("262a33")
const PIPING:=Color("656d79")
const FABRIC:="seat_nappa"
const GOLD:=Color("ffbf16")
const COLS:=64
const ROWS:=72
var level:int
var tone:Color
var height:float

func build(d,lv:int) -> void:
	level=lv
	tone=[Color.WHITE,Color("19191e"),Color("292632"),Color("d4d8de")][lv]
	height=[0.,.702,.728,.824][lv]
	_cushion(d)
	_back(d)
	_mechanism(d)
	d.collider("Headrest",Vector3(0,.433+height*.5,.249),Vector3(.39,height,.075))

func _cushion(d) -> void:
	d.box(UP*.392,Vector3(.443,.048,.436),"plastic",TRIM,.019)
	d._flush("SeatFrame")
	var frame:Node3D=d.root
	d._foam=Node3D.new()
	d._foam.name="FoamCushion"
	frame.add_child(d._foam)
	d.root=d._foam
	var points:=PackedVector3Array()
	var colors:=PackedColorArray()
	for j in 35:
		var b:=j/17.-1.
		for i in 41:
			var a:=i/20.-1.
			var wing:=smoothstep(.64,.94,absf(a))
			var y:=.461+.033*wing+.005*b*b-.022*pow(maxf(absf(a),absf(b)),12.)
			y-=.003*exp(-pow((absf(a)-.65)*36.,2.))
			points.append(Vector3(a*.226*(1.-.084*pow(b,8.)),y,b*.217*(1.-.077*pow(a,8.))))
			colors.append(tone.darkened(.18).lerp(GOLD if level==1 else tone,wing))
	d.drape(points,41,FABRIC,tone,Rect2(0,0,1.3,1.3),false,colors)
	var edge:=PackedVector3Array()
	for i in 41:edge.append(points[i])
	for j in range(1,35):edge.append(points[j*41+40])
	for i in range(39,-1,-1):edge.append(points[34*41+i])
	for j in range(33,-1,-1):edge.append(points[j*41])
	var band:=PackedVector3Array()
	for k in 6:
		var f:=k/5.
		for p in edge:
			var swell:=1.+.017*sin(PI*f)-.055*pow(1.-f,4.)
			band.append(Vector3(p.x*swell,lerpf(.402,p.y,f),p.z*swell))
	d.drape(band,edge.size(),FABRIC,tone.darkened(.16),Rect2(0,0,4,.22),true)
	d.tube(edge,.0018,FABRIC,TRIM,7)
	for i in [7,33]:
		var line:=PackedVector3Array()
		for j in 35:line.append(points[j*41+i])
		d.tube(line,.0012,FABRIC,PIPING,6)
	d._flush("SeatTextile")
	d.root=frame

# Mould a continuous lumbar curve, waist, shoulder wings and rounded head.
# The port boundaries track fixed mesh columns while the fabric curves around them.
func _skin(i:float,j:float,back:bool) -> Vector3:
	var t:=j/float(ROWS)
	var a:=absf(i/32.-1.)
	var shoulder:=exp(-pow((t-.665)*8.4,2.))
	var waist:=exp(-pow((t-.415)*6.,2.))
	var width:=.213-.029*waist+.046*shoulder-.071*smoothstep(.71,.91,t)
	width-=.016*pow(1.-t,12.)+.03*pow(t,24.)
	if level!=2 and j>=41 and j<=59:
		var v:=clampf((j-45.)/10.,0.,1.)
		var blend:=smoothstep(41.,45.,j)*(1.-smoothstep(55.,59.,j))
		var half_port:=.104+.091*sqrt(maxf(0.,1.-pow(2.*v-1.,2.)))
		var center:=.505-.071*v
		if level==1:
			half_port*=1.08-.68*v
			center=.399-.166*v
		var b:=remap(a,0.,.3125,0.,center-half_port)
		if a>.3125:b=remap(a,.3125,.6875,center-half_port,center+half_port)
		if a>.6875:b=remap(a,.6875,1.,center+half_port,1.)
		a=lerpf(a,b,blend)
	var lumbar:=exp(-pow((t-.233)*6.,2.))
	var y:=.427+t*height-.022*pow(a,5.)*pow(t,13.)+.015*pow(a,6.)*pow(1.-t,9.)
	var arc:=.215+.086*t-.026*lumbar-(.058+.029*shoulder)*a*a
	var roll:=sqrt(maxf(.001,1.-pow(a,9.)))*sqrt(maxf(.001,1.-pow(2.*t-1.,14.)))
	var depth:=(.038+.009*lumbar+.008*shoulder)*roll
	var z:=arc+(depth if back else -depth)
	if not back:
		z-=.019*smoothstep(.56,.94,a)*roll
		z+=.0023*exp(-pow((a-.59)*40.,2.))*roll
		if t<.58:z+=.0018*pow(maxf(0.,cos((t-.25)*52.)),8.)*roll
	return Vector3(signf(i-32.)*width*a,y,z)

func _back(d) -> void:
	var holes:Array[Rect2i]=[]
	if level!=2:holes=[Rect2i(10,45,12,10),Rect2i(42,45,12,10)]
	var piping:=GOLD if level==1 else TRIM
	for back:bool in [false,true]:
		var points:=PackedVector3Array()
		var colors:=PackedColorArray()
		for j in ROWS+1:
			for i in COLS+1:
				var u:=absf(i/32.-1.)
				var row:=float(j)
				if level==1 and back:
					# Skew the rows along the stripe so its edges stay straight between stitches.
					var blend:=smoothstep(0.,11.,row)*(1.-smoothstep(23.,39.,row))
					row+=(32.-i)*.15*blend*(1.-smoothstep(.75,1.,u))
				points.append(_skin(COLS-i if back else i,row,back))
				var shade:=.06+.20*pow(u,7.)+.12*pow(1.-j/72.,8.)
				if not back and u<.59:shade+=.085
				var leather:=tone
				if level==1:
					var wing:=u>=.72 and j<53
					var stripe:=back and j>=11 and j<23
					if wing or stripe:leather=GOLD
				colors.append(leather.darkened(shade))
		d.drape(points,COLS+1,FABRIC,tone,Rect2(0,0,1.5,2.7),false,colors,holes)
		for i in [3,61] if back else [3,13,51,61]:
			var seam:=PackedVector3Array()
			for j in ROWS+1:
				if not back and i in [13,51] and j>=43:break
				seam.append(_skin(i,j,back)+REAR*(.00045 if back else -.00045))
			d.tube(seam,.0011,FABRIC,tone.darkened(.32),6)
			if level==3:
				for k in range(1,seam.size()-1):
					d.cylinder(seam[k],seam[k].lerp(seam[k+1],.54),.00042,FABRIC,Color("edece6"),4)
	for i in [0,COLS]:
		var line:=PackedVector3Array()
		for j in ROWS+1:line.append(_skin(i,j,true))
		d.tube(line,.0024,FABRIC,piping,7)
	for j in [0,ROWS]:
		var line:=PackedVector3Array()
		for i in COLS+1:line.append(_skin(i,j,true))
		d.tube(line,.0024,FABRIC,piping,7)
	for rect in holes:
		var loop:Array[Vector2i]=[]
		for i in range(rect.position.x,rect.end.x):loop.append(Vector2i(i,rect.position.y))
		for j in range(rect.position.y,rect.end.y):loop.append(Vector2i(rect.end.x,j))
		for i in range(rect.end.x,rect.position.x,-1):loop.append(Vector2i(i,rect.end.y))
		for j in range(rect.end.y,rect.position.y,-1):loop.append(Vector2i(rect.position.x,j))
		loop.append(loop.front())
		var tunnel:=PackedVector3Array()
		for back:bool in [false,true]:
			var rim:=PackedVector3Array()
			for p in loop:rim.append(_skin(p.x,p.y,back))
			tunnel.append_array(rim)
			d.tube(rim,.007,"rubber",piping,10)
		d.drape(tunnel,loop.size(),FABRIC,piping,Rect2(0,0,1,.25),true)
	if level==1:_monogram(d)
	if level>=2:
		d.box(Vector3(0,.427+height*.885,.222),Vector3(.226,.107,.068),FABRIC,tone,.032)
		d.box(Vector3(0,.427+height*.86,.329),Vector3(.077,.024,.004),"rubber",TRIM,.0019)
		for i in 3:
			d.push(Vector3(-.011+i*.011,.427+height*.86,.332),Basis(REAR,-.38))
			d.box(Vector3.ZERO,Vector3(.006,.013,.001),"metal",Color("d2cfc8"))
			d.pop()

# Lay each stroke of the GL / HF embroidery directly on the curved back.
func _monogram(d) -> void:
	for stroke in [
		Rect2(0,0,6,1),Rect2(0,1,1,4),Rect2(0,5,6,1),Rect2(5,3,1,2),Rect2(3,2,3,1),
		Rect2(7,0,1,5),Rect2(7,5,6,1),
		Rect2(3,7,1,6),Rect2(4,9,4,1),Rect2(8,7,1,6),
		Rect2(10,7,1,6),Rect2(11,7,5,1),Rect2(11,9,4,1)
	]:
		var points:=PackedVector3Array()
		var cols:=int(stroke.size.x)*2+1
		for row in int(stroke.size.y)+1:
			for col in cols:
				var x:float=stroke.position.x+col*.5-8.
				var y:float=stroke.position.y+row
				points.append(_skin(32.+x*1.95,39.-y*.94+x*.25,true)+REAR*.001)
		d.drape(points,cols,FABRIC,GOLD)

func _mechanism(d) -> void:
	for s:float in [-1.,1.]:
		var hinge:=Vector3(s*.212,.438,.154)
		d.tube([Vector3(s*.14,.38,.102),hinge,Vector3(s*.19,.539,.146)],.017,"metal",TRIM,10,3)
		d.cylinder(hinge,hinge+SIDE*s*.024,.038,"plastic",TRIM,28)
		d.cylinder(hinge+SIDE*s*.024,hinge+SIDE*s*.026,.022,"metal",PIPING,28)
		d.cylinder(hinge+SIDE*s*.026,hinge+SIDE*s*.028,.012,"rubber",TRIM,20)
		var x:=s*.253
		d.tube([Vector3(s*.136,.363,0),Vector3(x,.373,.02),Vector3(x,.438,.024)],.016,"metal",TRIM,12,3)
		d.box(Vector3(x,.47,.02),Vector3(.036,.16,.063),"plastic",TRIM,.012)
		d.box(Vector3(x,.569,.02),Vector3(.029,.121,.046),"metal",PIPING,.008)
		d.box(Vector3(x,.615,-.013),Vector3(.072,.022,.184),"plastic",TRIM,.009)
		d.box(Vector3(x,.636,-.013),Vector3(.083,.033,.247),"rubber",Color("3b404b"),.016)
		if level==3:
			d.box(Vector3(x+s*.023,.573,.04),Vector3(.013,.052,.025),"metal",PIPING,.005)
