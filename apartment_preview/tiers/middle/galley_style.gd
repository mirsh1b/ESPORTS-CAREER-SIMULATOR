extends "res://apartment_preview/kitchen/counters.gd"
## New semi-matte cabinets around the existing calibrated drain, sink,
## cooker and electrical gap. No borrowed handles/patina on the facade.
const MID_FINISH:=preload("res://apartment_preview/tiers/middle/middle_palette.gd")
var surfaces:=MID_FINISH.new()

func _tiles() -> void:
	var mat:=surfaces.get_surface("porcelain").duplicate() as StandardMaterial3D
	mat.albedo_color=Color("f7e9d0")
	mat.vertex_color_use_as_albedo=false
	for i in 5:
		c.materials["glazed_%d"%i]=mat.duplicate()
	c.materials["middle_galley_tile"]=mat
	c.swatch("middle_joint","929b96",.91,.0)
	c.swatch("middle_socket","c2c7bf",.78,.09)
	c.swatch("middle_pull","656e69",.51,.59)
	c.box(n,Vector3(.854,1.34,.009),Vector3(1.572,.996,.014),"middle_joint")
	for row in 4:
		var y:=.971+float(row)*.227
		for i in 22:
			var x:=.092+float(i)*.069
			c.box(n,Vector3(x,y,.019),Vector3(.066,.223,.009),"middle_galley_tile",.00118)
	c.box(n,Vector3(.818,.864,.024),Vector3(1.524,.0091,.018),"middle_pull",.0015)
	# Flush double outlet, not the starter's external conduit and utility rail.
	var p:=Vector3(1.430,1.214,.034)
	c.box(n,p,Vector3(.123,.074,.013),"middle_socket",.004)
	for x in [-.028,.028]:
		c.cyl(n,p+Vector3(x,.0,.008),.021,.0018,"tile",18,ROT_X)
		for y in [-.006,.006]:
			c.cyl(n,p+Vector3(x,y,.010),.00261,.0012,"middle_joint",11,ROT_X)

func _cabinet() -> void:
	var timber:=surfaces.get_surface("oak").duplicate() as StandardMaterial3D
	timber.albedo_color=Color("bfaa8e")
	timber.vertex_color_use_as_albedo=false
	c.materials["middle_joinery"]=timber
	c.swatch("middle_front","85977a",.72,.071)
	c.swatch("middle_cream","ebe3d0",.795,.04)
	c.swatch("middle_kick","636d66",.746,.11)
	c.swatch("middle_gap","4d5550",.86,.02)
	c.swatch("butter","b0b4a9",.71,.075)
	c.swatch("cherry","939186",.713,.04)
	c.box(n,Vector3(.565,.410,.286),Vector3(.924,.589,.490),"middle_gap",.0045)
	c.box(n,Vector3(.562,.055,.251),Vector3(.924,.110,.420),"middle_kick",.0043)
	c.box(n,Vector3(.565,.123,.307),Vector3(.934,.037,.459),"middle_joinery",.003)
	for x in [.115,.747,1.021]:
		c.box(n,Vector3(x,.433,.280),Vector3(.018,.673,.525),"middle_joinery",.0026)
	c.box(n,Vector3(.454,.757,.531),Vector3(.530,.113,.013),"middle_gap",.0021)
	c.box(n,Vector3(.169,.753,.281),Vector3(.088,.098,.508),"middle_gap",.002)
	c.box(n,Vector3(.841,.753,.279),Vector3(.287,.098,.508),"middle_gap",.002)
	for i in 2:
		var x:=.274+.309*float(i)
		c.box(n,Vector3(x,.462,.551),Vector3(.302,.667,.027),"middle_front",.0037)
		# Edge profile handle integrated into clean slab; no moulding.
		c.box(n,Vector3(x,.771,.570),Vector3(.247,.018,.014),"middle_pull",.0032)
		c.box(n,Vector3(x,.758,.576),Vector3(.230,.0054,.006),"middle_gap",.0017)
	for i in 3:
		var y:=.235+.229*i
		c.box(n,Vector3(.885,y,.549),Vector3(.266,.220,.030),"middle_joinery",.0042)
		c.box(n,Vector3(.884,y+.056,.568),Vector3(.171,.0142,.017),"middle_pull",.0026)
	# The actual basin remains recessed: maintain its exact old cutout.
	_laminate(.101,.221,.044,.608)
	_laminate(.689,1.039,.044,.608)
	_laminate(.221,.689,.044,.147)
	_laminate(.221,.689,.51,.608)
	c.box(n,Vector3(.569,.844,.609),Vector3(.938,.026,.008),"butter",.0024)
	c.box(n,Vector3(.568,.827,.609),Vector3(.937,.005,.009),"middle_joinery",.0018)
	c.box(n,Vector3(.568,.876,.041),Vector3(.937,.039,.022),"butter",.0019)

