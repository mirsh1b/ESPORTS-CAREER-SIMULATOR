extends Node3D
## Street-local metres. Each tower is a stack of perimeter rings sharing a
## single window material. The ground-floor shops face the existing pavement.
const Craft:=preload("res://apartment_preview/kitchen/craft.gd")
const GROUND:=-42.825
var glazing:=ShaderMaterial.new()
var craft:=Craft.new()
var facade:=SurfaceTool.new()
var signs:Array[Label3D]=[]
var light_pools:Node3D

func _ready() -> void:
	glazing.shader=preload("res://apartment_preview/streets/high/glass.gdshader")
	glazing.set_shader_parameter("offices",preload("res://apartment_preview/streets/textures/office.png"))
	craft.swatch("basalt","192434",.42,.26)
	craft.swatch("alloy","788792",.32,.56)
	craft.swatch("oak","99724a")
	craft.swatch("hedge","29483c")
	craft.swatch("amber","ffb756",.4,0.,1.4)
	craft.swatch("pearl","b9eaff",.4,0.,1.1)
	craft.swatch("ruby","ff4838",.4,0.,1.9)
	craft.swatch("shop","814532",.4,0.,.82)
	craft.swatch("copper","c17744",.35,.46)
	craft.swatch("port","732b36",.67)
	craft.swatch("pine","154240",.64)
	craft.swatch("flour","dfded2",.92)
	craft.swatch("shop_glass","84a4c23a",.13,.14,0.,true)
	craft.swatch("saffron","ffd596",.32,0.,2.85)
	facade.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Square helical tower, sloped crown and rounded curtain walls.
	_tower(-56,-133,27,105,4,1.88,0.)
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
	_shop(-22.14,-72.6,"КОФЕ",true)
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
	_underpass()
	_plaza()
	_boulevard()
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
			# Keep one glass draw call. Each tower has its own tint, crown
			# and floor rhythm, independent of the atlas offset.
			facade.set_color(Color(clampf((x+120.)/246.,0.,1.),float(j)/sections,float(count)/24.))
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
			if count>=8 and j<sections and i%3==0:
				craft.rod(self,a,d,.115,"alloy",5)
		prev=row
	if count==24:
		# Stepped mechanical crown with a luminous observation deck.
		var top := Vector3(x,GROUND+height,z)
		for k in 3:
			var r := width*(.45-.095*k)
			craft.cyl(self,top,r,2.4,"basalt",24)
			craft.cyl(self,top+Vector3.UP*1.14,r+.1,.33,"pearl",24)
			top += Vector3.UP*2.35
		craft.rod(self,top,top+Vector3.UP*13.,.58,"alloy",8,.13)
		craft.cyl(self,top+Vector3.UP*13.,.28,.6,"ruby",6)

