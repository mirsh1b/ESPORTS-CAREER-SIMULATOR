extends RefCounted
## Local +X is forward. Each moving piece has a single vertex-colour draw.
const Walk := preload("res://apartment_preview/streets/common/walk_cycle.gd")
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

static func create(coat: String, scarf: String, look: int) -> Walk:
	var tailor := new()
	return tailor._make(Color(coat),Color(scarf),look)

func _make(coat: Color, scarf: Color, look: int) -> Walk:
	style = look%5
	var skin := Color(["d19978","c78b6e","ad7154","e2ae90","855342"][style])
	palette = {
		"shell":coat,"hem":coat.darkened(.29),"seam":coat.lightened(.14),
		"zip":Color("9e9991"),"wool":scarf,"rib":scarf.darkened(.25),
		"denim":Color(["344154","272a34","475361","333844","303132"][style]),
		"ink":Color("171a20"),"sole":Color("27282a"),"lace":Color("cfb995"),
		"leather":Color(["714735","412f2e","272730","7a4d36","272c36"][style]),
		"skin":skin,"warm":skin.darkened(.15),"lip":skin*Color(.81,.59,.63),
		"hair":Color(["553529","34202a","211b1b","975639","221c1c"][style]),
		"hat":Color(["333842","eee0c6","25303b","753942","262433"][style]),
		"canvas":Color(["a88157","37413d","603a29","4d3342","b59169"][style])
	}
	fabric.shader = preload("res://apartment_preview/streets/common/outerwear.gdshader")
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
	pool.contact(actor,Vector2(1.43,.79),.026,true)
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
	var ids := PackedInt32Array()
	for key in c.batches[holder]:
		var part: Craft.Batch = c.batches[holder][key]
		var offset := points.size()
		points.append_array(part.points)
		normals.append_array(part.normals)
		var dye: Color = palette[key]
		var cloth := 1. if key in ["hat","shell","hem","wool","seam","denim","canvas","rib"] else 0.
		for normal in part.normals:
			var shade := .89+.11*normal.y
			colors.append(Color(dye.r*shade,dye.g*shade,dye.b*shade,cloth))
		for j in part.indices: ids.append(j+offset)
	c.batches.clear()
	arrays[Mesh.ARRAY_VERTEX] = points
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
	var hem := -.143 if long_coat else -.075
	var wide := 1. if style in [0,2,4] else .93
	_cut([Vector4(hem,.018,.183,.239),Vector4(hem+.028,.016,.178,.234),
		Vector4(.034,0,.146,.204),Vector4(.164,.004,.123,.164*wide),
		Vector4(.355,.012,.139,.191*wide),Vector4(.441,.014,.132,.209*wide),
		Vector4(.494,.017,.106,.177*wide),Vector4(.537,.022,.079,.084)],"shell",20)
	if style in [0,2]:
		for i in 6:
			var h := -.081+.09*i
			var r := .182+.022*absf(i-2.5)*.49
			var depth := .138+absf(i-2.5)*.008
			_cut([Vector4(h,.006,depth-.006,r-.006),Vector4(h+.019,.006,depth+.003,r+.004),
				Vector4(h+.056,.006,depth+.004,r+.006),Vector4(h+.088,.006,depth-.006,r-.006)],"shell",18)
			_cut([Vector4(h,.006,depth-.004,r-.003),Vector4(h+.005,.006,depth-.003,r-.002)],"hem",18)
	c.pipe(holder,[Vector3(.158,hem,0),Vector3(.158,.163,0),Vector3(.171,.401,0),Vector3(.123,.507,0)],.008,"hem",6)
	if long_coat:
		for i in 4:
			c.egg(holder,Vector3(.145,.033+.088*i,.044),Vector3(.01,.014,.014),"ink",7,4)
	else:
		c.box(holder,Vector3(.177,.37,0),Vector3(.009,.051,.015),"zip")
	for s: float in [-1.,1.]:
		c.rod(holder,Vector3(.112,.129,.135*s),Vector3(.062,.014,.191*s),.012,"hem",6)
		c.rod(holder,Vector3(.121,.126,.136*s),Vector3(.073,.021,.19*s),.004,"seam",5)
	# Collar, hood and folded scarf.
	c.egg(holder,Vector3(-.097,.457,0),Vector3(.099,.098,.173),"hem",16,8)
	c.egg(holder,Vector3(-.087,.496,0),Vector3(.093,.083,.167),"shell",16,8)
	c.cyl(holder,Vector3(.041,.56,0),.066,.169,"warm",14)
	for i in 3:
		c.egg(holder,Vector3(.045,.494+.035*i,0),Vector3(.135-i*.011,.049,.147-i*.011),
			"wool" if i!=1 else "rib",16,7,Basis(X,.12-.11*i))
	if style in [1,3]:
		c.box(holder,Vector3(.16,.364,.072),Vector3(.039,.265,.084),"wool",.015,Basis(X,-.146))
		for j in 6:
			c.rod(holder,Vector3(.161,.249,.06+j*.013),Vector3(.16,.201,.057+j*.013),.004,"rib",4)
	if style in [2,4]:
		c.box(holder,Vector3(-.185,.259,0),Vector3(.212,.45,.339),"canvas",.074,Basis(Z,-.064),2)
		c.box(holder,Vector3(-.286,.18,0),Vector3(.092,.217,.279),"leather",.033)
		c.box(holder,Vector3(-.333,.223,0),Vector3(.009,.014,.241),"zip")
		for s: float in [-1.,1.]:
			c.pipe(holder,[Vector3(-.194,.429,.106*s),Vector3(.01,.498,.16*s),Vector3(.134,.413,.139*s),
				Vector3(.13,.317,.119*s),Vector3(.088,.185,.151*s),Vector3(-.168,.089,.148*s)],.024,"leather",7,true)