func _upper() -> void:
	for i in 3:
		var x:=.392+.459*float(i)
		if i==1:
			c.box(n,Vector3(x,1.821,.045),Vector3(.448,.621,.041),"middle_joinery",.003)
			c.box(n,Vector3(x,1.946,.306),Vector3(.442,.35,.027),"middle_cream",.0059)
			c.box(n,Vector3(x,1.762,.173),Vector3(.448,.023,.292),"middle_joinery",.003)
			for j in 3:
				var mug:=Vector3(x-.132+j*.127,1.523,.222)
				c.turned(n,mug,[Vector2(.037,0),Vector2(.045,.089),Vector2(.039,.091),Vector2(.029,.013)],"middle_cream",24)
				c.loop(n,mug+Vector3(.044,.045,0),Vector2(.021,.026),Vector2(.004,.004),"middle_cream",18,6,ROT_X)
			continue
		c.box(n,Vector3(x,1.821,.153),Vector3(.448,.621,.279),"middle_gap",.0039)
		c.box(n,Vector3(x,1.821,.306),Vector3(.442,.599,.027),"middle_cream",.0059)
		c.box(n,Vector3(x,1.525,.323),Vector3(.371,.0127,.0135),"middle_pull",.0028)
		c.box(n,Vector3(x,1.516,.328),Vector3(.342,.0031,.0045),"middle_gap",.0011)
	c.box(n,Vector3(.879,1.507,.180),Vector3(1.427,.030,.313),"middle_joinery",.0041)
	var edge:=c.swatch("middle_diffuser","e1dcc5",.65,.0)
	edge.metallic_specular=.19
	edge.emission_enabled=true
	edge.emission=Color("ffce82")
	edge.emission_energy_multiplier=1.38
	c.box(n,Vector3(.879,1.491,.266),Vector3(1.302,.0085,.023),"middle_diffuser",.0027)

func _rack() -> void:
	# Quiet narrow rail with two grey ceramic cups, away from the tap arc.
	c.rod(n,Vector3(.737,1.165,.101),Vector3(1.389,1.165,.101),.0072,"middle_pull",13)
	for x in [.737,1.389]:
		c.rod(n,Vector3(x,1.165,.101),Vector3(x,1.165,.032),.0077,"middle_pull",13)
	for x in [1.035,1.214]:
		c.rod(n,Vector3(x,1.158,.100),Vector3(x,1.078,.101),.0032,"middle_pull",8)
		c.cyl(n,Vector3(x,1.040,.106),.028,.074,"middle_cream",20)
		c.cyl(n,Vector3(x,1.080,.106),.025,.0025,"middle_pull",20)

func _surface_wear() -> void:
	# Thin bottom quartz joint and faint wipe bands instead of the old
	# paint chips. No simulated dirt patches on the clean working zone.
	c.box(n,Vector3(.813,.861,.576),Vector3(.128,.00031,.00081),"middle_joinery",.0)
