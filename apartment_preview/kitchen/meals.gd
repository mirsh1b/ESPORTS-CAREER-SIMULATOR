extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Food=preload("res://apartment_preview/kitchen/ingredients.gdshader")
const Orders=preload("res://scripts/delivery/orders.gd")
static var surfaces:Dictionary={}

static func prepare(c:Craft):
	if surfaces.is_empty():
		for row in [
			["brioche","ee9b40","a13d16",.59,1.36],["crumb","f2be78","b96c2c",.86,1.8],
			["crust","f8af51","6d250e",.6,1.25],["beef","733518","260c06",.56,2.9],
			["chicken","f2a02f","913709",.75,2.4],["rice","fff7e2","d4bc98",.46,2.7],
			["salmon","ff9759","e44220",.35,1.2],["roe","ff8a15","d83c05",.37,3.8],
			["mozz","ffe895","cd5d14",.40,1.22],["pepperoni","d9401d","7e120b",.38,1.6],
			["lettuce","a7cb43","427019",.5,1.5],["pickle","b1ba4a","4b661d",.35,1.6]]:
			var mat:=ShaderMaterial.new()
			mat.shader=Food
			mat.set_shader_parameter("base_color",Color(row[1]))
			mat.set_shader_parameter("toast",Color(row[2]))
			mat.set_shader_parameter("matte",row[3])
			mat.set_shader_parameter("grain",row[4])
			surfaces[row[0]]=mat
	c.materials.merge(surfaces,true)
	c.swatch("cheddar","ffac18",.33)
	c.swatch("nori","192418",.45)
	c.swatch("tomato","d92b11",.27)
	c.swatch("onion","b45b83",.39)
	c.swatch("cream","ffe9ba",.38)
	c.swatch("glaze","63210b",.26)
	c.swatch("bacon","a54022",.38)

static func burger(c:Craft,n:Node3D,id:String):
	var double:=id=="double"
	var h:=.012 if double else 0.
	c.turned(n,Vector3(0,-h,0),[Vector2(0,-.041),Vector2(.044,-.041),Vector2(.054,-.038),
		Vector2(.057,-.032),Vector2(.057,-.024),Vector2(.055,-.022),Vector2(0,-.022)],"crumb",40)
	for layer in (2 if double else 1):
		var y:=-.012-h+.021*layer
		var meat:="chicken" if id=="chicken" else "beef"
		c.egg(n,Vector3(0,y,0),Vector3(.060,.013,.059),meat,28,10)
		for j in 35:
			var a:=TAU*j/35.
			c.egg(n,Vector3(.054*sin(a),y+.001*cos(8*a),.053*cos(a)),Vector3(.006+.001*sin(j*3.3),.005,.006),meat,7,5)
		if id!="chicken":
			# The corners of a softened square droop past the patty.
			var center:=Vector3(0,y+.012,0)
			for j in 48:
				var edge:=[]
				for k:int in [j,j+1]:
					var a:=TAU*k/48.+layer*.29
					var r:=.049/maxf(absf(sin(a-layer*.29)),absf(cos(a-layer*.29)))
					edge.append(center+Vector3(sin(a)*r,-maxf(0.,r-.053)*.92,cos(a)*r))
				c.triangle(n,center,edge[0],edge[1],"cheddar")
				c.rod(n,edge[0],edge[1],.0014,"cheddar",5)
	var y:=h+.005
	if double:
		for i in 5:
			var at:=Vector3(.032*cos(i*1.257),y,.032*sin(i*1.257))
			c.cyl(n,at,.019,.005,"pickle",22)
			c.loop(n,at,Vector2(.019,.019),Vector2(.001,.0026),"nori")
	else:
		if id!="burger":
			c.cyl(n,Vector3(0,y,0),.056,.008,"tomato",36)
		for i in 34:
			var a:=TAU*i/34.
			var leaf:=Vector3(.051*cos(a),y+.007+.003*cos(9*a),.051*sin(a))
			c.egg(n,leaf,Vector3(.015,.002,.013),"lettuce",9,5,Basis.from_euler(Vector3(.38*sin(7*a),-a,.28*cos(5*a))))
		if id=="special":
			for i in 3:
				c.loop(n,Vector3(.025*sin(i*2.),.018,.025*cos(i*2.)),Vector2(.035,.032),Vector2(.003,.003),"onion")
	var top:=Vector3(0,y+(.006 if double else .014),0)
	c.cyl(n,top,.054,.005,"cream",32)
	c.turned(n,top,[Vector2(0,0),Vector2(.052,0),Vector2(.057,.003),Vector2(.058,.008),
		Vector2(.055,.016),Vector2(.045,.023),Vector2(.032,.028),Vector2(.015,.031),Vector2(0,.032)],"brioche",48)
	# Sauce beads left by the last squeeze of the crown.
	for i in 17:
		var angle:=i*TAU/17.
		var drop:=.003+.004*pow(sin(4.7*i),4.)
		c.egg(n,top+Vector3(.053*sin(angle),-.002,.053*cos(angle)),Vector3(.007,drop,.006),"cream" if id!="special" else "glaze",10,6)
	for i in 68:
		var r:=.052*sqrt((i+.5)/68.)
		var a:=i*2.39996
		var pos:=Vector3(r*cos(a),.0326-.0135*pow(r/.052,2.4),r*sin(a))
		c.egg(n,top+pos,Vector3(.0011,.00072,.0021),"cream",7,4,Basis.from_euler(Vector3(.22*sin(a),a*4.3,.19*cos(a))))

