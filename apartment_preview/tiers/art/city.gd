extends Node3D
## Static, metre-scale district beyond the north glass. All facade openings,
## balconies, panes, roofs and streets are actual mesh pieces, not a backdrop.
## Opaque walls and every block's glazing are batched separately. There is no
## process callback, probe refresh, traffic simulation, or animated emitter here.
const MIDDLE_Y := -24.24
const HIGH_Y := -42.40
const DISTRICT_LAYER := 1 << 15
const Finish := preload("finish.gd")
var profile := "middle"
var street_y := MIDDLE_Y
var blocks: Array[Dictionary] = []
var triangles := 0
var batches := 0
var _mat: Dictionary = {}

class Batch extends RefCounted:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()
	func quad(a: Vector3,b: Vector3,cc: Vector3,d: Vector3,tint: Color) -> void:
		var normal := (b-a).cross(d-a).normalized()
		var base := p.size()
		p.append_array(PackedVector3Array([a,b,cc,d]))
		for v in 4:
			c.append(tint)
			n.append(normal)
		uv.append_array(PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]))
		i.append_array(PackedInt32Array([base,base+2,base+1,base,base+3,base+2]))
	func quad_tint(a:Vector3,b:Vector3,cc:Vector3,d:Vector3,outer:Color,inner:Color) -> void:
		var base:=p.size()
		quad(a,b,cc,d,outer)
		c[base+2]=inner
		c[base+3]=inner
	func front(x0:float,x1:float,y0:float,y1:float,z:float,tint:Color) -> void:
		if x1<=x0 or y1<=y0: return
		quad(Vector3(x0,y0,z),Vector3(x1,y0,z),Vector3(x1,y1,z),Vector3(x0,y1,z),tint)
	func top(x0:float,x1:float,z0:float,z1:float,y:float,tint:Color) -> void:
		quad(Vector3(x0,y,z1),Vector3(x1,y,z1),Vector3(x1,y,z0),Vector3(x0,y,z0),tint)
	func cube(center:Vector3,size:Vector3,tint:Color) -> void:
		var a:=center-size*.5
		var b:=center+size*.5
		front(a.x,b.x,a.y,b.y,b.z,tint)
		quad(Vector3(b.x,a.y,a.z),Vector3(a.x,a.y,a.z),Vector3(a.x,b.y,a.z),Vector3(b.x,b.y,a.z),tint*.86)
		quad(Vector3(b.x,a.y,b.z),Vector3(b.x,a.y,a.z),Vector3(b.x,b.y,a.z),Vector3(b.x,b.y,b.z),tint*.84)
		quad(Vector3(a.x,a.y,a.z),Vector3(a.x,a.y,b.z),Vector3(a.x,b.y,b.z),Vector3(a.x,b.y,a.z),tint*.95)
		top(a.x,b.x,a.z,b.z,b.y,tint.lightened(.09))
		quad(Vector3(a.x,a.y,a.z),Vector3(b.x,a.y,a.z),Vector3(b.x,a.y,b.z),Vector3(a.x,a.y,b.z),tint*.77)
	func finish() -> ArrayMesh:
		var out:=ArrayMesh.new()
		if i.is_empty(): return out
		var a: Array=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=p
		a[Mesh.ARRAY_NORMAL]=n
		a[Mesh.ARRAY_COLOR]=c
		a[Mesh.ARRAY_TEX_UV]=uv
		a[Mesh.ARRAY_INDEX]=i
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		return out

func _tint(hex: String) -> Color:
	return Color.html(hex)

func _hash(x: int,y: int,salt: int) -> float:
	var a:=float(x*113+y*191+salt*271)
	return fposmod(sin(a*.9973)*43757.381,1.)

func _surface(id:String, rough:float, dielectric:float, unlit:bool=false) -> StandardMaterial3D:
	var durable:=id.begins_with("masonry") or id.begins_with("asphalt")
	var m:StandardMaterial3D=Finish.layer(&"plaster").duplicate() if durable else StandardMaterial3D.new()
	m.albedo_color=Color.WHITE
	m.resource_name="District/"+id
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	m.roughness=rough
	m.metallic_specular=dielectric
	if unlit:
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func _mesh(b:Batch,id:String,type:String) -> void:
	if b.i.is_empty(): return
	var n:=MeshInstance3D.new()
	n.name=id
	n.mesh=b.finish()
	n.layers=DISTRICT_LAYER
	n.material_override=_mat[type]
	# Distant facade shadows are modelled on the pieces themselves. Near
	# frames/slats in the apartment remain real high-resolution shadow casters.
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	batches+=1
	triangles+=floori(float(b.i.size())/3.)

