## Real, gravity-aligned meniscus for the bottle during the gesture.
##
## A pivoted cylinder would pull the drink to the *bottom* of an inverted
## bottle. Instead cut horizontal planes through the lathed inner glass.
## Volume is integrated by circular segments, never by simulating particles.
## This is a purely visual effect, local to the 3-second close-up.
extends RefCounted

# (inside radius, height), metres. The top excludes the glass lip.
const GLASS_INNER_RATIO:=.963
const OUTLINE:=[
	Vector2(.0248,.005),Vector2(.0297,.008),Vector2(.03115,.013),
	Vector2(.03115,.137),Vector2(.0299,.145),Vector2(.0265,.151),
	Vector2(.0177,.165),Vector2(.0149,.171),Vector2(.0128,.183),
	Vector2(.01235,.196),Vector2(.0113,.211),Vector2(.0096,.220),
	Vector2(.0091,.230),Vector2(.0089,.241)]
const LEVEL:=.196
var _profile:Array[Vector2]=[]
const RES:=28
const SAMPLES:=48
const UP:=Vector3.UP
const SMALL:=.0000005
# Absolute time on the same clock as the recorded three-part drink cue.
const SIPS:=[3.350,3.666,4.034]
const DOWNSTROKE:=.106
const RELEASE:=.238

var _node:MeshInstance3D
var _source:ArrayMesh
var _juice:Material
var _sample_y:=PackedFloat32Array()
var _sample_r:=PackedFloat32Array()
var _sample_area:=PackedFloat32Array()
var _target_volume:=0.
var _current_up:=UP
var _current_amount:=1.
var _normal:=Vector3.UP
var _right:=Vector3.RIGHT
var _back:=Vector3.BACK
var _inclination:=0.
var _plane:=0.
var _points:=PackedVector3Array()
var _normals:=PackedVector3Array()
var _indices:=PackedInt32Array()

static func profile() -> Array[Vector2]:
	var path:Array[Vector2]=[]
	for p:Vector2 in OUTLINE:
		path.append(Vector2(p.x*GLASS_INNER_RATIO,p.y))
	return path

static func initial() -> Array[Vector2]:
	var points:Array[Vector2]=[Vector2(0,OUTLINE.front().y)]
	for p in profile():
		if p.y>LEVEL:
			break
		points.append(p)
	points.append(Vector2(0,LEVEL))
	return points

func setup(item:Dictionary):
	_profile=profile()
	_node=item.liquid.get_node("Craft") as MeshInstance3D
	_source=_node.mesh
	_juice=_source.surface_get_material(0)
	var first:float=_profile.front().y
	var span:float=_profile.back().y-first
	for i in SAMPLES:
		var y:=first+span*(i+.5)/SAMPLES
		var r:=_radius(y)
		_sample_y.append(y)
		_sample_r.append(r)
		_sample_area.append(r*r)
		if y<=LEVEL:
			_target_volume+=PI*r*r
	reset()

func reset():
	if _node.mesh!=_source:
		_node.mesh=_source
	_node.visible=true
	_current_up=UP
	_current_amount=1.

static func swallow(time:float) -> float:
	for start:float in SIPS:
		if time>=start and time<=start+RELEASE:
			return smoothstep(start,start+DOWNSTROKE,time)*(1.-smoothstep(start+DOWNSTROKE,start+RELEASE,time))
	return 0.

static func remaining(time:float) -> float:
	# Flow slows between swallows, while the water surface still follows
	# gravity. Absolute sampling keeps slow and fast playback identical.
	var drunk:=.04*smoothstep(SIPS.front(),SIPS.back()+RELEASE,time)
	drunk+=.33*smoothstep(SIPS[0],SIPS[0]+RELEASE,time)
	drunk+=.34*smoothstep(SIPS[1],SIPS[1]+RELEASE,time)
	drunk+=.29*smoothstep(SIPS[2],SIPS[2]+RELEASE,time)
	return maxf(0.,1.-drunk)

