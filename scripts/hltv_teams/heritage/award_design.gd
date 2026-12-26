extends RefCounted
## Original in-game collection objects, not replicas or official tournament emblems.
## Award design follows the archived event name, never the club's highest tier.
const H=preload("res://scripts/hltv_teams/heritage/kit.gd")
const ORIGINAL:="res://assets/hltv_heritage/championship.glb"
const PREVIEWS:="res://assets/hltv_heritage/editions/"
const DESIGNS:={
	"iem":["IEM",Color("#72b9df")], "blast":["BLAST",Color("#eaa55c")],
	"esl":["ESL",Color("#b3d76c")], "cct":["CCT",Color("#9caafa")],
	"circuit":["CIRCUIT",Color("#77c9bc")], "regional":["SERIES",Color("#d69c82")],
	"heritage":["CUP",Color("#d1b780")], "archive":["АРХИВ",Color("#a7b3c2")]}
const NAVY:=Color("#1b2736")
const STEEL:=Color("#c2d0df")
const GOLD:=Color("#d8b575")
const DARK:=Color("#404958")

static func family(event_name:String)->String:
	var n:=event_name.strip_edges().to_lower()
	if n.begins_with("iem "):return "iem"
	if n.begins_with("blast "):return "blast"
	if n.begins_with("esl "):return "esl"
	if n.begins_with("cct "):return "cct"
	if n in ["thunderpick world championship","fireleague","res regional champions","masters cup"]:return "circuit"
	if n in ["united21","european pro league","esea advanced","yalla compass","challenger cup"]:return "regional"
	if n=="premier cup":return "heritage"
	return "archive"

static func accent(shape:String)->Color:return DESIGNS[shape][1]
static func preview(shape:String)->Texture2D:
	return load(PREVIEWS+shape+".webp") as Texture2D
static func metal(color:Color,rough:float=.28,metallic:float=.86)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=rough
	m.metallic=metallic
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m
static func _mesh(p:Node3D,mesh:Mesh,mat:Material)->MeshInstance3D:
	var o:=MeshInstance3D.new();o.mesh=mesh;o.material_override=mat;p.add_child(o)
	return o
# Turn a closed, hollow silversmith's profile. Optional flutes run continuously through the bowl.
static func _lathe(p:Node3D,profile:Array,mat:Material,facets:int=64,flutes:int=0,depth:float=0.0)->void:
	var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profile.size()-1:
		for i in facets:
			for code:int in [0,1,2,0,2,3]:
				var row:=j+(1 if code>=2 else 0)
				var col:=i+(1 if code in [1,2] else 0)
				var a:=TAU*col/facets
				var v:Vector2=profile[row]
				var radius:=v.x*(1.0+depth*cos(flutes*a+.24*v.y)) if flutes else v.x
				s.add_vertex(Vector3(radius*cos(a),v.y,radius*sin(a)))
	s.generate_normals();s.index();_mesh(p,s.commit(),mat)
# A swept polished rod with an elliptical cross-section; closed rings need no torus seams.
static func _tube(p:Node3D,points:PackedVector3Array,r:float,mat:Material)->void:
	var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides:=8
	var rings:Array=[]
	for i in points.size():
		var tangent:=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var u:=tangent.cross(Vector3.FORWARD)
		if u.length_squared()<.001:u=tangent.cross(Vector3.UP)
		u=u.normalized()
		var v:=tangent.cross(u).normalized()
		var ring:=PackedVector3Array()
		for k in sides:ring.append(points[i]+r*(u*cos(TAU*k/sides)+v*sin(TAU*k/sides)))
		rings.append(ring)
	for i in rings.size()-1:
		for k in sides:
			var l:=(k+1)%sides
			for v:Vector3 in [rings[i][k],rings[i+1][k],rings[i+1][l],rings[i][k],rings[i+1][l],rings[i][l]]:s.add_vertex(v)
	s.generate_normals();s.index();_mesh(p,s.commit(),mat)
static func _ring(p:Node3D,r:float,y:float,th:float,m:Material)->void:
	var pts:=PackedVector3Array()
	for j in 73:pts.append(Vector3(r*cos(TAU*j/72),y,r*sin(TAU*j/72)))
	_tube(p,pts,th,m)
static func _base(p:Node3D,body:Material,trim:Material)->void:
	_lathe(p,[Vector2(.01,0),Vector2(.63,0),Vector2(.69,.052),Vector2(.69,.13),Vector2(.65,.15),Vector2(.65,.34),Vector2(.61,.38),Vector2(.57,.39),Vector2(.57,.46),Vector2(.53,.49),Vector2(.01,.49)],body,12)
	_lathe(p,[Vector2(.65,.135),Vector2(.665,.144),Vector2(.665,.164),Vector2(.65,.17)],trim,12)
	_lathe(p,[Vector2(.571,.38),Vector2(.59,.39),Vector2(.59,.409),Vector2(.57,.419)],trim,12)