func build(which: String, ground_height: float) -> void:
	profile=which
	name="NorthDistrict"
	street_y=ground_height
	_mat={
		"solid":_surface("masonry, brushed roofs",.89,.19),
		"paint":_surface("asphalt and snow",.93,.16),
		"glass":_surface("window glazing",.31,.45),
		"emit":_surface("occupied interior",.81,.06,true),
		"contact":_surface("ambient softer ground",1.,.0,true)
	}
	var contact:StandardMaterial3D=_mat.contact
	contact.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	contact.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	contact.cull_mode=BaseMaterial3D.CULL_DISABLED
	contact.render_priority=-6
	if profile=="high":
		_high()
	else:
		_middle()
	_land_contact()

func _shell(body:Batch,width:float,depth:float,h:float,at:Vector3,col:Color,roof:Color) -> void:
	var a:=at.x-width*.5
	var b:=at.x+width*.5
	var z:=at.z
	var back:=z-depth
	var y:=at.y
	body.quad(Vector3(a,y,back),Vector3(a,y,z),Vector3(a,y+h,z),Vector3(a,y+h,back),col*.79)
	body.quad(Vector3(b,y,z),Vector3(b,y,back),Vector3(b,y+h,back),Vector3(b,y+h,z),col*.89)
	body.quad(Vector3(b,y,back),Vector3(a,y,back),Vector3(a,y+h,back),Vector3(b,y+h,back),col*.72)
	body.top(a,b,back,z,y+h,roof)
	body.cube(Vector3(at.x,y+h+.215,z-depth*.55),Vector3(width*.98,.43,depth*.94),roof)
	# Lightweight plant/service housing behind the parapet.
	body.cube(Vector3(at.x+width*.19,y+h+.99,z-depth*.56),Vector3(width*.15,1.52,depth*.31),col*.92)
	body.cube(Vector3(at.x+width*.19,y+h+1.79,z-depth*.56),Vector3(width*.17,.12,depth*.36),roof)

func _rectangle_reveal(body:Batch,x0:float,x1:float,y0:float,y1:float,z:float,setback:float,col:Color) -> void:
	body.top(x0,x1,z-setback,z,y0,col.lightened(.08))
	body.quad(Vector3(x0,y1,z),Vector3(x1,y1,z),Vector3(x1,y1,z-setback),Vector3(x0,y1,z-setback),col*.66)
	body.quad(Vector3(x0,y0,z),Vector3(x0,y1,z),Vector3(x0,y1,z-setback),Vector3(x0,y0,z-setback),col*.78)
	body.quad(Vector3(x1,y0,z-setback),Vector3(x1,y1,z-setback),Vector3(x1,y1,z),Vector3(x1,y0,z),col*.87)

