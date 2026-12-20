extends RefCounted

## Adaptive foam lattice, refined at the free edge and the two hand plants.
## Bone poses are the tangent planes, not just downward translations. Each
## vertex interpolates four nearby planes, including the embroidered rim and
## the cotton ticking. No vertex uploads while moving. No idle processing.
const X := [.155, .329, .447, .544, .639, .731, .82, .906, .987, 1.063, 1.13, 1.191, 1.252]
const Z := [3.265, 3.396, 3.5, 3.62, 3.779, 3.926, 4.047, 4.135, 4.211,
	4.29, 4.378, 4.468, 4.548, 4.628, 4.701, 4.761, 4.813, 4.875]
const NX := 13
const NZ := 18
const N := NX*NZ
# Pelvis, shoulder blades, hands, heels, optional thighs. X and Z imprint radii
# are different; the foam reacts along the heel, across the shoulder blades.
const SUPPORT := [Vector2(.336,.313),Vector2(.402,.39),
	Vector2(.158,.126),Vector2(.158,.126),Vector2(.127,.185),Vector2(.127,.185),
	Vector2(.169,.093),Vector2(.169,.093)]
const TOP := .493
const UNIT := 65535
var _rig: Skeleton3D
var _offset: int
var _centers:=PackedVector3Array()
var _heights:=PackedFloat32Array()
var _previous:=PackedFloat32Array()
var _poses: Array[Transform3D]=[]
var _loads:=PackedVector3Array()
var _classic:=.0
var _vertices:=PackedVector3Array()
var _links:=PackedInt32Array()
var _blend:=PackedFloat32Array()
var _stride:=0
var _rows:=0

func make(rig:Skeleton3D, skin:Skin) -> void:
	_rig=rig
	_offset=rig.get_bone_count()
	for j in NZ:
		for i in NX:
			var id:=_offset+j*NX+i
			rig.add_bone("Foam%02d_%02d"%[i,j])
			rig.set_bone_parent(id,0)
			skin.add_bind(id,Transform3D.IDENTITY)
			_centers.append(Vector3(X[i],TOP,Z[j]))
			_poses.append(Transform3D.IDENTITY)
	_previous.resize(N)
	_previous.fill(.0)
	_heights.resize(N)
	_heights.fill(.0)

func attach(data:Array, columns:int, rows:int) -> void:
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var links:=PackedInt32Array()
	var blend:=PackedFloat32Array()
	links.resize(points.size()*4)
	blend.resize(points.size()*4)
	for i in points.size():
		var p:=points[i]
		var j:=4*i
		# Pins lie under the timber rail. Ticking above it is free to yield;
		# use a triangle and the stationary pin only at this hidden return.
		var high:=smoothstep(.338,.462,p.y)
		# The draped side is free below the timber. Let the fabric follow
		# the edge load down instead of pinning it halfway along the drop.
		if p.x>1.22:
			high=lerpf(high,smoothstep(.22,.485,p.y),smoothstep(1.22,1.30,p.x))
		if high <= .00001:
			blend[j]=1.
			continue
		var ix:=clampi(X.bsearch(p.x)-1,0,NX-2)
		var iz:=clampi(Z.bsearch(p.z)-1,0,NZ-2)
		var u:=smoothstep(X[ix],X[ix+1],p.x)
		var v:=smoothstep(Z[iz],Z[iz+1],p.z)
		# Across the short edge cells near the dangling knees, ease
		# into a near-linear partition. The tangent transforms still turn
		# the surface, but no single yarn absorbs the whole downward tug.
		var edge:=smoothstep(1.209,1.235,p.x)*(1.-smoothstep(4.44,4.62,p.z))
		if edge>0.:
			u=lerpf(u,clampf(inverse_lerp(X[ix],X[ix+1],p.x),0.,1.),.61*edge)
			v=lerpf(v,clampf(inverse_lerp(Z[iz],Z[iz+1],p.z),0.,1.),.72*edge)
		var k:=_offset+iz*NX+ix
		links[j]=k
		links[j+1]=k+1
		links[j+2]=k+NX
		links[j+3]=k+NX+1
		var a:=(1.-u)*(1.-v)
		var b:=u*(1.-v)
		var c:=(1.-u)*v
		if high < .99999:
			links[j+3]=0
			if u+v<=1.:
				a=(1.-u-v)*high
				b=u*high
				c=v*high
			else:
				links[j]=k+NX+1
				a=(u+v-1.)*high
				b=(1.-v)*high
				c=(1.-u)*high
		var n0:=roundi(a*UNIT)
		var n1:=mini(UNIT-n0,roundi(b*UNIT))
		var n2:=mini(UNIT-n0-n1,roundi(c*UNIT))
		blend[j]=float(n0)/UNIT
		blend[j+1]=float(n1)/UNIT
		blend[j+2]=float(n2)/UNIT
		blend[j+3]=float(UNIT-n0-n1-n2)/UNIT
	data[Mesh.ARRAY_BONES]=links
	data[Mesh.ARRAY_WEIGHTS]=blend
	if columns>0 and rows>0:
		_vertices=points
		_links=links
		_blend=blend
		_stride=columns
		_rows=rows