func evaluate(time:float,bottle_basis:Basis):
	if time>=SIPS.back()+RELEASE:
		_node.visible=false
		return
	if time<=.68:
		if _node.mesh!=_source or not _node.visible:
			reset()
		return
	var amount:=remaining(time)
	var local_up:=bottle_basis.inverse()*UP
	# While the lip is above the settled beverage, fluid only moves if the
	# glass actually tilts. Avoid rebaking for plain translations.
	if _node.visible and absf(_current_amount-amount)<.00025 and _current_up.dot(local_up)>.999996:
		return
	_node.visible=amount>.00014
	if not _node.visible:
		return
	_current_up=local_up
	_current_amount=amount
	_normal=local_up.normalized()
	_inclination=Vector2(_normal.x,_normal.z).length()
	_back=Vector3(_normal.x,0,_normal.z).normalized() if _inclination>.00001 else Vector3.BACK
	_right=_back.cross(UP)
	_solve(_target_volume*amount)
	var mesh:=_liquid_mesh()
	if mesh:
		_node.mesh=mesh
	else:
		_node.visible=false

func _radius(y:float) -> float:
	for j in range(1,_profile.size()):
		var a:Vector2=_profile[j-1]
		var b:Vector2=_profile[j]
		if y<=b.y:
			return lerpf(a.x,b.x,inverse_lerp(a.y,b.y,y))
	return _profile.back().x

## Fractional area below a circular chord, expressed as area / r².
func _capacity(height:float) -> float:
	var volume:=0.
	for i in SAMPLES:
		var level:=height-_sample_y[i]*_normal.y
		var scale:=_sample_r[i]*_inclination
		if level>=scale:
			volume+=PI*_sample_area[i]
		elif level > -scale and scale>0.:
			var u:=level/scale
			volume+=(.5*PI+asin(u)+u*sqrt(maxf(0.,1.-u*u)))*_sample_area[i]
	return volume

func _solve(volume:float):
	var top:float=_profile.back().y+.033
	var bot:float=-top
	for i in 15:
		var mid:float=.5*(top+bot)
		if _capacity(mid)>volume:
			top=mid
		else:
			bot=mid
	_plane=.5*(top+bot)
	# Near upright, the sample grid cannot identify sub-sample changes in
	# level. Use the exact initial height for a stable, still meniscus.
	if _current_amount>.9999 and _inclination<.15:
		_plane=lerpf(LEVEL*_normal.y,_plane,smoothstep(.03,.15,_inclination))

## Include the exact intersections of the cutting plane with both edges
## of each cone segment. Subdivide only the rings crossed by the fluid line.
func _rings() -> PackedVector2Array:
	var out:=PackedVector2Array()
	for i in range(1,_profile.size()):
		var a:Vector2=_profile[i-1]
		var b:Vector2=_profile[i]
		var cuts:=[0.,1.]
		for sign_side:float in [-1.,1.]:
			var x0:=a.y*_normal.y+sign_side*a.x*_inclination-_plane
			var x1:=b.y*_normal.y+sign_side*b.x*_inclination-_plane
			if x0*x1<0.:
				var k:=x0/(x0-x1)
				if k>.00001 and k<.99999:
					cuts.append(k)
		cuts.sort()
		for j in range(1,cuts.size()):
			var f:float=cuts[j-1]
			var t:float=cuts[j]
			if t-f<.00001:
				continue
			var mid:=a.lerp(b,(t+f)*.5)
			var excess:=_plane-mid.y*_normal.y
			if excess < -mid.x*_inclination:
				continue
			var steps:=1
			if excess<mid.x*_inclination:
				# The long cylindrical section often needs just one strip:
				# subdivide by actual angular curvature rather than height.
				var u:=a.lerp(b,f)
				var v:=a.lerp(b,t)
				var start:=clampf((_plane-u.y*_normal.y)/maxf(_inclination*u.x,SMALL),-1.,1.)
				var end:=clampf((_plane-v.y*_normal.y)/maxf(_inclination*v.x,SMALL),-1.,1.)
				steps=clampi(ceili(absf(acos(start)-acos(end))*2.2),1,7)
			var begin:=a.lerp(b,f)
			if out.is_empty() or out[-1].distance_squared_to(begin)>SMALL*SMALL:
				out.append(begin)
			for k in range(1,steps+1):
				out.append(a.lerp(b,lerpf(f,t,float(k)/steps)))
	return out

