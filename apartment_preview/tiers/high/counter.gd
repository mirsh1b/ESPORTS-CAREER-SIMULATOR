## Original cabinetmaker's 1.51 m galley in the signed fixture envelope.
extends RefCounted
const Craft:=preload("res://apartment_preview/kitchen/craft.gd")
const Finish:=preload("res://apartment_preview/tiers/art/finish.gd")
const PhotoSink:=preload("res://apartment_preview/assets/photoreal_pbr/photo_materials.gd")
const PremiumKitchenProps:=preload("res://apartment_preview/tiers/high/premium_kitchen_props.gd")
const PremiumCoffeeAccessories:=preload("res://apartment_preview/tiers/high/premium_coffee_accessories.gd")
var c:Craft
var n:Node3D
const TOP:=.889
const HOB:=Vector3(1.218,.893,.311)

func build(parent:Node3D,craft:Craft):
	c=craft
	c.materials["basalt"]=Finish.layer(&"basalt")
	c.swatch("brass_vein","ae8a65",.33,.27)
	n=c.part(parent,"Scullery",Vector3(6.79,0,0),-PI*.5)
	c.collider(n,Vector3(.852,.431,.310),Vector3(1.503,.862,.605),"BaseCabinets")
	c.collider(n,Vector3(.875,1.851,.174),Vector3(1.426,.609,.302),"UpperCabinets")
	_case()
	_countertop()
	_sink()
	_induction()
	_wall()
	_storage()
	_objects()
	_bistro(parent)

func _case():
	var built_in:=_blender_high_oven()
	c.box(n,Vector3(.854,.075,.233),Vector3(1.506,.146,.414),"hi_shade",.006)
	if built_in:
		# True built-in bay: nothing in the volume occupied by the oven chassis.
		# Original external cabinet collision bounds and countertop stay fixed.
		_case_segment(.1065,.988,.0985,.6715,.013,.549)
		_case_segment(1.482,1.6015,.0985,.6715,.013,.549)
		_case_segment(.988,1.482,.0985,.192,.013,.549)
		# Thin installation pads seat the actual two oven skids on the cabinet shelf.
		for x in [1.076,1.394]:c.box(n,Vector3(x,.19375,.317),Vector3(.034,.0035,.440),"hi_frame")
		_case_segment(.988,1.482,.192,.6715,.013,.062)
		_case_segment(.1065,.988,.673,.859,.542,.56)
		_case_segment(1.482,1.6015,.673,.859,.542,.56)
		_case_segment(.988,1.482,.712,.859,.542,.56)
		_case_segment(.762,.988,.673,.859,.028,.534)
		_case_segment(1.482,1.602,.673,.859,.028,.534)
		_case_segment(.988,1.482,.712,.859,.028,.534)
	else:
		# Missing-resource fallback preserves the original selected sink cavity.
		c.box(n,Vector3(.854,.385,.281),Vector3(1.495,.573,.536),"hi_slate",.006)
		c.box(n,Vector3(.854,.766,.551),Vector3(1.495,.186,.018),"hi_slate",.003)
		c.box(n,Vector3(1.182,.766,.281),Vector3(.840,.186,.506),"hi_slate",.003)
	c.box(n,Vector3(.854,.766,.027),Vector3(1.495,.186,.018),"hi_slate",.003)
	c.box(n,Vector3(.159,.766,.281),Vector3(.105,.186,.506),"hi_slate",.003)
	var doors: Array=[[.280,.338],[.632,.351]] if built_in else [[.280,.338],[.632,.351],[1.020,.408],[1.418,.388]]
	for door:Array in doors:
		var x:float=door[0]
		var w:float=door[1]
		c.box(n,Vector3(x,.445,.562),Vector3(w-.011,.633,.032),"hi_walnut",.007,Basis.IDENTITY,2)
		c.box(n,Vector3(x,.753,.582),Vector3(w-.043,.018,.009),"hi_frame",.0025)
		c.box(n,Vector3(x,.744,.582),Vector3(w-.043,.003,.008),"hi_bronze",.001)
	if built_in:
		_oven_bay_trim()
	else:
		c.box(n,Vector3(1.235,.451,.583),Vector3(.483,.511,.034),"hi_appliance",.006,Basis.IDENTITY,2)
		c.box(n,Vector3(1.235,.457,.603),Vector3(.440,.367,.009),"hi_frame",.016,Basis.IDENTITY,2)
		c.box(n,Vector3(1.235,.432,.608),Vector3(.407,.278,.003),"hi_oven_glass",.010,Basis.IDENTITY,2)
		c.box(n,Vector3(1.235,.626,.625),Vector3(.340,.018,.026),"hi_nickel",.005,Basis.IDENTITY,2)
		c.box(n,Vector3(1.235,.687,.604),Vector3(.169,.031,.002),"hi_shade",.0035)
		for k in 5:
			c.box(n,Vector3(1.192+k*.021,.688,.606),Vector3(.009,.0015,.0013),"hi_diffuser")