func classic(w:float) -> void:
	if _classic==w:return
	_classic=w
	if _loads.is_empty():_evaluate()

func press(points:PackedVector3Array) -> void:
	if points==_loads:return
	_loads=points.duplicate()
	_evaluate()

func _evaluate() -> void:
	_heights.fill(.0)
	if _loads.is_empty():
		# A compact fallback for earlier poses that only supply a body load.
		if _classic>0.:
			for i in N:
				var p:=_centers[i]
				var half:=.131+.071*smoothstep(3.84,4.49,p.z)
				var along:=smoothstep(3.28,3.54,p.z)*(1.-smoothstep(4.745,4.868,p.z))
				var shape:=(1.-smoothstep(half,.433,absf(p.x-.666)))*along
				_heights[i]=-.009*_classic*shape*lerpf(.67,1.,smoothstep(3.74,4.06,p.z))
	else:
		var count:=SUPPORT.size() if _loads.size()==8 else mini(_loads.size(),6)
		for i in count:
			var c:=_loads[i]
			if c.y<.00001 or not c.is_finite(): continue
			var r:Vector2=SUPPORT[i]
			var load_y:=minf(c.y,.07)
			var start_x:=X.bsearch(c.x-r.x)
			var start_z:=Z.bsearch(c.z-r.y)
			var end_x:=X.bsearch(c.x+r.x)
			var end_z:=Z.bsearch(c.z+r.y)
			for iz in range(start_z,end_z):
				var z:float=(Z[iz]-c.z)/r.y
				var row:=iz*NX
				for ix in range(start_x,end_x):
					var x:float=(X[ix]-c.x)/r.x
					var t:=x*x+z*z
					if t>=1.:continue
					# Compression has a broad centre and a raised collar. The
					# cloth lifts a little under the pressure displaced sideways.
					var body:=1.-smoothstep(.026,.69,t)
					var ridge:=smoothstep(.19,.62,t)*(1.-smoothstep(.62,1.,t))
					var f:=load_y*(body-.116*ridge)
					var k:=row+ix
					_heights[k]=clampf(_heights[k]-f,-.070,.005)
	for i in N:
		# Keep the fitted sheet below the stationary pillow. A little material
		# can still gather at the folded return just below the neck.
		var p:=_centers[i]
		_heights[i]*=smoothstep(.15,.38,p.x)*smoothstep(3.265,3.44,p.z)*(1.-smoothstep(4.667,4.873,p.z))
	for j in NZ:
		for i in NX:
			var k:=j*NX+i
			var ix0:=maxi(0,i-1)
			var ix1:=mini(NX-1,i+1)
			var iz0:=maxi(0,j-1)
			var iz1:=mini(NZ-1,j+1)
			var left:=j*NX+ix0
			var right:=j*NX+ix1
			var front:=iz0*NX+i
			var rear:=iz1*NX+i
			if _heights[k]==_previous[k] and _heights[left]==_previous[left] and _heights[right]==_previous[right] and _heights[front]==_previous[front] and _heights[rear]==_previous[rear]:
				continue
			var sx:float=(_heights[right]-_heights[left])/(X[ix1]-X[ix0])
			var sz:float=(_heights[rear]-_heights[front])/(Z[iz1]-Z[iz0])
			# End the tangent field on the rolled mattress edge. The loose
			# fabric below it falls almost vertically, not along an extrapolated
			# uphill tangent that would flip its piped rim away from the rail.
			if i==NX-1:
				sx*=0.34
				sz*=0.47
			var n:=Vector3(-sx,1.,-sz).normalized()
			var rot:=Quaternion(Vector3.UP,n)
			var p:=_centers[k]
			var shift:=p-rot*p+Vector3.UP*_heights[k]
			_rig.set_bone_pose_rotation(_offset+k,rot)
			_rig.set_bone_pose_position(_offset+k,shift)
			_poses[k]=Transform3D(Basis(rot),shift)
	var cache:=_previous
	_previous=_heights
	_heights=cache

