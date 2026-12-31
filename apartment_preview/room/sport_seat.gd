extends RefCounted
## Sewn bucket on the existing gas lift. All vertices stay in swivel space.
const Starter:=preload("res://apartment_preview/room/starter_setup.gd")
const Mono:=preload("res://apartment_preview/room/mono_seat.gd")
const UP:=Vector3.UP
const SIDE:=Vector3.RIGHT
const REAR:=Vector3.BACK
const TRIM:=Color("262a33")
const PEARL:=Color("ecedf5")
const PIPING:=Color("656d79")
const CRIMSON:=Color("a62932")
const TRACK:=Color("db3269")
const INDIGO:=Color("7166d3")
const COLS:=64
const ROWS:=72
var level:int
var fabric:String
var tone:Color
var height:float

func build(d,lv:int) -> void:
	level=lv
	tone=[Color.WHITE,Color("292c35"),Color("333640"),Color("292632"),Color("3a3b47")][lv]
	fabric=["","starter_hide",Mono.HIDE,"seat_nappa","eclipse_nappa"][lv]
	height=[0.,.774,.778,.728,.824][lv]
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
			var c:=tone.darkened(.18).lerp(tone,wing)
			if level==1:
				# The pad is sewn to a pair of firm raised rails. Keep the centre
				# height fixed when seated and fold the vinyl at the seam.
				var fold:=exp(-pow((absf(a)-.65)*21.,2.))
				var bolster:=exp(-pow((absf(a)-.85)*9.,2.))
				var recess:=exp(-pow((absf(a)-.52)*24.,2.))
				var edge:=smoothstep(.76,1.,absf(b))
				y+=.026*bolster-.007*fold-.004*recess
				y+=.007*(1.-a*a)*smoothstep(.42,.91,-b)-.006*edge
				y+=.0015*sin(29.*a+8.*b)*edge*(1.-a*a)
				y+=.0023*sin(33.*b+7.*absf(a))*fold
				var pull:=sin(27.*a+9.*b+1.4*sin(11.*a))*exp(-pow((b+.86)*6.,2.))
				var pinch:=sin(28.*b+13.*a+sin(18.*b))*exp(-pow((absf(a)-.61)*12.,2.))
				y+=.0023*pull+.0017*pinch
				y-=.014*pow(absf(a),7.)*smoothstep(.66,1.,-b)
				var rise:=smoothstep(.49,.86,-b)
				var inset:=tone.lightened(.034*rise)
				c=inset.lerp(CRIMSON,smoothstep(.90,.99,absf(a)))
				c=c.darkened(.28*fold+.12*recess+.40*smoothstep(.17,.79,b)+.042*pinch+.038*pull)
			if level==2:
				var groove:=exp(-pow((absf(a)-.65)*21.,2.))
				var crown:=exp(-pow((absf(a)-.84)*9.,2.))
				y+=.016*crown-.005*groove+.004*cos(b*PI*3.)*(1.-wing)
				c=Color("343842").lerp(Mono.BONE,smoothstep(.64,.74,absf(a)))
				c=c.darkened(.24*groove+.26*pow(maxf(absf(a),absf(b)),8.))
			if level==3:
				var bolster:=exp(-pow((absf(a)-.82)*10.,2.))
				var tuck:=exp(-pow((absf(a)-.65)*26.,2.))
				y+=.015*bolster-.005*tuck
				c=Color("3e3a4b").lerp(tone,wing).darkened(.39*tuck+.18*pow(b,8.))
				if i in [3,37]:c=TRACK if a<0. else INDIGO
			if level==4:
				var join:=exp(-pow((absf(a)-.61)*28.,2.))
				var crown:=exp(-pow((absf(a)-.81)*9.,2.))
				y+=.019*crown-.005*join+.003*(1.-wing)*cos(b*5.)
				var inset:=smoothstep(.59,.68,absf(a))*(1.-smoothstep(.87,.98,absf(a)))
				c=tone.lerp(PEARL,inset).darkened(.29*join+.13*pow(b,8.))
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
	edge.append(edge[0])
	for k in 6:
		var f:=k/5.
		for p in edge:
			var swell:=1.+.017*sin(PI*f)-.055*pow(1.-f,4.)
			band.append(Vector3(p.x*swell,lerpf(.402,p.y,f),p.z*swell))
			if level==1:
				var stripe:=smoothstep(.122,.17,absf(p.x))*(1.-smoothstep(.62,.95,f))
				skirt.append(tone.lerp(CRIMSON,stripe).darkened(.23*(1.-f)))
			if level==3:
				var trim:=TRACK if p.x<0. else INDIGO
				skirt.append(trim if k==3 and absf(p.x)>.15 else tone.darkened(.26*(1.-f)))
			if level in [2,4]:
				var inset:=smoothstep(.143,.158,absf(p.x))*(1.-smoothstep(.201,.217,absf(p.x)))
				skirt.append(tone.lerp(Mono.BONE,inset).darkened(.39*(1.-f)))
	d.drape(band,edge.size(),fabric,tone.darkened(.16),Rect2(0,0,4,.22),true,skirt)
	d.tube(edge,.0018,"starter_leather" if level==1 else fabric,TRIM,7)
	for i in [7,33]:
		var line:=PackedVector3Array()
		for j in 35:line.append(points[j*41+i])
		d.tube(line,.0016 if level==1 else .0012,"starter_leather" if level==1 else fabric,TRIM if level==1 else PIPING,6)
		var thread:=PackedVector3Array()
		for j in 35:thread.append(points[j*41+(8 if i==7 else 32)]+UP*.0007)
		Mono.stitch(d,thread,Color("665258") if level==1 else Mono.SILVER)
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
		var shoulder_pad:=exp(-pow((t-.615)*9.,2.))*smoothstep(.55,.91,a)
		var neck:=.008*exp(-pow((t-.81)*9.,2.))*a*a
		var loft:=(.024*bolster-.006*join+tension+.016*shoulder_pad)*roll*(1.-smoothstep(.61,.765,t))
		z+=neck
		z+=loft if back else -loft
		y-=.035*pow(a,2.4)*smoothstep(.83,1.,t)
	if level==2:
		y-=.044*pow(a,2.4)*smoothstep(.83,1.,t)
		var pad:=exp(-pow((a-.834)*9.,2.))
		var seam:=exp(-pow((a-.77)*32.,2.))
		var fold:=.002*sin(107.*t+6.*a)*exp(-pow((t-.39)*9.,2.))
		var loft:=(.015*pad-.005*seam+fold*pad)*roll*(1.-smoothstep(.66,.8,t))
		z+=loft*.65 if back else -loft
	if level==3:
		var bolster:=exp(-pow((a-.81)*9.,2.))
		var seam:=exp(-pow((a-.59)*29.,2.))
		var support:=(.022*bolster-.007*seam)*roll*(1.-smoothstep(.7,.87,t))
		z+=support*.5 if back else -support
		y-=.041*pow(a,3.)*smoothstep(.84,1.,t)
		if not back:
			# Tensioned centre panel with a sequence of V-shaped padded ribs.
			var rib:=.5+.5*cos((j-6.*a)*TAU/7.)
			z-=(.013*lumbar+.008*(1.-rib*rib))*roll*(1.-smoothstep(.51,.61,a))*(1.-smoothstep(.69,.78,t))
	if level==4:
		var join:=exp(-pow((a-.59)*29.,2.))
		var pad:=exp(-pow((a-.765)*9.,2.))
		var loft:=(.026*pad-.006*join)*roll*(1.-smoothstep(.62,.85,t))
		z+=loft*.5 if back else -loft-.015*lumbar*roll
		y-=.035*pow(a,2.4)*smoothstep(.8,1.,t)
	if not back:
		z-=.019*smoothstep(.56,.94,a)*roll
		z+=.0023*exp(-pow((a-.59)*40.,2.))*roll
		if level==4 and t<.59:
			# Stitched chevrons depress the centre insert between the bolsters.
			var fold:=cos((j-3.*a)*TAU/5.)
			z+=.003*pow(.5+.5*fold,4.)*(1.-smoothstep(.46,.59,a))
		if t<.58 and level==1:z+=.0018*pow(maxf(0.,cos((t-.25)*52.)),8.)*roll
	return Vector3(signf(i-32.)*width*a,y,z)

