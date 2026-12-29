## Cotton batiste with a lace hem in shallow gathers; real window and
## radiator belong to the apartment shell. Direct light passes the drapes.
extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const W=preload("res://apartment_preview/kitchen/wares.gd")
var c:Craft
var n:Node3D
var cloth:Node3D
var flush_left:=false

func build(parent:Node3D,craft:Craft):
	c=craft
	n=c.part(parent,"Sill")
	cloth=c.part(n,"Lace")
	_surface()
	var tier:StringName=parent.get_parent().get_meta("tier_id",&"starter")
	match tier:
		&"high":
			_bonsai(Vector3(5.288,.846,.106))
		&"middle":
			# Linen folds cover only the roller housing. The blind still travels behind them.
			for j in 4:
				c.box(cloth,Vector3(5.30,2.273-j*.055,.184+j*.009),Vector3(1.686,.08,.019),"cotton",.008)
			for i in 3:
				var p:=Vector3(4.884+.445*i,.846,.103)
				_pot(p,.062,.107,"pot_saucer")
				for j in 32:
					var a:=j*2.39
					var end:=p+Vector3(.048*sin(a),.218+.055*sin(j*1.35),.048*cos(a))
					c.rod(n,p+Vector3.UP*.096,end,.0019,"branch",5)
					_leaf(end,a,.076,.022,.042,"leaf" if j%2 else "leaf_tip")
		_:
			_pole()
			for s in [-1,1]:_panel(s)
			_top()
			_geranium(Vector3(4.899,.846,.094))
			_sprouts(Vector3(5.493,.846,.096))

func finish():
	for part in cloth.get_children():
		if part is MeshInstance3D:
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _surface():
	c.swatch("terracotta","b96c46",.77)
	c.swatch("pot_saucer","90523a",.78)
	c.swatch("soil","483729",.92)
	c.swatch("branch","67713f",.77)
	c.swatch("leaf","517347",.74,0.,0.,true)
	c.swatch("leaf_tip","6c9352",.75,0.,0.,true)
	c.swatch("chive","7aa953",.72,0.,0.,true)
	c.swatch("green_stem","92ae55",.71,0.,0.,true)
	c.swatch("petal","bf3a32",.67,0.,0.,true)
	c.swatch("petal2","d9604c",.62,0.,0.,true)
	c.swatch("roots","bd9152",.72)
	c.swatch("water","a3c4b272",.23,.04)
	c.swatch("thread_cord","cec0a3",.82)
	# Delicate open pattern. Printed in one tile, repeated continuously
	# around each gather by assigning UVs to the curved cloth itself.
	var s:="""<svg width="384" height="384" xmlns="http://www.w3.org/2000/svg">
	<rect x="0" y="0" width="384" height="384" fill="#eee7d2" fill-opacity=".29"/>"""
	for i in 48:
		s+='<path d="M%d 0V384M0 %dH384" fill="none" stroke="#f9f4e3" stroke-opacity=".38" stroke-width="2"/>'%[i*8,i*8]
	s+='<path d="M0 192 192 0 384 192 192 384ZM16 192 192 16 368 192 192 368Z" fill="none" stroke="#fcf5e1" stroke-opacity=".67" stroke-width="5"/>'
	for i in 8:
		s+='<path transform="rotate(%d 192 192)" d="M192 182 Q167 134 192 104 Q217 134 192 182Z M192 92 Q173 75 192 57 Q211 75 192 92Z" stroke="#f8efd6" stroke-width="5" fill="#f3e8cd" fill-opacity=".45"/>'%(45*i)
	s+='<circle cx="192" cy="192" r="17" fill="#faf2db" stroke="#eedbbc" stroke-width="4"/>'
	s+='</svg>'
	var lace:=c.svg("lace",s,.84)
	lace.cull_mode=BaseMaterial3D.CULL_DISABLED
	lace.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	lace.albedo_color=Color(1.,.992,.96,.80)
	var border:StandardMaterial3D=c.materials["curtain"].duplicate()
	border.cull_mode=BaseMaterial3D.CULL_DISABLED
	c.materials["hem"]=border