func _head() -> void:
	# Jaw, cheekbones and temples taper into the neck below the ears.
	_cut([Vector4(-.106,.054,.027,.039),Vector4(-.092,.036,.056,.055),
		Vector4(-.052,.016,.079,.073),Vector4(-.021,.009,.087,.08),
		Vector4(.003,.002,.088,.078),Vector4(.035,0,.096,.081),
		Vector4(.073,-.009,.088,.076),Vector4(.104,-.013,.051,.052)],"skin",24)
	c.egg(holder,Vector3(-.047,.015,0),Vector3(.067,.098,.084),"hair",16,9)
	c.egg(holder,Vector3(.096,-.019,0),Vector3(.015,.031,.011),"skin",10,8,Basis(Z,.25))
	c.egg(holder,Vector3(.106,-.038,0),Vector3(.013,.01,.015),"skin",10,6)
	c.egg(holder,Vector3(.093,-.061,0),Vector3(.005,.005,.021),"lip",9,6)
	c.rod(holder,Vector3(.094,-.059,-.023),Vector3(.094,-.059,.023),.0018,"hair",5)
	for s: float in [-1.,1.]:
		c.egg(holder,Vector3(-.004,-.027,s*.078),Vector3(.014,.028,.012),"warm",9,6)
		c.egg(holder,Vector3(.083,-.007,s*.032),Vector3(.005,.007,.015),"warm",10,6)
		c.egg(holder,Vector3(.086,-.007,s*.031),Vector3(.004,.004,.012),"lace",9,6)
		c.rod(holder,Vector3(.09,-.004,.019*s),Vector3(.082,-.003,.045*s),.002,"hair",5)
		c.egg(holder,Vector3(.09,-.006,s*.029),Vector3(.003,.004,.005),"ink",7,4)
		c.rod(holder,Vector3(.092,.009,.016*s),Vector3(.076,.01,.051*s),.005,"hair",6,.003)
		if style in [1,3]:
			c.egg(holder,Vector3(-.035,-.071,s*.078),Vector3(.058,.136,.026),"hair",10,7,Basis(Z,-.2))
	if style==2:
		c.egg(holder,Vector3(.011,.059,0),Vector3(.115,.073,.102),"hat",16,9)
		c.egg(holder,Vector3(.114,.036,0),Vector3(.089,.009,.093),"hat",16,5,Basis(Z,-.092))
		c.egg(holder,Vector3(.054,-.082,0),Vector3(.047,.036,.054),"hair",12,6)
	else:
		_cut([Vector4(.022,0,.109,.098),Vector4(.07,-.009,.108,.099),
			Vector4(.109,-.017,.093,.083),Vector4(.134,-.027,.058,.053),Vector4(.142,-.033,.013,.013)],"hat",18)
		_cut([Vector4(.014,0,.108,.098),Vector4(.019,0,.116,.104),
			Vector4(.057,-.004,.115,.104),Vector4(.061,-.005,.111,.099)],"hat",20)
		for j in 24:
			var a := TAU*j/24.
			var p := Vector3(.116*cos(a),.019,.104*sin(a))
			c.rod(holder,p,p+Vector3(-.004,.038,0),.0019,"hem" if style==4 else "hat",4)
		if style==1: c.egg(holder,Vector3(-.038,.155,0),Vector3.ONE*.043,"hat",10,6)


