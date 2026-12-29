extends Node3D
## A small animated pedestrian seen through the two windows. This is purely
## scenery: no CharacterBody, AI, calendar entry or career data. Eight rigid
## pieces use the very same vertex-colour material as the rest of the yard.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var coat := Color("bd6341")
var scarf := Color("602e2c")
const LINING := Color("c6ae88")
const SKIN := Color("bc876b")
const WOOL := Color("332e36")
const DENIM := Color("34404c")
const DARK := Color("1e2329")
const SHOPPING := Color("7c9989")
const STEP := 1.214
const CONTACT := .542
const PERIOD := 1.084
const SHANK := .420
const DISTANCE := STEP*46.
const START := -25.
const OFFSET := 1.11
const LEVEL := -6.011
var torso:MeshInstance3D
var arm:MeshInstance3D
var thigh:Array[MeshInstance3D]=[]
var leg:Array[MeshInstance3D]=[]
var shoe:Array[MeshInstance3D]=[]
var travelled:=.0
var paint:RefCounted
var material:Material
var street_actor := false
var has_bag := true

# The crossing animation supplies metres travelled. Switching to a static
# stance at each kerb prevents an elevated foot hanging between cycles.
func pose_on_route(distance: float, pace: float) -> void:
	var sweep := fposmod(distance/STEP+.072,1.)
	_animate(sweep,pace)

func _quilt() -> void:
	for i in 6:
		var y := -.101+i*.098
		var r := .21-.019*sin(float(i)*.78)
		var x := -.009+maxf(y,0.)*.095
		_profile([Vector4(y,x,.146,r),Vector4(y+.02,x,.156,r+.012),
			Vector4(y+.063,x,.158,r+.013),Vector4(y+.096,x,.148,r)],coat,0.,20)
		_profile([Vector4(y,x,.15,r+.006),Vector4(y+.007,x,.151,r+.007)],coat.darkened(.24),0.,20)
		paint._line(Vector3(x+.158,y,0),Vector3(x+.168,y+.098,0),.008,WOOL)
	for side: int in [-1,1]:
		paint._line(Vector3(.164,.486,.086*side),Vector3(.171,.38,.096*side),.006,LINING)
		paint._line(Vector3(.213,.71,.077*side),Vector3(.24,.701,.054*side),.007,WOOL)
		paint._line(Vector3(.22,.685,.066*side),Vector3(.239,.684,.057*side),.005,WOOL)
	paint._line(Vector3(.245,.657,.022),Vector3(.245,.657,-.022),.004,scarf)
	for j in 28:
		var angle := TAU*j/28.
		paint._line(Vector3(.125+.137*cos(angle),.792,.13*sin(angle)),
			Vector3(.098+.101*cos(angle),.868,.113*sin(angle)),.004,WOOL.lightened(.11))


func make(source:RefCounted,surface:Material) -> void:
	name="Evening walk"
	# Re-entering from behind the garages must never blend across the yard.
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	material=surface
	paint=source.get_script().new()
	_body()
	torso=_piece("Scarf and parka")
	_bag()
	arm=_piece("Shopping bag")
	for i in 2:
		var tint:=DENIM if i==0 else DENIM.darkened(.24)
		_trousers(tint)
		thigh.append(_piece("Knee"+str(i)))
		_shin(tint)
		leg.append(_piece("Calf"+str(i)))
		_boot(.92 if i==0 else .7)
		shoe.append(_piece("Winter shoe"+str(i)))
	paint=null
	material=null
	_pose()

func _piece(title:String) -> MeshInstance3D:
	var mesh:=ArrayMesh.new()
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=paint.xyz
	a[Mesh.ARRAY_NORMAL]=paint.normals
	a[Mesh.ARRAY_COLOR]=paint.colors
	a[Mesh.ARRAY_INDEX]=paint.faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var inst:=MeshInstance3D.new()
	inst.name=title
	inst.mesh=mesh
	inst.material_override=material
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(inst)
	paint=paint.get_script().new()
	return inst

