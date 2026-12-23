extends Node3D
## Street-local metres. Each tower is a stack of perimeter rings sharing a
## single window material. The ground-floor shops face the existing pavement.
const Craft:=preload("res://apartment_preview/kitchen/craft.gd")
const GROUND:=-42.825
var glazing:=ShaderMaterial.new()
var craft:=Craft.new()
var facade:=SurfaceTool.new()
var signs:Array[Label3D]=[]

func _ready() -> void:
	glazing.shader=preload("res://apartment_preview/streets/high/glass.gdshader")
	craft.swatch("basalt","192434",.42,.26)
	craft.swatch("alloy","788792",.32,.56)
	craft.swatch("oak","99724a")
	craft.swatch("amber","ffb756",.4,0.,1.4)
	craft.swatch("pearl","b9eaff",.4,0.,1.1)
	craft.swatch("ruby","ff4838",.4,0.,1.9)
	craft.swatch("shop","463526",.4,0.,.45)
	facade.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Square helical tower, sloped crown and rounded curtain walls.
	_tower(-49,-133,27,105,4,1.88,0.)
	_tower(3,-201,32,104,4,.0,27.)
	_tower(48,-158,34,129,24,.0,0.)
	_tower(76,-174,31,104,8,.35,18.)
	_tower(-97,-154,40,153,16,0.,25.)
	_tower(93,-103,26,94,4,-1.16,0.)
	for i in 19:
		var x:float=(i-9)*34.+8.
		_tower(x,-260.-(i%3)*36.,21.+(i*7)%11,67.+(i*23)%74,4,0.,0.)
	var skin:=MeshInstance3D.new()
	skin.mesh=facade.commit()
	skin.material_override=glazing
	add_child(skin)
	_shop(-23.3,-72.6,"КОФЕ",true)
	_shop(4.5,-73.45,"МАРКЕТ",false)
	_shop(70.,-72.6,"ПЕКАРНЯ",true)
	_shop(-66.,-72.6,"ЦВЕТЫ",false)
	# Covered approaches hide the end of each finite stretch of road.
	for side:float in [-1.,1.]:
		var portal:=Vector3(side*96.,GROUND,-59.)
		for z:float in [-8.7,8.7]:
			craft.box(self,portal+Vector3(0,2.38,z),Vector3(23.,4.77,.62),"basalt")
		craft.box(self,portal+Vector3.UP*5.,Vector3(23.,.75,18.1),"alloy")
		craft.box(self,portal+Vector3(-side*11.52,4.77,0),Vector3(.1,.14,18.),"amber")
	craft.bake()

func _ring(x:float,z:float,width:float,height:float,count:int,angle:float,slope:float) -> PackedVector3Array:
	var pts:=PackedVector3Array()
	var r:=width*.5/cos(PI/count)
	for i in count:
		var a:=TAU*(i+.5)/count+angle
		var dx:=cos(a)*r
		pts.append(Vector3(x+dx,GROUND+height+slope*dx/width,z+sin(a)*r))
	return pts

func _tower(x:float,z:float,width:float,height:float,count:int,twist:float,slope:float) -> void:
	var sections:=ceili(height/3.6)
	var prev:=_ring(x,z,width,0.,count,.16,0.)
	var led:="amber" if count==4 else "pearl"
	var bays:=maxi(2,roundi(width*tan(PI/count)/1.26))
	for j in range(1,sections+1):
		var h:=float(j)/sections
		var row:=_ring(x,z,width,height*h,count,.16+h*twist,slope*maxf(0.,(h-.72)/.28))
		for i in count:
			var k:=(i+1)%count
			var a:=prev[i]
			var b:=prev[k]
			var d:=row[i]
			var e:=row[k]
			facade.set_normal((d-a).cross(b-a).normalized())
			var uv:=Vector2(i*bays+roundf(x)*11,j-1+roundf(z))
			for t:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				facade.set_uv(uv+Vector2(t.x*bays,t.y))
				facade.add_vertex(a.lerp(b,t.x).lerp(d.lerp(e,t.x),t.y))
			if j==sections or (j%12==0 and count>=8):
				craft.rod(self,d,e,.16 if j==sections else .076,led,5)
			if count==4:
				craft.rod(self,a,d,.155,led if i%2==0 else "alloy",5)
			if j==sections and i%maxi(1,count/4)==0:
				craft.cyl(self,d+Vector3.UP*.44,.25,.86,"ruby",6)
		prev=row

func _shop(x:float,z:float,title:String,cafe:bool) -> void:
	var shop:=craft.part(self,title,Vector3(x,GROUND+.134,z))
	var glow:="amber" if cafe else "pearl"
	craft.box(shop,Vector3(0,1.94,-1.52),Vector3(8.7,3.88,3.04),"basalt")
	craft.box(shop,Vector3(0,1.53,.022),Vector3(8.52,2.95,.05),"shop")
	craft.box(shop,Vector3(0,3.12,.365),Vector3(8.94,.19,.87),"alloy")
	craft.box(shop,Vector3(0,3.056,.81),Vector3(8.95,.06,.034),glow)
	craft.box(shop,Vector3(0,3.57,.30),Vector3(8.75,.79,.64),"basalt")
	for i in 9:
		var px:=(i-4)*1.055
		craft.box(shop,Vector3(px,1.52,.23),Vector3(.069,3.04,.45),"basalt")
		if i==8:continue
		craft.box(shop,Vector3(px+.52,2.84,.23),Vector3(.94,.06,.33),glow)
		if i in [3,4]:
			craft.box(shop,Vector3(px+.52,1.17,.23),Vector3(.98,2.33,.17),"basalt")
			craft.box(shop,Vector3(px+.52,1.54,.33),Vector3(.81,1.3,.04),"shop")
			craft.box(shop,Vector3(px+.77,1.12,.38),Vector3(.04,.72,.08),"alloy")
		else:
			for j in (2 if cafe else 4):
				var y:=.52+j*.48
				craft.box(shop,Vector3(px+.52,y,.24),Vector3(.99,.1,.36),"oak")
				for k in 4:
					craft.box(shop,Vector3(px+.18+k*.217,y+.166,.18),Vector3(.138,.23,.145),glow if (i+k+j)%3==0 else "oak")
	var sign:=Label3D.new()
	sign.text=title
	sign.font_size=56
	sign.pixel_size=.011
	sign.outline_size=0
	sign.position=Vector3(0,3.59,.66)
	sign.modulate=Color("ffcc7e" if cafe else "c3edff")
	shop.add_child(sign)
	signs.append(sign)

func set_evening(evening:bool) -> void:
	glazing.set_shader_parameter("night",1. if evening else 0.)
	for key in ["pearl","amber","shop","ruby"]:
		craft.materials[key].emission_enabled=evening
	for sign in signs:sign.shaded=not evening