func _back(d) -> void:
	var holes:Array[Rect2i]=[]
	if level in [1,2]:holes=[Rect2i(14,45,8,10),Rect2i(42,45,8,10)]
	if level==4:holes=[Rect2i(10,45,12,10),Rect2i(42,45,12,10)]
	var piping:=PEARL if level==4 else Mono.SILVER if level==2 else (CRIMSON if level==1 else TRIM)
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
					var wing:=u>=(.78 if back else .665) and j<53
					var stripe:=back and j>=11 and j<23
					if wing or stripe:leather=CRIMSON
					if not back:
						# Two fitted bolsters flank a tensioned centre panel. Keep pressure
						# folds local to the perimeter and underneath the cushions.
						var span:=smoothstep(8.,16.,row)*(1.-smoothstep(41.,45.,row))
						var groove:=exp(-pow((u-.636)*27.,2.))
						var wing_pad:=exp(-pow((u-.756)*10.,2.))
						var crease:=sin(row*1.53+u*16.+sin(row*.77))*exp(-pow((u-.58)*10.,2.))
						var stretch:=sin(i*.67+row*.55+sin(row*.49))*exp(-pow((row-22.)/6.,2.))
						point.z+=span*(.005*groove-.007*wing_pad+.0017*crease+.0016*stretch)
						point.z+=.003*span*(1.-u*u)
						points[points.size()-1]=point
						shade+=span*(.24*groove+.046*crease+.046*stretch)
						shade+=.49*exp(-pow((row-16.)/7.,2.))*(1.-smoothstep(.47,.86,u))
						shade+=.37*exp(-pow((row-49.)/6.,2.))*(1.-smoothstep(.32,.68,u))
						if u>.9 and row>28. and row<52.:
							leather=leather.lerp(TRIM,smoothstep(.9,1.,u)*smoothstep(28.,38.,row))
				if level==2:
					if u>=.78 and j<53 and u<.98:leather=Mono.BONE
					if not back and u<.59:
						leather=Color("474a55")
						shade+=.21*pressed+.24*exp(-pow((u-.56)*25.,2.))
						shade+=.20*exp(-pow((j-15.)/6.,2.))
				if level==3:
					var accent:=TRACK if point.x<0. else INDIGO
					var band:=.78-.13*smoothstep(29.,52.,row)+.19*smoothstep(53.,62.,row)
					var sweep:=smoothstep(8.,25.,row)*(1.-smoothstep(55.,63.,row))
					var inlay:=smoothstep(band-.04,band,u)*(1.-smoothstep(band+.06,band+.1,u))
					leather=Color("353140").lerp(accent,sweep*inlay)
					shade+=.24*exp(-pow((u-.59)*29.,2.))
					if not back and u<.59 and row<53.:
						leather=Color("4b4459")
						shade+=.24*pow(.5+.5*cos((row-6.*u)*TAU/7.),3.)
				if level==4:
					var taper:=smoothstep(53.,69.,row)
					var inset:=smoothstep(.57+.17*taper,.65+.17*taper,u)*(1.-smoothstep(.89,.97,u))
					leather=tone.lerp(PEARL,inset*(1.-smoothstep(61.,70.,row)))
					shade+=.19*exp(-pow((u-.59)*29.,2.))
				colors.append(leather.darkened(shade))
		d.drape(points,COLS+1,fabric,tone,Rect2(0,0,1.5,2.7),false,colors,holes)
		if level==1 and not back:_torn_seam(d,points)
		if level in [1,2]:
			_starter_seams(d,points,back)
			if level==2 and not back:Mono.bolster_seams(d,points,COLS+1)
			continue
		for i in [3,61] if back else [3,13,51,61]:
			var seam:=PackedVector3Array()
			for j in ROWS+1:
				if not back and i in [13,51] and j>=43:break
				seam.append(_skin(i,j,back)+REAR*(.00045 if back else -.00045))
			d.tube(seam,.0011,fabric,Color("777585") if level==4 else tone.darkened(.32),6)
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
				d.tube(lip,.0065,"enamel",CRIMSON,12)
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
					tint.append(CRIMSON.darkened(.13+.54*sin(depth*PI)))
			d.drape(shell,loop.size(),"rubber",CRIMSON,Rect2(0,0,1,.25),true,tint)
		elif level==2:Mono.port(d,tunnel,loop.size())
		else:d.drape(tunnel,loop.size(),fabric,piping,Rect2(0,0,1,.25),true)
	# Attach each pad to the centre panel between the harness slots. The
	# backing remains against the shell when the T4 inserts compress.
	var neck_row:float=[0.,48.,63.,63.,50.][level]
	for row:float in [neck_row,16.]:
		if row==16. and level==3:continue
		var anchor:=_skin(32,row,false)
		d.box(anchor-REAR*.008,Vector3(.065,.033,.024),"rubber",TRIM,.005)
	if level==1:_racing_pads(d)
	if level==2:Mono.pads(d,self)
	if level==4:
		for row in [20,25,30,35,40]:
			var join:=PackedVector3Array()
			for i in range(16,49):
				join.append(_skin(i,row+3.*absf(i/32.-1.),false)-REAR*.0017)
			Mono.stitch(d,join,Color("b1aac7"))
		preload("res://apartment_preview/room/eclipse_cushions.gd").straps(d,self)
		_rear_badge(d)
		var crest:=Vector3(0,1.179,.241)
		d.box(crest,Vector3(.119,.041,.013),fabric,Color("212229"),.006)
		for side:float in [-1.,1.]:
			d.box(crest+Vector3(side*.054,0,-.0068),Vector3(.0012,.012,.0012),"starter_thread",PEARL)
		var mark:Marker3D=d.marker("EclipseChairName",crest-REAR*.0074)
		mark.rotation.y=PI
	if level==3:
		_track_pad(d)
		d.box(Vector3(0,.427+height*.86,.329),Vector3(.077,.024,.004),"rubber",TRIM,.0019)
		for i in 3:
			d.push(Vector3(-.011+i*.011,.427+height*.86,.332),Basis(REAR,-.38))
			d.box(Vector3.ZERO,Vector3(.006,.013,.001),"metal",Color("d2cfc8"))
			d.pop()

