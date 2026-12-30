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
	var d:=.164 if Orders.shape(str(order.contents.keys()[0])).x==3 else .098
	c.swatch("film","badfe914",.21)
	c.swatch("seam","ffedc5",.80)
	c.swatch("cord","f5d399",.93)
	c.box(root,Vector3(0,.006,0),Vector3(.34,.012,d*2),"fold",.003)
	c.box(root,Vector3(0,.013,0),Vector3(.33,.002,d*2-.01),"paper")
	for sign_x in [-1,1]:
		var x:float=.168*sign_x
		c.box(root,Vector3(x,.14,0),Vector3(.004,.28,d*2),"kraft",.002)
		c.box(root,Vector3(x*1.012,.143,0),Vector3(.002,.271,.007),"fold")
		for side in [-1,1]:
			c.rod(root,Vector3(x*1.012,.072,0),Vector3(x*1.012,.005,d*side),.001,"fold")
		for j in 17:
			c.box(root,Vector3(x*1.015,.026+.014*j,.008),Vector3(.001,.007,.001),"seam")
	for side in [-1,1]:
		var face:=Basis(Vector3.UP,PI if side<0 else 0.)
		var z:float=d*side
		# Reinforced kraft frame with a clear panel on each face.
		c.box(root,Vector3(0,.138,z),Vector3(.323,.222,.001),"film")
		for edge in [-1,1]:
			c.box(root,Vector3(.163*edge,.14,z),Vector3(.014,.28,.004),"kraft",.001)
			c.box(root,Vector3(.156*edge,.14,z+.002*side),Vector3(.002,.22,.001),"seam")
		c.box(root,Vector3(0,.016,z),Vector3(.34,.032,.005),"brand",.001)
		c.box(root,Vector3(0,.263,z),Vector3(.34,.034,.005),"kraft",.001)
		for y in [.032,.246,.278]:
			c.box(root,Vector3(0,y,z+.003*side),Vector3(.34,.002,.001),"seam")
		label(root,Vector3(0,.016,z+.003*side),title,minf(.164,.014*title.length()),face)
		# Die-cut handle mounts and a twisted cotton grip.
		var strap:=c.part(root,"HandleFront" if side>0 else "HandleBack",Vector3(0,.26,z))
		for edge in [-1,1]:
			var center:=Vector3(.07*edge,.264,z+.003*side)
			c.box(root,center,Vector3(.034,.024,.002),"fold",.002)
			c.cyl(root,center+Vector3.BACK*.002*side,.008,.003,"foil",20,Basis(Vector3.RIGHT,PI*.5))
			c.cyl(root,center+Vector3.BACK*.004*side,.005,.002,"ink",16,Basis(Vector3.RIGHT,PI*.5))
		c.pipe(strap,[Vector3(-.07,0,0),Vector3(-.068,.038,-d*.28*side),Vector3(-.059,.104,(.016-d)*side),
			Vector3(-.043,.125,(.009-d)*side),Vector3(.043,.125,(.009-d)*side),
			Vector3(.059,.104,(.016-d)*side),Vector3(.068,.038,-d*.28*side),Vector3(.07,0,0)],.005,"cord",10,true)
		for j in 19:
			c.cyl(strap,Vector3((j-9)*.004,.125,(.009-d)*side),.0056,.0014,"fold",10,Basis(Vector3.BACK,1.36))
	var seal:=c.part(root,"Seal")
	c.box(seal,Vector3(-.122,.281,0),Vector3(.036,.002,2*d),"brand")
	for j in 9:
		c.box(seal,Vector3(-.122,.2822,.004*j-.016),Vector3(.022,.0004,.001 if j%3 else .002),"ink")
	c.bake()
	_pack(c.part(root,"Contents"),order,d)
	if order.has("bag"):
		seal.hide()
		root.get_node("HandleFront").rotation.x=2.64
		root.get_node("HandleBack").rotation.x=-2.64
	return root