func _flat(id:int,at:Vector3,width:float,depth:float,levels:int,rows:int,palette:Array,detailed:bool) -> void:
	var wall:=Batch.new()
	var glass:=Batch.new()
	var glow:=Batch.new()
	const STOREY:=3.03
	var height:=float(levels)*STOREY+.58
	var z:=at.z
	var left:=at.x-width*.5
	var section:=width/float(rows)
	var base:Color=_tint(palette[0])
	var stripe:Color=_tint(palette[1])
	var sash:Color=_tint(palette[2])
	var cap:=_tint(palette[3])
	_shell(wall,width,depth,height,at,base,cap)
	# Do not put an opaque slab in front of the reveals. Each sill, head and
	# pier is explicit, sharing edges with the next bay.
	for floor: int in levels:
		var y:=at.y+float(floor)*STOREY
		for bay: int in rows:
			var start:=left+bay*section
			var end:=start+section
			var col:=base.lerp(stripe,.22 if floor%4==0 else .045)
			col=col.lightened(.042*_hash(bay,floor,id)).darkened(.035*_hash(floor,bay,id+3))
			var loggia:=detailed and (bay%3==1 or (id%2==0 and bay==rows-2)) and floor>0
			var margin:=section*(.135 if loggia else .212)
			var lo:=start+margin
			var hi:=end-margin
			var bottom:=y+(.43 if loggia else .86)
			var top:=y+2.55
			var recess:=.35 if loggia else .19
			if floor==0 and bay==floori(float(rows)/2.):
				bottom=y+.12
				top=y+2.64
			wall.front(start,end,y,bottom,z,col)
			wall.front(start,end,top,y+STOREY,z,col)
			wall.front(start,lo,bottom,top,z,col)
			wall.front(hi,end,bottom,top,z,col)
			wall.front(start,end,y+.054,y+.125,z+.018,col*.76)
			# Narrow independent ceramic/chamfer on the bearing pier.
			if bay%3==2:
				wall.front(start+.028,lo-.11,y,y+STOREY,z+.026,stripe.lerp(base,.44))
			if floor in [1,5,9,13] and bay%3==0:
				wall.front(hi+.14,end-.10,y+1.30,y+1.36,z+.012,col.lightened(.08))
			_rectangle_reveal(wall,lo,hi,bottom,top,z,recess,col)
			var behind:=z-recess
			var lit:=_hash(bay+id*3,floor,id+2) < (.21 if profile=="high" else .09)
			var shade:=_hash(bay,floor,id+999)
			var glasscol:=_tint("465c6a").lerp(_tint("9db6c7"),shade*.81)
			if lit:
				glasscol=_tint("9f7652").lerp(_tint("e2bc84"),shade*.94)
			var b:=bottom+.045
			var t:=top-.039
			var l:=lo+.052
			var r:=hi-.052
			var pane:=glow if lit else glass
			pane.front(l,r,b,t,behind,glasscol)
			var bar:=.026 if not detailed else .037
			wall.front(lo,hi,bottom,b,behind+.011,sash)
			wall.front(lo,hi,t,top,behind+.011,sash)
			wall.front(lo,l,b,t,behind+.011,sash)
			wall.front(r,hi,b,t,behind+.011,sash)
			var mid:=lerpf(l,r,.49)
			wall.front(mid-bar,mid+bar,b,t,behind+.013,sash)
			if loggia or (bay+floor)%3==0:
				var lintel:=lerpf(b,t,.68)
				wall.front(l,r,lintel-bar*.59,lintel+bar*.59,behind+.014,sash)
			if detailed and shade>.62:
				# A second physical plane behind the glazing frame: curtains
				# vary in length but never form lit window stickers in midair.
				var curtain_end:=lerpf(l,mid,.71)
				var fold:=_tint("adb9be") if not lit else _tint("e1d3b3")
				pane.front(l+.014,curtain_end,b+.105,t-.096,behind+.001,glasscol.lerp(fold,.36))
				pane.front(curtain_end-.018,curtain_end-.006,b+.11,t-.09,behind+.002,glasscol.lerp(fold,.52))
			if loggia:
				var zz:=z+1.16
				var xx:=lo-.12
				var ww:=hi+.12
				wall.cube(Vector3((xx+ww)*.5,y+.183,z+.545),Vector3(ww-xx,.16,1.2),col*.87)
				wall.top(xx,ww,z-.04,zz,y+.27,_tint("bfcbd0")*.92)
				wall.front(xx,ww,y+.37,y+.99,zz,_tint("52717b").lerp(col,.22))
				wall.cube(Vector3((xx+ww)*.5,y+1.06,zz),Vector3(ww-xx,.048,.045),sash)
				for k: int in 3:
					var mx:=lerpf(xx,ww,float(k)*.5)
					wall.cube(Vector3(mx,y+.674,zz),Vector3(.034,.738,.036),sash)
				wall.cube(Vector3(xx,y+.685,z+.57),Vector3(.05,.70,1.16),col*.81)
				if shade>.73:
					wall.cube(Vector3(lerpf(xx,ww,.77),y+.349,z+.808),Vector3(.36,.18,.24),_tint("806c59"))
	# Coherent finish on the roof edge and subtle division lines at true floors.
	wall.front(left,left+width,at.y+height-.58,at.y+height,z+.024,base*.86)
	blocks.append({"id":id,"front_z":z,"x":at.x,"base_y":at.y,"floor_count":levels,"height":height,"width_m":width,"depth_m":depth,
		"actual_glazing":rows*levels,"modelled_balconies":detailed})
	_mesh(wall,"Block_%02d masonry"%id,"solid")
	_mesh(glass,"Block_%02d panes"%id,"glass")
	_mesh(glow,"Block_%02d warm occupied panes"%id,"emit")