func _pole():
	c.rod(n,Vector3(4.378 if flush_left else 4.298,2.322,.191),Vector3(6.309,2.322,.191),.014,"oak",16)
	for side in [-1,1]:
		var x:float=5.30+side*.923
		c.rod(n,Vector3(x,2.322,0),Vector3(x,2.322,.191),.012,"patina",10)
		c.rod(n,Vector3(x,2.322,.0),Vector3(x,2.322,.019),.027,"brass",10)
		if not flush_left or side>0:
			c.egg(n,Vector3(x+side*.101,2.322,.191),Vector3(.034,.025,.025),"cherry",16,8)
		for i in 11:
			var px:float=5.30+side*(.936-.0432*i)
			c.rod(n,Vector3(px-.003,2.322,.191),Vector3(px+.003,2.322,.191),.019,"brass",10)
			c.box(n,Vector3(px,2.296,.191),Vector3(.009,.044,.008),"butter",.002)

func _sheet_point(side:int,t:float,v:float) -> Vector3:
	# Sill is ≤.140 deep. Minimum z=.162, leaving a gap for air.
	var taper:=sin(v*PI*.88)
	var gathered:=pow(maxf(0.,sin(PI*smoothstep(.20,1.08,v))),2.)
	var width:=.464-.172*taper-.124*gathered
	var outer:=.929-.023*v
	var x:=5.30+side*(outer-t*width)
	var z:=.212+(.028-.007*gathered)*sin(t*TAU*6.+.42*v)+.009*cos(t*TAU*2.+3.7*v)
	var y:=2.294-v*(1.412+.018*sin(PI*t)+.014*cos(t*TAU*9.))
	return Vector3(x,y,z)

func _panel(side:int):
	const NW:=54
	const NH:=10
	for i in NW:
		var u:=float(i)/NW
		var u1:=float(i+1)/NW
		for j in NH:
			var v:=float(j)/NH
			var v1:=float(j+1)/NH
			var a:=_sheet_point(side,u,v1)
			var b:=_sheet_point(side,u1,v1)
			var d:=_sheet_point(side,u,v)
			var e:=_sheet_point(side,u1,v)
			c.quad(cloth,a,b,e,d,"lace",Rect2(u*4.,v*9.,(u1-u)*4.,(v1-v)*9.))
			if j==NH-1:
				c.quad(cloth,a-Vector3(0,.007,0),b-Vector3(0,.007,0),b+Vector3(0,.007,0),a+Vector3(0,.007,0),"hem")
			if i==NW-1:
				c.quad(cloth,b,b-Vector3(.008*side,0,0),e-Vector3(.008*side,0,0),e,"hem")
		# Woven tape at the tie point.
		var at:=_sheet_point(side,u,.646)+Vector3(0,0,.014)
		var to:=_sheet_point(side,u1,.646)+Vector3(0,0,.014)
		c.quad(cloth,at,to,to+Vector3(0,.034,0),at+Vector3(0,.034,0),"hem")
	var knot:=_sheet_point(side,.42,.646)+Vector3(0,.016,.045)
	if ProjectSettings.get_setting("apartment/curtain_level",2)!=1:
		_ribbon(knot,side)
		return
	c.egg(cloth,knot,Vector3(.024,.022,.021),"thread_cord",10,6)
	for s in [-1,1]:
		var twist:=Basis(Vector3.BACK,s*.52)
		c.egg(cloth,knot+Vector3(.041*s,.012,0),Vector3(.046,.016,.009),"thread_cord",9,5,twist)
		c.rod(cloth,knot,knot+Vector3(.028*s,-.14+.025*s,.014),.006,"thread_cord",7)