func _case_segment(x0:float,x1:float,y0:float,y1:float,z0:float,z1:float) -> void:
	c.box(n,Vector3((x0+x1)*.5,(y0+y1)*.5,(z0+z1)*.5),Vector3(x1-x0,y1-y0,z1-z0),"hi_slate",.0025)

func _oven_bay_trim() -> void:
	# Narrow walnut service cupboards either side of the real oven opening;
	# separate top drawer and lower ventilation trim, instead of handles hidden
	# behind a decorative oven sticker. Four millimetre reveal on each side.
	for panel in [[.820,.989],[1.481,1.596]]:
		var x:float=(panel[0]+panel[1])*.5
		var w:float=panel[1]-panel[0]
		c.box(n,Vector3(x,.455,.562),Vector3(w-.006,.614,.032),"hi_walnut",.005,Basis.IDENTITY,2)
		c.box(n,Vector3(x,.752,.582),Vector3(w-.025,.017,.009),"hi_frame",.0025)
		c.box(n,Vector3(x,.743,.582),Vector3(w-.025,.003,.008),"hi_bronze",.001)
	c.box(n,Vector3(1.235,.783,.562),Vector3(.482,.131,.032),"hi_walnut",.004,Basis.IDENTITY,2)
	c.box(n,Vector3(1.235,.836,.582),Vector3(.438,.016,.009),"hi_frame",.0025)
	c.box(n,Vector3(1.235,.827,.582),Vector3(.438,.003,.008),"hi_bronze",.001)
	c.box(n,Vector3(1.235,.171,.563),Vector3(.478,.034,.027),"hi_frame",.0025)
	for i in 16:
		c.box(n,Vector3(1.235-.207+.0276*i,.171,.577),Vector3(.016,.004,.002),"hi_shade",.001)

func _blender_high_oven() -> bool:
	const path := "res://apartment_preview/assets/photoreal/fixtures/high_built_in_oven.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if packed==null:return false
	var visual:=packed.instantiate() as Node3D
	if visual==null:return false
	# Asset validation is tightened with the authorized author handoff.
	for required in ["HighOvenChassisShell","HighOvenCavityLiner","HighOvenDoorOuterFrame","HighOvenDoorOuterGlass","HighOvenDoorBrushedHandle","HighOvenDoorHinge"]:
		if visual.find_child(required,true,false)==null:
			visual.free();return false
	visual.name="HighBuiltInOvenVisual"
	visual.position=Vector3(1.235,.451,.583)
	# Use the apartment's photographed opaque appliance/metal finishes.
	# Imported transparent outer/inner safety glass keeps its actual alpha.
	for item:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		for slot in item.mesh.get_surface_count():
			var source:=item.get_active_material(slot)
			if source==null:continue
			for key in ["hi_appliance","hi_nickel","hi_oven_glass"]:
				if String(source.resource_name).begins_with(key):
					item.set_surface_override_material(slot,c.materials[key])
					break
	n.add_child(visual)
	return true

func _countertop():
	# Four separate pieces define the cutout under the ceramic rim.
	for slab:Array in [
		[Vector3(.175,TOP-.016,.306),Vector3(.147,.035,.614)],
		[Vector3(1.181,TOP-.016,.306),Vector3(.878,.035,.614)],
		[Vector3(.498,TOP-.016,.045),Vector3(.505,.035,.091)],
		[Vector3(.498,TOP-.016,.563),Vector3(.505,.035,.101)]
	]:
		c.box(n,slab[0],slab[1],"basalt",.006,Basis.IDENTITY,2)
	c.box(n,Vector3(.855,.858,.6118),Vector3(1.501,.018,.005),"hi_ceramic_edge",.0012)
	c.box(n,Vector3(.854,.916,.015),Vector3(1.5,.059,.030),"basalt",.0015)

