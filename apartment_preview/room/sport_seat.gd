extends RefCounted
## Sewn bucket on the existing gas lift. All vertices stay in swivel space.
const Mono:=preload("res://apartment_preview/room/mono_seat.gd")
const UP:=Vector3.UP
const SIDE:=Vector3.RIGHT
const REAR:=Vector3.BACK
const TRIM:=Color("262a33")
const PIPING:=Color("656d79")
const GOLD:=Color("ffbf16")
const COLS:=64
const ROWS:=72
var level:int
var fabric:String
var tone:Color
var height:float

func build(d,lv:int) -> void:
	level=lv
	tone=[Color.WHITE,Color("34333a"),Color("333640"),Color("292632"),Color("28292d")][lv]
	fabric=["","starter_leather",Mono.HIDE,"seat_nappa","seat_nappa"][lv]
	height=[0.,.702,.778,.728,.824][lv]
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
			var c:=tone.darkened(.18).lerp(GOLD if level==1 else tone,wing)
			if level==2:
				var groove:=exp(-pow((absf(a)-.65)*21.,2.))
				var crown:=exp(-pow((absf(a)-.84)*9.,2.))
				y+=.016*crown-.005*groove+.004*cos(b*PI*3.)*(1.-wing)
				c=Color("343842").lerp(Mono.BONE,smoothstep(.64,.74,absf(a)))
				c=c.darkened(.24*groove+.26*pow(maxf(absf(a),absf(b)),8.))
			points.append(Vector3(a*.226*(1.-.084*pow(b,8.)),y,b*.217*(1.-.077*pow(a,8.))))
			colors.append(c)
	d.drape(points,41,fabric,tone,Rect2(0,0,1.3,1.3),false,colors)
	var edge:=PackedVector3Array()
	for i in 41:edge.append(points[i])
	for j in range(1,35):edge.append(points[j*41+40])
	for i in range(39,-1,-1):edge.append(points[34*41+i])
	for j in range(33,-1,-1):edge.append(points[j*41])
	var band:=PackedVector3Array()
	var skirt:=PackedColorArray()
	if level==2:edge.append(edge[0])
	for k in 6:
		var f:=k/5.
		for p in edge:
			var swell:=1.+.017*sin(PI*f)-.055*pow(1.-f,4.)
			band.append(Vector3(p.x*swell,lerpf(.402,p.y,f),p.z*swell))
			if level==2:
				var inset:=smoothstep(.143,.158,absf(p.x))*(1.-smoothstep(.201,.217,absf(p.x)))
				skirt.append(tone.lerp(Mono.BONE,inset).darkened(.39*(1.-f)))
	d.drape(band,edge.size(),fabric,tone.darkened(.16),Rect2(0,0,4,.22),true,skirt)
	d.tube(edge,.0018,fabric,TRIM,7)
	for i in [7,33]:
		var line:=PackedVector3Array()
		for j in 35:line.append(points[j*41+i])
		d.tube(line,.0012,fabric,PIPING,6)
		if level==2:
			var thread:=PackedVector3Array()
			for j in 35:thread.append(points[j*41+(8 if i==7 else 32)]+UP*.0007)
			Mono.stitch(d,thread,Mono.SILVER)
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
	if level!=3 and j>=41 and j<=59:
		var v:=clampf((j-45.)/10.,0.,1.)
		var blend:=smoothstep(41.,45.,j)*(1.-smoothstep(55.,59.,j))
		var half_port:=.104+.091*sqrt(maxf(0.,1.-pow(2.*v-1.,2.)))
		var center:=.505-.071*v
		if level==1:
			half_port*=1.08-.68*v
			center=.399-.166*v
		if level==2:
			half_port*=.89-.24*v
			center=.469-.173*v
		var outer:=.5625 if level in [1,2] else .6875
		var b:=remap(a,0.,.3125,0.,center-half_port)
		if a>.3125:b=remap(a,.3125,outer,center-half_port,center+half_port)
		if a>outer:
			# Pin the outer seam while the apertures taper towards the headrest.
			var edge:=.75 if level in [1,2] else 1.
			b=remap(a,outer,edge,center+half_port,edge) if a<edge else a
		a=lerpf(a,b,blend)
	var lumbar:=exp(-pow((t-.233)*6.,2.))
	var y:=.427+t*height-.022*pow(a,5.)*pow(t,13.)+.015*pow(a,6.)*pow(1.-t,9.)
	var arc:=.215+.086*t-.026*lumbar-(.058+.029*shoulder)*a*a
	var roll:=sqrt(maxf(.001,1.-pow(a,9.)))*sqrt(maxf(.001,1.-pow(2.*t-1.,14.)))
	var depth:=(.038+.009*lumbar+.008*shoulder)*roll
	var z:=arc+(depth if back else -depth)
	if level==1:
		# Compress the panel join, then roll the padded shoulders into the piping.
		var join:=exp(-pow((a-.766)*34.,2.))
		var bolster:=exp(-pow((a-.85)*8.,2.))
		var folds:=sin(t*104.+a*7.)+.44*sin(t*181.-a*5.)
		var tension:=folds*.0017*exp(-pow((t-.404)*9.,2.))*bolster
		var loft:=(.009*bolster-.0042*join+tension)*roll*(1.-smoothstep(.66,.78,t))
		z+=loft if back else -loft
		y-=.035*pow(a,2.4)*smoothstep(.83,1.,t)
	if level==2:
		y-=.044*pow(a,2.4)*smoothstep(.83,1.,t)
		var pad:=exp(-pow((a-.834)*9.,2.))
		var seam:=exp(-pow((a-.77)*32.,2.))
		var fold:=.002*sin(107.*t+6.*a)*exp(-pow((t-.39)*9.,2.))
		var loft:=(.015*pad-.005*seam+fold*pad)*roll*(1.-smoothstep(.66,.8,t))
		z+=loft*.65 if back else -loft
	if not back:
		z-=.019*smoothstep(.56,.94,a)*roll
		z+=.0023*exp(-pow((a-.59)*40.,2.))*roll
		if t<.58 and level!=2:z+=.0018*pow(maxf(0.,cos((t-.25)*52.)),8.)*roll
	return Vector3(signf(i-32.)*width*a,y,z)