func _add(p:Vector3,n:Vector3):
	_points.append(p)
	_normals.append(n)

func _face(a:int,b:int,c:int,d:int):
	_indices.append(a)
	_indices.append(c)
	_indices.append(b)
	_indices.append(a)
	_indices.append(d)
	_indices.append(c)

func _triangle(a:int,b:int,c:int):
	_indices.append(a)
	_indices.append(b)
	_indices.append(c)

func _slice_edge(a:int,b:int,c:int,n:Vector3):
	# A grazing plane ends on a single point. Avoid degenerate triangles
	# on either bank of the meniscus, including perfectly level fills.
	var axis:=(_points[b]-_points[a]).cross(_points[c]-_points[a])
	if axis.length_squared()<=1.e-26:
		return
	if axis.dot(n)>=0.:
		_triangle(a,c,b)
	else:
		_triangle(a,b,c)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3):
	var i:=_points.size()
	_add(a,n)
	_add(b,n)
	_add(c,n)
	_add(d,n)
	_slice_edge(i,i+1,i+2,n)
	_slice_edge(i,i+2,i+3,n)

func _end_cap(first:int,n:Vector3):
	var centre:=(_points[first]+_points[first+RES])*.5
	if _points[first].distance_squared_to(_points[first+RES])<.000000002:
		centre=UP*centre.y
	var offset:=_points.size()
	_add(centre,n)
	for j in RES+1:
		_add(_points[first+j],n)
		if j>0:
			_indices.append(offset)
			_indices.append(offset+j+(1 if n.y>0. else 0))
			_indices.append(offset+j+(0 if n.y>0. else 1))

func _liquid_mesh() -> ArrayMesh:
	var rings:=_rings()
	if rings.size()<2:
		return null
	_points.clear()
	_normals.clear()
	_indices.clear()
	var prev:=-1
	var prev_arc:=0.
	var circle:=PackedVector3Array()
	for i in rings.size():
		var pair:=rings[i]
		var y:=pair.y
		var r:=pair.x
		var delta:=rings[mini(i+1,rings.size()-1)]-rings[maxi(i-1,0)]
		var slope:=delta.x/maxf(delta.y,SMALL)
		var chord:=clampf((_plane-y*_normal.y)/maxf(_inclination*r,SMALL),-1.,1.)
		var arc:=acos(-chord)
		if chord>.99995:
			arc=PI
		elif chord<-.99995:
			arc=0.
		var first:=_points.size()
		# Each ring of zero angular span is just a pole. Use one vertex
		# and a triangle fan instead of resampling identical positions.
		if arc==0.:
			_add(UP*y-_back*r,(-_back-UP*slope).normalized())
		elif arc==PI:
			# Below the fluid line all rings have the same angular samples.
			if circle.is_empty():
				for j in range(RES+1):
					var t:=PI*(2.*j/RES-1.)
					circle.append(_right*sin(t)-_back*cos(t))
			for radial in circle:
				_add(radial*r+UP*y,(radial-UP*slope).normalized())
		else:
			for j in range(RES+1):
				var t:=arc*(2.*j/RES-1.)
				var radial:=_right*sin(t)-_back*cos(t)
				_add(radial*r+UP*y,(radial-UP*slope).normalized())
		if prev>=0:
			if arc>0. and prev_arc>0.:
				for j in RES:
					_face(prev+j,prev+j+1,first+j+1,first+j)
			elif arc>0.:
				for j in RES:
					_triangle(prev,first+j,first+j+1)
			elif prev_arc>0.:
				for j in RES:
					_triangle(prev+j,first,prev+j+1)
			if arc<PI or prev_arc<PI:
				var bank_a:=prev+RES if prev_arc>0. else prev
				var bank_b:=first+RES if arc>0. else first
				_quad(_points[bank_a],_points[prev],_points[first],_points[bank_b],_normal)
		if i==0 and arc>.0001:
			_end_cap(first,-UP)
		if i==rings.size()-1 and arc>.0001:
			_end_cap(first,UP)
		prev=first
		prev_arc=arc
	if _indices.is_empty():
		return null
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_points
	arrays[Mesh.ARRAY_NORMAL]=_normals
	arrays[Mesh.ARRAY_INDEX]=_indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,_juice)
	return mesh