func _shop(x:float,z:float,title:String,cafe:bool) -> void:
	var shop:=craft.part(self,title,Vector3(x,GROUND+.134,z))
	var glow:="amber" if cafe else "pearl"
	craft.box(shop,Vector3(0,1.94,-1.52),Vector3(8.7,3.88,3.04),"basalt")
	var fabric := "port" if cafe else "pine"
	craft.box(shop,Vector3(0,1.53,.022),Vector3(8.52,2.95,.05),"shop" if cafe else "oak")
	craft.box(shop,Vector3(0,3.94,-1.47),Vector3(8.85,.13,3.15),"flour")
	craft.box(shop,Vector3(0,1.56,.444),Vector3(8.43,2.91,.013),"shop_glass")
	craft.box(shop,Vector3(0,.13,.177),Vector3(8.6,.24,.63),"basalt")
	for side: int in [-1,1]:
		var awning := Vector3(side*2.64,2.81,.744)
		for j in 15:
			var stripe := awning+Vector3((j-7)*.213,0,0)
			var color := fabric if j%3!=0 else "flour"
			craft.box(shop,stripe,Vector3(.214,.073,1.21),color,0.,Basis(Vector3.RIGHT,.32))
			craft.box(shop,stripe+Vector3(0,-.238,.57),Vector3(.214,.16,.046),color)
		for j in 5:
			var rib := Vector3(side*(4.23+j*.058),1.49,.42)
			craft.box(shop,rib,Vector3(.036,2.88,.15),"copper")
		craft.box(shop,Vector3(side*3.13,3.5,.648),Vector3(1.84,.031,.038),glow)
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
		elif cafe:
			var centre := Vector3(px+.52,0,.26)
			craft.cyl(shop,centre+Vector3.UP*.58,.052,.99,"basalt",6)
			craft.cyl(shop,centre+Vector3.UP*.99,.37,.09,"oak",12)
			craft.cyl(shop,centre+Vector3.UP*1.14,.087,.19,"flour",8)
			craft.cyl(shop,centre+Vector3.UP*2.5,.016,.68,"basalt",4)
			craft.cyl(shop,centre+Vector3.UP*2.072,.226,.194,"copper",10,Basis.IDENTITY,.081)
			craft.egg(shop,centre+Vector3.UP*1.94,Vector3.ONE*.121,"saffron",8,5)
		else:
			for j in 4:
				var y:=.52+j*.48
				craft.box(shop,Vector3(px+.52,y,.24),Vector3(.99,.058,.36),"oak")
				craft.box(shop,Vector3(px+.52,y-.029,.401),Vector3(.96,.027,.04),"saffron")
				for k in 5:
					var item: String = ["pine","port","flour","copper"][(i*3+j+k/3)%4]
					var h := .225+sin(i*7.+j+k)*.069
					craft.cyl(shop,Vector3(px+.15+k*.187,y+h*.5+.03,.23),.071,h,item,6)
	var sign:=Label3D.new()
	sign.text=title
	sign.font_size=70
	sign.pixel_size=.011
	sign.outline_size=0
	sign.position=Vector3(0,3.59,.66)
	sign.modulate=Color("ffcc7e" if cafe else "c3edff")
	shop.add_child(sign)
	signs.append(sign)

func _boulevard() -> void:
	# A single batch of soft footprints instead of one shadow pass per pole.
	light_pools=craft.part(self,"StreetlightPools")
	var falloff:=GradientTexture2D.new()
	falloff.width=128
	falloff.height=128
	falloff.fill=GradientTexture2D.FILL_RADIAL
	falloff.fill_from=Vector2(.5,.5)
	falloff.fill_to=Vector2(1.,.5)
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.24,.68,1.])
	ramp.colors=PackedColorArray([Color("ffce843d"),Color("ffbd752a"),Color("ffa8650d"),Color("ffc37100")])
	falloff.gradient=ramp
	var glow:=craft.texture("pool",falloff)
	glow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var flat:=Basis(Vector3.RIGHT,-PI*.5)
	for side:float in [-1.,1.]:
		for i in range(-4,5):
			var x:=i*18.+(2. if side<0. else 5.)
			if i==-1:x=-19.5 # Keep both zebra crossings clear.
			var base:=Vector3(x,GROUND+.13,-59.08+side*9.34)
			var tip:=base+Vector3(0,7.36,-side*2.35)
			craft.rod(self,base,base+Vector3.UP*7.,.104,"basalt",8,.069)
			craft.rod(self,base+Vector3.UP*7.,tip,.068,"alloy",8)
			craft.box(self,tip,Vector3(.34,.17,1.17),"amber")
			craft.card(light_pools,Vector3(x,GROUND+.045,-59.08+side*5.32),Vector2(23.,12.8),"pool",flat)
			craft.card(light_pools,base+Vector3.UP*.075,Vector2(12.,4.8),"pool",flat)
		# Low promenade planters on the near side, clear of the junction.
		for i in 6:
			var center:=Vector3(-10.5+side*(12.+i*12.),GROUND,-46.8)
			craft.box(self,center+Vector3.UP*.39,Vector3(8.7,.78,1.74),"basalt")
			craft.box(self,center+Vector3.UP*.81,Vector3(8.84,.11,1.87),"alloy")
			craft.box(self,center+Vector3(.0,.855,.888),Vector3(8.54,.088,.11),"amber")
			for j in 8:
				craft.egg(self,center+Vector3(j-3.5,.87,0),Vector3(.67,.54+.13*sin(j),.67),"hedge",8,5)

func set_phase(evening:bool, fade:float) -> void:
	light_pools.visible=evening
	glazing.set_shader_parameter("night",fade)
	for key in ["pearl","amber","shop","ruby","saffron"]:
		craft.materials[key].emission_enabled=evening
	for sign in signs:sign.shaded=not evening

