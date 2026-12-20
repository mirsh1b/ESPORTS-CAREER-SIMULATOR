extends RefCounted
## Compact late-model cars for the view down from the third storey.
## Only folded steel, glass and built-up snow at the distance visible in play.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const WHITE := Color("dee5e9")
const SNOW := Color("e2e8ed")
const GREY := Color("8795a7")
const METAL := Color("677686")
const GLASS := Color("384854")
const TIRE := Color("20282b")
const DARK := Color("161f27")
const HEAD := Color("d8cfa8")
const RED := Color("ac3526")
const YELLOW := Color("d98c3f")
var canvas: RefCounted
var model: Transform3D
var paint:Color
var frost := .55
var cabin := 1.40
var rear := -1.32
var nose := 1.00
var roof_a := -.87
var roof_b := .41
var wagon := false

func build(batch:RefCounted) -> void:
	canvas=batch
	# Different stances and wear. Leave both approaches to the staircase
	# clear, as well as a space for the birch at the right of the pearl car.
	_car(-16.42,-15.24,-.05,Color("968877"),1.,.51,0)
	_car(-11.84,-15.15,PI+.06,Color("9d5346"),1.03,.86,1)
	_car(-3.89,-15.21,.082,Color("35697c"),.91,.54,2)
	_car(.74,-15.18,PI-.049,Color("b8bbae"),.975,.80,0)
	_car(10.47,-15.13,.027,Color("813d37"),1.,.31,1)
	_car(15.87,-15.21,-.135+PI,Color("4e5e70"),.925,.58,2)
	_car(20.37,-15.20,.14,Color("34655d"),.93,.75,0)

func _cast(c:Color,t:float) -> Color:
	return Color(c.r*t,c.g*t,c.b*t)

func _plane(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color,top:=Color.TRANSPARENT) -> void:
	if top.a > .1:
		canvas._fade(model*a,model*b,model*c,model*d,col,top)
	else:
		canvas._q(model*a,model*b,model*c,model*d,col)

func _rod(a:Vector3,b:Vector3,w:float,col:Color) -> void:
	canvas._rod(model*a,model*b,w,col)

func _side(x:float,y:float,z:float,w:float,h:float,col:Color) -> void:
	var p := Vector3(x,y,z)
	var a := X*w*.5
	var b := Y*h*.5
	_plane(p-a-b,p+a-b,p+a+b,p-a+b,col)

func _end(x:float,y:float,z:float,w:float,h:float,col:Color) -> void:
	var p := Vector3(x,y,z)
	var a := Z*w*.5
	var b := Y*h*.5
	_plane(p-a-b,p+a-b,p+a+b,p-a+b,col)