# Each section is (vertical ordinate, fore/aft centre, half length, half
# breadth). Warm cuffs, parka seams and casings are built into the mesh.
func _profile(rows:Array,col:Color,side:=.0,segments:=12) -> void:
	var last:=PackedVector3Array()
	var last_tint:=PackedColorArray()
	for j in rows.size():
		var pt:Vector4=rows[j]
		var ring:=PackedVector3Array()
		var tint:=PackedColorArray()
		var raise_t:=.0
		if j>0:
			var prev:Vector4=rows[j-1]
			raise_t=clampf((prev.w-pt.w)/maxf(.016,pt.x-prev.x),-.66,.85)
		for k in segments:
			var a:=TAU*k/segments
			ring.append(Vector3(pt.y+pt.z*cos(a),pt.x,side+pt.w*sin(a)))
			var strength:=clampf(.78+.18*sin(a-.38)+raise_t*.27,.46,1.24)
			tint.append(paint._shade(col,strength))
		if j>0:
			for k in segments:
				var m:=(k+1)%segments
				paint._quad(last[k],last[m],ring[m],ring[k],last_tint[k])
				paint.colors[-3]=paint._twilight(last_tint[m])
				paint.colors[-2]=paint._twilight(tint[m])
				paint.colors[-1]=paint._twilight(tint[k])
		last=ring
		last_tint=tint

func _body() -> void:
	if street_actor:
		_quilt()
	else:
		# Oval contact penumbra baked in local space under the coat, entirely
		# between the cleared path and shoe uppers even at the top of the stride.
		for k in 18:
			var a:=TAU*k/18.
			var b:=TAU*(k+1)/18.
			var centre:=Vector3(-.057,-.829,.012)
			var u:=X*.626*cos(a)+Z*.345*sin(a)
			var v:=X*.626*cos(b)+Z*.345*sin(b)
			paint._quad(centre+.029*u,centre+.029*v,centre+v,centre+u,Color("586775"))
			paint.colors[-2]=paint._twilight(Color("b0bfce"))
			paint.colors[-1]=paint._twilight(Color("b0bfce"))
	# Far arm bent to the pocket, deliberately quieter than the weighted one.
	_profile([Vector4(.088,.103,.057,.067),Vector4(.174,-.051,.077,.081),
		Vector4(.211,-.096,.088,.071),Vector4(.344,-.031,.076,.083),
		Vector4(.496,.034,.09,.078),Vector4(.554,.052,.041,.039)],coat.darkened(.19),-.191)
	_profile([Vector4(-.154,.013,.126,.184),Vector4(-.126,.013,.155,.216),
		Vector4(-.049,-.004,.151,.22),Vector4(.133,-.006,.135,.194),
		Vector4(.226,.009,.142,.207),Vector4(.374,.029,.16,.205),
		Vector4(.491,.043,.15,.226),Vector4(.547,.071,.128,.176),
		Vector4(.581,.088,.089,.092)],coat,.0,13)
	_profile([Vector4(-.157,.01,.133,.188),Vector4(-.146,.01,.146,.204),
		Vector4(-.122,.013,.158,.22)],scarf,.0,12)
	# Ribbed waist stitch and diagonal pocket.
	for j in 3:
		var p:=Vector3(.126,.201+.094*j,.147)
		paint._line(p,p-X*.207-Y*.012,.008,scarf)
	paint._line(Vector3(.041,-.015,.212),Vector3(.106,.092,.183),.014,scarf)
	paint._line(Vector3(.041,-.006,.212),Vector3(.106,.103,.183),.006,LINING)
	# Gathered hood, neck, profile, scarf and knit cap.
	_profile([Vector4(.416,-.062,.062,.105),Vector4(.492,-.115,.102,.164),
		Vector4(.562,-.122,.087,.181),Vector4(.603,-.074,.12,.156),
		Vector4(.629,-.013,.079,.12)],coat.darkened(.15))
	_profile([Vector4(.561,.104,.083,.086),Vector4(.62,.152,.091,.092),
		Vector4(.648,.165,.086,.093),Vector4(.711,.151,.109,.106),
		Vector4(.799,.134,.105,.104),Vector4(.845,.132,.061,.079)],SKIN)
	_profile([Vector4(.668,.243,.012,.014),Vector4(.684,.267,.022,.021),
		Vector4(.720,.245,.013,.018)],SKIN)
	_profile([Vector4(.516,.093,.119,.152),Vector4(.551,.113,.154,.156),
		Vector4(.604,.119,.154,.138),Vector4(.638,.135,.122,.125),
		Vector4(.646,.145,.096,.095)],scarf)
	_profile([Vector4(.576,.111,.16,.153),Vector4(.586,.111,.16,.151)],LINING)
	_profile([Vector4(.695,.1,.09,.105),Vector4(.732,.127,.146,.127),
		Vector4(.812,.122,.133,.13),Vector4(.869,.095,.105,.112),
		Vector4(.902,.064,.054,.064),Vector4(.913,.042,.008,.01)],WOOL)
	_profile([Vector4(.731,.123,.149,.134),Vector4(.776,.124,.152,.137),
		Vector4(.788,.119,.144,.139)],LINING)
	_profile([Vector4(.757,.123,.152,.138),Vector4(.767,.123,.153,.139)],scarf)
	# Cheek and hat silhouette only occupy a few pixels in the final view.
	# Tiny dark features under the brow keep the face legible at the sill.
	_profile([Vector4(.648,.111,.017,.007),Vector4(.679,.11,.022,.011),
		Vector4(.697,.119,.012,.007)],SKIN.darkened(.11),.093,7)
	paint._line(Vector3(.211,.714,.084),Vector3(.243,.709,.054),.009,WOOL,.006)
	paint._line(Vector3(.225,.696,.074),Vector3(.239,.694,.063),.008,WOOL,.004)
	paint._line(Vector3(.136,.654,.119),Vector3(.099,.662,.117),.009,scarf,.004)
	for j in 10:
		var x:float=-.012+j*.0289
		var distance:=clampf((x-.123)/.153,-.97,.97)
		var z:=.138*sqrt(1.-distance*distance)
		paint._line(Vector3(x,.741,z),Vector3(x-.004,.759,z-.001),.006,
			LINING.darkened(.33),.003)
	# Piping sewn into the hood and collar, plus a short scarf tail.
	paint._line(Vector3(-.171,.585,.126),Vector3(-.108,.606,.151),.008,LINING)
	paint._line(Vector3(-.108,.606,.151),Vector3(-.047,.606,.142),.011,LINING)
	paint._line(Vector3(-.139,.574,.153),Vector3(-.169,.472,.163),.051,scarf,.048)
	paint._line(Vector3(-.169,.472,.163),Vector3(-.201,.364,.152),.048,scarf,.051)
	paint._line(Vector3(-.197,.377,.154),Vector3(-.194,.392,.157),.052,LINING)
	for j in 4:
		var a:=Vector3(-.225+j*.014,.366,.151)
		paint._line(a,a-X*.007-Y*(.019+.013*absf(sin(1.46*j))),.005,scarf)


