extends RefCounted
const Real:=preload("res://apartment_preview/room/monitor_assets.gd")
const R:=Vector3.RIGHT
const U:=Vector3.UP
const F:=Vector3.BACK
const FRAME:=Color("171e2b")
const ALLOY:=Color("616976")
const RUBBER:=Color("222738")
const SIDE_HEIGHT:=[0.,.464,.487,.527,.598]
const STARTER_DEPTH:=.303

static func bezel(lv:int) -> float:
	return .009 if lv==1 else .009-.0015*lv

static func chassis(d,p:Vector3,w:float,h:float,lv:int,real_visual:=false,portrait:=false) -> void:
	var edge:=bezel(lv)
	if not real_visual:
		d.box(p-F*.009,Vector3(w+edge*2.,h+edge*2.,.017),"starter_satin" if lv==1 else "metal",FRAME,.003)
		if lv==1:
			for s:float in [-1.,1.]:
				d.box(p+R*s*(w*.5+.002),Vector3(.004,h+.005,.002),"rubber",Color("101118"),.0008)
				d.box(p+U*s*(h*.5+.001),Vector3(w,.002,.001),"rubber",Color("101118"))
				for j in 18:
					d.box(p+Vector3(s*(.046+.006*j),.102,-.019),Vector3(.003,.012,.003),"rubber",Color("15171b"),.001)
			for i in 5:
				d.box(p+Vector3(w*.44-i*.012,-h*.5-.009,-.005),Vector3(.007,.002,.005),"starter_satin",ALLOY,.00085)
			d.box(p-U*(h*.5+.009),Vector3(w+.014,.008,.01),"starter_satin",FRAME,.002)
		d.box(p-F*.026,Vector3(w*.67,h*.68,.024),"plastic",FRAME,.011)
		d.box(p-F*.047,Vector3(.108,.108,.023),"metal",ALLOY,.005)
		d.box(p-U*(h*.5+.0045),Vector3(w+edge*2.,.009,.008),"metal",RUBBER,.002)
		for i in 3:
			d.push(p-U*(h*.5+.0047)+R*(i-1)*.005+F*.0043,Basis(F,-.4))
			d.box(Vector3.ZERO,Vector3(.0026,.004,.0006),"metal",Color("d8e1e9"))
			d.pop()
	d.box(p+Vector3(w*.46,-h*.5-.004,.0043),Vector3(.006,.0014,.0007),"lcd_led",Color("97ecff"))
	d.panel(p-F*.0002,R*w,-U*h,"lcd_black",FRAME)
	d.collider("Monitor",p-F*.010,Vector3(w+edge*2.,h+edge*2.,.021) if lv==1 else Vector3(w+.008,h+.012,.021))
	if lv==4:
		if real_visual and not portrait:
			d.ring(p-F*.059,F,.086,.0019,"setup_rgb",Color.WHITE,80,6)
		else:
			for s:float in [-1.,1.]:
				d.push(p+Vector3(s*w*.205,0,-.039),Basis(F,s*.23))
				d.box(Vector3.ZERO,Vector3(.007,h*.41,.004),"setup_rgb",Color.WHITE,.001)
				d.pop()

static func primary(d,p:Vector3,size:Vector2,lv:int) -> void:
	var real_visual:=Real.add(d,"primary_%d"%lv,p)
	chassis(d,p,size.x,size.y,lv,real_visual)
	var foot:=Vector3(0,.762,p.z-.135)
	if lv==1:
		preload("res://apartment_preview/room/starter_setup.gd").mount(d,p,Basis.IDENTITY,false,real_visual)
	elif lv==4 and not real_visual:
		var ceramic:=Color("eef1f7")
		d.box(foot,Vector3(.223,.014,.130),"case_powder",ceramic,.006)
		d.cylinder(foot+U*.006,foot+U*.011,.039,"metal",ALLOY,32)
		d.tube([foot+U*.009,p-F*.135-U*.065,p-F*.107,p-F*.053],.024,"case_powder",ceramic,24,8)
	elif not real_visual:
		for s:float in [-1.,1.]:
			var end:=foot+Vector3(.17*s,0,.139)
			d.tube([foot,end],.008,"metal",ALLOY,8)
			d.cylinder(end-U*.006,end+U*.005,.011,"rubber",RUBBER,12)
			d.tube([foot,foot+Vector3(s*.078,0,-.092)],.008,"metal",ALLOY,8)
		var rise:=p.y-foot.y
		d.box(foot+U*(rise*.5-.002),Vector3(.04,rise,.043),"metal",FRAME,.006)
		d.box(foot+U*(rise-.122)+F*.022,Vector3(.022,.215,.004),"metal",ALLOY,.001)
		d.cylinder(p-F*.143,p-F*.056,.026,"metal",FRAME,20)
		d.tube([p-F*.033+R*.064,p-F*.11+R*.053,foot+U*.058+R*.02,foot-F*.081+U*.005],.003,"rubber",FRAME,7,5)
	if real_visual and lv==4:
		d.tube([p+Vector3(-.037,-size.y*.31,-.043),p+Vector3(-.036,-size.y*.31-.028,-.095),foot+U*.068+R*.025,foot+U*.012-F*.058],.003,"rubber",FRAME,9,5)
	var light:=OmniLight3D.new()
	light.position=d._place*(p-F*.16)
	light.light_color=Color("e3e7fb") if lv==1 else Color("50d3ff")
	if lv==4:
		light.light_color=Color("b38cf4")
		light.light_size=.07 if real_visual else .13
		light.omni_attenuation=1.08
	light.light_energy=(.065 if real_visual else .165) if lv==4 else .65
	light.omni_range=.94
	light.light_specular=.01 if real_visual and lv==4 else .05
	d.root.add_child(light)
	d.moving_parts["BiasLight"]=light
	if lv==1:
		# Soft fill from the front of the LCD follows the same power switch.
		light.light_energy=.16
		var spill:=OmniLight3D.new()
		spill.position=d._place.basis*(F*.63+U*.21-R*.08)
		spill.light_color=Color("b8d5ff")
		spill.light_energy=.49
		spill.omni_attenuation=1.1
		spill.omni_range=1.32
		# This is diffuse LCD bounce. A specular return on the source
		# surface creates a bright patch over the browser.
		spill.light_specular=0.
		spill.light_size=.26
		light.add_child(spill)