func _car(cx:float,cz:float,yaw:float,tone:Color,scale_by:float,snow:float,mode:int) -> void:
	paint=tone
	frost=snow
	wagon=mode==1
	cabin=1.48 if wagon else (1.39 if mode==2 else 1.42)
	rear=-1.935 if wagon else (-1.83 if mode==2 else -1.52)
	nose=1.21 if mode==2 else 1.04
	roof_a=-1.803 if wagon else (-1.26 if mode==2 else -.991)
	roof_b=.379 if mode==2 else .482
	var long_scale := scale_by*(.899 if mode==2 else 1.)
	model=Transform3D(Basis(Y,yaw)*Basis.from_scale(Vector3(long_scale,scale_by,scale_by)),
		Vector3(cx,-6.011,cz))
	canvas._patch(cx,cz,2.50*long_scale,1.14*scale_by,.010,Color("364653"),Color("c2d0db"),.015,.38,16)
	canvas._patch(cx,cz,2.19*long_scale,.94*scale_by,.008,Color("202e38"),Color("617789"),.027,.28,14)
	# Body rails and short chamfers on bonnet and boot.
	var sections := [
		Vector4(-2.024,.696,.352,.742),Vector4(-1.986,.763,.293,.810),
		Vector4(-1.753,.789,.238,.839),Vector4(-1.32,.81,.206,.851),
		Vector4(-.18,.812,.184,.846),Vector4(1.11,.805,.20,.826),
		Vector4(1.59,.787,.239,.793),Vector4(1.988,.745,.269,.734),
		Vector4(2.072,.684,.334,.681)]
	for j in sections.size()-1:
		var p:Vector4=sections[j]
		var q:Vector4=sections[j+1]
		for s: float in [-1.,1.]:
			var a := Vector3(p.x,p.z,s*(p.y-.055))
			var b := Vector3(q.x,q.z,s*(q.y-.055))
			var c := Vector3(q.x,.50,s*q.y)
			var d := Vector3(p.x,.50,s*p.y)
			var e := Vector3(p.x,p.w,s*(p.y-.034))
			var f := Vector3(q.x,q.w,s*(q.y-.034))
			_plane(a,b,c,d,_cast(paint,.46),_cast(paint,.79))
			_plane(d,c,f,e,_cast(paint,.74),_cast(paint,1.09))
			_plane(d-Y*.074,c-Y*.074,c-Y*.031,d-Y*.031,DARK)
			_rod(d-Y*.022,c-Y*.022,.022,METAL)
			if p.x<rear or q.x>nose:
				var hoar := paint.lerp(SNOW,minf(1.,snow+.095))
				_plane(e,f,Vector3(q.x,q.w+.023,.0),Vector3(p.x,p.w+.023,.0),
					paint.lerp(SNOW,snow*.62),hoar)
	# Front, rear fascias and bumpers.
	_end(-2.025,.548,0.,1.40,.404,_cast(paint,.65))
	_end(2.073,.507,0.,1.369,.36,_cast(paint,.78))
	_end(2.079,.579,0.,.757,.171,DARK)
	for i in 4:
		_end(2.084,.531+i*.031,0.,.704,.012,METAL)
	for s:float in [-1.,1.]:
		var cap := -2.046 if s<0. else 2.094
		_end(cap,.339,.0,1.504,.117,TIRE)
		_end(cap+s*.009,.371,.0,1.476,.023,GREY)
		_end(cap+s*.017,.452,.0,.502,.098,WHITE)
		for j in 4:
			_end(cap+s*.023,.454,-.125+j*.072,.03,.044,METAL)
		var h := .649 if s<0. else .576
		for u:float in [-1.,1.]:
			_end(cap+s*.010,h,.544*u,.284,.145,RED if s<0. else HEAD)
			_end(cap+s*.016,h,.658*u,.065,.114,YELLOW)
	_cabin()
	for s:float in [-1.,1.]:
		_wheel(-1.286,s)
		_wheel(1.338,s)
		_details(s)
		_dirt(s)
	# Small piles at the side of the tyres break the perfect footprint.
	for u:float in [-1.,1.]:
		var p := model*Vector3(1.29*u,0,.873 if cos(yaw)>0. else -.873)
		if snow>.45:
			canvas._patch(p.x,p.z,.405,.157,.058*snow,WHITE,GREY,.021,.58,9)