static func _bowl(p:Node3D,silver:Material,trim:Material,enamel:Material,regional:bool=false)->void:
	var neck:=[Vector2(.37,.49),Vector2(.39,.53),Vector2(.34,.59),Vector2(.24,.62),Vector2(.15,.83),Vector2(.12,1.06),Vector2(.13,1.20),Vector2(.22,1.29),Vector2(.26,1.31)]
	_lathe(p,neck,silver,64)
	_ring(p,.153,.83,.025,trim);_ring(p,.247,1.28,.028,trim)
	var bowl:=[Vector2(.07,1.26),Vector2(.22,1.3),Vector2(.39,1.39),Vector2(.57,1.60),Vector2(.68,1.9),Vector2(.735,2.2),Vector2(.74,2.36),Vector2(.79,2.44),Vector2(.79,2.48),Vector2(.745,2.485),Vector2(.69,2.32),Vector2(.64,1.99),Vector2(.49,1.65),Vector2(.25,1.44),Vector2(.00,1.43)]
	_lathe(p,bowl,silver,80,10,.019)
	_ring(p,.779,2.47,.028,trim);_ring(p,.734,2.30,.016,enamel)
	for side:float in [-1.,1.]:
		var pts:=PackedVector3Array()
		for j in 29:
			var t:=float(j)/28
			var pt:=Vector2(.68,2.25).bezier_interpolate(Vector2(1.36,2.64),Vector2(1.33,1.68),Vector2(.52,1.57),t)
			pts.append(Vector3(side*pt.x,pt.y,-.02))
		_tube(p,pts,.061 if not regional else .049,trim)
# Chamfered helical wings. Each face is explicit; the body is genuine closed geometry.
static func _wings(p:Node3D,n:int,silver:Material,trim:Material,enamel:Material,open_top:bool)->void:
	for j in n:
		var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rings:Array=[]
		for i in 29:
			var t:=float(i)/28
			var a:=TAU*j/n + (.48 if open_top else .82)*t
			var radius:=(.12+.57*pow(t,.8)) if open_top else (.16+.46*sin(PI*t*.82))
			var thick:=.042+.054*sin(PI*t)
			var width:=(.09+.20*sin(t*PI*.79))*(1.0-.74*pow(t,4))
			var center:=Vector3(radius*cos(a),.49+t*(2.25+.25*cos(TAU*j/n)),radius*sin(a))
			var v:=Vector3(cos(a),0,sin(a));var u:=v.cross(Vector3.UP)
			var ring:=PackedVector3Array()
			for k:Vector2 in [Vector2(-1,-.58),Vector2(-.83,-1),Vector2(.83,-1),Vector2(1,-.58),Vector2(1,.58),Vector2(.83,1),Vector2(-.83,1),Vector2(-1,.58)]:ring.append(center+u*width*k.x+v*thick*k.y)
			rings.append(ring)
		for i in rings.size()-1:
			for k in 8:
				var l:=(k+1)%8
				for v:Vector3 in [rings[i][k],rings[i][l],rings[i+1][l],rings[i][k],rings[i+1][l],rings[i+1][k]]:s.add_vertex(v)
		for i in [0,rings.size()-1]:
			for k in range(1,7):
				for v:Vector3 in [rings[i][0],rings[i][k],rings[i][k+1]]:s.add_vertex(v)
		s.generate_normals();s.index();_mesh(p,s.commit(),[silver,trim,enamel][j%3])
static func _disc(p:Node3D,y:float,r:float,trim:Material,color:Material,count:int)->void:
	# Medal pierced by concentric rings around a machined, radial star.
	var hoop:=Node3D.new();p.add_child(hoop);hoop.position.y=y;hoop.rotation.x=PI/2
	_ring(hoop,r,0,.073,trim);_ring(hoop,r-.085,0,.018,trim)
	_lathe(hoop,[Vector2(.0,-.105),Vector2(.18,-.09),Vector2(.37,-.04),Vector2(.39,0),Vector2(.37,.06),Vector2(.18,.10),Vector2(.0,.12)],color,count*2)
	for j in count:
		var a:=TAU*j/count
		_tube(hoop,PackedVector3Array([Vector3(.26*cos(a),0,.26*sin(a)),Vector3(.42*cos(a+.30),.067,.42*sin(a+.30)),Vector3((r-.05)*cos(a+.45),0,(r-.05)*sin(a+.45))]),.050,trim)
static func sculpture(shape:String)->Node3D:
	if shape=="heritage":return (load(ORIGINAL) as PackedScene).instantiate() as Node3D
	var p:=Node3D.new()
	var silver:=metal(STEEL,.25);var gold:=metal(GOLD,.30)
	var base:=metal(NAVY,.32,.50);var gun:=metal(DARK,.28)
	var enamel:=metal(accent(shape),.27,.66)
	_base(p,base,gold if shape in ["blast","regional"] else silver)
	match shape:
		"iem":_bowl(p,silver,gold,enamel)
		"blast":_wings(p,3,gold,gun,enamel,true)
		"esl":
			_wings(p,4,silver,gun,enamel,false)
			_disc(p,2.29,.45,silver,enamel,6)
		"cct":
			_lathe(p,[Vector2(.43,.48),Vector2(.46,.56),Vector2(.28,.75),Vector2(.20,1.04),Vector2(.38,1.23),Vector2(.49,1.39),Vector2(.36,1.44)],silver,10)
			_disc(p,1.98,.71,silver,enamel,8)
		"circuit":
			_lathe(p,[Vector2(.45,.49),Vector2(.48,.55),Vector2(.38,.63),Vector2(.18,1.12),Vector2(.28,1.38),Vector2(.45,1.70),Vector2(.66,2.17),Vector2(.72,2.28),Vector2(.67,2.32),Vector2(.62,2.25),Vector2(.44,1.85),Vector2(.15,1.49),Vector2(.0,1.48)],enamel,8)
			_ring(p,.23,1.27,.043,gold);_ring(p,.69,2.28,.046,silver)
		"regional":
			_wings(p,3,gun,silver,enamel,false)
			_disc(p,2.24,.44,gold,enamel,5)
		_:
			_lathe(p,[Vector2(.37,.49),Vector2(.35,.61),Vector2(.18,.74),Vector2(.15,1.22),Vector2(.30,1.42)],gun,12)
			_disc(p,1.88,.67,silver,enamel,8)
	return p