# The two end panels and their binding share the curved neck-roll profile.
func _track_pad(d) -> void:
	d.push(Vector3(0,.427+height*.878,.200),Basis(SIDE,.12))
	var pad:=PackedVector3Array()
	var colors:=PackedColorArray()
	for j in 33:
		var a:=TAU*j/32.
		for i in 49:
			var u:=(i-24.)/24.
			var p:=Mono._pad(u,a,true)
			pad.append(p*Vector3(.98,1.13,1.13))
			var tint:=Color("444051")
			if absf(u)>.76:tint=TRACK if u<0. else INDIGO
			colors.append(tint.darkened(.2*absf(sin(a))+.25*pow(u,8.)))
	d.drape(pad,49,fabric,tone,Rect2(0,0,1.5,1.5),false,colors)
	for s in [-1,1]:
		var edge:=PackedVector3Array()
		var thread:=PackedVector3Array()
		for j in 33:
			var k:int=j*49+24+s*18
			edge.append(pad[k])
			thread.append(pad[k-s*2]+Vector3(0,sin(TAU*j/32.),-cos(TAU*j/32.))*.001)
		d.tube(edge,.002,fabric,TRIM,7)
		Mono.stitch(d,thread,Mono.SILVER)
	for i in [-1,0,1]:
		var crest:=PackedVector3Array()
		for j in 7:
			var v:=(j-3.)/3.
			for dx:float in [-.025,.025]:
				var p:=Mono._pad(i*.094+dx-v*.033,v*.117,true)
				crest.append(p*Vector3(.98,1.13,1.13)-REAR*.0015)
		d.drape(crest,2,"starter_thread",PEARL)
	d.pop()
	for row in [14,21,28,35,42]:
		var chevron:=PackedVector3Array()
		for i in range(15,50):
			chevron.append(_skin(i,row+6.*absf(i/32.-1.),false)-REAR*.002)
		Mono.stitch(d,chevron,Color("9993b5"))