static func secondary(d,lv:int,half_width:float) -> void:
	var h:float=SIDE_HEIGHT[lv]
	var w:=h*9./16.
	var turn:=Basis(U,.48)
	# Measure the gap from the outside of both bezels, including the angled panel.
	var starter:bool=d.gear.get("monitor")==1
	var gap:=bezel(1)+bezel(lv)*turn.x.x+.006 if starter else .018
	var y:=maxf(1.104,.857+h*.5+bezel(lv)) if starter else 1.104
	var center:=Vector3(-half_width-gap,y,STARTER_DEPTH if starter else .255)-turn.x*w*.5
	if d.gear.get("monitor") in [2,3]:
		var curve:=preload("res://apartment_preview/room/curved_display.gd")
		var mono:bool=d.gear.monitor==2
		var pivot:=curve.MONO_P if mono else curve.WIDE_P
		center.x+=pivot.x
		center.z=pivot.z+(.023 if mono else .047)+turn.x.z*(-w*.5)
		center.y=maxf(center.y,.858+h*.5+bezel(lv))
	if d.gear.get("desk")==2:
		center.y=maxf(center.y,.824+h*.5+bezel(lv))
	if lv==1:
		preload("res://apartment_preview/room/starter_setup.gd").mount(d,center,turn,true)
	else:
		var mount:=center-turn.z*.077
		var base:=Vector3(center.x,.768,.094) if lv==4 else Vector3(-.368,.768,.049)
		# Keep the entire 97 mm clamp clear of the relief and cable rail.
		match d.gear.get("desk"):
			2,4:base.z=maxf(base.z,.086)
			3:
				base.z=.183
				if base.x>-.535:base.y+=.003
		var elbow:=Vector3(-.539,1.043,.125)
		var coat:=Color("eaeef9") if lv==4 else FRAME
		if lv==4:
			d.shade(base-U*.0124,.145,.143,.61)
			if not Real.arm_available(true):d.cylinder(base+U*.013,base+U*.02,.03,"metal",ALLOY,26)
		if Real.arm_available(lv==4):
			var suffix:="_white" if lv==4 else "_dark"
			Real.add(d,"arm_base"+suffix,base)
			for pair in [[base+U*.244,elbow],[elbow,mount]]:
				Real.span(d,"arm_link"+suffix,pair[0],pair[1])
				Real.add(d,"arm_hinge"+suffix,pair[1])
		else:
			d.box(base,Vector3(.104 if lv==4 else .076,.026,.097),"metal",coat,.006)
			d.cylinder(base,base+U*.283,.020 if lv==4 else .016,"metal",coat if lv==4 else ALLOY,24)
			for pair in [[base+U*.244,elbow],[elbow,mount]]:
				d.cylinder(pair[0],pair[1],.021 if lv==4 else .015,"case_powder" if lv==4 else "metal",coat,16 if lv==4 else 10)
				d.cylinder(pair[1]-U*.021,pair[1]+U*.021,.021,"metal",ALLOY,24)
		var cable_end:=center
		if Real.available("secondary_%d"%lv):cable_end=center-turn.z*.047-turn.x*w*.31-U*.05
		d.tube([base,base+U*.234,elbow-U*.021,mount-U*.021,cable_end],.0033,"rubber",RUBBER,7,4)
	d.push(center,turn)
	var real_visual:=Real.add(d,"secondary_%d"%lv,Vector3.ZERO)
	chassis(d,Vector3.ZERO,w,h,lv,real_visual,true)
	if lv!=1:d.cylinder(-F*.08,-F*.056,.023,"metal",FRAME,20)
	# A separate powered layer leaves the browser and its pointer on display one.
	d._moving_begin("Portrait")
	var panel:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(w,h)
	panel.mesh=quad
	panel.material_override=d.mats.get_surface("browser_side")
	panel.transform=d._place
	panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.root.add_child(panel)
	var clock:=Label3D.new()
	clock.name="SideClock"
	clock.font=preload("res://assets/career_home/inter/Inter_700Bold.ttf")
	clock.font_size=96
	clock.pixel_size=h*.00050
	clock.outline_size=0
	clock.position=Vector3(0,-h*.441,.001)
	clock.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.add_child(clock)
	d._moving_end()
	d.pop()