static func pizza(c:Craft,n:Node3D,id:String):
	var tip:=Vector3(0,0,.079)
	for j in 16:
		var a:=tip+Basis(Vector3.UP,(j-8)*PI/64.)*Vector3.FORWARD*.15
		var b:=tip+Basis(Vector3.UP,(j-7)*PI/64.)*Vector3.FORWARD*.15
		var down:=Vector3.DOWN*.009
		c.triangle(n,tip,a,b,"mozz")
		c.triangle(n,tip+down,b+down,a+down,"crumb")
		c.rod(n,a,b,.0115+.001*sin(j*1.4),"crust",12)
		if j in [0,15]:
			var edge:=a if j==0 else b
			c.quad(n,tip,edge,edge+down,tip+down,"crumb")
			c.rod(n,tip,edge,.0017,"tomato" if id!="cheese" else "cheddar")
	# Blistered crust and toasted cheese bubbles.
	for i in 18:
		var angle:=(i-8.5)*PI/78.
		var center:=tip+Basis(Vector3.UP,angle)*Vector3.FORWARD*.15
		c.egg(n,center+Vector3.UP*(.009+.002*sin(i)),Vector3(.004,.0026,.004),"crumb" if i%4 else "glaze",8,5)
	for i in 24:
		var d:=.032+.1*sqrt(i/24.)
		c.egg(n,tip+Vector3(.32*d*sin(i*2.39),.002,-d),Vector3(.003,.0015,.004),"cheddar" if i%5 else "crust",7,4)
	for j in 30:
		var d:=.033+.098*sqrt((j+.2)/30.)
		var at:=tip+Vector3(.28*d*sin(j*2.4),.0008,-d)
		c.egg(n,at,Vector3(.008,.002,.009),"mozz",8,5)
		if id=="cheese":
			c.egg(n,at+Vector3.UP*.002,Vector3(.004,.002,.006),["cream","cheddar","glaze" if j%7==0 else "mozz"][j%3],7,4)
		elif id=="dodo" and j%2==0:
			c.box(n,at+Vector3.UP*.004,Vector3(.011,.005,.014),["bacon","lettuce","cream"][j%3],.002,Basis(Vector3.UP,j))
		elif id=="cheesy" and j%3==0:
			c.box(n,at+Vector3.UP*.004,Vector3(.012,.008,.014),"chicken",.003,Basis(Vector3.UP,j))
	if id=="pizza":
		for at in [Vector3(.022,.004,-.034),Vector3(-.021,.004,-.036),Vector3(.002,.004,.002)]:
			c.cyl(n,at,.016,.003,"pepperoni",28)
			for j in 13:
				var r:=.013*sqrt(j/13.)
				c.egg(n,at+Vector3(r*sin(j*2.4),.0016,r*cos(j*2.4)),Vector3(.001,.0004,.0008),"crumb",5,3)
	if id=="cheesy":
		var sauce:=[]
		for j in 40:
			sauce.append(Vector3((.034-j*.0007)*sin(j*.69),.009,-.05+j*.00245))
		c.pipe(n,sauce,.002,"cheddar",7)

static func roll(c:Craft,n:Node3D,at:Vector3,id:String,detail:bool):
	var salmon:=id in ["rolls","baked"]
	c.box(n,at,Vector3(.045,.034,.045),"rice" if id!="california" else "roe",.012,Basis.IDENTITY,3)
	c.cyl(n,at+Vector3.UP*.017,.015,.0016,"nori",22)
	c.cyl(n,at+Vector3.UP*.018,.013,.0015,"paper",22)
	c.box(n,at+Vector3(.005,.019,.002),Vector3(.01,.004,.014),"pickle",.001)
	c.egg(n,at+Vector3(-.005,.019,-.001),Vector3(.007,.003,.009),"salmon" if salmon else "cream")
	if salmon:
		for j in 2:
			var side:=1 if j else -1
			c.box(n,at+Vector3(0,0,side*.022),Vector3(.041,.032,.004),"salmon",.002)
			for k in 4:
				c.box(n,at+Vector3(-.016+.009*k,0,side*.0241),Vector3(.001,.031,.0004),"cream",0.,Basis(Vector3.BACK,-.24))
	if detail:
		for j in 58:
			var a:=j*2.39996
			var edge:=.022/maxf(absf(sin(a)),absf(cos(a)))
			if salmon and absf(cos(a))>.72: continue
			var pos:=Vector3(edge*sin(a),.024*sin(j*5.2)*.5,edge*cos(a))
			c.egg(n,at+pos,Vector3(.0017,.002,.0016),"roe" if id=="california" else ("nori" if id=="sesame" and j%2 else "rice"),6,4,Basis(Vector3.BACK,a))
	if id=="baked":
		c.egg(n,at+Vector3.UP*.019,Vector3(.022,.009,.022),"mozz",16,8)
		for j in [-1,0,1]:
			c.rod(n,at+Vector3(-.017,.026,j*.009),at+Vector3(.017,.026,j*.009+.003),.0015,"glaze")
	for j in (42 if detail else 14):
		var a:=j*2.4
		var r:=.014+.006*sin(j*.47)
		var p:=at+Vector3(r*sin(a),.017,r*cos(a))
		c.egg(n,p,Vector3(.0011,.001,.002),("nori" if j%3 else "cream") if id=="sesame" else ("roe" if id=="california" else "rice"),6,4,Basis(Vector3.UP,a))
