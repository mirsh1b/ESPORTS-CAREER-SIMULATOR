extends "res://apartment_preview/kitchen/fridge.gd"
const Finish:=preload("res://apartment_preview/tiers/high/finishes.gd")
const Pull:=preload("res://apartment_preview/kitchen/cold_case.gd")

func _materials():
	super._materials()
	Finish.install(c)
	c.materials.worn_enamel=c.materials.hi_appliance
	c.swatch("milk_glaze","ebebe4",.41,.03)
	c.swatch("butter","d2d7d4",.44,.02)
	c.swatch("frost","d9e3e3",.39)
	c.swatch("cold_seal","9aa5a9",.62)
	c.swatch("seal_light","b5bec2",.57)
	c.swatch("crisper_rim","adbcc0",.39)
	c.swatch("crisper","a2c5d15d",.34,.0,0.,true)

func _door():
	# Same contact diameter, panel and magnetic seal as E.
	c.box(panel,Vector3(0,.873,.301),Vector3(.603,1.50,.071),"hi_appliance",.032,Basis.IDENTITY,3)
	c.box(panel,Vector3(0,.872,.268),Vector3(.563,1.43,.019),"seal_light",.009)
	c.box(panel,Vector3(0,.858,.246),Vector3(.495,1.332,.042),"frost",.017)
	for side:float in [-1.,1.]:
		c.box(gasket,Vector3(.276*side,.869,-.011),Vector3(.017,1.416,.016),"cold_seal",.005)
		c.box(gasket,Vector3(.273*side,.869,-.017),Vector3(.007,1.40,.006),"seal_light",.002)
		c.box(gasket,Vector3(0,.869+.705*side,-.011),Vector3(.562,.016,.016),"cold_seal",.004)
		c.box(panel,Vector3(side*.241,.80,.211),Vector3(.015,1.144,.046),"frost",.006)
		var pin:=HANDLE+Vector3(0,.115*side,0)
		c.box(panel,pin-Vector3(0,0,.048),Vector3(.055,.067,.027),"hi_frame",.01)
		c.rod(panel,pin-Vector3(0,0,.047),pin,.015,"wire",16)
		c.cyl(panel,pin-Vector3(0,0,.012),.019,.025,"hi_nickel",14,Basis(Vector3.RIGHT,PI*.5))
	Pull.molded_pull(c,panel,HANDLE)
	c.materials.cast_amber=c.materials.hi_bronze
	var trim:=Vector3(.087,1.447,.33685)
	c.box(panel,trim,Vector3(.166,.037,.0019),"hi_frame",.005)
	c.box(panel,trim+Vector3(.0,-.0005,.0012),Vector3(.147,.024,.00068),"hi_slate",.005)
	for i in 3:
		c.box(panel,trim+Vector3(-.052+.035*i,.0008,.00171),Vector3(.017,.0017,.00025),"hi_diffuser")
	c.box(panel,Vector3(0,.369,.33677),Vector3(.499,.0016,.00062),"hi_bronze")
	# E rack positions, neighboring props and hand clearance remain exact.
	for h in [.289,.700,1.065]:
		c.box(trays,Vector3(0,h,.195),Vector3(.47,.016,.074),"crisper_rim",.005)
		c.box(trays,Vector3(0,h+.029,.162),Vector3(.47,.052,.009),"crisper",.004)
		c.rod(trays,Vector3(-.235,h+.065,.16),Vector3(.235,h+.065,.16),.006,"wire",9)
		for s in [-1,1]:
			c.box(trays,Vector3(.226*s,h+.033,.191),Vector3(.017,.072,.077),"frost",.008)
	Pull.liner(c,trays)
	_egg_rack()
	for i in 3:
		_jar(trays,Vector3(-.116+i*.093,.708,.194),.028,.09+i*.017,["pickle","preserves","brine"][i])
	for i in 4:
		var p:=Vector3(-.124+i*.077,.297,.194)
		var h:=.151+i*.021
		var m:String=["pickle","broth","dark_blue","preserves"][i]
		c.lathe(trays,p,[Vector2(.024,0),Vector2(.028,.014),Vector2(.028,h-.055),Vector2(.014,h-.033),Vector2(.013,h)],m,12)
		c.cyl(trays,p+Vector3(0,h,0),.015,.019,"sage_lid" if i%2 else "dark_blue",12)