# Follow the actual shoulder grid. The exposed backing and curled lip
# share a torn edge, even where the bolster turns away from the seam.
func _torn_seam(d,points:PackedVector3Array) -> void:
	var backing:=PackedVector3Array()
	var strip:=PackedVector3Array()
	var fray:=PackedVector3Array()
	for j in 9:
		for i in 8:
			var u:=i/7.
			var t:=j/8.
			var edge:=sin(PI*u)
			var cut:=.25+.16*sin(i*3.1)+.34*sin(i*1.8)
			var row:=(36+j)*(COLS+1)+4+i
			var p:=points[row].lerp(points[row+COLS+1],.46+cut*.51)
			var lift:=edge*(.012+.033*sin(PI*u)+.003*cos(i*4.))
			var anchor:=p-REAR*.0013
			backing.append(anchor-UP*(1.-t)*(.001+lift))
			var flap:=anchor-UP*(lift*(1.-.44*t)+.002*edge*sin(16.*u))
			flap-=REAR*(.001+edge*(.012*sin(t*PI*.72)+.004*t))
			strip.append(flap)
			if j==8:fray.append(flap)
	d.drape(backing,8,"starter_hide",Color("ac937a"),Rect2(0,0,.19,.28))
	d.drape(strip,8,"starter_hide",CRIMSON.darkened(.24),Rect2(0,0,.18,.21))
	d.tube(fray,.00125,"starter_thread",Color("694340"),6)
	# Part of the old repair has opened up. The outer tacks still span
	# both lips of the cut and pull the vinyl down against the backing.
	for i in [1,2,5,6]:
		var upper:=backing[64+i]+UP*.005
		var lower:=fray[i]-UP*.004
		for side:float in [-1.,1.]:
			var drift:=SIDE*.0024*side
			var middle:=upper.lerp(lower,.5)-REAR*.002
			d.tube([upper-drift,middle,lower+drift],.00082,"starter_thread",Color("dfbc91"),5,2)
	for i in [2,3,5]:
		var p:=fray[i]
		d.tube([p,p+Vector3(.002,.003,-.003),p+Vector3(.003,-.009,-.005)],.00052,"starter_thread",Color("d4b491"),5)

