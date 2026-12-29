extends RefCounted
## Local +X is forward. Each moving piece has a single vertex-colour draw.
const Walk := preload("res://apartment_preview/streets/common/walk_cycle.gd")
const Portrait := preload("res://apartment_preview/streets/common/portrait.gd")
const Craft := preload("res://apartment_preview/kitchen/craft.gd")
const Pool := preload("res://apartment_preview/streets/common/motor_pool.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var c := Craft.new()
var holder := Node3D.new()
var fabric := ShaderMaterial.new()
var palette := {}
var style: int
var face: int

static func create(coat: String, scarf: String, look: int) -> Walk:
	var tailor := new()
	return tailor._make(Color(coat),Color(scarf),look)

func _make(coat: Color, scarf: Color, look: int) -> Walk:
	style = look%5
	face = 5 if look==5 else style
	var skin := Color(["cc947c","b98468","ba876d","d7a185","784937","c98d76"][face])
	palette = {
		"shell":coat,"hem":coat.darkened(.29),"seam":coat.lightened(.14),
		"zip":Color("9e9991"),"wool":scarf,"rib":scarf.darkened(.25),
		"denim":Color(["344154","272a34","475361","333844","303132"][style]),
		"ink":Color("171a20"),"sole":Color("27282a"),"lace":Color("cfb995"),
		"leather":Color(["714735","412f2e","272730","7a4d36","272c36"][style]),
		"face":skin,"warm":skin.darkened(.13),"ear":skin*Color(1.,.92,.93),
		"hair":Color(["553529","34202a","211b1b","824125","221c1c","837b76"][face]),
		"hat":Color(["333842","eee0c6","25303b","753942","262433"][style]),
		"canvas":Color(["a88157","37413d","603a29","4d3342","b59169"][style])
	}
	fabric.shader = preload("res://apartment_preview/streets/common/outerwear.gdshader")
	fabric.set_shader_parameter("portraits",preload("res://apartment_preview/streets/textures/faces.png"))
	fabric.set_shader_parameter("swatches",preload("res://apartment_preview/streets/textures/cloth.png"))
	var actor := Walk.new()
	actor.name = "Pedestrian"
	actor.style = style
	actor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_jacket()
	actor.body = _piece(actor,"Jacket")
	_head()
	actor.head = _piece(actor.body,"Head")
	for i in 2:
		var s := 1. if i==0 else -1.
		_sleeve(s)
		actor.upper.append(_piece(actor.body,"Shoulder"+str(i)))
		_glove(s)
		actor.fore.append(_piece(actor.upper[i],"Elbow"+str(i)))
		_trousers(s)
		actor.thigh.append(_piece(actor,"Hip"+str(i)))
		_calf(s)
		actor.shin.append(_piece(actor,"Knee"+str(i)))
		_boot(s)
		actor.shoe.append(_piece(actor,"Boot"+str(i)))
	if look==6:
		_pram()
		_piece(actor,"Pram")
		actor.pram = true
	elif style==0 or style==3:
		_satchel()
		actor.bag = _piece(actor,"Tote")
	holder.free()
	var pool := Pool.new()
	pool.contact(actor,Vector2(3.35,3.35),.026,true)
	actor.shadow = ShaderMaterial.new()
	actor.shadow.shader = preload("res://apartment_preview/streets/common/silhouette.gdshader")
	actor.get_node("Contact").material_override = actor.shadow
	for i in 2:
		var shadow := Node3D.new()
		actor.add_child(shadow)
		pool.contact(shadow,Vector2(.576,.293),.022,true)
		actor.contacts.append(shadow)
	actor.pose_on_route(0.,0.,0.)
	return actor

func _piece(parent: Node3D, label: String) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var ids := PackedInt32Array()
	for key in c.batches[holder]:
		var part: Craft.Batch = c.batches[holder][key]
		var offset := points.size()
		points.append_array(part.points)
		normals.append_array(part.normals)
		if key=="ear":
			for point in part.points:
				uv.append(Portrait.ear_uv(point,face))
		else:
			uv.append_array(part.uv)
		var dye: Color = palette[key]
		var kind := 0
		match key:
			"face": kind = 1
			"ear": kind = 7
			"shell","hem","seam","canvas": kind = 2
			"hat","wool","rib": kind = 3
			"denim": kind = 4
			"hair": kind = 5
		if key in ["shell","hem"] and label=="Jacket":
			kind = 6 if style in [0,2] else 8
		for i in part.normals.size():
			var local := part.points[i]
			var shade := .93+.07*part.normals[i].y
			if label=="Jacket" and key=="shell":
				shade *= 1.-.33*smoothstep(.33,.51,local.y)
				shade *= 1.-.17*smoothstep(.132,.195,absf(local.z))
			if label.begins_with("Hip"): shade *= 1.-.29*smoothstep(-.19,0.,local.y)
			colors.append(Color(dye.r*shade,dye.g*shade,dye.b*shade,.1*kind))
		for j in part.indices: ids.append(j+offset)
	c.batches.clear()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = fabric
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(part)
	return part

# Cross-sections in metres: height, forward offset, depth radius, width radius.
func _cut(rows: Array, key: String, segments := 14) -> void:
	var batch := c._batch(holder,key)
	for i in rows.size():
		var row: Vector4 = rows[i]
		var diff: Vector4 = rows[mini(i+1,rows.size()-1)]-rows[maxi(i-1,0)]
		var first := batch.points.size()
		for j in segments:
			var a := TAU*j/segments
			var at := Vector3(row.y+row.z*cos(a),row.x,row.w*sin(a))
			if key=="denim" or (key=="shell" and row.w<.09):
				at.y += .007*sin(a*2.+row.x*15.)+.007*cos(a+row.x*9.)
				at.x += .003*sin(a*3.+row.x*26.)
			var around := Vector3(-row.z*sin(a),0,row.w*cos(a))
			var up := Vector3(diff.y+diff.z*cos(a),diff.x,diff.w*sin(a))
			batch.add(at,up.cross(around).normalized(),Vector2.ZERO)
			if i:
				var p := first+j
				var next := first+(j+1)%segments
				batch.quad(p-segments,p,next,next-segments)
		for j in range(1,segments-1):
			if i==0 or i==rows.size()-1:
				batch.indices.append_array(PackedInt32Array([first,first+j,first+j+1]))

func _jacket() -> void:
	var long_coat := style in [1,3]
	var hem := -.123 if long_coat else -.075
	var wide := 1. if style in [0,2,4] else .93
	_cut([Vector4(hem,.014,.194,.239),Vector4(hem+.028,.012,.188,.234),
		Vector4(-.022,.009,.169,.219),Vector4(.034,0,.146,.204),Vector4(.164,.004,.123,.164*wide),
		Vector4(.355,.012,.139,.191*wide),Vector4(.441,.014,.132,.225*wide),
		Vector4(.494,.017,.106,.193*wide),Vector4(.537,.022,.079,.084)],"shell",20)
	if style in [0,2]:
		for i in 6:
			var h := -.081+.09*i
			var r := .182+.022*absf(i-2.5)*.49
			var depth := .138+absf(i-2.5)*.008
			_cut([Vector4(h,.006,depth-.006,r-.006),Vector4(h+.019,.006,depth+.003,r+.004),
				Vector4(h+.056,.006,depth+.004,r+.006),Vector4(h+.088,.006,depth-.006,r-.006)],"shell",18)
			_cut([Vector4(h,.006,depth-.004,r-.003),Vector4(h+.005,.006,depth-.003,r-.002)],"hem",18)
	c.pipe(holder,[Vector3(.207,hem,0),Vector3(.18,-.022,0),Vector3(.153,.034,0),Vector3(.154 if style in [0,2] else .13,.163,0),
		Vector3(.162,.355,0),Vector3(.158,.444,0),Vector3(.123,.507,0)],.008,"hem",8)
	if long_coat:
		for i in 4:
			c.egg(holder,Vector3([.146,.128,.127,.141][i],.033+.088*i,-.039),Vector3(.01,.014,.014),"ink",7,4)
	else:
		c.box(holder,Vector3(.17,.37,0),Vector3(.009,.051,.015),"zip")
	for s: float in [-1.,1.]:
		c.rod(holder,Vector3(.112,.129,.135*s),Vector3(.062,.014,.191*s),.012,"hem",6)
		c.rod(holder,Vector3(.121,.126,.136*s),Vector3(.073,.021,.19*s),.004,"seam",5)
	# Collar, hood and folded scarf.
	c.egg(holder,Vector3(-.097,.457,0),Vector3(.099,.098,.173),"hem",16,8)
	c.egg(holder,Vector3(-.087,.496,0),Vector3(.093,.083,.167),"shell",16,8)
	c.cyl(holder,Vector3(.023,.561,0),.059,.166,"warm",24)
	for i in 3:
		c.egg(holder,Vector3(.022,.49+.033*i,0),Vector3(.135-i*.015,.044,.143-i*.011),
			"wool" if i!=1 else "rib",32,13,Basis(X,.194-.146*i)*Basis(Z,.077*sin(i*3.8)))
	if style in [1,3]:
		c.box(holder,Vector3(.153,.364,.065),Vector3(.039,.269,.084),"wool",.018,Basis(X,-.146)*Basis(Z,.043),3)
		for j in 6:
			c.rod(holder,Vector3(.161,.244,.05+j*.013),Vector3(.16,.198+.007*sin(j),.046+j*.013),.004,"rib",4)
	if style in [2,4]:
		c.box(holder,Vector3(-.185,.259,0),Vector3(.212,.45,.339),"canvas",.074,Basis(Z,-.064),2)
		c.box(holder,Vector3(-.286,.18,0),Vector3(.092,.217,.279),"leather",.033)
		c.box(holder,Vector3(-.333,.223,0),Vector3(.009,.014,.241),"zip")
		for s: float in [-1.,1.]:
			c.pipe(holder,[Vector3(-.194,.429,.106*s),Vector3(.01,.498,.16*s),Vector3(.134,.413,.139*s),
				Vector3(.13,.317,.119*s),Vector3(.088,.185,.151*s),Vector3(-.168,.089,.148*s)],.024,"leather",7,true)

func _head() -> void:
	Portrait.build(c._batch(holder,"face"),face)
	# Skull and sideburns sit behind the cheek mesh, clear of the temples.
	c.egg(holder,Vector3(-.043,.004,0),Vector3(.071,.098,.079),"hair",22,13)
	c.egg(holder,Vector3(-.012,-.049,0),Vector3(.05,.057,.058),"warm",20,12)
	for s: float in [-1.,1.]:
		c.egg(holder,Vector3(-.002,-.021,s*.074),Vector3(.016,.03,.011),"ear",18,11,Basis(Z,.16))
		if style in [1,3]:
			for j in 6:
				var x := -.077+.018*j
				var z := s*(.062+.024*sin(.24+.439*j))
				var length := .098+.014*sin(j*1.94)+(.032 if style==3 else .0)
				c.egg(holder,Vector3(x,-.063,z),Vector3(.024,length,.014),"hair",10,9,Basis(Z,-.14+.09*sin(j)))
			c.egg(holder,Vector3(.023,-.026,s*.076),Vector3(.013,.062,.008),"hair",10,8,Basis(Z,.15))
		else:
			c.egg(holder,Vector3(.014,.007,s*.072),Vector3(.014,.036,.006),"hair",10,6,Basis(Z,.11))
	if style==2:
		c.egg(holder,Vector3(.002,.059,0),Vector3(.108,.073,.094),"hat",28,13)
		c.egg(holder,Vector3(.114,.036,0),Vector3(.089,.009,.093),"hat",26,7,Basis(Z,-.092))
		c.pipe(holder,[Vector3(.126,.043,-.089),Vector3(.18,.034,-.062),
			Vector3(.199,.03,0),Vector3(.18,.034,.062),Vector3(.126,.043,.089)],.003,"ink",6)
	else:
		_cut([Vector4(.03,0,.101,.091),Vector4(.07,-.009,.104,.096),
			Vector4(.094,-.013,.102,.093),Vector4(.108,-.017,.093,.083),
			Vector4(.121,-.023,.081,.072),Vector4(.132,-.027,.058,.053),
			Vector4(.138,-.031,.035,.032),Vector4(.142,-.033,.004,.004)],"hat",32)
		_cut([Vector4(.023,0,.104,.094),Vector4(.026,0,.11,.099),
			Vector4(.057,-.004,.11,.099),Vector4(.061,-.005,.108,.097)],"hat",34)
		c.loop(holder,Vector3(0,.026,0),Vector2(.109,.098),Vector2(.002,.003),"hat",32,5)
		if style==1: c.egg(holder,Vector3(-.038,.155,0),Vector3.ONE*.043,"hat",10,6)


func _sleeve(side: float) -> void:
	_cut([Vector4(-.341,0,.062,.066),Vector4(-.306,0,.076,.073),
		Vector4(-.292,.002,.071,.068),Vector4(-.274,.003,.075,.072),
		Vector4(-.237,-.006,.071,.069),Vector4(-.121,0,.085,.081),
		Vector4(-.033,.005,.089,.079),Vector4(.033,.004,.078,.073),Vector4(.058,0,.056,.055),Vector4(.071,0,.03,.029)],"shell",20)
	if style in [0,2,4]:
		for y: float in [-.237,-.137]:
			c.loop(holder,Vector3(0,y,0),Vector2(.079,.075),Vector2(.003,.004),"hem",12,4)
		c.box(holder,Vector3(.003,-.105,side*.081),Vector3(.087,.054,.013),"hem",.005)
		c.box(holder,Vector3(.007,-.103,side*.089),Vector3(.051,.008,.006),"lace")

func _glove(side: float) -> void:
	_cut([Vector4(-.271,0,.054,.055),Vector4(-.242,0,.064,.059),
		Vector4(-.217,-.002,.067,.062),Vector4(-.208,0,.061,.058),
		Vector4(-.193,.003,.066,.063),Vector4(-.167,.004,.064,.061),
		Vector4(-.126,0,.072,.066),Vector4(-.068,.007,.072,.067),Vector4(0,0,.073,.065),
		Vector4(.051,0,.049,.048)],"shell")
	c.cyl(holder,Vector3(0,-.266,0),.063,.045,"hem",12)
	c.egg(holder,Vector3(.002,-.315,0),Vector3(.049,.079,.039),"sole",10,7)
	c.egg(holder,Vector3(.039,-.307,-side*.021),Vector3(.021,.045,.02),"ink",8,5,Basis(Z,.26))
	for j in 3:
		c.rod(holder,Vector3(.032-j*.021,-.327,.03*side),Vector3(.029-j*.021,-.378,.015*side),.01,"sole",6)

func _trousers(side: float) -> void:
	_cut([Vector4(-.478,.008,.048,.045),Vector4(-.446,.006,.071,.062),
		Vector4(-.384,.009,.071,.067),Vector4(-.367,.006,.068,.064),
		Vector4(-.354,.004,.073,.069),Vector4(-.332,0,.074,.068),
		Vector4(-.224,0,.088,.076),Vector4(-.096,-.006,.079,.069),Vector4(-.035,-.009,.075,.069),
		Vector4(.048,-.006,.101,.082)],"denim")
	c.pipe(holder,[Vector3(-.005,-.098,.068*side),Vector3(-.003,-.224,.076*side),
		Vector3(0,-.332,.068*side),Vector3(.006,-.422,.064*side)],.0019,"denim",5)

func _calf(side: float) -> void:
	_cut([Vector4(-.403,0,.057,.058),Vector4(-.366,.002,.071,.068),Vector4(-.344,.005,.063,.062),
		Vector4(-.318,-.003,.067,.06),
		Vector4(-.299,-.005,.059,.056),Vector4(-.289,-.002,.065,.063),
		Vector4(-.276,-.004,.058,.057),Vector4(-.248,-.006,.059,.059),
		Vector4(-.136,-.019,.075,.069),Vector4(-.064,-.004,.065,.067),
		Vector4(-.009,.011,.068,.062),Vector4(.038,.013,.043,.05)],"denim")
	c.rod(holder,Vector3(-.006,-.069,.063*side),Vector3(0,-.341,.058*side),.002,"denim",5)
	c.cyl(holder,Vector3(0,-.372,0),.071,.024,"hem" if style==2 else "ink",12)

func _boot(side: float) -> void:
	_cut([Vector4(-.085,.053,.124,.058),Vector4(-.07,.053,.133,.064),
		Vector4(-.053,.052,.131,.061),Vector4(-.042,.05,.127,.057)],"sole",18)
	_cut([Vector4(-.062,.052,.134,.065),Vector4(-.055,.052,.134,.065)],"zip",18)
	c.egg(holder,Vector3(.069,-.021,0),Vector3(.118,.048,.058),"leather",14,8)
	c.box(holder,Vector3(.009,.011,0),Vector3(.148,.126,.112),"leather",.047)
	for j in 3:
		c.rod(holder,Vector3(.071+.013*j,.045-.013*j,-.031),
			Vector3(.079+.013*j,.036-.013*j,.031),.005,"lace",5)
	c.box(holder,Vector3(-.051,.045,.051*side),Vector3(.02,.041,.013),"canvas")

func _satchel() -> void:
	c.box(holder,Vector3(0,-.289,0),Vector3(.328,.293,.123),"canvas",.034)
	c.box(holder,Vector3(.001,-.159,0),Vector3(.329,.042,.129),"leather",.018)
	for s: float in [-1.,1.]:
		c.pipe(holder,[Vector3(-.086,-.179,s*.055),Vector3(-.042,-.021,0),
			Vector3(.042,-.021,0),Vector3(.086,-.179,s*.055)],.009,"leather",6)
	c.box(holder,Vector3(0,-.197,.067),Vector3(.062,.035,.01),"lace")


func _pram() -> void:
	var axis := Basis(X,PI*.5)
	c.box(holder,Vector3(.874,.594,0),Vector3(.806,.304,.504),"hem",.122,Basis.IDENTITY,2)
	c.egg(holder,Vector3(1.057,.742,0),Vector3(.273,.259,.26),"shell",16,10)
	for y: float in [.62,.687]:
		c.rod(holder,Vector3(1.272,y,-.177),Vector3(1.272,y,.177),.015,"hem",6)
	c.box(holder,Vector3(1.27,.655,0),Vector3(.12,.159,.353),"hem",.035)
	c.box(holder,Vector3(1.334,.696,0),Vector3(.013,.029,.146),"lace")
	c.box(holder,Vector3(.861,.788,0),Vector3(.091,.322,.473),"ink",.044,Basis(Z,-.416))
	c.box(holder,Vector3(.687,.723,0),Vector3(.446,.09,.483),"wool",.041)
	c.rod(holder,Vector3(.409,.996,-.253),Vector3(.409,.996,.253),.019,"leather",10)
	for side: float in [-1.,1.]:
		var z := .243*side
		c.rod(holder,Vector3(.409,.996,z),Vector3(1.161,.12,z),.015,"sole",8)
		c.rod(holder,Vector3(.56,.134,z),Vector3(1.236,.596,z),.015,"zip",8)
		c.cyl(holder,Vector3(.864,.442,z),.052,.046,"sole",12,axis)
		for x: float in [.56,1.161]:
			c.cyl(holder,Vector3(x,.133,z),.132,.053,"ink",20,axis)
			c.cyl(holder,Vector3(x,.133,z+side*.029),.086,.014,"zip",16,axis)
			c.cyl(holder,Vector3(x,.133,z+side*.042),.044,.018,"sole",14,axis)
