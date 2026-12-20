extends RefCounted
## The nearest flat fronts share one permanent batch with the snow. All
## shades, warm spill, reveal depth and silhouettes are baked once; there is
## no extra camera, projector, real lamp, texture lookup or per-flat tick.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BLUE := Color("637f99")
const DARK := Color("213749")
const SLATE := Color("394b59")
const BIRCH := Color("b0b4a9")
const ASH := Color("a99d87")
const BOOT := Color("42302c")
const GLINT := Color("fada9a")
const PALE := Color("dbe3e7")
var yard: RefCounted
var dice := RandomNumberGenerator.new()

func _init(canvas:RefCounted) -> void:
	yard=canvas
	dice.seed=19781109

func _t(tone:Color,k:float) -> Color:
	return Color(tone.r*k,tone.g*k,tone.b*k).clamp()

func _f(x:float,y:float,z:float,w:float,h:float,col:Color,top:=Color.TRANSPARENT) -> void:
	if top.a>0.:
		yard._graded(x,y,z,w,h,col,top)
	else:
		yard._face(x,y,z,w,h,col)

func _plane(p:Vector3,q:Vector3,r:Vector3,s:Vector3,low:Color,high:Color) -> void:
	yard._quad(p,q,r,s,low)
	yard.colors[-1]=yard._twilight(high)
	yard.colors[-2]=yard._twilight(high)

func _stripe(a:Vector3,b:Vector3,width:float,tone:Color,end:=-1.) -> void:
	yard._line(a,b,width,tone,end)

func _near(x:float,z:float)->bool:
	return z> -26. and x> -14.33 and x<19.82

func index(x:float,y:float)->Vector2i:
	return Vector2i(roundi((x+18.75)/2.92),roundi((y+4.01)/2.74))

func bay(x:float,y:float,z:float,w:float,h:float,col:Color,s:int,level:int,stair:bool) -> void:
	if not _near(x,z): return
	# Rain shadow and a softer contact under each horizontal panel joint.
	var left:=x-w*.5
	var join:=y+h*.5
	_f(x,join-.12,z+.007,w-.075,.176,_t(col,1.018),_t(col,.835))
	var steel:=_t(col,.735)
	if s%5==0:
		# Soft vertical shadow behind the warm rain downpipe.
		var xx:=x-w*.46+.052
		var b:=Vector3(xx,y-h*.49,z+.018)
		var dy:=Y*h*.98
		_plane(b,b+dy,b+dy+X*.165,b+X*.165,steel,col)
	# Repairs follow precast expansion lines, not random stains over the pane.
	for side:int in [-1,1]:
		var start:=Vector3(x+side*(w*.5-.045),y-h*.473,z+.021)
		var shift:Vector3=X*(-side)*.062
		_plane(start,start+Y*h*.936,start+Y*h*.936+shift,start+shift,
			_t(col,.687),_t(col,1.009))
		var tall:=dice.randf_range(.123,.415)
		if (s*5+level+side)%3==0:
			var a:=Vector3(start.x,join-.076,z+.029)
			var b:=a+Vector3(-side*.076,-tall,.0)
			_stripe(a,b,.026,_t(col,.785),.016)
			_stripe(b,b+Vector3(.064*side,-.13,.0),.015,_t(col,.83),.006)
		if dice.randf()<.46:
			var d:=.043+dice.randf()*.101
			var p:=Vector3(start.x,y-.861+dice.randf()*.384,z+.038)
			_plane(p,p+Y*d,p+shift*1.83+Y*d*.67,p+shift*1.38-Y*d*.19,
				_t(col,.733),_t(col,.924))
	# Lower floors sit in cool bounce from compacted snow. Clarify the
	# rectangular plinth without an additional flat layer over the floor.
	if level==0:
		_f(x,-5.24,z+.038,w-.086,.336,_t(col,.555),_t(col,.91))
	if stair:
		var frame:=_t(col,.645)
		var ax:=x-1.11
		_f(ax,y-.001,z+.041,.132,h-.101,frame,_t(col,.919))
		_f(ax+.082,y,z+.046,.031,h-.14,_t(col,1.11))
	if s%5 in [1,2] and level<4:
		# Sloping falloff of a balcony shadow. The upper portion is behind
		# the edge of the projecting slab; the rest hits the room above.
		var a:=Vector3(x-1.17,y+1.828,z+.025)
		var v:=X*2.35
		var kick:=X*.145-Y*.531
		_plane(a+kick,a+kick+v,a+v,a,_t(col,.926),_t(col,.55))
	if s%5 not in [1,2] and not stair:
		var edge:float=left+.392+.2*sin(float(level*43+s*12))
		var line:=Vector3(edge,y-.909,z+.032)
		var fade:=_t(col,.77)
		for j in 3:
			var a:=line+X*(.147*j)
			var b:=a+Y*(.174+.105*sin(float(s*31+j*4)))
			_plane(a-X*.026,a+X*.042,b+X*.016,b-X*.023,_t(col,.91),fade)