func _starter_seams(d,points:PackedVector3Array,back:bool) -> void:
	var lift:=REAR*(.0011 if back else -.0011)
	var boundary:=21 if level==1 and not back else 25
	for side in [-1,1]:
		var join:=PackedVector3Array()
		var thread:=PackedVector3Array()
		for j in 53:
			var k:int=j*(COLS+1)+32+side*boundary
			join.append(points[k].lerp(points[k-side],.5)+lift)
			thread.append(points[k+side]+lift)
		for i in range(boundary,33):
			var k:int=53*(COLS+1)+32+side*i
			join.append(points[k].lerp(points[k-COLS-1],.5)+lift)
		d.tube(join,.0021,"starter_leather" if level==1 else fabric,Color("241d1c"),8)
		for j in thread.size()-1:
			d.cylinder(thread[j],thread[j].lerp(thread[j+1],.58),.00055,"starter_thread",Color("942327") if level==1 else Color("8c909b"),5)
	if level==1 and not back:
		for side in [-1,1]:
			var edge:=PackedVector3Array()
			var darts:=PackedVector3Array()
			for j in range(13,44):
				var k:int=j*(COLS+1)+32+side*19
				edge.append(points[k]+lift)
				darts.append(points[k-side]+lift)
			d.tube(edge,.0014,"starter_leather",Color("14151c"),6)
			Mono.stitch(d,darts,Color("5a5660"))
	if back and level==1:
		for row in [11,23]:
			var seam:=PackedVector3Array()
			for i in range(8,57):
				var k:int=row*(COLS+1)+i
				seam.append(points[k].lerp(points[k-COLS-1],.5)+lift)
			d.tube(seam,.00125,fabric,TRIM,7)

# Shaped covers taper at the seam. The upper corners of the head cushion
# flare around the neck, while the lumbar roll cups the waist.
static func _pillow(u:float,a:float,head:bool) -> Vector3:
	var t:=absf(u)
	var join:=exp(-pow((t-.747)*20.,2.))
	var cap:=sqrt(maxf(.00001,1.-pow(t,8.)))
	var v:=Mono._round(sin(a))
	# Both lobes turn forward around the bolsters and raised shoulder rims.
	var curve:=-.025*t*t-.009*smoothstep(.35,.68,t) if head else -.057*t*t
	var tension:=sin(9.*a+4.*u+.63*sin(a*5.))*.003*exp(-pow((t-.69)*7.,2.))
	var h:=(.045+.038*t*t if head else .078-.008*t*t)-.003*join
	var depth:=.042+.009*t*t-.006*join+tension
	var y:=h*v*cap
	if head:y+=.019*t*t+.013*pow(t,3.)*v
	return Vector3(u*(.148 if head else .166),y,curve-depth*cap*Mono._round(cos(a)))