func _back(d) -> void:
	var holes:Array[Rect2i]=[]
	if level in [1,2]:holes=[Rect2i(14,45,8,10),Rect2i(42,45,8,10)]
	if level==4:holes=[Rect2i(10,45,12,10),Rect2i(42,45,12,10)]
	var piping:=Color("d1ff0b") if level==4 else Mono.SILVER if level==2 else (GOLD if level==1 else TRIM)
	for back:bool in [false,true]:
		var points:=PackedVector3Array()
		var colors:=PackedColorArray()
		for j in ROWS+1:
			for i in COLS+1:
				var u:=absf(i/32.-1.)
				var row:=float(j)
				if level in [1,2] and u>.75:
					row+=3.5*smoothstep(.75,1.,u)*smoothstep(42.,53.,row)*(1.-smoothstep(53.,64.,row))
				if level==1 and back:
					# Skew the rows along the stripe so its edges stay straight between stitches.
					var blend:=smoothstep(0.,11.,row)*(1.-smoothstep(23.,39.,row))
					row+=(32.-i)*.15*blend*(1.-smoothstep(.75,1.,u))
				var pressed:=0.
				if level==2 and not back:
					# Sweep the mesh rows with each seam, then pull the foam in at the stitch.
					var mask:=(1.-smoothstep(.48,.60,u))*smoothstep(15.,21.,row)*(1.-smoothstep(40.,44.,row))
					row+=mask*(.93-3.7*u)
					pressed=mask*pow(.5+.5*cos((j-22)*TAU/6.),3.)
				var point:=_skin(COLS-i if back else i,row,back)
				if level==2 and not back:
					point.z+=pressed*.008-.009*exp(-pow((u-.674)*12.,2.))+.004*exp(-pow((u-.56)*30.,2.))
				points.append(point)
				var shade:=.06+.20*pow(u,7.)+.12*pow(1.-j/72.,8.)
				if not back and u<.59:shade+=.085
				var leather:=tone
				if level==1:
					var wing:=u>=.78 and j<53
					var stripe:=back and j>=11 and j<23
					if wing or stripe:leather=GOLD
				if level==2:
					if u>=.78 and j<53 and u<.98:leather=Mono.BONE
					if not back and u<.59:
						leather=Color("474a55")
						shade+=.21*pressed+.24*exp(-pow((u-.56)*25.,2.))
						shade+=.20*exp(-pow((j-15.)/6.,2.))
				colors.append(leather.darkened(shade))
		d.drape(points,COLS+1,fabric,tone,Rect2(0,0,1.5,2.7),false,colors,holes)
		if level in [1,2]:
			_starter_seams(d,points,back)
			if level==2 and not back:Mono.bolster_seams(d,points,COLS+1)
			continue
		for i in [3,61] if back else [3,13,51,61]:
			var seam:=PackedVector3Array()
			for j in ROWS+1:
				if not back and i in [13,51] and j>=43:break
				seam.append(_skin(i,j,back)+REAR*(.00045 if back else -.00045))
			d.tube(seam,.0011,fabric,Color("b8da16") if level==4 else tone.darkened(.32),6)
			if level==4:
				for k in range(1,seam.size()-1):
					d.cylinder(seam[k],seam[k].lerp(seam[k+1],.54),.00042,fabric,Color("edece6"),4)
	for i in [0,COLS]:
		var line:=PackedVector3Array()
		for j in ROWS+1:line.append(_skin(i,j,true))
		d.tube(line,.0024,fabric,piping,7)
	for j in [0,ROWS]:
		var line:=PackedVector3Array()
		for i in COLS+1:line.append(_skin(i,j,true))
		d.tube(line,.0024,fabric,piping,7)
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
			if level==1:
				d.tube(rim,.009,"rubber",Color("261f1b"),12)
				var lip:=PackedVector3Array()
				for v in rim:lip.append(v+REAR*(.004 if back else -.004))
				d.tube(lip,.0065,"enamel",GOLD,12)
			elif level==4:
				d.tube(rim,.007,"rubber",TRIM,12)
				var lip:=PackedVector3Array()
				for v in rim:lip.append(v+REAR*(.006 if back else -.006))
				d.tube(lip,.0018,"enamel",piping,10)
			elif level!=2:d.tube(rim,.007,"rubber",piping,10)
		if level==1:
			var shell:=PackedVector3Array()
			var tint:=PackedColorArray()
			for depth:float in [0.,.16,.5,.84,1.]:
				for k in loop.size():
					shell.append(tunnel[k].lerp(tunnel[k+loop.size()],depth))
					tint.append(GOLD.darkened(.13+.54*sin(depth*PI)))
			d.drape(shell,loop.size(),"rubber",GOLD,Rect2(0,0,1,.25),true,tint)
		elif level==2:Mono.port(d,tunnel,loop.size())
		else:d.drape(tunnel,loop.size(),fabric,TRIM,Rect2(0,0,1,.25),true)
	if level==1:_monogram(d)
	if level==2:Mono.pads(d,self)
	if level>=3:
		d.box(Vector3(0,.427+height*.885,.222),Vector3(.226,.107,.068),fabric,tone,.032)
		d.box(Vector3(0,.427+height*.86,.329),Vector3(.077,.024,.004),"rubber",TRIM,.0019)
		for i in 3:
			d.push(Vector3(-.011+i*.011,.427+height*.86,.332),Basis(REAR,-.38))
			d.box(Vector3.ZERO,Vector3(.006,.013,.001),"metal",Color("d2cfc8"))
			d.pop()

