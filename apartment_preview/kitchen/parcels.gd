extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Meals=preload("res://apartment_preview/kitchen/meals.gd")
const Cans=preload("res://apartment_preview/kitchen/order_drinks.gd")
const Print=preload("res://apartment_preview/kitchen/print.gd")
static var prints:Dictionary={}
const Orders=preload("res://scripts/delivery/orders.gd")

static func materials() -> Craft:
	var c:=Craft.new()
	c.swatch("kraft","bc844e",.92)
	c.swatch("fold","905733",.89)
	c.swatch("paper","fff4d8",.86)
	c.swatch("ink","282530",.46)
	c.swatch("foil","c2c8ce",.26,.81)
	c.swatch("lid","e5faff48",.18)
	c.swatch("fish","ff8559")
	c.swatch("green","759b37")
	return c

static func bag(parent:Node3D,order:Dictionary) -> Node3D:
	var c:=materials()
	var root:=c.part(parent,"CourierBag")
	var title:String=order.get("place","Доставка")
	var accent:="e85534"
	for place in Orders.PLACES:
		if place.title==title: accent=place.accent
	c.swatch("brand",accent)
	# Square bottom accommodates a full pizza carton.
	var pizza:bool=Orders.shape(str(order.contents.keys()[0])).x==3
	var d:=.164 if pizza else .098
	# A hollow gusseted bag lets the order rise through the opening.
	c.box(root,Vector3(0,.004,0),Vector3(.34,.008,d*2),"fold",.002)
	c.box(root,Vector3(0,.01,0),Vector3(.332,.003,d*2-.006),"ink")
	for s in [-1,1]:
		c.box(root,Vector3(.168*s,.14,0),Vector3(.004,.28,d*2),"kraft",.001)
		c.box(root,Vector3(0,.14,s*(d-.002)),Vector3(.34,.28,.004),"kraft",.001)
		c.box(root,Vector3(0,.268,s*d),Vector3(.337,.023,.003),"fold",.001)
		c.box(root,Vector3(.169*s,.14,0),Vector3(.003,.277,.008),"fold")
		for t in [-1,1]:
			c.rod(root,Vector3(.17*s,.063,0),Vector3(.17*s,.004,d*t),.001,"fold")
		var strap:=c.part(root,"HandleFront" if s>0 else "HandleBack",Vector3(0,.26,d*s))
		c.pipe(strap,[Vector3(-.07,0,0),Vector3(-.064,.09,(.024-d)*s),Vector3(-.043,.125,(.009-d)*s),
			Vector3(.043,.125,(.009-d)*s),Vector3(.064,.09,(.024-d)*s),Vector3(.07,0,0)],.0045,"fold",8,true)
		var face:=Basis(Vector3.UP,PI if s<0 else 0.)
		c.box(root,Vector3(0,.101,d*s),Vector3(.338,.086,.003),"brand")
		c.box(root,Vector3(.085*s,.214,(d+.002)*s),Vector3(.072,.11,.002),"paper")
		for j in 10:
			c.box(root,Vector3(.083*s,.249-j*.008,(d+.0032)*s),Vector3(.054 if j%3 else .033,.002,.001),"ink")
		label(root,Vector3(0,.101,(d+.002)*s),title,.26,face)
	var seal:=c.part(root,"Seal")
	c.box(seal,Vector3(0,.281,0),Vector3(.049,.003,2*d),"brand")
	c.bake()
	return root

static func label(parent:Node3D,p:Vector3,title:String,width:float,frame:=Basis.IDENTITY):
	var tag:=Label3D.new()
	tag.text=title
	tag.font_size=48
	tag.outline_size=0
	tag.modulate=Color("281d1b")
	tag.pixel_size=width/maxf(220.,title.length()*30.)
	tag.transform=Transform3D(frame,p)
	parent.add_child(tag)

static func placement(item:Dictionary) -> Transform3D:
	var slot:=int(item.slot)
	if Orders.on_door(slot):
		var x:=(2-(slot-Orders.SHELF_CAPACITY))*.080
		return Transform3D(Basis(Vector3.UP,PI+.68),Vector3(x,1.073,.190))
	var size:=Orders.shape(item.id)
	var height:=1.044 if slot>=12 else (.779 if slot<6 else .514)
	var pos:=Vector3((slot%3-1+(size.x-1)*.5)*.148,height,.068-((slot/3)%2+(size.y-1)*.5)*.176)
	return Transform3D(Basis(Vector3.UP,.014*sin(slot*4.3)),pos)

static func product(parent:Node3D,item:Dictionary) -> Node3D:
	var c:=materials()
	var id:String=item.id
	var size:=Orders.shape(id)
	var root:=c.part(parent,"Parcel_"+str(item.slot))
	root.transform=placement(item)
	var accent:="cf6532"
	for place in Orders.PLACES:
		if id in place.items: accent=place.accent
	c.swatch("brand",accent)
	if Orders.use_label(id)=="Выпить":
		Cans.build(c,root,id)
	elif size.x==2:
		_tray(c,root,item)
	elif id in Orders.PLACES[4].items:
		c.box(root,Vector3(0,.0145,0),Vector3(.074,.029,.128),"paper",.003)
		c.box(root,Vector3(0,.011,0),Vector3(.075,.006,.129),"brand")
		var picture:="res://assets/delivery/"+id+".webp"
		if ResourceLoader.exists(picture):
			c.texture("art",load(picture),.56,0.,true)
			c.card(root,Vector3(0,.03,0),Vector2(.065,.09),"art",Basis(Vector3.RIGHT,-PI*.5))
	else:
		_carton(c,root,item,size.x==3)
	c.bake()
	return root