func _sample(tone:Color,warm:bool,kind:int,u:float,v:float,pivot:float) -> Color:
	var horizontal:=minf(1.,absf((u-pivot)*1.80))
	var shadow:=smoothstep(.59,1.,horizontal)*.27
	var border:=smoothstep(.69,1.,absf(v-.46)*2.)*.143
	var floor_light:=smoothstep(.0,.48,v)
	var bulb:=1.-smoothstep(.03,1.,Vector2((u-pivot)*1.51,(v-.714)*1.67).length())
	var cool:=Color("2d4d69")
	if warm or kind>=2:
		var wall:=tone if warm else Color("de9f64")
		var join:=wall.lerp(Color("ffdab0"),.18)
		var base:=Color("67412e").lerp(join,.31+.35*floor_light)
		var shine:=base.lerp(Color("fff2cc"),bulb*.84)
		return _t(shine,1.-shadow-border*.78)
	if kind==1:
		var t:=1.-smoothstep(.04,1.,Vector2((u-.547)*1.26,(v-.37)*1.39).length())
		return _t(Color("203042").lerp(Color("71c5d1"),t*.785),1.-shadow-border)
	var face:=cool.lerp(tone,.73)
	var roll:=.52+.58*v+.156*bulb+.084*floor_light
	return _t(face,maxf(.244,roll-shadow-border))

func _pane_back(x:float,y:float,z:float,w:float,h:float,tone:Color,warm:bool,kind:int) -> void:
	var nx:=7 if warm or kind else 4
	var ny:=5 if warm or kind else 4
	var pivot:=.43+.166*cos(2.7*x+y*1.437)
	var previous:=PackedColorArray()
	for j in ny+1:
		var row:=PackedColorArray()
		for i in nx+1:
			row.append(_sample(tone,warm,kind,i/float(nx),j/float(ny),pivot))
		if j>0:
			var v:=Y*h/ny
			var u:=X*w/nx
			var corner:=Vector3(x-w*.5,y-h*.5,z+.048)+v*(j-1)
			for i in nx:
				var p:=corner+u*i
				_plane(p,p+u,p+u+v,p+v,previous[i],row[i])
				yard.colors[-3]=yard._twilight(previous[i+1])
				yard.colors[-2]=yard._twilight(row[i+1])
		previous=row

func pane(x:float,y:float,z:float,w:float,h:float,tint:Color,warm:bool,frame:Color)->int:
	if not _near(x,z):return -1
	var id:=index(x,y)
	var kind:=0
	if not warm:
		if id in [Vector2i(8,2),Vector2i(3,3),Vector2i(10,1)]:kind=1
		if id in [Vector2i(9,2),Vector2i(4,3),Vector2i(8,4)]:kind=2
		if id in [Vector2i(10,3),Vector2i(5,2)]:kind=3
	_pane_back(x,y,z,w,h,tint,warm,kind)
	# Painted returns and the irregular black rubber weather seal.
	var lower:=y-h*.5
	var upper:=lower+h
	for side:float in [-1.,1.]:
		var u:=x+side*w*.5
		var front:=Vector3(u,lower,z+.121)
		var rear:=front-Z*.063
		var metal:=_t(frame,.77 if side<.0 else .54)
		_plane(front,rear,rear+Y*h,front+Y*h,metal,_t(metal,.71))
		_f(u+side*.014,y,z+.127,.017,h+.071,metal)
		_f(u+side*.062,y+.021,z+.129,.04,h+.122,_t(frame,1.09))
	_f(x,upper-.024,z+.126,w+.051,.048,_t(frame,.58))
	_f(x,lower+.02,z+.131,w+.04,.047,_t(frame,.68))
	# Slightly uneven bank of snow on the sill. Two distinct icicles
	# darken the wall below, rather than a repeating white comb.
	var tip:=Vector3(x-.46*w,lower-.026,z+.189)
	for j in 5:
		var a:=tip+X*w*(.184*j)
		var b:=a+X*w*.184
		var v:=.021+.019*cos(3.21*x+y+j*.72)
		_plane(a,b,b+Y*(v+.012),a+Y*v,Color("d8e2e8"),Color("e9eef0"))
	if (id.x*5+id.y)%6==0:
		for j in 3:
			var p:=tip+X*(w*.636+j*.091)-Y*.051
			_stripe(p,p-Y*(.097+.031*j+.059*absf(sin(x+y+j))),.034,BIRCH,.009)
	if kind==1:
		_tv(x,y,z,w,h,id)
	elif kind>=2:
		_evening(x,y,z,w,h,id,kind)
	elif not warm:
		_skyline(x,y,z,w,h,tint,id)
	return kind