func _cabin() -> void:
	var top := _cast(paint,1.07).lerp(SNOW,frost+.096)
	var window := GLASS.lerp(GREY,.19*frost)
	var lo := Vector3(rear,.842,.765)
	var hi := Vector3(roof_a,cabin,.609)
	var rf := Vector3(roof_b,cabin,.607)
	var hood := Vector3(nose,.825,.755)
	var back := Vector3(-2.036 if wagon else -1.985,.826,.717)
	for side:float in [-1.,1.]:
		var signum := Vector3(1.,1.,side)
		var a := lo*signum
		var b := hi*signum
		var c := rf*signum
		var d := hood*signum
		var glass_color := window.lerp(GREY,.13+.07*side)
		# Leave an actual offset between the rubber seals and glass. They can
		# otherwise shimmer on a 16-bit depth buffer at the oblique window.
		var recess:=Z*side*.0135
		_side_reflection(a-recess,d-recess,c-recess,b-recess,side,window,glass_color)
		_plane(a,b,b-recess,a-recess,METAL)
		_plane(d,c,c-recess,d-recess,DARK)
		_plane(a,d,d-recess,a-recess,METAL)
		_plane(b,c,c-recess,b-recess,DARK)
		# Side window frames, door mullions and triangular rear quarter light.
		_plane(a,b,b+X*.095,a+X*.114,paint)
		_plane(d,c,c-X*.069,d-X*.084,paint)
		_plane(a,d,d.lerp(c,.08),a.lerp(b,.078),METAL)
		_plane(b,c,c.lerp(d,.119),b.lerp(a,.119),paint.lerp(SNOW,.34*frost))
		for pos:float in [-.088,-.997]:
			if pos < roof_a+.08: continue
			var sill := Vector3(pos,.829,.764*side)
			var upper := Vector3(pos-.06,cabin,.619*side)
			_plane(sill-X*.053,sill+X*.044,upper+X*.044,upper-X*.053,_cast(paint,.78))
			_rod(sill+X*.036,upper+X*.036,.018,METAL)
		# Slim reflection under the snowy gutter and a little de-iced patch.
		_plane(b.lerp(a,.156),c.lerp(d,.156),c.lerp(d,.185),b.lerp(a,.213),GREY)
		if wagon:
			_rod(back*signum,hi*signum,.085,paint)
			_rod(Vector3(-1.65,cabin+.093,.47*side),Vector3(.34,cabin+.093,.47*side),.034,METAL)
			for xx in [-1.56,.277]:
				_rod(Vector3(xx,cabin,.47*side),Vector3(xx,cabin+.109,.47*side),.039,METAL)
		# Soft snow cap on the roof, with irregular thinning towards the gutters.
		var e := Vector3(roof_a-.019,cabin+.014,.632*side)
		var f := Vector3(roof_b+.013,cabin+.016,.64*side)
		var g := Vector3(roof_b-.013,cabin+.045+.036*frost,0.)
		var h := Vector3(roof_a+.028,cabin+.043+.039*frost,0.)
		_plane(b,c,f,e,_cast(paint,.82),top)
		_plane(e,f,g,h,top,top.lerp(SNOW,.734))
		_plane(b,e,h,Vector3(roof_a,cabin,0.),METAL,top)
		_plane(c,f,g,Vector3(roof_b,cabin,0.),METAL,top)
		# Thin shed residue where a driver swept snow off the roof.
		for j in 3:
			var lx:=lerpf(roof_a,roof_b,.23+.282*j)
			var band:=Vector3(lx,cabin+.019,.63*side)
			_rod(band-X*.171,band-X*.084+Y*.006,.025,GREY.lerp(top,.69))
			_rod(band-X*.082+Y*.006,band+X*.105,.028,top)
	# Rear and front glass volumes. Not an opaque cube floating on the chassis.
	for is_front in [false,true]:
		var a := hood if is_front else lo
		var b := rf if is_front else hi
		var ra := Vector3(a.x,a.y,-a.z)
		var rb := Vector3(b.x,b.y,-b.z)
		var outward := X*(.007 if is_front else -.007)
		_screen_reflection(a,ra,rb,b,is_front,window)
		for screen_side:float in [-1.,1.]:
			var hi_top:Vector3=b if screen_side>0 else rb
			var lo_edge:Vector3=a if screen_side>0 else ra
			var rim:=Z*.052*screen_side
			_plane(lo_edge+outward,hi_top+outward,hi_top-rim+outward,lo_edge-rim+outward,paint)
		# White de-icing lines slope with the front or rear screen.
		if not is_front:
			for n in 5:
				var slip:=outward*1.14
				var v:=.24+n*.117
				_rod(a.lerp(b,v)+slip-Z*.08,ra.lerp(rb,v)+slip+Z*.08,.008,_cast(GREY,.69))
		var len := .085 if is_front else .113
		var scuff := .02+.20*maxf(0.,frost-.3)
		_plane(a+outward,ra+outward,ra.lerp(rb,scuff)+outward,a.lerp(b,scuff+.025)+outward,GREY,WHITE)
		_plane(b+outward,rb+outward,rb.lerp(ra,len)+outward,b.lerp(a,len)+outward,top,top.lerp(GREY,.32))
		if is_front:
			for j in 2:
				var point := a.lerp(ra,.43*j+.054)+outward*1.6+Y*.051
				_rod(point,point-Z*.494+Y*.017,.024,DARK)