static func _tray(c:Craft,n:Node3D,item:Dictionary):
	Meals.prepare(c)
	c.swatch("tray","16191b",.25,.12)
	c.swatch("rim","343433",.27,.1)
	c.swatch("lid","bdd8ec19",.25)
	c.swatch("seal","b92329",.67)
	c.box(n,Vector3(0,.009,0),Vector3(.243,.018,.128),"tray",.008)
	c.box(n,Vector3(0,.017,0),Vector3(.254,.006,.136),"rim",.003)
	c.box(n,Vector3(0,.02,0),Vector3(.245,.003,.128),"ink",.001)
	for i in Orders.portions(item)*2:
		Meals.roll(c,n,Vector3((i%4-1.5)*.058,.039,(i/4-.5)*.057),item.id,false)
	c.box(n,Vector3(0,.046,0),Vector3(.253,.055,.134),"lid",.009,Basis.IDENTITY,3)
	for s in [-1,1]:
		c.rod(n,Vector3(-.113,.073,s*.057),Vector3(.113,.073,s*.057),.0008,"lid")
		c.box(n,Vector3(.032,.047,s*.067),Vector3(.018,.056,.001),"seal")
	c.box(n,Vector3(.032,.074,0),Vector3(.018,.001,.135),"seal")
	for i in 4:
		c.box(n,Vector3(.032,.0747,-.02+i*.012),Vector3(.007,.0004,.007),"paper",0.,Basis(Vector3.UP,PI*.25))

static func _carton(c:Craft,n:Node3D,item:Dictionary,pizza:bool):
	var w:=.317 if pizza else .134
	var h:=.045 if pizza else .094
	var accent:String={"burger":"df4920","chicken":"27734b","special":"342b25","double":"d78a11","cheesy":"ec8216","cheese":"d99813","dodo":"156345"}.get(item.id,"c1291d")
	c.swatch("print",accent,.81)
	c.swatch("board","edd4a3",.87)
	c.box(n,Vector3(0,h*.36,0),Vector3(w-.006,h*.72,w-.006),"kraft",.004)
	c.box(n,Vector3(0,h*.76,0),Vector3(w,h*.48,w),"board",.003)
	c.box(n,Vector3(0,h*.5,0),Vector3(w+.001,.003,w+.001),"fold",.001)
	c.box(n,Vector3(0,.009,0),Vector3(w-.005,.012,w-.005),"print",.002)
	for side in [-1,1]:
		c.box(n,Vector3(side*w*.477,h*.765,w*.501),Vector3(.009,h*.38,.0008),"print")
		for i in 3:
			c.box(n,Vector3(side*w*.501,h*.76,(i-1)*.025),Vector3(.001,.005,.012),"fold",.0004)
	c.box(n,Vector3(0,h*.48,w*.504),Vector3(.032,h*.25,.001),"print",.0004)
	label(n,Vector3(0,h*.79,w*.504),item.title,minf(w*.75,.085 if pizza else .111))
	if not prints.has(item.id):
		var ink:="#"+accent
		var art:='<svg width="512" height="512" xmlns="http://www.w3.org/2000/svg"><rect width="512" height="512" fill="#efd5a2"/>'
		for i in 16:
			for j in 2:
				art+='<path d="M%d %dh16v16h-16Z M%d %dh16v16h-16Z" fill="%s"/>'%[32*i+16*j,16*j,32*i+16*j,496-16*j,ink]
		art+='<circle cx="256" cy="228" r="151" fill="'+ink+'"/><circle cx="256" cy="228" r="140" fill="none" stroke="#ffe8b7" stroke-width="3"/>'
		if pizza:
			art+='<path d="M163 164Q256 104 349 164L256 338Z" fill="#ffe2a3"/><path d="M158 156Q256 89 354 156" stroke="#fff0bc" stroke-width="18" stroke-linecap="round" fill="none"/>'
			for p in [Vector2(224,195),Vector2(278,217),Vector2(250,260),Vector2(283,169)]:
				art+='<circle cx="%d" cy="%d" r="15" fill="%s"/>'%[p.x,p.y,ink]
		else:
			art+='<path d="M152 213C152 114 360 114 360 213ZM152 276H360Q354 314 323 314H189Q158 314 152 276Z" fill="#ffe9bc"/><path d="M160 240H226L258 256 289 240H352" fill="none" stroke="#ffe9bc" stroke-width="22" stroke-linecap="round"/>'
			for i in 5: art+='<circle cx="%d" cy="%d" r="5" fill="%s"/>'%[195+i*29,183-(i%2)*14,ink]
		art+=Print.ink(str(item.title).to_upper(),66,410,380,34,accent,1.9)
		prints[item.id]=c.svg("top",art+"</svg>",.85)
	c.materials.top=prints[item.id]
	c.card(n,Vector3(0,h+.0003,0),Vector2.ONE*(w-.005),"top",Basis(Vector3.RIGHT,-PI*.5))

static func portion(parent:Node3D,id:String) -> Node3D:
	var c:=materials()
	var root:=c.part(parent,"Serving")
	Meals.prepare(c)
	if id in Orders.PLACES[1].items:
		Meals.pizza(c,root,id)
	elif id in Orders.PLACES[2].items:
		for x in [-.026,.026]:
			var piece:=c.part(root,"First" if x<0 else "Second",Vector3(x,0,0))
			Meals.roll(c,piece,Vector3.ZERO,id,true)
		c.box(root,Vector3(0,-.021,0),Vector3(.11,.006,.059),"ink",.002)
	else:
		Meals.burger(c,root,id)
	c.bake()
	return root