func _sink():
	var mid:=Vector3(.498,.874,.306)
	if not _blender_composite_sink(mid):
		var out:=Vector2(.263,.225)
		var rim:=Vector2(.238,.208)
		var seat:=Vector2(.202,.174)
		var last:Array[Vector3]=[]
		for i in 49:
			var angle:=TAU*float(i)/48.
			var dir:=Vector2(sin(angle),cos(angle))
			dir=Vector2(signf(dir.x)*pow(absf(dir.x),.43),signf(dir.y)*pow(absf(dir.y),.43))
			var next:Array[Vector3]=[
				mid+Vector3(dir.x*out.x,.019,dir.y*out.y),
				mid+Vector3(dir.x*rim.x,.016,dir.y*rim.y),
				mid+Vector3(dir.x*seat.x,-.119,dir.y*seat.y),
				mid+Vector3(dir.x*seat.x*.89,-.133,dir.y*seat.y*.89)]
			if not last.is_empty():
				for j in 3:
					c.quad(n,last[j],next[j],next[j+1],last[j+1],"hi_nickel" if j==0 else "hi_basin_dark")
				c.triangle(n,mid-Vector3.UP*.133,last[3],next[3],"hi_basin_dark")
			last=next
		c.cyl(n,mid+Vector3(0,-.132,.012),.035,.004,"hi_nickel",26)
		c.cyl(n,mid+Vector3(0,-.1285,.012),.023,.003,"hi_knurl",23)
		for i in 7:
			var angle:=i*TAU/7.
			c.cyl(n,mid+Vector3(.013*cos(angle),-.1268,.012+.013*sin(angle)),.0023,.0011,"hi_shade",8)
	if not _blender_high_kitchen_tap():
		var tap:=Vector3(.466,.910,.073)
		c.cyl(n,tap,.029,.045,"hi_nickel",26)
		c.tube(n,[
			tap,tap+Vector3(0,.145,0),tap+Vector3(0,.192,.021),
			tap+Vector3(0,.226,.069),tap+Vector3(0,.224,.128),
			tap+Vector3(0,.203,.168),tap+Vector3(0,.169,.178)],.011,"hi_nickel",14)
		c.rod(n,tap+Vector3(.025,.051,.003),tap+Vector3(.068,.070,.003),.007,"hi_nickel",11)

func _blender_high_kitchen_tap() -> bool:
	const path := "res://apartment_preview/assets/photoreal/fixtures/high_kitchen_tap.glb"
	if not ResourceLoader.exists(path,"PackedScene"):return false
	var packed:=ResourceLoader.load(path,"PackedScene") as PackedScene
	if packed==null:return false
	var visual:=packed.instantiate() as Node3D
	if visual==null:return false
	for required in ["HighKitchenTapBase","HighKitchenTapBody","HighKitchenTapHollowSpout","HighKitchenTapAeratorSleeve","HighKitchenTapControlLever"]:
		if visual.find_child(required,true,false)==null:
			visual.free();return false
	visual.name="HighKitchenTapVisual"
	# 41mm diameter base fits the 45mm rear stone deck exactly, without
	# overlapping the new composite sink flange. It lands on TOP=.8905.
	visual.position=Vector3(.466,.890,.049)
	for item:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		var source:=item.get_active_material(0)
		if source==null:continue
		var key:=String(source.resource_name)
		if key.begins_with("HighTap_nickel"):item.material_override=c.materials["hi_nickel"]
		elif key.begins_with("HighTap_steel"):item.material_override=c.materials["hi_frame"]
		elif key.begins_with("HighTap_rubber") and c.materials.has("hi_rubber"):item.material_override=c.materials["hi_rubber"]
	n.add_child(visual)
	return true