func _details(side:float) -> void:
	var tone := _cast(paint,.57)
	for x:float in [-.90,-.062,.823]:
		_rod(Vector3(x,.26,.795*side),Vector3(x,.48,.819*side),.014,tone)
		_rod(Vector3(x,.48,.819*side),Vector3(x,.821,.79*side),.014,tone)
	for k in 2:
		var x := -.754+.856*k
		_side(x,.727,.793*side,.166,.037,TIRE)
		_side(x,.738,.797*side,.135,.021,GREY)
	_side(.797,.611,.79*side,.056,.028,YELLOW)
	var mirror := Vector3(.805,.943,.902*side)
	_rod(mirror,Vector3(.761,.839,.736*side),.032,TIRE)
	_side(mirror.x,mirror.y,mirror.z,.151,.093,_cast(paint,.73))
	_side(mirror.x,mirror.y+.043,mirror.z,.148,.026,GREY)
	_plane(mirror-X*.07+Y*.05,mirror+X*.077+Y*.05,
		mirror+X*.083+Y*.054-Z*side*.108,mirror-X*.072+Y*.054-Z*side*.108,WHITE)
	for cap in [-1.,1.]:
		var x := -1.964 if cap<0. else 1.997
		_side(x,.621,.759*side,.138,.101,RED if cap<0. else YELLOW)
		_side(x,.354,.775*side,.201,.117,TIRE)

func _wheel(x:float,side:float) -> void:
	var o := Vector3(x,.286,.816*side)
	const SEG := 15
	for j in SEG:
		var angle := TAU*j/SEG
		var a := X*cos(angle)+Y*sin(angle)
		var b := X*cos(angle+TAU/SEG)+Y*sin(angle+TAU/SEG)
		var zz := Z*.008*side
		_plane(o+a*.291,o+b*.291,o+b*.180,o+a*.180,TIRE,DARK)
		_plane(o+a*.291,o+b*.291,o+b*.291-zz*19,o+a*.291-zz*19,DARK)
		_plane(o+a*.177+zz,o+b*.177+zz,o+b*.007+zz,o+a*.007+zz,
			GREY if j%3 else METAL,METAL)
		if j<8:
			_plane(o+a*.295+zz,o+b*.295+zz,o+b*.347+zz,o+a*.347+zz,
				DARK,_cast(paint,.65))
			_plane(o+a*.347+zz,o+b*.347+zz,o+b*.359+zz,o+a*.359+zz,
				_cast(paint,1.14),paint)
		if j%3==0:
			_rod(o+zz*2+a*.064,o+zz*2+a*.143,.023,GLASS)
		_plane(o+zz*2.18+a*.175,o+zz*2.18+b*.175,o+zz*2.18+b*.146,o+zz*2.18+a*.146,
			METAL,_cast(GREY,1.12-.24*sin(angle)))
		_plane(o+zz*2.20+a*.071,o+zz*2.20+b*.071,o+zz*2.20+b*.015,o+zz*2.20+a*.015,DARK,GREY)



# The car occupies a few dozen pixels at the window. Paint the sky and the
# shadow of the opposing high-rise directly onto the recessed glass. The
# changing profile is generated from cabin size, direction and snow burden.
func _side_reflection(a: Vector3,d: Vector3,c: Vector3,b: Vector3,
		side:float,dark:Color,bright:Color) -> void:
	var bands:=[.0,.13,.43,.464,.69,.877,1.]
	var day:=bright.lerp(WHITE,.28+.13*frost)
	var street:=dark.lerp(DARK,.63)
	var hues:=[dark,street,dark.lerp(DARK,.26),dark.lerp(day,.19),
		bright.lerp(day,.28),day,bright]
	var oldp:=a
	var oldq:=d
	for j in range(1,bands.size()):
		var h:float=bands[j]
		var slope:=.012+.087*sin(frost*8.34+side)
		slope*=sin(h*PI)
		var p:=a.lerp(b,h-slope)
		var q:=d.lerp(c,h+slope)
		_plane(oldp,oldq,q,p,hues[j-1],hues[j])
		oldp=p
		oldq=q
	var rim:=Z*side*.006
	# Headrest silhouettes are kept beneath the brighter patch of sky.
	for k in 2:
		var x:float=-.648+k*.917
		if x<roof_a+.23: continue
		var shade:=DARK.lerp(GLASS,.3)
		var u:=(x-a.x)/(d.x-a.x)
		var v:=(x-.024-b.x)/(c.x-b.x)
		var foot:=a.lerp(d,u)+rim
		var tip:=b.lerp(c,v)+rim
		var anchor:=foot.lerp(tip,.073)
		var middle:=foot.lerp(tip,.215)-X*.032
		var fin:=foot.lerp(tip,.425-.04*k)-X*.049
		_plane(anchor-X*.149,anchor+X*.078,middle+X*.051,middle-X*.112,shade,shade)
		_plane(middle-X*.092,middle+X*.046,fin+X*.036,fin-X*.072,shade,GLASS)
	# Faint asymmetrical shear in the reflection, not a pure gloss strip.
	for corner:float in [.19,.61,.812]:
		var ratio:=corner+.048*sin(corner*11.+frost*12.)
		var bot:=a.lerp(d,ratio-.074)+rim
		var top:=b.lerp(c,ratio)+rim
		var cleave:=bot.lerp(top,.56)
		var glint:=bot.lerp(top,.829)
		_plane(cleave,cleave+X*.035,glint+X*.051,glint,bright,day.lerp(SNOW,.08))
	# Keep the rear quarter and front seals parallel with the actual glass.
	_plane(a,d,d.lerp(c,.08),a.lerp(b,.078),METAL,METAL.lerp(dark,.6))