# A single front-facing layer keeps even a 4 × 9 order countable.
# Share baked meshes between duplicates, never the interactive opener.
static func _pack(contents:Node3D,order:Dictionary,depth:float):
	var remaining:Dictionary=order.get("bag",order.contents)
	var ids:Array[String]=[]
	for id in remaining:
		for i in int(remaining[id]): ids.append(id)
	if ids.is_empty(): return
	var prototypes:Dictionary={}
	var extent:=Vector3.ZERO
	for id in remaining:
		if int(remaining[id])<1: continue
		var model:=product(contents,{"id":id,"slot":0,"title":Orders.receipt_title(order,id)})
		if model.has_meta("beverage"): model.remove_meta("beverage")
		model.transform=Transform3D.IDENTITY
		var wrapper:=Node3D.new()
		contents.add_child(wrapper)
		model.reparent(wrapper,false)
		var dims:=Vector3(.138,.106,.138)
		var tilt:=.96
		if Orders.use_label(id)=="Выпить":
			dims=Vector3(.071,.249 if Orders.alcohol(id) and id not in ["baltika","zhiguli"] else .168,.071)
			tilt=0.
		elif Orders.shape(id).x==3:
			dims=Vector3(.32,.048,.32)
			tilt=1.22
		elif Orders.shape(id).x==2:
			dims=Vector3(.256,.077,.139)
			tilt=1.06
		elif id in Orders.PLACES[4].items:
			dims=Vector3(.078,.032,.132)
			tilt=1.27
		model.rotation.x=tilt
		model.position=-model.basis.y*dims.y*.5
		extent=extent.max(Vector3(dims.x,dims.y*cos(tilt)+dims.z*sin(tilt),dims.z*cos(tilt)+dims.y*sin(tilt)))
		wrapper.set_meta("product_id",id)
		prototypes[id]=wrapper
	var columns:=1
	var fit:=0.
	for cols in range(1,ids.size()+1):
		var rows:=ceili(float(ids.size())/cols)
		var scale_fit:=minf(.304/(cols*extent.x),.208/(rows*extent.y))
		if scale_fit>fit:
			fit=scale_fit
			columns=cols
	fit=minf(1.,minf(fit,(2.*depth-.014)/extent.z))
	var rows:=ceili(float(ids.size())/columns)
	# Folded separators hold the stacked packs in their individual cells.
	var insert:=materials()
	var dividers:=insert.part(contents.get_parent(),"Dividers")
	for row in rows:
		var y:=.034+row*extent.y*fit
		insert.box(dividers,Vector3(0,y,0),Vector3(.326,.002,depth*1.95),"kraft",.0007)
		insert.box(dividers,Vector3(0,y-.001,depth*.97),Vector3(.326,.004,.002),"fold")
	insert.bake()
	var originals:Dictionary={}
	for i in ids.size():
		var id:=ids[i]
		var piece:Node3D=prototypes[id]
		if originals.has(id):
			piece=piece.duplicate(0)
			contents.add_child(piece)
		originals[id]=true
		piece.name="Packed_"+str(i)
		piece.set_meta("product_id",id)
		piece.scale=Vector3.ONE*fit
		var row:=i/columns
		var width:=mini(columns,ids.size()-row*columns)
		piece.position=Vector3((i%columns-(width-1)*.5)*.308/columns,.036+(rows-row-.5)*extent.y*fit,0)
		contents.move_child(piece,i)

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
	if size.x==3:
		var slice_mesh:=root.get_node("Slice0/Craft")
		for i in range(1,Orders.portions(item)*2):
			root.get_node("Slice"+str(i)).add_child(slice_mesh.duplicate(0))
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
		var piece:=c.part(n,"Roll"+str(i),Vector3((i%4-1.5)*.058,.039,(i/4-.5)*.057),.065*sin(i*2.7))
		Meals.roll(c,piece,Vector3.ZERO,item.id,true)
	for side in [-1,1]:
		for i in 28:
			c.box(n,Vector3((i-13.5)*.0085,.009,.064*side),Vector3(.003,.012,.002),"rim",.0008)
	c.box(n,Vector3(0,.046,0),Vector3(.253,.055,.134),"lid",.009,Basis.IDENTITY,3)
	for s in [-1,1]:
		c.rod(n,Vector3(-.113,.073,s*.057),Vector3(.113,.073,s*.057),.0008,"lid")
		c.box(n,Vector3(.032,.047,s*.067),Vector3(.018,.056,.001),"seal")
	c.box(n,Vector3(.032,.074,0),Vector3(.018,.001,.135),"seal")
	for i in 4:
		c.box(n,Vector3(.032,.0747,-.02+i*.012),Vector3(.007,.0004,.007),"paper",0.,Basis(Vector3.UP,PI*.25))

static func _carton(c:Craft,n:Node3D,item:Dictionary,pizza:bool):
	var w:=.317 if pizza else .134
	var h:=.045 if pizza else .103
	var accent:String={"burger":"df4920","chicken":"27734b","special":"342b25","double":"d78a11","cheesy":"ec8216","cheese":"d99813","dodo":"156345"}.get(item.id,"c1291d")
	c.swatch("print",accent,.81)
	c.swatch("board","edd4a3",.87)
	# Die-cut window, folded rim and greaseproof liner.
	Meals.prepare(c)
	c.swatch("cellophane","edf9ff15",.24)
	c.box(n,Vector3(0,.003,0),Vector3(w,.006,w),"kraft",.002)
	c.box(n,Vector3(0,.006,0),Vector3(w-.007,.001,w-.007),"paper")
	var trim:=w*.065
	for j in 4:
		var rot:=Basis(Vector3.UP,PI*.5*j)
		c.box(n,rot*Vector3(0,h*.5,w*.5-.0025),Vector3(w-.004,h-.002,.004),"board",.001,rot)
		c.box(n,rot*Vector3(0,h*.5,w*.5),Vector3(w,.002,.001),"fold",.0004,rot)
		c.box(n,rot*Vector3(0,.009,w*.5),Vector3(w,.005,.001),"print",.0004,rot)
		c.box(n,rot*Vector3(0,h-.001,(w-trim)*.5),Vector3(w,.002,trim),"board",.0007,rot)
		c.box(n,rot*Vector3(0,h,w*.5-trim),Vector3(w-2*trim,.001,.002),"print",.0003,rot)
	c.box(n,Vector3(0,h-.002,0),Vector3(w-trim,.0005,w-trim),"cellophane")
	if pizza:
		var slice_node:=c.part(n,"Slice0")
		Meals.pizza(c,slice_node,item.id)
		for j in Orders.portions(item)*2:
			var slice_part:=slice_node if j==0 else c.part(n,"Slice"+str(j))
			var rot:=Basis(Vector3.UP,j*PI*.25)
			slice_part.transform=Transform3D(rot.scaled(Vector3.ONE*.906),Vector3.UP*.021-rot.z*.074)
	else:
		var bun:=c.part(n,"Burger",Vector3(0,.054,0),.19)
		bun.scale=Vector3.ONE*.84
		Meals.burger(c,bun,item.id)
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
	var sticker:=Vector3(-.325*w,h+.001,-.32*w)
	c.box(n,sticker,Vector3(.315*w,.001,.315*w),"paper",.0004)
	c.card(n,sticker+Vector3.UP*.0006,Vector2.ONE*w*.30,"top",Basis(Vector3.RIGHT,-PI*.5))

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