func _ground(high:bool) -> void:
	var road:=Batch.new()
	var y:=street_y
	var limit:=650. if high else 184.
	road.top(-limit,limit,-limit,-.2,y,_tint("99a9b0" if high else "c3cdd0"))
	# Pressed winter road and concrete kerb, at the actual base of each building.
	var avenue:float=-52. if high else -23.
	var roadwidth:=12.5 if high else 7.6
	road.top(-limit,limit,avenue-roadwidth*.5,avenue+roadwidth*.5,y+.023,_tint("657480"))
	road.top(-limit,limit,avenue+roadwidth*.5,avenue+roadwidth*.5+1.7,y+.114,_tint("8d999e"))
	road.top(-limit,limit,avenue-roadwidth*.5-1.42,avenue-roadwidth*.5,y+.105,_tint("929da2"))
	for x: int in range(-48 if high else -28,45 if high else 31):
		road.top(x*4.28,x*4.28+2.18,avenue-.052,avenue+.052,y+.027,_tint("b2b4a9"))
	for i: int in 10:
		var k:float=.21+float(i)*.635
		road.top(-3.2,-.12,avenue-roadwidth*.48+k,avenue-roadwidth*.48+k+.31,y+.029,_tint("b4bcb9"))
	# Cars are coherent metre-scale 3D silhouettes; window tint is vertex
	# colour, not billboard glass on a miniature plane.
	for j: int in (42 if high else 24):
		var x:float=float(j)*5.34-(102. if high else 59.)+1.1*_hash(j,3,319)
		var z:=avenue+(-1. if j%2==0 else 1.)*(roadwidth*.5+.71)
		var tone:=_tint(["6d7f89","717480","9b7360","9aa1a4","526c73","63676a"][j%6])
		_volumed_car(road,Vector3(x,y+.025,z),tone,j%2==1)
	for j: int in (72 if high else 43):
		var x:float=float(j)*2.12-(73. if high else 45.)
		var d:=.18+1.02*_hash(j,6,42)
		var z:=avenue+roadwidth*.5+2.4+4.4*_hash(j,2,203)
		road.cube(Vector3(x,y+d*.59,z),Vector3(.065+d*.041,d*2.7,.079+d*.051),_tint("6a6761"))
		road.cube(Vector3(x+.14,y+d*1.4,z-.13),Vector3(.24,d*1.42,.235),_tint("828a87"))
		if j%4==0:
			road.cube(Vector3(x,y+.53,z),Vector3(.73,1.05,.17),_tint("946b42"))
	if high:
		# The river/rail corridor runs between actual nearer and distant
		# meshes. The neutral strip breaks the city into depth layers.
		road.top(-limit,limit,-267.,-223.,y+.028,_tint("718d9e"))
		road.top(-limit,limit,-223.,-219.,y+.10,_tint("9ba9ad"))
		road.top(-limit,limit,-271.2,-267.,y+.11,_tint("adbcbe"))
		road.cube(Vector3(61.,y+.87,-246.),Vector3(4.96,1.50,48.),_tint("8b98a1"))
		road.cube(Vector3(58.87,y+1.78,-246.),Vector3(.25,.55,48.),_tint("a5adb0"))
		road.cube(Vector3(63.13,y+1.78,-246.),Vector3(.25,.55,48.),_tint("a5adb0"))
	# Curb textures are represented by real calibrated scale geometry.
	var snow:=_tint("d0dae0" if not high else "a4b4c0")
	for j:int in range(-18,20):
		var x:float=float(j)*3.3
		var width:float=1.1+1.6*_hash(j,6,104)
		var z:=avenue-roadwidth*.5-2.14-_hash(j,13,79)*2.1
		road.cube(Vector3(x,y+.031,z),Vector3(width,.068,.23+.39*_hash(j,3,45)),snow)
	_near_context(road,y,avenue,high)
	_winter_trees(road,avenue,y,high)
	_mesh(road,"Ground, roadway, small parked cars","paint")

func _middle() -> void:
	_ground(false)
	var end:=street_y
	_flat(1,Vector3(-11.0,end,-36.5),22.,11.1,13,9,["b5bdc0","ccb59f","4c6069","c4cfd4"],true)
	_flat(2,Vector3(16.6,end,-44.5),20.,13.1,11,8,["c3a99b","adb7ba","4d5960","b0bec1"],true)
	_flat(3,Vector3(41.8,end,-29.4),25.,12.,16,9,["99a4aa","aaa591","556473","98a8b5"],true)
	_flat(4,Vector3(-34.2,end,-62.2),18.,11.,15,7,["929ca4","a8b2ad","657684","a6b0b4"],false)
	var skyline:=Batch.new()
	for i: int in 17:
		var x:float=-130.+i*16.2
		var z:float=-97.-_hash(i,6,51)*49.
		var h:float=22.+_hash(i,3,89)*37.
		var colour:=_tint("879cab").lerp(_tint("a4aaaf"),_hash(i,17,559))
		skyline.cube(Vector3(x,end+h*.5,z),Vector3(13.+_hash(i,5,8)*8.4,h,15.),colour)
		skyline.cube(Vector3(x+.4,end+h+.35,z-.13),Vector3(5.,.66,6.),colour.lightened(.117))
	_mesh(skyline,"Farthest blocks, Middle","solid")