func _induction():
	c.box(n,HOB,Vector3(.552,.012,.495),"hi_appliance",.014,Basis.IDENTITY,3)
	for pole:Array in [[-.128,-.113,.091],[.126,-.109,.087],[-.128,.104,.094],[.123,.110,.088]]:
		var p:=HOB+Vector3(pole[0],.0071,pole[1])
		c.loop(n,p,Vector2(pole[2],pole[2]),Vector2(.0007,.00045),"hi_jamb",40,6)
		c.loop(n,p,Vector2(pole[2]-.008,pole[2]-.008),Vector2(.00028,.00043),"hi_frame",36,5)
		for axis:int in [0,1]:
			var badge:=Vector3(.013,.0007,.00125) if axis==0 else Vector3(.00125,.0007,.013)
			c.box(n,p,badge,"hi_knurl")
	for i in 5:
		c.box(n,HOB+Vector3(-.090+.045*i,.0069,.221),Vector3(.016,.0005,.0029),"hi_diffuser",.0002)

func _wall():
	c.box(n,Vector3(.86,1.269,.012),Vector3(1.49,.746,.028),"basalt",.002)
	for i in 4:
		var path:Array=[]
		for j in 27:
			var t:=float(j)/26.
			path.append(Vector3(.125+i*.324+t*.399+.014*sin(t*13.+i)+.004*sin(j*2.7),.926+t*.615,.027))
		c.tube(n,path,.0013,"brass_vein",5)
	for seams:float in [.604,1.106]:
		c.box(n,Vector3(seams,1.269,.027),Vector3(.002,.742,.001),"hi_ceramic_edge")
	c.box(n,Vector3(.866,1.173,.042),Vector3(.115,.063,.029),"hi_slate",.006)
	for offset:float in [-.025,.025]:
		c.cyl(n,Vector3(.866+offset,1.173,.060),.019,.007,"hi_frame",20,Basis(Vector3.RIGHT,PI*.5))
		for p:float in [-.0055,.0055]:
			c.cyl(n,Vector3(.866+offset+p,1.173,.064),.0018,.0014,"hi_shade",8,Basis(Vector3.RIGHT,PI*.5))

func _storage():
	c.box(n,Vector3(.858,1.855,.155),Vector3(1.426,.609,.298),"hi_frame",.009)
	for width:Array in [[.349,.365],[.705,.341],[1.053,.358],[1.419,.352]]:
		var x:float=width[0]
		var w:float=width[1]
		c.box(n,Vector3(x,1.852,.318),Vector3(w-.008,.607,.029),"hi_slate",.006,Basis.IDENTITY,2)
		c.box(n,Vector3(x,1.568,.337),Vector3(w-.036,.014,.006),"hi_bronze",.0022)
	c.box(n,Vector3(.858,1.546,.248),Vector3(1.404,.013,.043),"hi_frame",.002)
	c.box(n,Vector3(.857,1.539,.252),Vector3(1.374,.0046,.018),"hi_diffuser",.0014)
	c.box(n,Vector3(.418,1.309,.098),Vector3(.477,.018,.171),"hi_walnut",.005)
	c.rod(n,Vector3(.207,1.222,.112),Vector3(.650,1.222,.112),.006,"hi_bronze",12)
	for i in 3:
		var p:=Vector3(.289+.106*i,1.323,.083)
		c.turned(n,p,[Vector2(.025,.002),Vector2(.028,.005),Vector2(.032,.067),Vector2(.030,.074),Vector2(.026,.073),Vector2(.022,.008)],"hi_hard_white",22)
		c.loop(n,p+Vector3(.030,.040,.0),Vector2(.014,.019),Vector2(.0031,.0031),"hi_hard_white",19,5,Basis(Vector3.RIGHT,PI*.5))

