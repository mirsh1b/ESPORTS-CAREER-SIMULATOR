## Crate under the light switch. Staging only: an empty stays in the room,
## with a duplicate mesh instance, not a new game inventory or save entry.
extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const W=preload("res://apartment_preview/kitchen/wares.gd")
const CENTER:=Vector3(5.395,0,2.299)
const LANE:=.106
const ROW:=.041
const RELEASE:=5.331
const LAND:=5.670
const ROUND_OFF:=5.810
const FREE_FALL:=.5*9.81*(LAND-RELEASE)*(LAND-RELEASE)

var crate:Node3D
var slots:Dictionary={}
var current:Node3D

func build(parent:Node3D,c:Craft):
	crate=c.part(parent,"Returns",CENTER,PI)
	c.collider(crate,Vector3(0,.162,0),Vector3(.378,.324,.193),"Crate")
	# Low slatted sides give a sightline to the empties, taller handholds
	# sit at each end. Nominal size: 376 x 194 mm.
	c.box(crate,Vector3(0,.025,0),Vector3(.369,.023,.174),"oak",.003)
	for s in [-1,1]:
		for t in [-1,1]:
			c.box(crate,Vector3(.174*s,.155,.077*t),Vector3(.025,.300,.024),"cherry",.004)
			c.box(crate,Vector3(.174*s,.018,.077*t),Vector3(.026,.026,.025),"oak_dark",.003)
		for y in [.068,.146]:
			c.box(crate,Vector3(0,y,.09*s),Vector3(.374,.064,.012),"birch",.002)
			c.box(crate,Vector3(.182*s,y,0),Vector3(.012,.065,.154),"oak",.002)
			for end in [-1,1]:
				c.rod(crate,Vector3(.174*end,y,.094*s),Vector3(.174*end,y,.098*s),.0035,"patina",8)
		c.box(crate,Vector3(.173*s,.289,0),Vector3(.022,.035,.15),"oak",.008)
		c.box(crate,Vector3(.173*s,.202,0),Vector3(.019,.028,.147),"birch",.004)
		for y in [.05,.163]:
			c.box(crate,Vector3(s*.168,y,.098),Vector3(.032,.014,.003),"steel",.0009)
	# Thin dividers and individual contact shadows.
	for x in [-.053,.053]:
		c.box(crate,Vector3(x,.077,0),Vector3(.005,.102,.164),"oat")
	c.box(crate,Vector3(0,.077,0),Vector3(.311,.102,.005),"oat")
	for i in 3:
		for j in 2:
			W.shade(c,crate,Vector3((i-1.)*LANE,.037,ROW*(1-2*j)),.096,.076)
	c.lettering(crate,Vector3(-.072,.146,.097),"ТАРА",.038,"765437")
	c.box(crate,Vector3(.119,.147,.097),Vector3(.063,.036,.001),"note")
	c.lettering(crate,Vector3(.119,.147,.098),"12",.033,"6f654e")

func prepare(stock:Dictionary):
	var spaces:={"garage":-1.,"flash":0.,"ultra":1.}
	for key:String in spaces:
		slots[key]=[]
		var full:Node3D=stock[key].root
		for i in 2:
			# Preserve the pressed shell and shared ArrayMeshes. Do not
			# clone hidden liquid, fizz or a removed crown into an empty.
			var empty:=Node3D.new()
			for part:Node in full.get_children():
				if part.name not in [&"Meniscus",&"Lemon",&"TwistOff"]:
					empty.add_child(part.duplicate(0))
			empty.name=key.capitalize()+"Empty"+str(i+1)
			empty.visible=false
			crate.add_child(empty)
			# Duplicate geometry deliberately shares the original ArrayMeshes.
			var lane:float=spaces[key]
			empty.position=Vector3(lane*LANE,.03675,ROW*(1-2*i))
			empty.rotation=Vector3(0,lane*.15-.10,0)
			if key!="garage":
				empty.get_node("ScoredPanel").rotation.x=1.31
				empty.get_node("PullRing").rotation.x=.20
			slots[key].append(empty)

func start(key:String,remaining:int):
	current=slots[key][clampi(2-remaining,0,1)]
	current.visible=false

func target() -> Transform3D:
	return current.global_transform

func lower(bottle:Node3D,seconds:float):
	if seconds<RELEASE:
		return
	var f:=clampf((seconds-RELEASE)/(LAND-RELEASE),0.,1.)
	var settle:=smoothstep(LAND,ROUND_OFF,seconds)
	var end:=target()
	# Short free fall, then a soft single settling contact between dividers.
	var y:=FREE_FALL*(1.-f*f)+.008*sin(PI*settle)
	var rock:=.031*sin(TAU*settle)*(1.-settle)
	bottle.global_transform=Transform3D(end.basis*Basis(Vector3.BACK,rock),end.origin+Vector3.UP*y)

func place():
	if current:
		current.visible=true
		current=null