func _sleeve(side: float) -> void:
	_cut([Vector4(-.341,0,.062,.066),Vector4(-.297,0,.076,.073),
		Vector4(-.237,-.006,.071,.069),Vector4(-.121,0,.085,.081),
		Vector4(-.033,.005,.089,.079),Vector4(.033,.004,.072,.062),Vector4(.063,0,.034,.029)],"shell")
	if style in [0,2,4]:
		for y: float in [-.237,-.137]:
			c.loop(holder,Vector3(0,y,0),Vector2(.079,.075),Vector2(.003,.004),"hem",12,4)
		c.box(holder,Vector3(.003,-.105,side*.081),Vector3(.087,.054,.013),"hem",.005)
		c.box(holder,Vector3(.007,-.103,side*.089),Vector3(.051,.008,.006),"lace")

func _glove(side: float) -> void:
	_cut([Vector4(-.271,0,.054,.055),Vector4(-.242,0,.064,.059),Vector4(-.167,.004,.064,.061),
		Vector4(-.126,0,.072,.066),Vector4(-.068,.007,.072,.067),Vector4(0,0,.073,.065),
		Vector4(.051,0,.049,.048)],"shell")
	c.cyl(holder,Vector3(0,-.266,0),.063,.045,"hem",12)
	c.egg(holder,Vector3(.002,-.315,0),Vector3(.049,.079,.039),"sole",10,7)
	c.egg(holder,Vector3(.039,-.307,-side*.021),Vector3(.021,.045,.02),"ink",8,5,Basis(Z,.26))
	for j in 3:
		c.rod(holder,Vector3(.032-j*.021,-.327,.03*side),Vector3(.029-j*.021,-.378,.015*side),.01,"sole",6)

func _trousers(side: float) -> void:
	_cut([Vector4(-.478,.008,.048,.045),Vector4(-.446,.006,.071,.062),
		Vector4(-.384,.009,.071,.067),Vector4(-.332,0,.074,.068),
		Vector4(-.224,0,.088,.076),Vector4(-.096,-.006,.079,.069),Vector4(-.035,-.009,.075,.069),
		Vector4(.048,-.006,.101,.082)],"denim")
	c.rod(holder,Vector3(-.004,-.074,.089*side),Vector3(0,-.405,.063*side),.004,"ink",5)

func _calf(side: float) -> void:
	_cut([Vector4(-.403,0,.057,.058),Vector4(-.366,.002,.071,.068),Vector4(-.344,.005,.063,.062),
		Vector4(-.318,-.003,.067,.06),Vector4(-.248,-.006,.059,.059),
		Vector4(-.136,-.019,.075,.069),Vector4(-.064,-.004,.065,.067),
		Vector4(-.009,.011,.068,.062),Vector4(.038,.013,.043,.05)],"denim")
	c.rod(holder,Vector3(-.006,-.069,.063*side),Vector3(0,-.341,.058*side),.004,"ink",5)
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