# From the inner kerbs of the junction to a covered ramp. The deck and
# pavements leave both 3.6 m running lanes clear for their full length.
func _underpass() -> void:
	var road := craft.part(self,"Underpass",Vector3(-10.61,GROUND,-67.38))
	var asphalt := ShaderMaterial.new()
	asphalt.shader = preload("res://apartment_preview/streets/high/asphalt.gdshader")
	craft.materials.asphalt = asphalt
	craft.swatch("chalk","c8c8bc")
	craft.swatch("paving","888887")
	craft.swatch("shade","090f19")
	craft.box(road,Vector3(0,-.061,-54.),Vector3(10.79,.139,108.),"asphalt")
	for side: int in [-1,1]:
		craft.box(road,Vector3(side*6.46,.036,-68.),Vector3(2.12,.18,80.),"paving")
		craft.box(road,Vector3(side*5.36,.063,-66.),Vector3(.16,.18,81.),"chalk")
		craft.box(road,Vector3(side*4.99,.018,-53.5),Vector3(.093,.012,99.),"chalk")
		craft.box(road,Vector3(side*5.58,2.4,-101.),Vector3(.44,4.82,14.),"basalt")
		for i in 6:
			craft.box(road,Vector3(side*5.34,2.8,-94.6-i*2.35),Vector3(.09,.17,1.1),"amber")
		for i in 10:
			var p := Vector3(side*10.4,.15,-32.-i*6.2)
			craft.box(road,p,Vector3(4.8,.31,5.84),"basalt")
			for j in 3:
				craft.egg(road,p+Vector3(0,.35,(j-1)*1.62),Vector3(1.54,.79,1.23),"hedge",9,5)
	for i in 16:
		craft.box(road,Vector3(0,.021,-5.-6.*i),Vector3(.116,.018,2.97),"chalk")
	craft.box(road,Vector3(0,5.06,-101.),Vector3(11.9,.65,14.),"alloy")
	craft.box(road,Vector3(0,4.83,-93.95),Vector3(11.84,.13,.11),"amber")
	craft.box(road,Vector3(0,2.4,-107.95),Vector3(10.8,4.87,.1),"shade")

# Twin walks start beyond the planters. Their inside edges stop short
# of the side road at x=-16.0 and -5.2, including the snow caps.
func _plaza() -> void:
	# Resurfaced junction covers the former dashed centre lines beneath
	# the crossing. Its top stays below the slush and headlamp passes.
	craft.box(self,Vector3(-10.61,GROUND+.013,-38.),Vector3(10.78,.015,4.52),"asphalt")
	for i in 12:
		craft.box(self,Vector3(-15.45+i*.88,GROUND+.026,-38.),Vector3(.41,.007,3.46),"chalk")
	for side: int in [-1,1]:
		var inner := -10.61+side*7.1
		var walk := craft.part(self,"GardenWalk",Vector3(inner,GROUND,-38.))
		craft.box(walk,Vector3(side*24.4,.014,0),Vector3(52.2,.097,4.52),"paving")
		for i in 12:
			craft.box(walk,Vector3(side*(.4+i*4.4),.068,0),Vector3(.107,.025,4.51),"basalt")
		for edge: int in [-1,1]:
			craft.box(walk,Vector3(side*25.,.083,edge*2.15),Vector3(51.,.16,.22),"flour")
			for i in 7:
				var p := Vector3(side*(.54+i*8.),0,edge*2.14)
				craft.cyl(walk,p+Vector3.UP*.59,.116,1.14,"basalt",8)
				craft.cyl(walk,p+Vector3.UP*1.03,.12,.17,"saffron",8)
				if edge==1:
					var bench := p+Vector3(side*3.93,0,-.55)
					for offset: int in [-1,1]:
						craft.box(walk,bench+Vector3(offset*1.21,.281,0),Vector3(.21,.41,.69),"basalt")
					for j in 5:
						craft.box(walk,bench+Vector3(0,.52,(j-2)*.128),Vector3(3.21,.11,.11),"oak")
		# A second row of firs frames the pedestrian promenade.
		for i in 4:
			var p := Vector3(side*(3.47+i*12.),0,5.51)
			craft.cyl(walk,p+Vector3.UP*.12,2.1,.27,"basalt",20)
			craft.cyl(walk,p+Vector3.UP*.27,2.02,.08,"saffron",20)
			craft.cyl(walk,p+Vector3.UP*.35,1.95,.13,"flour",20)