func _bag() -> void:
	# An old shopping bag with a contrasting band. At 20 m the only really
	# legible detail is its silhouette and the way its weight damps the arm.
	_profile([Vector4(-.576,.034,.05,.058),Vector4(-.543,.026,.069,.072),
		Vector4(-.301,-.059,.078,.082),Vector4(-.242,-.053,.091,.093),
		Vector4(-.216,-.047,.082,.088),Vector4(-.048,-.008,.092,.091),
		Vector4(.025,.01,.09,.082),Vector4(.079,.012,.053,.054),
		Vector4(.083,.012,.018,.019)],coat,.018)
	_profile([Vector4(-.592,.04,.055,.05),Vector4(-.548,.034,.066,.074)],scarf,.022)
	_profile([Vector4(-.422,-.017,.079,.081),Vector4(-.413,-.019,.08,.08)],
		coat.darkened(.24),.018,12)
	_profile([Vector4(-.289,-.058,.084,.085),Vector4(-.278,-.055,.083,.086)],
		coat.darkened(.16),.018,12)
	_profile([Vector4(-.132,-.029,.089,.092),Vector4(-.122,-.033,.088,.091)],
		coat.darkened(.18),.018,12)
	paint._line(Vector3(-.047,-.101,.106),Vector3(-.019,-.209,.119),.035,scarf)
	paint._line(Vector3(-.033,-.156,.116),Vector3(-.029,-.174,.118),.038,LINING)

	_profile([Vector4(-.673,.094,.035,.032),Vector4(-.661,.092,.052,.04),
		Vector4(-.608,.059,.059,.055),Vector4(-.574,.045,.041,.041)],WOOL,.035)
	if not has_bag: return
	for side:float in [-1.,1.]:
		var pull:=Vector3(.094,-.63,.045)
		paint._line(pull,pull+X*.079*side-Y*.112,.019,SHOPPING)
	_profile([Vector4(-1.043,.105,.108,.068),Vector4(-1.034,.105,.151,.072),
		Vector4(-.945,.109,.157,.081),Vector4(-.734,.081,.138,.074),
		Vector4(-.711,.091,.112,.061)],SHOPPING,.056,8)
	_profile([Vector4(-.916,.103,.156,.085),Vector4(-.845,.095,.152,.083)],
		LINING,.056,8)
	paint._line(Vector3(.013,-.889,.141),Vector3(.177,-.889,.145),.025,scarf)