# On the new blind the old lace panels are held well out of the way
# of the pull-chain. The two open loops are folded strips of cotton.
func _ribbon(at:Vector3,side:int):
	for s:float in [-1.,1.]:
		var sign_side:=s*side
		var length:=.054+.005*sign_side
		var skew:=.014+.008*sign_side
		for loop:bool in [true,false]:
			var a:Vector3
			var b:Vector3
			for i in 17:
				var t:=float(i)/16.
				var p:Vector3
				var w:Vector3
				if loop:
					var f:=sin(t*PI)
					p=at+Vector3(s*(.007+length*f),skew*f+.007*cos(PI*t),.001+.0115*cos(PI*t))
					w=Vector3(-s*.22,.95,.18-.35*f)*(.0075+.006*f)
				else:
					var fall:=.128-.022*s
					p=at+Vector3(s*(.005+.032*t+.009*sin(t*4.)),-fall*t,.017*sin(t*PI)+.008*t)
					w=Vector3(.96,.27*s,.42*sin(t*6.+s))*(.010+.002*t)
					if i==16:
						w.y+=.004*s
				var d:=p-w
				var e:=p+w
				if i>0:
					c.quad(cloth,a,b,e,d,"hem",Rect2(0.,(i-1)/16.,1.,.0625))
				a=d
				b=e
	c.egg(cloth,at,Vector3(.016,.017,.015),"thread_cord",12,7,Basis(Vector3.BACK,.13*side))
	for i in [-1,1]:
		var top:=at+Vector3(i*.005,.012,.008)
		c.pipe(cloth,[top,at+Vector3(i*.006,0.,.014),at+Vector3(i*.004,-.012,.009)],.0015,"thread_cord",5)

func _top():
	const NC:=112
	for i in NC:
		var u:=float(i)/NC
		var f:=float(i+1)/NC
		var a:=Vector3(4.39+u*1.82,2.186-.042*sin(u*PI*7.),.255+.015*cos(u*TAU*23.))
		var b:=Vector3(4.39+f*1.82,2.186-.042*sin(f*PI*7.),.255+.015*cos(f*TAU*23.))
		var d:=Vector3(a.x,2.291,a.z)
		var e:=Vector3(b.x,2.291,b.z)
		c.quad(cloth,a,b,e,d,"lace",Rect2(u*13,0,(f-u)*13,1.))
		c.quad(cloth,a,b,b+Vector3(0,.009,0),a+Vector3(0,.009,0),"hem")
		c.quad(cloth,d,e,e+Vector3(0,.016,0),d+Vector3(0,.016,0),"hem")
	for i in 9:
		c.box(cloth,Vector3(4.912+i*.0968,2.302,.226),Vector3(.012,.036,.035),"thread_cord",.004)

func _pot(p:Vector3,r:float,h:float,ink:String):
	W.shade(c,n,p,minf(r*2.7,.135),.115)
	c.lathe(n,p,[Vector2(0,.001),Vector2(r*.92,0),Vector2(r,.009),Vector2(r,.016),Vector2(r*.90,.014),Vector2(r*.84,.006),Vector2(0,.006)],"pot_saucer",18)
	c.lathe(n,p,[Vector2(r*.69,.006),Vector2(r*.96,h*.82),Vector2(r,h*.84),Vector2(r,h),Vector2(r*.91,h),Vector2(r*.89,.84*h)],ink,22)
	c.cyl(n,p+Vector3(0,h*.905,0),r*.9,.008,"soil",22)

func _fold(point:Vector3) -> Vector3:
	# Leaves press out sideways along the narrow sill, remaining clear of
	# both old glazing and the travelling blackout hem.
	point.z=.095+.046*tanh((point.z-.095)/.047)
	return point

func _leaf(p:Vector3,angle:float,length:float,width:float,elevation:float,ink:String):
	# A folded leaf with a real central vein; no planes endlessly facing camera.
	var rot:=Basis(Vector3.UP,angle)
	var peak:=_fold(p+rot*Vector3(0,elevation*.53+.008,length*.55))
	var end:=_fold(p+rot*Vector3(0,elevation,length))
	var base:=_fold(p+rot*Vector3(0,elevation*.10,length*.15))
	for side in [-1,1]:
		var a:=_fold(p+rot*Vector3(side*width*.75,elevation*.32,length*.32))
		var b:=_fold(p+rot*Vector3(side*width,elevation*.48,length*.57))
		var d:=_fold(p+rot*Vector3(side*width*.73,elevation*.70,length*.82))
		c.quad(n,base,a,b,peak,ink)
		c.quad(n,peak,b,d,end,ink)
	c.rod(n,p,peak,.0014,"branch",5)
	c.rod(n,peak,end,.00084,"leaf_tip",5)