func _tv(x:float,y:float,z:float,w:float,h:float,id:Vector2i) -> void:
	# A cold reflected rectangle at one end of the room and a low cabinet.
	var side:=1. if id.x%2==0 else -1.
	var mid:=x-side*w*.069
	var floor_y:=y-h*.327
	_f(x,floor_y-.097,z+.055,w-.039,.218,Color("14232c"),Color("324855"))
	_f(mid,floor_y+.021,z+.06,w*.675,.072,Color("192838"))
	_f(mid,y-.116,z+.067,w*.457,.413,Color("152834"))
	_f(mid,y-.116,z+.073,w*.415,.336,Color("5290b8"),Color("a7e4ea"))
	_f(mid-.078,y-.088,z+.079,w*.235,.138,Color("67acc6"),Color("b1edf3"))
	_f(mid+side*.14,y-.206,z+.082,.128,.145,Color("317096"))
	# Books against the window, not visible writing at this distance.
	var shelf:=Vector3(x+side*.487,y-.214,z+.073)
	for j in 3:
		var h_book:=.138+.102*absf(sin(.43+x+y+j*3.79))
		_f(shelf.x-.067*j,shelf.y+h_book*.5,shelf.z,.059,h_book,SLATE)

func _evening(x:float,y:float,z:float,w:float,h:float,_id:Vector2i,kind:int) -> void:
	var o:=Vector3(x-.196,y+.275,z+.066)
	var tint:=Color("724638")
	_stripe(o+Y*.354,o+Y*.08,.02,tint)
	_plane(o+Vector3(-.211,-.074,0.),o+Vector3(.211,-.074,0.),o+Vector3(.134,.084,0.),o+Vector3(-.135,.084,0.),
		Color("fff1bb"),Color("d29265"))
	_f(o.x,o.y-.079,o.z+.006,.367,.037,Color("fff1bf"))
	_f(x,y-h*.397,z+.059,w-.05,h*.217,Color("644736"),Color("a27353"))
	_f(x+.211,y-h*.278,z+.067,.637,.067,Color("422a23"))
	if kind==3:
		var p:=Vector3(x+.246,y-h*.297,z+.074)
		_f(p.x,p.y+.141,p.z,.029,.336,SLATE)
		for j in 6:
			var u:=float(j)/6.
			var v:=p+Y*(.104+.524*u)+Z*(.0011*j)
			var span:=.24*(1.-u)+.061
			_plane(v-X*span+Y*.026,v+X*span,v+X*.059+Y*.18,v-X*.025+Y*.198,
				Color("253e35"),Color("374c3f"))
			if j%2==0:
				for side in [-1.,1.]:
					_f(v.x+span*.563*side,v.y+.067,p.z+.011,.047,.051,GLINT)
	else:
		var p:=Vector3(x+.124,y-h*.246,z+.073)
		_f(p.x,p.y+.144,p.z,.373,.241,BOOT)
		_f(p.x,p.y+.088,p.z+.005,.275,.123,Color("57433c"))
		for i in 3:
			_f(p.x+.122+i*.068,p.y+.166,p.z+.006,.044,.281,
				Color("694334") if i!=1 else Color("a76942"))

func _skyline(x:float,y:float,z:float,w:float,h:float,tint:Color,id:Vector2i) -> void:
	var rim:=Color("7992aa").lerp(tint,.42)
	var foot:=y-h*.409
	for n in 5:
		var u:=x-w*.50+w*(n+.50)/5.
		var height:=h*(.26+.084*cos(1.82*u)+.057*sin(float(n*5-id.x)*.68))
		_f(u,foot+.5*height,z+.054,w*.199,height,_t(tint,.502),_t(rim,.634))
		if n==1 and id.x%3==0:
			_f(u,foot+height+.062,z+.057,.031,.127,_t(rim,.682))