func _screen_reflection(a:Vector3,d:Vector3,c:Vector3,b:Vector3,
		is_front:bool,base:Color) -> void:
	var rim:=X*(.004 if is_front else -.004)
	var sky:=GREY.lerp(WHITE,.31*frost)
	var shade:=base.lerp(DARK,.41)
	var h:=.28+.22*frost
	var left:=a.lerp(b,h)
	var right:=d.lerp(c,h+.08)
	_plane(a,d,right,left,shade,base)
	var p:=a.lerp(b,h+.023)
	var q:=d.lerp(c,h+.10)
	_plane(left,right,q,p,base,base.lerp(sky,.47))
	_plane(p,q,c,b,base.lerp(sky,.47),sky)
	# A broken rim of old snow under the rubber seal.
	for j in 17:
		var t:=float(j)/17.
		var u:=float(j+1)/17.
		var height:float=.073+frost*.062+sin(t*16.76)*.022+cos(t*43.52)*.021
		var threshold:=.13 if is_front else .108
		if height<threshold: continue
		var foot:=a.lerp(d,t)+rim*3.
		var next:=a.lerp(d,u)+rim*3.
		var t_top:=b.lerp(c,t)+rim*3.
		var n_top:=b.lerp(c,u)+rim*3.
		_plane(foot.lerp(t_top,threshold*.6),next.lerp(n_top,threshold*.6),
				next.lerp(n_top,height-.026),foot.lerp(t_top,height),SNOW,WHITE.lerp(GREY,.07))

func _dirt(side:float) -> void:
	# Greying snow, dried salt and splash patterns along sill and rear arch.
	var seeds:=RandomNumberGenerator.new()
	seeds.seed=8192+roundi(frost*130.)+int(side+1.)*417
	var edge:=paint.lerp(Color("84827c"),.57)
	var shadow:=paint.lerp(Color("4c4a4b"),.55)
	for j in 26:
		var x:=seeds.randf_range(-.869,.836)
		var y:=seeds.randf_range(.255,.419)
		var v:=clampf(1.-absf(x+.229)/1.44,.0,1.)
		var z:=side*(.761+v*.008+(y-.198)*.18)
		var p:=Vector3(x,y,z)
		var dx:=X*seeds.randf_range(.028,.181)
		var rise:=seeds.randf_range(.012,.036)
		var dy:=(Y+Z*.19*side)*rise
		var tint:=shadow.lerp(edge,seeds.randf())
		_plane(p,p+dx,p+dx*.87+dy*.43,p+dy,tint,_cast(tint,.86))
	for xx:float in [-1.286,1.338]:
		var o:=Vector3(xx,.286,.829*side)
		for j in 8:
			var a:=.08+PI*j/8.5
			var b:=a+seeds.randf_range(.044,.276)
			var u:=X*cos(a)+Y*sin(a)
			var v:=X*cos(b)+Y*sin(b)
			var r0:=.340+seeds.randf_range(-.018,.007)
			var tone:=edge.lerp(WHITE,.52*frost*seeds.randf())
			_plane(o+u*r0,o+v*r0,o+v*.353,o+u*.36,shadow,tone)
		# Short icicles hanging behind rear mudguard, not over the tire.
		var sink:=o-X*.359-Y*.053-Z*.017*side
		_plane(sink,sink+X*.068,sink+X*.058-Y*.082,sink+X*.019-Y*.109,shadow,GREY)
		for j in 3:
			var start:=sink+X*.016*j-Y*.08
			var end:=start-Y*(.046+.024*frost+.025*sin(float(j)*1.48))
			_plane(start-X*.008,start+X*.008,end+X*.001,end-X*.001,GREY,WHITE)