func _high() -> void:
	_ground(true)
	_low_housing()
	var end:=street_y
	_flat(10,Vector3(-22.2,end,-59.6),26.,15.2,12,10,["8b989f","a2aab0","425462","a6b5ba"],true)
	_flat(11,Vector3(25.8,end,-83.3),25.,14.1,10,9,["949fa4","829aa7","4a5d6a","a2b1b8"],true)
	_flat(12,Vector3(59.3,end,-122.3),24.,16.8,20,9,["7a8998","9baab2","5a6e7c","a0aab6"],false)
	_flat(13,Vector3(-55.4,end,-126.5),24.,14.5,17,7,["8e9ba8","8e95a7","5f7081","aeb4bd"],false)
	_flat(14,Vector3(6.6,end,-117.),21.6,14.3,7,8,["8d918f","adada7","566970","b2bbbe"],false)
	_flat(15,Vector3(-8.1,end,-205.),20.1,14.6,14,7,["82949e","a1aaaf","47626f","b2babd"],false)
	_flat(16,Vector3(92.6,end,-186.5),23.5,15.,22,8,["738893","9cabb2","515e71","a8b3bf"],false)
	var far:=Batch.new()
	var pane:=Batch.new()
	var warm:=Batch.new()
	# Handmade silhouette families, not a repeating flat strip.
	for row: int in 3:
		for i: int in 19:
			var at:=Vector3(-271.+31.5*i+8.1*_hash(i,row,81),end,-299.-95.*row-46.3*_hash(i,3,12))
			var tall:=i in [4,8,12,16] and row<2
			var h:float=(59.+38.*_hash(i,4,row+102)) if tall else (17.+47.*pow(_hash(i,4,row+102),1.2))
			var width:=13.8+13.2*_hash(i,row,32)
			var depth:=15.3+12.4*_hash(i,1,62)
			var col:=_tint("70889d").lerp(_tint("99aebb"),_hash(i,row,44)*.81)
			far.cube(at+Vector3(.0,h*.5,.0),Vector3(width,h,depth),col)
			far.cube(at+Vector3(.08*h,h+.29,-3.3),Vector3(width*.38,.59,depth*.56),col.lightened(.085))
			var z:=at.z+depth*.5+.018
			var nn:=floori(h/3.45)
			var columns:=5 if width<20. else 7
			for floor: int in nn:
				for bay: int in columns:
					var x:=at.x-width*.44+(float(bay)+.5)*width*.88/columns
					var y:=at.y+float(floor)*3.45+.89
					if _hash(i+bay*2,floor,row+3)>.853:
						warm.front(x-.556,x+.556,y,y+1.28,z,_tint("aa9180").lerp(_tint("c9af8a"),_hash(i,floor,4)))
					else:
						pane.front(x-.556,x+.556,y,y+1.32,z,col*.75)
			if i in [3,9,15] and row<2:
				far.cube(at+Vector3(-width*.10,h+2.8,-1.),Vector3(.31,5.6,.33),col*.76)
	_mesh(far,"Distant height and skyline","solid")
	_mesh(pane,"Distant damp glass","glass")
	_mesh(warm,"Distant occupied interiors","emit")

func _branch(batch:Batch,a:Vector3,b:Vector3,r0:float,r1:float,tone:Color) -> void:
	var direction:Vector3=(b-a).normalized()
	var ortho:=direction.cross(Vector3.FORWARD if absf(direction.z)<.87 else Vector3.RIGHT).normalized()
	var edge:=direction.cross(ortho).normalized()
	for i:int in 6:
		var t:=TAU*float(i)/6.
		var v:=TAU*float(i+1)/6.
		var u:=ortho*cos(t)+edge*sin(t)
		var w:=ortho*cos(v)+edge*sin(v)
		batch.quad(a+u*r0,b+u*r1,b+w*r1,a+w*r0,tone.lerp(Color.html("bcc1bd"),.16 if i%2==0 else .03))