func entrance(x:float,z:float) -> void:
	if not _near(x,z): return
	# Wet enamel catches the light of a single hooded fitting. A pool on
	# the shared steps follows the real treads, not a floating rectangle.
	var door:=Vector3(x,-4.389,z+.378)
	var tint:=Color("6c807e") if x>0. else Color("695b4e")
	_f(door.x,door.y,door.z,1.306,2.218,Color("26343d"))
	_f(door.x,door.y-.005,door.z+.013,1.206,2.123,_t(tint,.505),tint)
	for side:float in [-1.,1.]:
		var end:=door+X*(side*.608)+Z*.026
		_f(end.x,end.y,end.z,.053,2.15,_t(tint,.48),_t(tint,1.18))
		for j in 3:
			var p:=end-Y*(.854-.831*j)
			_f(p.x,p.y,p.z+.021,.072,.126,_t(SLATE,.87))
	var head:=door+Y*1.168+Z*.025
	_f(head.x,head.y,head.z,.432,.162,Color("644b35"))
	_f(head.x,head.y-.052,head.z+.024,.381,.097,Color("ffe5a0"))
	_f(head.x,head.y-.104,head.z+.028,.272,.058,Color("fff8ce"))
	# Fall-off over the cast-metal panel. Splitting at three heights avoids
	# turning the cone into a yellow warning stripe at normal viewing range.
	var tint_a:=Color("a37443").lerp(tint,.34)
	var tint_b:=_t(tint,.72)
	for i in 3:
		var s:=float(i)/3.
		var e:=float(i+1)/3.
		var p:=head-Y*(.145+.865*s)+Z*.013
		var q:=head-Y*(.145+.865*e)+Z*.013
		var a:=X*(.208+.324*s)
		var b:=X*(.208+.324*e)
		_plane(p-a,p+a,q+b,q-b,tint_a.lerp(tint_b,s),tint_a.lerp(tint_b,e))
	var stem:=door+Vector3(.34,-.057,.069)
	_stripe(stem-Y*.146-Z*.025,stem-Y*.168,.049,SLATE)
	_stripe(stem+Y*.151-Z*.025,stem+Y*.168,.049,SLATE)
	_stripe(stem-Y*.168,stem+Y*.168,.045,Color("bba584"))
	_f(door.x-.251,door.y+.057,door.z+.049,.235,.358,Color("383f42"))
	_f(door.x-.247,door.y+.056,door.z+.052,.192,.295,Color("adb1a6"))
	_f(door.x-.212,door.y-.023,door.z+.061,.105,.041,Color("526575"))
	for j in 3:
		_f(door.x-.268,door.y+.112-.041*j,door.z+.068,.142,.017,Color("756d64"))
	# Dark blue ceramic house number on the wall between stair and panel.
	var plate:=Vector3(x+.982,-3.603,z+.226)
	yard._prism(plate.x,plate.y,plate.z,.58,.421,.235,Color("314866"),PALE)
	_f(plate.x,plate.y,plate.z+.012,.529,.36,Color("b5bcb4"))
	_f(plate.x,plate.y,plate.z+.021,.493,.327,Color("183458"))
	var a:=plate+Vector3(-.109,.116,.039)
	_stripe(a-X*.061-Y*.046,a,.045,PALE)
	_stripe(a,a-Y*.24,.041,PALE)
	var b:=plate+Vector3(.059,.111,.039)
	_stripe(b-X*.056,b+X*.104,.047,PALE)
	_stripe(b+X*.088,b-Y*.233,.047,PALE)
	# Crunchy light caught on the stair noses and under the handrail.
	for i in 4:
		var p:=Vector3(x,-6.05+.139+.134*i,-22.11-.337*i)
		var warm:=Color("b89668").lerp(Color("8795a7"),.53-i*.113)
		var u:=X*(.747-.033*i)
		var v:=-Z*(.30 if i<3 else .672)
		_plane(p-u,p+u,p+u+v,p-u+v,Color("91a0ad"),warm)
		for j in 8:
			var mark:=p+X*(dice.randf()*.97-.57)-Z*dice.randf()*.29+Y*.005
			var x0:=X*(.065+.072*dice.randf())
			_plane(mark,mark+x0,mark+x0+Z*.029,mark+Z*.021,
				_t(warm,1.138),_t(warm,.816))