func _racing_pads(d) -> void:
	for head:bool in [true,false]:
		var center:=Vector3(0,.948,.179) if head else Vector3(0,.583,.118)
		d.push(center,Basis(SIDE,.12 if head else -.08))
		var fabric_points:=PackedVector3Array()
		var tints:=PackedColorArray()
		for j in 33:
			var a:=TAU*j/32.
			for i in 49:
				var u:=(i-24.)/24.
				var p:=_pillow(u,a,head)
				var dart:=exp(-pow((absf(u)-.74)*22.,2.))
				fabric_points.append(p)
				tints.append((tone if absf(u)<.77 else CRIMSON).darkened(.11*absf(sin(a))+.27*dart+.25*maxf(0.,-sin(a))))
		d.drape(fabric_points,49,fabric,tone,Rect2(0,0,1.8,1.8),false,tints)
		for s:float in [-1.,1.]:
			var seam:=PackedVector3Array()
			for j in 41:seam.append(_pillow(s*.77,j*TAU/40.,head))
			d.tube(seam,.0016,"starter_leather",TRIM,7)
			var thread:=PackedVector3Array()
			for j in 33:thread.append(fabric_points[j*49+24+int(s*15)]-REAR*.0008)
			Mono.stitch(d,thread,Color("61565a"))
		if not head:Starter.embroidery(d,-REAR*.0435,-SIDE,-UP,"XINBAO",.00127,1.61)
		else:
			# Worn twin stripes run around the rolled top and bottom hems.
			for j in [5,27]:
				var lip:=PackedVector3Array()
				for i in range(6,43):
					lip.append(fabric_points[j*49+i]-REAR*.001)
				d.tube(lip,.0019,"starter_leather",CRIMSON,6)
		d.pop()
	var crown:=_skin(32,66,false)
	var down:=(_skin(32,65,false)-_skin(32,67,false)).normalized()
	Starter.embroidery(d,crown-REAR*.0015,-SIDE,down,"XINBAO",.00163,3.2)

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
		if level in [1,3,4]:
			# Narrow carrier under a continuous rolled urethane pad.
			d.box(Vector3(x,.627,-.013),Vector3(.075,.025,.221),"rubber",TRIM,.012)
			var pad:=PackedVector3Array()
			var shades:=PackedColorArray()
			for j in 37:
				var v:=-cos(PI*j/36.)
				var taper:=sqrt(maxf(.00001,1.-pow(v,10.)))
				for i in 33:
					var a:=TAU*i/32.
					var u:=signf(sin(a))*pow(absf(sin(a)),.63)
					var h:=signf(cos(a))*pow(absf(cos(a)),.61)
					var top:=.638+.005*v*v+taper*(.017*h+.003*u*u)
					pad.append(Vector3(x+.046*u*taper,top,-.013+.126*v))
					shades.append(Color("51545b").darkened(.36*smoothstep(-.5,.4,-h)))
			d.drape(pad,33,"starter_satin",Color("50535b"),Rect2(0,0,.55,.88),true,shades)
			var stripe:=PEARL if level==4 else Color("db1424")
			if level==3:stripe=TRACK if s<0. else INDIGO
			d.box(Vector3(x+s*.044,.635,-.074),Vector3(.003,.004,.052),"metal",stripe,.0009)
			d.box(Vector3(x+s*.02,.566,.056),Vector3(.015,.037,.008),"plastic",TRIM,.003)
			for i in 4:
				d.box(Vector3(x+s*.02,.557+i*.006,.061),Vector3(.012,.002,.001),"rubber",PIPING)
		if level==4:
			d.box(Vector3(x+s*.023,.573,.04),Vector3(.013,.052,.025),"metal",PIPING,.005)
			d.box(Vector3(x,.604,-.016),Vector3(.048,.009,.137),"metal",PIPING,.003)
			d.box(Vector3(x+s*.033,.614,-.059),Vector3(.014,.013,.043),"rubber",TRIM,.004)
			d.ring(hinge+SIDE*s*.027,SIDE,.029,.0018,"metal",PEARL,24,6)

func _rear_badge(d) -> void:
	var badge:=_skin(32.,63.,true)+REAR*.002
	d.ring(badge,REAR,.018,.0014,"metal",PEARL,32,5)
	d.ring(badge+SIDE*.005+UP*.003,REAR,.013,.0008,"metal",PIPING,24,5)