func _winter_trees(batch:Batch,avenue:float,y:float,high:bool) -> void:
	const BARK:=Color("8b847d")
	var total:=22 if high else 17
	for j:int in total:
		var start:=Vector3(-41.+j*5.25+_hash(j,3,77)*1.1,y,avenue-5.8-_hash(j,8,303)*6.8)
		var h:=3.56+_hash(j,4,376)*4.01
		var elbow:=start+Vector3(.1*_hash(j,12,17),h*.55,.08*_hash(j,13,15))
		var tip:=start+Vector3(.4*_hash(j,19,7),h,.18*_hash(j,18,32))
		_branch(batch,start,elbow,.084+h*.007,.052,BARK)
		_branch(batch,elbow,tip,.052,.010,BARK)
		for b:int in 8:
			var u:float=.36+.065*b
			var spin:=.95*b+_hash(j,7,18)*TAU
			var off:=Vector3(cos(spin),.32,sin(spin))*((1.-u)*(2.2+h*.61))
			var inset:=start.lerp(tip,u)
			var end:=inset+off
			_branch(batch,inset,end,.035*(1.-u),.004,BARK)
			for k:int in 3:
				var pivot:=inset.lerp(end,.39+k*.21)
				var d:=Vector3(cos(spin+.57+k*.4),.84,sin(spin+.57+k*.4))*.41
				_branch(batch,pivot,pivot+d,.009,.0018,BARK.lightened(.09))

func _near_context(terrain:Batch, y:float, avenue:float, high:bool) -> void:
	var concrete:=Color.html("bac1c5" if not high else "8a969d")
	var trail:=Color.html("aebac0" if not high else "71848c")
	var paved:=Color.html("66757f" if not high else "555f6a")
	var snow:=Color.html("c8d6dd" if high else "dfe9eb")
	var far_edge:float=-227. if high else -89.
	var near_edge:float=avenue-4.9
	# Asphalt joins the cross street at a genuine junction. It continues
	# under the middle distance rather than ending at a background plane.
	var lanes: Array[Vector2]=[Vector2(-7.3,5.3),Vector2(43.6,6.1),Vector2(-43.6,5.7)]
	if high:lanes.append(Vector2(82.5,6.9))
	for l:Vector2 in lanes:
		terrain.top(l.x-l.y*.5,l.x+l.y*.5,far_edge,near_edge,y+.03,paved)
		terrain.top(l.x-l.y*.5-.72,l.x-l.y*.5,far_edge+.9,near_edge-.92,y+.108,concrete)
		terrain.top(l.x+l.y*.5,l.x+l.y*.5+.65,far_edge+1.,near_edge-1.11,y+.107,concrete)
		for n:int in (26 if high else 9):
			var z:float=near_edge-2.7-n*5.2
			if z>far_edge:terrain.top(l.x-.041,l.x+.041,z-2.44,z,y+.039,Color("bcc8c5")*.85)
	for n:int in (18 if high else 12):
		var x:float=-40.+n*7.9+1.3*_hash(n,17,51)
		var q:float=near_edge-7.5-2.4*_hash(n,14,92)
		var cover:float=3.5+4.1*_hash(n,3,111)
		terrain.top(x-cover*.5,x+cover*.5,q-7.2,q,y+.115,trail.lerp(concrete,.57*_hash(n,7,299)))
		for j:int in 4:
			var z:float=q-.632-j*1.72
			terrain.top(x-cover*.46,x+cover*.40,z-.046,z+.044,y+.119,snow.darkened(.13))
		terrain.cube(Vector3(x+cover*.44,y+.104,q+.21),Vector3(cover*.103,.213,.48),concrete.darkened(.12))
	# Paths read as smaller parcels of snow and planters, not as the same
	# untextured expanse beneath every building.
	for n:int in (72 if high else 43):
		var x:float=-54.+n*2.7+2.6*_hash(n,35,351)
		var step:float=4.9+_hash(n,7,55)*(133. if high else 36.)
		var z:=near_edge-step
		if absf(x+7.3)<3.46 or absf(x-43.6)<3.7 or absf(x+43.6)<3.6:continue
		var sz:=Vector2(1.02+2.3*_hash(n,16,912),.6+3.1*_hash(n,43,9))
		terrain.top(x-sz.x,x+sz.x,z-sz.y,z+sz.y,y+.064,snow.lerp(trail,.46*_hash(n,2,28)))
		if n%5==1:
			terrain.cube(Vector3(x,y+.10,z),Vector3(1.77,.201,.92),Color("8c9596").lerp(snow,.21))
	if high:
		var path_z:float=-218.4
		for i:int in range(-43,44):
			var x:float=i*7.4
			terrain.top(x,x+6.6,path_z-1.22,path_z+.10,y+.181,concrete.lightened(.071*_hash(i,8,7)))
			if i%2==0:
				terrain.cube(Vector3(x,y+.601,path_z-1.4),Vector3(.046,.95,.055),Color("95a9b5"))
				terrain.cube(Vector3(x+1.84,y+1.041,path_z-1.4),Vector3(3.8,.048,.045),Color("b8c2c7"))
		for i:int in 42:
			var x:float=-169.4+i*8.15
			var z:float=-263.+_hash(i,33,26)*32.8
			terrain.top(x,x+6.9,z,z+.286,y+.054,Color("8ea4b1").lerp(Color("acbcc5"),_hash(i,3,12)*.39))