func washing(x:float,y:float,z:float,w:float,level:int,glazed:bool,has_rug:bool) -> void:
	if not _near(x,z):return
	var column:=roundi((x+18.75)/2.92)
	# One balcony is distinct from the otherwise interchangeable flats:
	# an old folded wool rug airing over the rail, and its braided fringe.
	if column==7 and level==2 and not glazed and not has_rug:
		_carpet(Vector3(x+.081,y+.896,z+1.022))
	if column==6 and level==3 and not glazed:
		_festoon(Vector3(x,y+1.719,z+.827),w)
	if column==12 and level==3 and not glazed:
		_linen(Vector3(x-.019,y+.889,z+1.022))
	# Run-off follows the leading edge of each slab.
	var low:=Vector3(x-w*.5+.036,y-.089,z+.978)
	for i in 3:
		var p:=low+X*dice.randf_range(.04,w-.297)
		var r:=.072+dice.randf()*.156
		_f(p.x,p.y+.02,p.z,r,.034,Color("795f53"),Color("978a77"))
		if i<1 and level!=1:
			_stripe(p,p-Y*dice.randf_range(.076,.199),.033,Color("b7c8cf"),.006)
	# Jagged frost at the lower edge of glazed upper frames.
	if glazed:
		for i in 5:
			var span:=w*.17
			var p:=Vector3(x-w*.441+i*span,y+.921,z+.948)
			var dy:=Y*(.027+.167*dice.randf())
			_plane(p,p+X*span,p+X*span+dy*.57,p+dy,Color("b9cad0"),Color("718698"))

func _carpet(c:Vector3)->void:
	var wool:=Color("842f27")
	var border:=Color("af7855")
	var gold:=Color("d4ae7c")
	var line:=Color("442f3b")
	var bottom:=c-Y*.769
	for i in 10:
		var s:float=(float(i)-5.)*.122
		var curve:=sin(float(i)*3.543+.172)
		var p:=c+X*s+Z*curve*.011
		var lower:=bottom+X*s-Y*curve*.017
		_plane(lower,lower+X*.122,p+X*.122,p,_t(wool,.75+curve*.08),_t(wool,.982+curve*.088))
		_plane(p,p+X*.122,p+X*.122-Z*.132,p-Z*.132,_t(wool,1.16),border)
		for j in 2:
			var u:=lower+X*(.036+.052*j)
			_stripe(u,u+Vector3(-.018,-.064-.036*absf(curve),.031),.022,gold,.013)
	var mid:=c-Y*.365+Z*.024
	for side:float in [-1.,1.]:
		_f(mid.x+side*.535,mid.y,mid.z,.061,.699,border)
		_f(mid.x+side*.478,mid.y,mid.z,.018,.697,line)
		_f(mid.x,mid.y+side*.291,mid.z+.006,1.125,.039,gold)
	for i in 3:
		var o:=mid+X*(i-1)*.321+Z*.012
		var dx:=X*.156
		var dy:=Y*.222
		_plane(o-dx,o-dy,o+dx,o+dy,gold,border)
		o+=Z*.007
		_plane(o-dx*.74,o-dy*.69,o+dx*.74,o+dy*.69,line,_t(wool,.714))
		o+=Z*.007
		_plane(o-dx*.35,o-dy*.32,o+dx*.35,o+dy*.32,gold,gold)

func _festoon(c:Vector3,width:float)->void:
	# A short domestic garland. No blinking lights or real light sources.
	var a:=c-X*width*.457
	_stripe(a-Y*.798,a,.028,SLATE)
	for j in range(1,13):
		var t:=float(j)/12.
		var b:=c+X*(t-.5)*width*.914-Y*(.14*sin(PI*t))
		_stripe(a,b,.017,SLATE)
		var stem:=Y*(.035+.026*sin(j*2.7))
		_stripe(b,b-stem,.013,SLATE)
		var bulb:=Color("ffce84") if j%3 else Color("ff9462")
		_f(b.x,b.y-stem.y-.022,b.z+.014,.049,.061,bulb,Color("fff3be"))
		a=b
	_stripe(a-Y*.798,a,.028,SLATE)

func _linen(c:Vector3) -> void:
	# Two pieces of laundry airing over a steel rail, not a second copy of
	# the red rug. Even in still air each has a different hem and folds.
	for j in 2:
		var x:=c+X*(-.51+.825*j)
		var cloth:=Color("d9d7c6") if not j else Color("567d74")
		var fall:=.682 if not j else .34
		var step:=.096 if not j else .061
		var prev:=x
		var last:=x-Y*fall
		for i in range(1,8):
			var t:=float(i)/7.
			var p:=x+X*step*i+Z*(.006*sin(i*2.41))
			var q:=p-Y*(fall+.021*cos(1.447*i))+.042*sin(2.813*i)*Z
			_plane(last,q,p,prev,_t(cloth,.665+.209*sin(t*4.44)),_t(cloth,1.007))
			_plane(prev,p,p-Z*.091,prev-Z*.091,cloth,_t(cloth,1.08))
			var side:=Z*.008
			var hem_a:=last.lerp(prev,.062)+side
			var hem_b:=q.lerp(p,.062)+side
			var band:=Color("804c49") if not j else PALE
			_plane(hem_a,hem_b,hem_b+Y*.037,hem_a+Y*.036,band,band)
			prev=p
			last=q