func _objects():
	var pot:=Vector3(1.072,.903,.297)
	if not PremiumKitchenProps.mount(n,Transform3D(Basis.IDENTITY,pot),"kettle"):
		c.turned(n,pot,[Vector2(.062,0),Vector2(.068,.003),Vector2(.073,.021),Vector2(.069,.083),Vector2(.058,.093),Vector2(.047,.094),Vector2(.045,.088)],"hi_appliance",28)
		c.cyl(n,pot+Vector3(0,.094,0),.052,.008,"hi_nickel",26)
		c.cyl(n,pot+Vector3(0,.102,0),.017,.015,"hi_jamb",20)
		c.tube(n,[pot+Vector3(-.052,.074,0),pot+Vector3(-.053,.141,0),pot+Vector3(.046,.137,0),pot+Vector3(.059,.071,0)],.008,"hi_slate",10)
	var board:=Vector3(.797,.904,.286)
	c.box(n,board,Vector3(.174,.019,.296),"hi_walnut",.018,Basis(Vector3.UP,.055),2)
	c.box(n,Vector3(.39,.918,.056),Vector3(.178,.005,.061),"hi_canvas",.006)
	var cup:=Vector3(.178,.899,.425)
	c.turned(n,cup,[Vector2(.026,.0),Vector2(.032,.005),Vector2(.036,.054),Vector2(.034,.064),Vector2(.030,.064),Vector2(.024,.008)],"hi_hard_white",21)

func _bistro(parent:Node3D):
	var bar:=c.part(parent,"Breakfast",Vector3(4.505,0,.917))
	c.collider(bar,Vector3(.256,.366,.001),Vector3(.737,.736,.831),"BreakfastBench")
	c.box(bar,Vector3(.248,.718,0),Vector3(.742,.042,.871),"hi_walnut",.085,Basis.IDENTITY,3)
	c.box(bar,Vector3(.302,.350,0),Vector3(.086,.660,.621),"hi_frame",.031,Basis.IDENTITY,2)
	c.box(bar,Vector3(.302,.022,0),Vector3(.441,.031,.693),"hi_frame",.018,Basis.IDENTITY,2)
	if not PremiumCoffeeAccessories.mount(bar,Transform3D(Basis.IDENTITY,Vector3(.148,.755,-.225)),"white_mug"):
		c.cyl(bar,Vector3(.148,.755,-.225),.066,.007,"hi_hard_white",32)
		c.turned(bar,Vector3(.148,.759,-.225),[Vector2(.025,0),Vector2(.032,.003),Vector2(.035,.076),Vector2(.033,.081),
			Vector2(.030,.08),Vector2(.024,.008)],"hi_hard_white",24)
		c.loop(bar,Vector3(.182,.799,-.225),Vector2(.018,.021),Vector2(.0033,.0033),"hi_hard_white",18,6,Basis(Vector3.RIGHT,PI*.5))
	# Stool slides under the counter, clear of the service aisle.
	c.cyl(bar,Vector3(.588,.22,.077),.024,.44,"hi_frame",20)
	c.cyl(bar,Vector3(.588,.022,.077),.165,.025,"hi_frame",32)
	c.cyl(bar,Vector3(.588,.464,.077),.159,.062,"hi_leather",36)

# Actual watertight composite basin and perforated steel strainer,
# designed in Blender against the existing counter opening. No extra physics
# or gameplay state. The original tap, slabs, cookware and cabinet anchors remain.
func _blender_composite_sink(at:Vector3)->bool:
	const PATH:="res://apartment_preview/assets/photoreal/fixtures/high_kitchen_composite_sink.glb"
	if not ResourceLoader.exists(PATH,"PackedScene"):return false
	var packed:=ResourceLoader.load(PATH,"PackedScene") as PackedScene
	if packed==null:return false
	var visual:=packed.instantiate() as Node3D
	if visual==null:return false
	if visual.find_child("KitchenBasinComposite",true,false)==null or visual.find_child("KitchenDrainStrainer",true,false)==null:
		visual.free()
		return false
	var composite:=StandardMaterial3D.new()
	composite.resource_name="High / graphite mineral composite basin"
	composite.albedo_color=Color("596063")
	composite.roughness=.70
	composite.metallic_specular=.34
	PhotoSink.bind(composite,"high/quartz",.22,.72)
	PhotoSink.projected(composite,Vector3.ONE/.16,false)
	for item:MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if item.name==&"KitchenBasinComposite":item.material_override=composite
		elif item.name==&"KitchenDrainRecess":item.material_override=c.materials["hi_shade"]
		else:item.material_override=c.materials["hi_nickel"]
	visual.name="BlenderKitchenCompositeSink"
	visual.position=at
	n.add_child(visual)
	return true