# Replace the obstructing freestanding lamp and speakers with a bar light
# and a low soundbar. The rocker remains at the fixed hand contact point.
static func accessories(d) -> void:
	var base:=Vector3(-.609,.765,.214)
	d.box(base,Vector3(.106,.02,.08),"metal",ALLOY,.006)
	d._moving_begin("Rocker")
	d.cylinder(base+U*.01,base+U*.023,.011,"metal",FRAME,18)
	d._moving_end()
	var emitter:=Vector3(0,1.358,.289)
	if d.gear.get("monitor")==4:
		emitter.y=1.312
		# Rear jaw, bridge over the bezel and visible retaining lip.
		d.box(Vector3(0,1.284,.236),Vector3(.064,.043,.022),"metal",FRAME,.004)
		d.box(Vector3(0,1.3,.263),Vector3(.069,.014,.056),"metal",FRAME,.003)
		d.box(Vector3(0,1.295,.265),Vector3(.059,.009,.007),"rubber",RUBBER,.001)
		d.box(emitter,Vector3(.052,.024,.037),"metal",ALLOY,.004)
	else:
		var rail:=.084 if d.gear.get("desk") in [3,4] else .035
		d.tube([base,Vector3(-.634,.786,rail),Vector3(-.634,1.352,rail),
			Vector3(0,1.352,rail),emitter],.007,"metal",FRAME,12)
	_bar_housing(d,emitter)
	d.panel(emitter-U*.0091,R*.39,-F*.016,"bulb",Color("dcf0ff"))
	d.desk_light=SpotLight3D.new()
	d.desk_light.light_color=Color("d4e5ff")
	d.desk_light.light_energy=1.14
	d.desk_light.spot_range=1.65
	d.desk_light.spot_angle=58.
	var pos:Vector3=d._place*(emitter-U*.013)
	var target:Vector3=d._place*Vector3(0,.77,.535)
	d.desk_light.transform=Transform3D(Basis.looking_at(target-pos,U),pos)
	d.root.add_child(d.desk_light)
	d.desk_bounce=OmniLight3D.new()
	d.desk_bounce.position=d._place*Vector3(-.37,.93,.404)
	d.desk_bounce.light_energy=.24
	d.desk_bounce.light_color=Color("7eefff")
	d.desk_bounce.omni_range=1.02
	d.root.add_child(d.desk_bounce)
	if d.gear.get("desk")==4:
		d.desk_light.light_color=Color("fff6ed")
		d.desk_light.light_energy=.42
		d.desk_light.spot_angle=51.
		d.desk_light.light_size=.072
		d.desk_bounce.light_color=Color("eaefff")
		d.desk_bounce.light_energy=.07
		d.desk_bounce.position=d._place*Vector3(-.59,1.10,.64)
		d.panel(emitter+F*.0166-U*.004,R*.398,-U*.004,"bulb",Color("fcf6ef"))
		d.set_lamp(true)
		return
	d.set_lamp(true)
	_soundbar(d)

static func _soundbar(d) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("soundbar_compact",Vector3(0,.784,.335))],Callable(_native_soundbar).bind(d))

static func _native_soundbar(d) -> void:
	d.box(Vector3(0,.784,.335),Vector3(.437,.058,.068),"plastic",FRAME,.015)
	for x:float in [-.159,-.095,.095,.159]:
		d.cylinder(Vector3(x,.785,.366),Vector3(x,.785,.37),.023,"speaker_cone",RUBBER,24)
		d.ring(Vector3(x,.785,.371),F,.022,.001,"metal",ALLOY,24,5)

static func _bar_housing(d,emitter:Vector3) -> void:
	var remodel := preload("res://apartment_preview/room/accessory_remodel.gd")
	remodel.replace(d,[remodel.specification("monitor_lightbar",emitter)],Callable(_native_bar_housing).bind(d,emitter))

static func _native_bar_housing(d,emitter:Vector3) -> void:
	d.box(emitter,Vector3(.419,.018,.033),"metal",FRAME,.008)