func _geranium(p:Vector3):
	_pot(p,.049,.105,"terracotta")
	for i in 13:
		var g:=i*2.398
		var length:=.092+.021*sin(1.43*i)
		var home:=p+Vector3(.019*sin(g),.099,.02*cos(g))
		var up:=home+Vector3(.022*sin(g),.062+.024*cos(i*.96),.022*cos(g))
		c.rod(n,home,up,.0025,"branch",7)
		_leaf(up,g,length,.034,.033+.038*sin(1.94*i),"leaf" if i%2 else "leaf_tip")
	for i in 3:
		var end:=p+Vector3(-.062+.059*i,.268+.051*sin(2.07*i),.002+.012*cos(i*2.))
		c.rod(n,p+Vector3(0,.099,0),end,.0031,"branch",7)
		for j in 8:
			var t:=j*TAU/8.
			var rot:=Basis(Vector3.UP,t)*Basis(Vector3.RIGHT,-.49)
			var bloom:=end+rot*Vector3(0,.007,.023)
			for k in 4:
				var b:=rot*Basis(Vector3.BACK,k*PI*.5+t)
				c.egg(n,bloom+b*Vector3(0,.007,0),Vector3(.007,.009,.002),"petal2" if (k+j)%3==0 else "petal",6,4,b)
			c.egg(n,bloom+rot*Vector3(0,.002,.003),Vector3.ONE*.004,"mustard",6,4)

func _sprouts(p:Vector3):
	W.shade(c,n,p,.128,.116)
	c.lathe(n,p,[Vector2(0,.001),Vector2(.044,.001),Vector2(.046,.008),Vector2(.046,.101),Vector2(.04,.119),Vector2(.04,.127)],"tumbler",20)
	c.cyl(n,p+Vector3(0,.05,0),.044,.088,"water",18)
	c.lathe(n,p,[Vector2(.039,.121),Vector2(.043,.124),Vector2(.043,.129),Vector2(.039,.129)],"edge_glass",20)
	c.egg(n,p+Vector3(0,.128,0),Vector3(.039,.046,.039),"roots",16,10)
	for i in 12:
		var g:=TAU*i/12.
		var start:=p+Vector3(.012*sin(g),.149,.014*cos(g))
		c.rod(n,start,start+Vector3(.026*sin(g),.118+.064*cos(i*1.91),.017*cos(g)),.0047,"chive" if i%2 else "green_stem",6,.00097)
		var foot:=p+Vector3(.017*sin(g),.111,.016*cos(g))
		c.rod(n,foot,foot-Vector3(.009,.072+.013*cos(g),.009*sin(g)),.00091,"thread",5)

func _cutting(p:Vector3):
	_pot(p,.044,.077,"sage_lid")
	for i in 10:
		var g:=2.399*i
		_leaf(p+Vector3(0,.067+.004*i,0),g,.051+.011*sin(2.9*i),.019,.044+.026*cos(i),"leaf" if i%2==0 else "leaf_tip")