func _at(i:int) -> Vector3:
	var p:=_vertices[i]
	var out:=Vector3.ZERO
	for link in range(i*4,i*4+4):
		var idx:=_links[link]-_offset
		var w:=_blend[link]
		if w>.000001:
			out+=(_poses[idx]*p if idx>=0 else p)*w
	return out

func _triangle(x:float,z:float,a:Vector3,b:Vector3,c:Vector3) -> float:
	var p:=Vector2(x-a.x,z-a.z)
	var u:=Vector2(b.x-a.x,b.z-a.z)
	var v:=Vector2(c.x-a.x,c.z-a.z)
	var det:=u.cross(v)
	if absf(det)<.0000001:return -INF
	var f:=p.cross(v)/det
	var g:=u.cross(p)/det
	if f<-.00001 or g<-.00001 or f+g>1.00001:return -INF
	return a.y+f*(b.y-a.y)+g*(c.y-a.y)

func _cell(x:float,z:float,i:int,j:int) -> float:
	var t:=i+j*_stride
	var a:=_at(t)
	var c:=_at(t+_stride+1)
	var y:=_triangle(x,z,a,_at(t+1),c)
	if y==-INF:y=_triangle(x,z,a,c,_at(t+_stride))
	return y

## Invert the sewn cloth coordinates near the contact point, then sample
## the actual skinned triangles, including the overfold at the free end.
func surface(x:float,z:float) -> float:
	if _stride==0:return TOP
	x=clampf(x,.136,1.26)
	z=clampf(z,3.34,4.808)
	var px:=x-.66
	if px>.553:
		px=.553+.073*asin(clampf((px-.553)/.073,0.,.99))
	px-=.008*sin(z*9.3)+.014*sin(z*5.6)
	var a:=(px+.621)/1.498
	var bend:=.019*sin(px*6.8+1.93)+.008*sin(px*15.3+1.6)
	var b:=(z-3.093)/1.74
	for i in 2:b=(z-3.093-bend*b*b)/1.74
	var ix:=clampi(floori(a*(_stride-1)),1,_stride-3)
	var cz:=clampi(floori(b*(_rows-1)),1,_rows-3)
	var y:=_cell(x,z,ix,cz)
	if y==-INF:
		for j in range(cz-1,cz+2):
			for i in range(ix-1,ix+2):
				y=maxf(y,_cell(x,z,i,j))
	if b>.943:
		var rz:=clampi(floori((b-.948)*9./.052),0,8)
		for j in range(maxi(0,rz-1),mini(9,rz+2)):
			for i in range(ix-1,ix+2):
				y=maxf(y,_cell(x,z,i,j+_rows))
	return .47 if y==-INF else y
