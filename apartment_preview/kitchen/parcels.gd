extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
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
	c.box(root,Vector3(0,.14,0),Vector3(.34,.28,d*2),"kraft",.006)
	for s in [-1,1]:
		c.box(root,Vector3(0,.268,s*d),Vector3(.337,.023,.003),"fold",.001)
		c.box(root,Vector3(.169*s,.14,0),Vector3(.003,.277,.008),"fold")
		for t in [-1,1]:
			c.rod(root,Vector3(.17*s,.063,0),Vector3(.17*s,.004,d*t),.001,"fold")
		c.pipe(root,[Vector3(-.07,.26,d*s),Vector3(-.064,.35,.024*s),Vector3(-.043,.385,.009*s),
			Vector3(.043,.385,.009*s),Vector3(.064,.35,.024*s),Vector3(.07,.26,d*s)],.0045,"fold",8,true)
		var face:=Basis(Vector3.UP,PI if s<0 else 0.)
		c.box(root,Vector3(0,.101,d*s),Vector3(.338,.086,.003),"brand")
		c.box(root,Vector3(.085*s,.214,(d+.002)*s),Vector3(.072,.11,.002),"paper")
		for j in 10:
			c.box(root,Vector3(.083*s,.249-j*.008,(d+.0032)*s),Vector3(.054 if j%3 else .033,.002,.001),"ink")
		label(root,Vector3(0,.101,(d+.002)*s),title,.26,face)
	c.box(root,Vector3(0,.281,0),Vector3(.049,.003,2*d),"brand")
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

static func product(parent:Node3D,item:Dictionary) -> Node3D:
	var c:=materials()
	var id:String=item.id
	var size:=Orders.shape(id)
	var slot:=int(item.slot)
	var p:=Vector3((slot%3-1+(size.x-1)*.5)*.148,.779 if slot<6 else .514,.068-((slot/3)%2+(size.y-1)*.5)*.176)
	var root:=c.part(parent,"Parcel_"+str(slot),p,.014*sin(slot*4.3))
	var accent:="cf6532"
	for place in Orders.PLACES:
		if id in place.items: accent=place.accent
	c.swatch("brand",accent)
	var picture:="res://assets/delivery/"+id+".webp"
	var art:=ResourceLoader.exists(picture)
	if art: c.texture("art",load(picture),.56,0.,true)
	if id in Orders.PLACES[3].items or id in Orders.PLACES[5].items or id in ["ice","wine"]:
		c.swatch("can",{"orange":"ef6a17","berry":"aa1548","cherry":"941733","energy":"315aae","baltika":"267240","zhiguli":"dfaa42"}.get(id,"202234"),.32,.42)
		c.cyl(root,Vector3(0,.087,0),.033,.162,"can",32)
		for y in [.005,.169]:
			c.cyl(root,Vector3(0,y,0),.031,.009,"foil",32)
			c.loop(root,Vector3(0,y+.004,0),Vector2(.029,.029),Vector2(.0015,.0015),"foil")
		c.box(root,Vector3(0,.175,0),Vector3(.014,.003,.026),"foil",.001)
		c.cyl(root,Vector3(0,.044,0),.0332,.009,"brand")
		if art: c.card(root,Vector3(0,.101,.034),Vector2(.05,.074),"art")
	elif size.x==2:
		c.box(root,Vector3(0,.01,0),Vector3(.251,.02,.133),"ink",.006)
		for i in 8:
			var at:=Vector3((i%4-1.5)*.058,.039,(i/4-.5)*.058)
			c.box(root,at,Vector3(.052,.04,.052),"paper",.01)
			c.cyl(root,at+Vector3.UP*.021,.015,.003,"green" if i%2 else "fish")
			c.box(root,at+Vector3.UP*.024,Vector3(.051,.006,.02),"fish",.002)
		c.box(root,Vector3(0,.049,0),Vector3(.254,.065,.136),"lid",.009)
		c.box(root,Vector3(0,.05,0),Vector3(.029,.067,.138),"brand")
	else:
		var pizza:=size.x==3
		var small:bool=id in Orders.PLACES[4].items
		var w:=.317 if pizza else (.074 if small else .134)
		var h:=.045 if pizza else (.029 if small else .086)
		var depth:=.317 if pizza else .128
		c.box(root,Vector3(0,h*.5,0),Vector3(w,h,depth),"kraft" if not small else "paper",.004)
		c.box(root,Vector3(0,h*.78,0),Vector3(w+.003,h*.43,depth+.003),"paper",.003)
		c.box(root,Vector3(0,h*.46,0),Vector3(w+.004,.008,depth+.004),"brand",.002)
		if art: c.card(root,Vector3(0,h+.001,0),Vector2.ONE*w*.78,"art",Basis(Vector3.RIGHT,-PI*.5))
		label(root,Vector3(0,h*.77,depth*.5+.002),item.title,w*.84)
	c.bake()
	return root