func _bonsai(p:Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7334
	c.swatch("bonsai_bark","594637",.83)
	c.swatch("bonsai_ridge","80634a",.78)
	c.swatch("bonsai_rim","b8894b",.28,.67)
	c.swatch("celadon","335658",.22,.13)
	c.swatch("moss_green","66733c",.91)
	for i in 4:
		var hue: String = ["274a34","4b713b","729842","a2b95c"][i]
		var mat := c.swatch("canopy"+str(i),hue,.64,0.,0.,true)
		mat.backlight_enabled = true
		mat.backlight = Color(hue)*.32
	W.shade(c,n,p,.214,.18)
	c.turned(n,p,[Vector2(.065,0),Vector2(.071,.006),Vector2(.07,.012),
		Vector2(.079,.014),Vector2(.095,.038),Vector2(.095,.055),Vector2(.101,.059),
		Vector2(.101,.066),Vector2(.089,.066),Vector2(.082,.045)],"celadon",40,{1:"bonsai_rim",6:"bonsai_rim"})
	c.cyl(n,p+Vector3.UP*.054,.084,.013,"soil",32)
	for i in 43:
		var a := i*2.399
		var r := .075*sqrt(float(i)/43.)
		c.egg(n,p+Vector3(r*cos(a),.062,r*sin(a)),Vector3(.016,.006+rng.randf()*.007,.013),"moss_green",7,4)
	var path := [p+Vector3.UP*.057,p+Vector3(.022,.082,.01),p+Vector3(.043,.109,.012),
		p+Vector3(.047,.132,.007),p+Vector3(.034,.151,0),p+Vector3(-.023,.18,-.007),
		p+Vector3(-.043,.203,-.009),p+Vector3(-.037,.229,-.004),p+Vector3(.013,.269,.006),
		p+Vector3(.032,.293,.01),p+Vector3(.031,.319,.003),p+Vector3(-.018,.359,0),p+Vector3(-.009,.405,0)]
	var radii := [.032,.025,.022,.021,.019,.018,.016,.014,.013,.012,.009,.006,.003]
	c.tube(n,path,.02,"bonsai_bark",14,radii)
	for i in 8:
		var radial := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/8.)
		var root := p+radial*.062+Vector3.UP*.062
		c.tube(n,[path[1],root.lerp(path[0],.46)+Vector3.UP*.014,root],.01,"bonsai_bark",6,[.014,.009,.002])
		var ridge := []
		for j in 8:
			ridge.append(path[j]+radial.rotated(Vector3.UP,.21*j)*float(radii[j]))
		c.tube(n,ridge,.0013,"bonsai_ridge",4)
	var tips := [Vector3(.141,.206,.014),Vector3(-.148,.237,.015),
		Vector3(-.019,.263,.047),Vector3(.105,.307,-.014),
		Vector3(-.11,.335,-.009),Vector3(.035,.372,.042),Vector3(-.023,.421,.003)]
	for i in tips.size():
		var limb: Vector3 = path[[4,6,7,8,9,10,11][i]]
		var crown: Vector3 = p+tips[i]
		var elbow := limb.lerp(crown,.62)-Vector3.UP*.024
		c.tube(n,[limb,elbow,crown],.009,"bonsai_bark",7,[.009,.005,.002])
		_twigs(rng,elbow,crown,.076 if i<2 else .063)

func _twigs(rng: RandomNumberGenerator, elbow: Vector3, crown: Vector3, spread: float) -> void:
	# A flattened crown, open below. Each short shoot carries a fan of
	# folded leaves with brighter new growth towards its tip.
	for j in 22:
		var a := j*2.399
		var r := spread*sqrt(j/22.)
		var twig := crown+Vector3(cos(a)*r,.028-r*.5+rng.randf_range(-.008,.008),sin(a)*r*.67)
		var fork := elbow.lerp(twig,.73)-Vector3.UP*.006
		c.tube(n,[elbow,fork,twig],.002,"bonsai_bark",4,[.003,.0015,.0006])
		for k in 12:
			var node := fork.lerp(twig,.46+.049*k)
			var axis := Vector3.BACK.rotated(Vector3.UP,a+k*2.4)
			var w := axis.cross(Vector3.UP)*rng.randf_range(.004,.008)
			var tip := node+axis*rng.randf_range(.013,.025)+Vector3.UP*rng.randf_range(.001,.019)
			var mid := node.lerp(tip,.52)
			var ink := "canopy"+str(clampi(int((twig.y-crown.y)*39.+k*.21+rng.randf()),0,3))
			var vein := mid+Vector3.UP*.003
			c.quad(n,node,mid-w,tip,vein,ink)
			c.quad(n,node,vein,tip,mid+w,ink)
