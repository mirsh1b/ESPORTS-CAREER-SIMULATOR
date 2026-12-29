extends RefCounted
## Detail pieces follow the existing animated body rigs, including suspension.
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const X := Vector3.RIGHT
const Z := Vector3.BACK
const UP := Vector3.UP
const END := Basis(Vector3.BACK,PI*.5)
var c := Craft.new()

func _init() -> void:
	c.swatch("trim","151b22",.37,.23)
	c.swatch("steel","95a0ad",.26,.61)
	c.swatch("marker","f99121",.38,.13,.68)

func hatchback(body: Node3D, paint: Material, head: Material, brake: Material) -> void:
	c.materials.paint = paint
	c.materials.head = head
	c.materials.brake = brake
	c.swatch("lens","831718",.25,.18)
	# Close the gaps between the imported fenders, grille and lamp housings.
	c.box(body,Vector3(2.071,.526,0),Vector3(.247,.529,1.618),"paint",.091)
	c.box(body,Vector3(2.179,.693,0),Vector3(.075,.183,1.556),"trim",.034)
	c.box(body,Vector3(2.201,.309,0),Vector3(.104,.095,1.615),"trim",.043)
	c.box(body,Vector3(2.211,.398,0),Vector3(.043,.144,1.108),"trim",.021)
	c.box(body,Vector3(2.234,.357,0),Vector3(.021,.017,.967),"steel")
	for j in 3:
		c.box(body,Vector3(2.219,.654+.042*j,0),Vector3(.015,.01,.815),"steel")
	c.box(body,Vector3(-2.048,.566,0),Vector3(.202,.578,1.613),"paint",.047)
	c.box(body,Vector3(-2.157,.762,0),Vector3(.032,.119,1.47),"trim",.015)
	c.box(body,Vector3(-2.177,.762,0),Vector3(.016,.029,.76),"steel")
	c.box(body,Vector3(-2.154,.338,0),Vector3(.108,.143,1.643),"trim",.042)
	for side: float in [-1.,1.]:
		var light := Vector3(2.217,.704,side*.608)
		c.box(body,light,Vector3(.058,.136,.343),"trim",.027)
		c.box(body,light+Vector3(.032,-.039,0),Vector3(.016,.023,.274),"head")
		c.cyl(body,light+Vector3(.032,.016,side*.045),.049,.021,"steel",14,END)
		c.cyl(body,light+Vector3(.048,.016,side*.045),.032,.013,"head",12,END)
		c.box(body,light+Vector3(.029,.008,side*.132),Vector3(.024,.068,.035),"marker")
		c.box(body,Vector3(2.183,.424,side*.662),Vector3(.047,.132,.209),"trim",.021)
		c.cyl(body,Vector3(2.214,.427,side*.66),.039,.021,"steel",12,END)
		c.box(body,Vector3(-.083,.326,side*.865),Vector3(1.812,.082,.075),"trim",.022)
		c.box(body,Vector3(-.083,.355,side*.895),Vector3(1.799,.013,.024),"steel")
		c.rod(body,Vector3(.93,.968,side*.349),Vector3(.826,1.021,side*.349-.443),.011,"trim",5)
		var tail := Vector3(-2.172,.768,side*.585)
		c.box(body,tail,Vector3(.063,.151,.397),"lens",.025)
		for y: float in [-.033,.033]:
			c.box(body,tail+Vector3(-.037,y,0),Vector3(.014,.019,.326),"brake")
		c.box(body,Vector3(-2.211,.401,side*.667),Vector3(.029,.032,.162),"lens")
	# Low-profile lip at the top of the rear glass.
	c.box(body,Vector3(-1.46,1.424,0),Vector3(.221,.054,1.268),"paint",.029)
	_bake(body)

func bus(body: Node3D, glass: Material) -> void:
	c.materials.glass = glass
	c.swatch("line","087581",.29,.34)
	c.swatch("mint","66d7cd",.39,.26)
	c.swatch("matrix","ffb948",.56,0.,1.5)
	# The imported front glass was recessed behind the opaque cab.
	c.box(body,Vector3(5.792,2.185,0),Vector3(.082,1.494,2.358),"trim",.041)
	c.box(body,Vector3(5.831,2.036,0),Vector3(.021,1.073,2.231),"glass",.01)
	c.box(body,Vector3(5.832,1.42,0),Vector3(.06,.091,2.304),"line")
	c.box(body,Vector3(5.737,.731,0),Vector3(.304,.183,2.415),"trim",.052)
	c.box(body,Vector3(5.854,.792,0),Vector3(.085,.096,2.213),"line",.024)
	c.box(body,Vector3(5.895,.856,0),Vector3(.033,.136,.491),"steel",.015)
	c.box(body,Vector3(-5.854,2.111,0),Vector3(.064,1.063,2.304),"trim",.031)
	c.box(body,Vector3(-5.889,2.123,0),Vector3(.013,.971,2.203),"glass")
	c.box(body,Vector3(-.2,3.291,0),Vector3(3.043,.093,1.548),"steel",.036)
	for x: float in [-1.063,.59]:
		var at := Vector3(x,3.343,0)
		c.cyl(body,at,.568,.015,"trim",22)
		for j in 9:
			var a := Basis(UP,TAU*j/9.)
			c.box(body,at+a.x*.295+UP*.012,Vector3(.389,.014,.114),"steel",0.,a*Basis(UP,.34))
		c.cyl(body,at+UP*.016,.122,.035,"line",16)
		c.loop(body,at+UP*.029,Vector2.ONE*.418,Vector2.ONE*.015,"trim",24,4)
	for side: float in [-1.,1.]:
		var z := side*1.272
		for i in 2:
			c.box(body,Vector3(-.28,1.469+i*.076,z),Vector3(10.871,.065,.016),"line" if i==0 else "mint")
		for x: float in [-5.372,-2.681,1.42,4.675]:
			c.box(body,Vector3(x,.66,side*1.309),Vector3(.162,.057,.024),"marker")
		for k in 6:
			c.box(body,Vector3(-5.141,.879+k*.071,z),Vector3(.942,.028,.029),"trim")
		c.box(body,Vector3(5.849,1.063,side*.912),Vector3(.071,.058,.341),"mint")
		c.rod(body,Vector3(5.863,1.507,side*.59),Vector3(5.863,1.864,side*.59-.324),.018,"trim",5)
		c.rod(body,Vector3(5.866,1.615,side*.59-.274),Vector3(5.866,2.251,side*.59-.405),.018,"trim",5)
		c.box(body,Vector3(5.857,2.763,side*.902),Vector3(.031,.041,.163),"marker")
		c.box(body,Vector3(5.524,.65,side*1.229),Vector3(.552,.261,.115),"trim",.03)
	_route(body)
	_bake(body)

func _route(body: Node3D) -> void:
	# Amber dot-matrix destination sign, read from +X towards -Z.
	var rows := ["111 1010 111 101 111 110","001 1010 100 101 010 101",
		"010 1010 110 111 010 110","010 1010 100 101 010 100","010 1111 111 101 010 100"]
	c.box(body,Vector3(5.851,2.748,0),Vector3(.058,.3,1.281),"trim",.027)
	for y in rows.size():
		var line: String = rows[y]
		for x in line.length():
			if line[x]=="1":
				c.box(body,Vector3(5.884,2.748+(2-y)*.043,(11.5-x)*.046),Vector3(.011,.034,.037),"matrix")

func _bake(body: Node3D) -> void:
	c.bake()
	var mesh := body.get_child(-1) as MeshInstance3D
	mesh.name = "ExteriorTrim"
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
