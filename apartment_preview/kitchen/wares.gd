## Small objects repeated in drawers, on open shelves and at the table.
## Contact patches are restricted to their support planes; no depth offset
## is added to the camera or player meshes.
extends RefCounted
const Paper=preload("res://apartment_preview/kitchen/paper.gd")
const Craft=preload("res://apartment_preview/kitchen/craft.gd")

static func set_palette(c:Craft):
	c.swatch("chalk","e8e2c9",.66)
	c.swatch("bone","f3ebcd",.30,.025)
	c.swatch("grout","928874",.74)
	c.swatch("join","534b3a",.78)
	c.swatch("inside","615748",.80)
	c.swatch("steel","9aa1a0",.39,.45)
	c.swatch("nickel","d5d5c9",.24,.57)
	c.swatch("iron","373736",.50,.24)
	c.swatch("black","232625",.48,.08)
	c.swatch("blackglass","2b302de5",.24,.18)
	c.swatch("brass","b6965b",.32,.45)
	c.swatch("patina","6b624b",.52,.23)
	c.swatch("wither","7b5c3e",.82)
	c.swatch("fadedblue","698599",.37)
	c.swatch("wine","843c30",.45)
	c.swatch("berry","a64940",.38)
	c.swatch("oat","b78a54",.67)
	c.swatch("mustard","dbad4e",.49)
	c.swatch("glaze","e9e9d8",.27)
	c.swatch("rose","bc7b64",.47)
	c.swatch("moss","626b44",.53)
	c.swatch("coffee","3c2317",.19)
	c.swatch("tea","7c4219",.16)
	c.swatch("towel","b6ae94",.83)
	c.swatch("salmon","cd7860",.60)
	c.swatch("tumbler","c0ddd555",.16,.11,0.,true)
	c.swatch("edge_glass","becbc3ab",.21,.06)
	c.swatch("newspaper","d7cdb0",.78)
	c.swatch("tea_ink","74613d",.81)
	c.swatch("foam","d2b347",.94)
	c.swatch("sponge","527359",.92)
	c.swatch("cloth_red","b75f47",.84)
	var shadow:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d:float=Vector2(x-31.5,y-31.5).length()/31.5
			shadow.set_pixel(x,y,Color(.11,.065,.037,.51*(1.-smoothstep(.31,.993,d))))
	shadow.generate_mipmaps()
	var contact:=c.texture("foot_shadow",ImageTexture.create_from_image(shadow))
	contact.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.render_priority=-1

static func shade(c:Craft,n:Node3D,p:Vector3,w:float,d:float):
	c.card(n,p+Vector3(0,.00048,0),Vector2(w,d),"foot_shadow",Basis(Vector3.RIGHT,-PI*.5))

static func cup(c:Craft,n:Node3D,p:Vector3,paint:String,stripe:String,yaw:float=0.,filled:bool=false):
	shade(c,n,p,.144,.139)
	var rot:=Basis(Vector3.UP,yaw)
	# Hollow ceramic cup, thickened base ring, rolled rim, bent handle.
	c.turned(n,p,[
		Vector2(0,.001),Vector2(.025,0),Vector2(.031,.003),Vector2(.0348,.040),
		Vector2(.035,.042),Vector2(.0359,.051),Vector2(.0365,.057),Vector2(.0381,.073),
		Vector2(.0386,.077),Vector2(.039,.080),Vector2(.0387,.0815),Vector2(.037,.082),
		Vector2(.035,.0815),Vector2(.034,.074),Vector2(.028,.011),Vector2(0,.01)],
		paint,24,{3:stripe,5:stripe,7:stripe})
	if filled:
		c.cyl(n,p+Vector3(0,.065,0),.0339,.002,"tea",24)
		c.loop(n,p+Vector3(0,.066,0),Vector2(.0324,.0324),Vector2(.001,.00058),"tea",24,5)
	var pts:=[]
	for i in 15:
		var t:=PI*i/14.
		pts.append(p+rot*Vector3(.030+.036*sin(t),.042+.025*cos(t),0))
	c.tube(n,pts,.0056,paint,10)

static func plate(c:Craft,n:Node3D,p:Vector3,r:float,ink:String):
	shade(c,n,p,r*2.9,r*2.65)
	c.turned(n,p,[Vector2(0,.002),Vector2(.61*r,0),Vector2(.64*r,.005),Vector2(r,.019),
		Vector2(r,.022),Vector2(.982*r,.023),Vector2(.92*r,.0228),Vector2(.89*r,.022),
		Vector2(.84*r,.0203),Vector2(.825*r,.0197),Vector2(.64*r,.010),Vector2(0,.009)],
		"glaze",30,{4:ink,5:ink,8:ink})

static func spoon(c:Craft,n:Node3D,p:Vector3,yaw:float=0.,tilt:float=0.):
	var rot:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt)
	c.egg(n,p+rot*Vector3(0,.004,.046),Vector3(.014,.0038,.024),"nickel",14,6,rot)
	c.box(n,p+rot*Vector3(0,.005,-.021),Vector3(.008,.0029,.094),"steel",.00125,rot)
	c.egg(n,p+rot*Vector3(0,.005,-.064),Vector3(.0061,.0017,.015),"nickel",10,5,rot)

static func drinking_glass(c:Craft,n:Node3D,p:Vector3,h:float=.105):
	shade(c,n,p,.128,.139)
	c.lathe(n,p,[Vector2(0,.001),Vector2(.024,.001),Vector2(.026,.005),Vector2(.034,h-.012)],"tumbler",14,Basis.IDENTITY,TAU,true)
	c.lathe(n,p,[Vector2(.034,h-.012),Vector2(.0345,h-.001),Vector2(.0332,h),Vector2(.031,h)],
		"edge_glass",24)
	c.cyl(n,p+Vector3(0,.006,0),.026,.004,"edge_glass",16)

static func tea_tin(c:Craft,n:Node3D,p:Vector3,paint:String,copy:String,r:float=.059):
	shade(c,n,p,r*3.1,r*2.84)
	c.lathe(n,p,[Vector2(0,0),Vector2(r,0),Vector2(r,.120),Vector2(r-.004,.124)],paint,18)
	c.cyl(n,p+Vector3(0,.115,0),r+.00085,.004,"butter",18)
	c.cyl(n,p+Vector3(0,.009,0),r+.00085,.004,"butter",18)
	c.cyl(n,p+Vector3(0,.129,0),r+.0017,.011,"brass",18)
	c.egg(n,p+Vector3(0,.135,0),Vector3(.017,.007,.017),"butter",12,5)
	if not copy.is_empty():
		c.box(n,p+Vector3(0,.064,r),Vector3(r*1.35,.043,.003),"note",.0014)
		Paper.flat(c,n,p+Vector3(0,.064,r+.0019),Vector2(r*1.34,.042),copy)

static func flower(c:Craft,n:Node3D,p:Vector3,r:float,ink:String,rot:Basis=Basis.IDENTITY):
	for j in 5:
		var turn:=rot*Basis(Vector3.BACK,TAU*j/5.)
		c.egg(n,p+turn*Vector3(0,r*.58,0),Vector3(.29*r,.42*r,.00075),ink,7,4,turn)
	c.egg(n,p+rot.z*.0007,Vector3(.32*r,.32*r,.0009),"mustard",9,4,rot)