func _trousers(tint:Color) -> void:
	_profile([Vector4(-.458,.032,.066,.064),Vector4(-.425,.013,.087,.078),
		Vector4(-.391,.0,.077,.076),Vector4(-.183,.0,.099,.085),
		Vector4(-.041,.02,.114,.091),Vector4(.023,.026,.09,.081)],tint)

func _shin(tint:Color) -> void:
	_profile([Vector4(-.403,.002,.071,.068),Vector4(-.366,.002,.077,.077),
		Vector4(-.332,.003,.067,.071),Vector4(-.273,-.004,.079,.069),
		Vector4(-.156,-.011,.086,.078),Vector4(-.058,.001,.079,.075),
		Vector4(.006,.009,.081,.072),Vector4(.044,.014,.051,.056)],tint)
	_profile([Vector4(-.397,.002,.077,.075),Vector4(-.382,.002,.08,.079)],DARK)

func _boot(k:float) -> void:
	_profile([Vector4(-.079,.054,.127,.058),Vector4(-.061,.057,.141,.069),
		Vector4(-.027,.058,.143,.062),Vector4(-.009,.024,.11,.061),
		Vector4(.025,.001,.082,.072),Vector4(.063,.001,.07,.07),
		Vector4(.1,.004,.079,.078)],DARK.lightened(.06*k))
	_profile([Vector4(-.085,.057,.139,.065),Vector4(-.069,.057,.144,.072),
		Vector4(-.06,.057,.141,.07)],DARK.darkened(.19))
	_profile([Vector4(-.014,.133,.055,.039),Vector4(-.007,.14,.037,.021)],
		Color("919699"))

func _process(delta:float) -> void:
	travelled=wrapf(travelled+delta*(STEP/PERIOD),.0,DISTANCE)
	_pose()

func _pose() -> void:
	var x:=wrapf(OFFSET+travelled,START,START+DISTANCE)
	var sweep:=fposmod(travelled/STEP+.072,1.)
	var offset:=.078*sin(.343*x+.38)-.142*exp(-.505*(x-19.03)*(x-19.03))
	position=Vector3(x,LEVEL,-19.58+offset)
	_animate(sweep,1.)

func _animate(sweep: float, pace: float) -> void:
	var up:=.854-.010*cos(TAU*sweep*2.)*pace
	var roll:=.013*sin(TAU*sweep)*pace
	var twist:=-.049*cos(TAU*sweep)*pace
	torso.position=Vector3(.0,up,roll)
	torso.rotation.y=twist
	arm.position=Vector3(.044+.212*sin(twist),up+.459,.214+roll)
	arm.rotation.z=(-.106 if has_bag else -.32)*cos(TAU*sweep-.21)*pace-.037
	_stride(sweep,0,.087,up,roll,pace)
	_stride(fposmod(sweep+.5,1.),1,-.087,up,roll,pace)

func _stride(t:float,i:int,z:float,up:float,roll:float,pace:float) -> void:
	# The contact foot moves backwards in local space at *exactly* the
	# velocity of the walker. A cycloid brings it forward on the other half,
	# with no pop in position or velocity when the soles touch down.
	var q:=clampf((t-CONTACT)/(1.-CONTACT),.0,1.)
	var dx:=STEP*(CONTACT*.5-t+q-sin(TAU*q)/TAU)
	var toe:float
	if t<CONTACT:
		toe=.136*(1.-smoothstep(.0,.13,t))-.21*smoothstep(CONTACT-.123,CONTACT,t)
	else:
		toe=-.21+.346*smoothstep(.15,.92,q)
	var lift:=.076*pow(maxf(.0,sin(PI*q)),1.42)
	dx = lerpf(.081 if i==0 else -.081,dx,pace)
	toe *= pace
	lift *= pace
	var foot:=.085*cos(toe)+maxf(.082*sin(toe),-.196*sin(toe))+lift
	var fall:=up-foot
	var kneel:=acos(clampf(sqrt(dx*dx+fall*fall)/(SHANK*2.),.0,1.))
	var above:=atan2(dx,fall)+kneel
	var below:=above-2.*kneel
	var hip:=Vector3(.0,up,z+roll*.48)
	thigh[i].position=hip
	thigh[i].rotation.z=above
	leg[i].position=hip+Vector3(sin(above),-cos(above),.0)*SHANK
	leg[i].rotation.z=below
	shoe[i].position=Vector3(dx,foot,z+roll*.48)
	shoe[i].rotation.z=toe