# Follow the actual displaced vertices so the saddle stitch stays on the upholstery.
func _starter_seams(d,points:PackedVector3Array,back:bool) -> void:
	var lift:=REAR*(.0011 if back else -.0011)
	for side in [-1,1]:
		var join:=PackedVector3Array()
		var thread:=PackedVector3Array()
		for j in 53:
			var k:int=j*(COLS+1)+32+side*25
			join.append(points[k].lerp(points[k-side],.5)+lift)
			thread.append(points[k+side]+lift)
		for i in range(25,33):
			var k:int=53*(COLS+1)+32+side*i
			join.append(points[k].lerp(points[k-COLS-1],.5)+lift)
		d.tube(join,.0021,fabric,Color("241d1c"),8)
		for j in thread.size()-1:
			d.cylinder(thread[j],thread[j].lerp(thread[j+1],.58),.00055,"starter_thread",Color("bb7e2a") if level==1 else Color("8c909b"),5)
	if back and level==1:
		for row in [11,23]:
			var seam:=PackedVector3Array()
			for i in range(8,57):
				var k:int=row*(COLS+1)+i
				seam.append(points[k].lerp(points[k-COLS-1],.5)+lift)
			d.tube(seam,.00125,fabric,TRIM,7)

# Lay each stroke of the GL / HF embroidery directly on the curved back.
func _monogram(d) -> void:
	# Match the three slanted marks sewn into the rest of the set.
	for i in [-1,0,1]:
		var mark:=PackedVector3Array()
		for row in 4:
			for x in [-.8,.8]:
				mark.append(_skin(32.+i*3.+x+1.3-row*.85,64.-row*.86,true)+REAR*.001)
		d.drape(mark,2,"starter_thread",Color("d9b677"),Rect2(0,0,.03,.08))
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
		d.drape(points,cols,"starter_thread",Color("ffce46"),Rect2(0,0,stroke.size.x*.045,stroke.size.y*.04))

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
		if level==2:
			Mono.arm(d,x)
			continue
		d.box(Vector3(x,.636,-.013),Vector3(.083,.033,.247),"rubber",Color("3b404b"),.016)
		if level==1:
			d.box(Vector3(x,.645,-.013),Vector3(.081,.022,.244),fabric,tone,.011)
			d.box(Vector3(x+s*.041,.635,-.074),Vector3(.002,.003,.052),"metal",Color("d09937"),.0009)
			d.box(Vector3(x+s*.02,.566,.056),Vector3(.015,.037,.008),"plastic",TRIM,.003)
			for i in 4:
				d.box(Vector3(x+s*.02,.557+i*.006,.061),Vector3(.012,.002,.001),"rubber",PIPING)
		if level==4:
			d.box(Vector3(x+s*.023,.573,.04),Vector3(.013,.052,.025),"metal",PIPING,.005)