func _volumed_car(b:Batch,at:Vector3,tone:Color,turn:bool) -> void:
	# Successive chamfered sections give the chassis a curved nose and
	# rounded shoulders. Tires are circles, not blocks that touch the road.
	var x_array:=PackedFloat32Array([-2.14,-1.88,-1.38,1.30,1.86,2.14])
	var breadth:=PackedFloat32Array([.63,.808,.865,.865,.812,.62])
	var ridge:=PackedFloat32Array([.517,.612,.650,.647,.594,.512])
	var shape:Array[PackedVector3Array]=[]
	var rot:Basis=Basis(Vector3.UP,PI) if turn else Basis.IDENTITY
	for j:int in x_array.size():
		var cut:=PackedVector3Array()
		for q:int in 8:
			var ang:=TAU*float(q)/8.
			var yy:=.376+(ridge[j]-.376)*sin(ang)
			var zz:=breadth[j]*cos(ang)
			cut.append(at+rot*Vector3(x_array[j],yy,zz))
		shape.append(cut)
	for k:int in shape.size()-1:
		for q:int in 8:
			var n:=(q+1)%8
			b.quad(shape[k][q],shape[k+1][q],shape[k+1][n],shape[k][n],tone.lerp(Color("8398a4"),.12 if q in [1,2] else .02))
	for idx:int in [0,shape.size()-1]:
		var station:=shape[idx]
		for q:int in 3:
			var i:=q*2
			if idx==0:b.quad(station[0],station[i+1],station[i+2],station[i+3],tone*.85)
			else:b.quad(station[0],station[i+3],station[i+2],station[i+1],tone*.85)
	var shell:PackedVector3Array=[]
	for a:Vector3 in [Vector3(-1.35,.609,-.705),Vector3(1.21,.615,-.705),Vector3(1.20,.615,.705),Vector3(-1.35,.609,.705),
		Vector3(-.72,1.055,-.585),Vector3(.61,1.055,-.57),Vector3(.61,1.055,.57),Vector3(-.72,1.055,.585)]:
		shell.append(at+rot*a)
	for j:int in 4:
		var k:=(j+1)%4
		b.quad(shell[j],shell[k],shell[k+4],shell[j+4],Color("627985").lerp(tone,.21 if j%2==0 else .30))
	b.quad(shell[4],shell[7],shell[6],shell[5],tone.lightened(.08))
	for x:float in [-1.34,1.36]:
		for z:float in [-.806,.806]:
			var p:=at+rot*Vector3(x,.217,z)
			for k:int in 10:
				var a:=TAU*float(k)/10.
				var q:=TAU*float(k+1)/10.
				var c0:=rot*Vector3(.233*cos(a),.218*sin(a),.096)
				var c1:=rot*Vector3(.233*cos(q),.218*sin(q),.096)
				var zf:=rot*Vector3(.0,.0,-.191)
				b.quad(p+c0,p+c1,p+c1+zf,p+c0+zf,Color("333c41"))
				if z>0.:
					b.quad(p+rot*Vector3(0.,0.,.098),p+c1,p+c0,p+rot*Vector3(.0,.0,.0981),Color("3e4749"))
				else:
					b.quad(p+rot*Vector3(0.,0.,-.097),p+c0+zf,p+c1+zf,p+rot*Vector3(.0,.0,-.0971),Color("3b4448"))
	for zz:float in [-.48,.48]:
		b.cube(at+rot*Vector3(2.117,.391,zz),Vector3(.051,.092,.294),Color("c5cec8"))
		b.cube(at+rot*Vector3(-2.116,.405,zz),Vector3(.055,.107,.296),Color("98453d"))

func _low_housing() -> void:
	var blocks_near:=Batch.new()
	var glass:=Batch.new()
	var lit:=Batch.new()
	var coverage:Array[Vector4]=[
		Vector4(-43.,-71.,16.,6.),Vector4(-5.,-89.,9.,5.),Vector4(9.2,-75.,10.,4.),
		Vector4(44.,-96.,14.,6.),Vector4(57.,-80.,13.,5.),Vector4(39.,-133.,16.,7.),
		Vector4(-33.,-125.,18.,5.),Vector4(-10.,-147.,21.,6.),Vector4(34.,-168.,17.,7.),
		Vector4(57.,-169.,16.,6.),Vector4(-55.,-181.,19.,8.),Vector4(21.,-197.,20.,5.),
		Vector4(-34.,-202.,12.,4.),Vector4(-74.,-125.,16.,6.),Vector4(86.,-147.,21.,5.)
	]
	for j:int in coverage.size():
		var a:=coverage[j]
		var y:=street_y
		var h:=a.w*2.94+.56
		var depth:=8.4+5.9*_hash(j,8,297)
		var tone:=Color("8d9fa8").lerp(Color("b4a99e"),_hash(j,241,13)*.71)
		blocks_near.cube(Vector3(a.x,y+h*.5,a.y-depth*.5),Vector3(a.z,h,depth),tone)
		blocks_near.cube(Vector3(a.x+.22,y+h-.21,a.y-depth*.51),Vector3(a.z+.33,.50,depth+.30),tone.lightened(.126))
		blocks_near.cube(Vector3(a.x+.23,y+h+.43,a.y-depth*.72),Vector3(a.z*.25,.88,depth*.23),tone.darkened(.13))
		var cells:=floori(a.z/1.94)
		for f:int in floori(a.w):
			blocks_near.front(a.x-a.z*.497,a.x+a.z*.497,y+2.94*f+.05,y+2.94*f+.125,a.y+.018,tone*.86)
			for k:int in cells:
				var x:=a.x-a.z*.447+(k+.5)*a.z*.894/cells
				var d:=y+f*2.94+.79
				var t:=d+1.42
				var color:Color=Color("657e90").lerp(tone,.42*_hash(k,f,j+113))
				var group:=glass
				if _hash(k,f,j+839)>.83:
					group=lit
					color=Color("b7a283").lerp(Color("cfb591"),_hash(k,f,j+5))
				group.front(x-.635,x+.635,d,t,a.y+.024,color)
				blocks_near.front(x-.656,x+.656,d-.058,d-.013,a.y+.026,tone.lightened(.18))
				blocks_near.front(x-.018,x+.018,d,t,a.y+.029,tone*.62)
	_mesh(blocks_near,"Lower residential parcels and stepped roofs","solid")
	_mesh(glass,"Glazing above local shops and passages","glass")
	_mesh(lit,"Lived-in lower housing","emit")

func _land_contact() -> void:
	var shade:=Batch.new()
	# Coherent near-contact: 3 rings follow the actual footprint, not a
	# screen-space black halo. Weight stays weak on damp winter ground.
	for footprint:Dictionary in blocks:
		var x:float=footprint.x
		var z:float=footprint.front_z
		var half:float=footprint.get("width_m",20.)*.50
		var depth:float=footprint.get("depth_m",10.)
		_contact_box(shade,Vector2(x,z-depth*.5),Vector2(half,depth*.5),.30 if profile=="middle" else .28,
			Vector2(2.23,1.76))
	if profile=="high":
		for q:Vector3 in [Vector3(-43.,16.,-71.),Vector3(-5.,9.,-89.),Vector3(9.2,10.,-75.),
			Vector3(44.,14.,-96.),Vector3(57.,13.,-80.),Vector3(39.,16.,-133.),Vector3(-33.,18.,-125.),
			Vector3(-10.,21.,-147.),Vector3(34.,17.,-168.),Vector3(57.,16.,-169.)]:
			_contact_box(shade,Vector2(q.x,q.z-4.9),Vector2(q.y*.5,4.9),.244,Vector2(1.65,1.33))
	_mesh(shade,"Soft static ground contact","contact")

func _contact_box(b:Batch,center:Vector2,size:Vector2,strength:float,outer:Vector2) -> void:
	const CORNERS:=[Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.),Vector2(-1.,-1.)]
	var rings:Array[Vector2]=[size*.991,size+outer*.41,size+outer*1.14]
	var gain:=PackedFloat32Array([strength,strength*.53,.0])
	for j:int in 2:
		for k:int in 4:
			var n:=(k+1)%4
			var a:Vector2=center+CORNERS[k]*rings[j+1]
			var bb:Vector2=center+CORNERS[n]*rings[j+1]
			var c:Vector2=center+CORNERS[n]*rings[j]
			var d:Vector2=center+CORNERS[k]*rings[j]
			var h:=street_y+.048
			b.quad_tint(Vector3(a.x,h,a.y),Vector3(bb.x,h,bb.y),Vector3(c.x,h,c.y),Vector3(d.x,h,d.y),
				Color(0.,0.,0.,gain[j+1]),Color(0.,0.,0.,gain[j]))

func descriptor() -> Dictionary:
	return {"profile":profile,"nominal_floor":15 if profile=="high" else 9,"street_y_m":street_y,
		"built_mesh_batches":batches,"source_triangles":triangles,"windowed_blocks":blocks,"loop":false}
