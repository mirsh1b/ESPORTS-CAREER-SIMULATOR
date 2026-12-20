## Fingernail shell. Position follows the actual dorsal vertices, not a
## generic cylinder. The 11 columns are supplied by Hand._nail_guide in
## descending X order. Same dorsal guide deforms both hands and every LOD.
extends RefCounted

const WIDTH:=11
const EDGE:=Color("#eee2d8")
const CUTICLE:=Color("#f5e8e1")
const N:=13
const STEPS:=[0.,.024,.061,.113,.197,.34,.51,.685,.81,.889,.933,.969,.988,1.]

## Convert to a millimetre chart with +z running towards the knuckle.
## The last section has radius .001r and is not used as a contact plane.
static func _chart(h:Node3D,base:Vector3,tip:float,index:int) -> PackedVector3Array:
	var surface:PackedVector3Array=h._nail_guide(index)
	for k in surface.size():
		surface[k]=(surface[k]-base)*1000.+Vector3.BACK*tip
	return surface

## Height of the real triangle, not an interpolation across the quad.
## Each row is sewn along the proximal-right to distal-left diagonal.
static func _skin(guide:PackedVector3Array,x:float,z:float) -> float:
	var row:=0
	while row+2*WIDTH<guide.size() and z<guide[row+WIDTH].z:
		row+=WIDTH
	var t:=clampf(inverse_lerp(guide[row].z,guide[row+WIDTH].z,z),0.,1.)
	var right:=guide[row].lerp(guide[row+WIDTH],t)
	for i in WIDTH-1:
		var j:=row+i
		var left:=guide[j+1].lerp(guide[j+WIDTH+1],t)
		if x>=left.x:
			var diag:=guide[j].lerp(guide[j+WIDTH+1],t)
			if x>diag.x:
				return lerpf(diag.y,right.y,clampf((x-diag.x)/maxf(.00001,right.x-diag.x),0.,1.))
			return lerpf(left.y,diag.y,clampf((x-left.x)/maxf(.00001,diag.x-left.x),0.,1.))
		right=left
	return right.y

## Width and length vary slightly with digit; a clipped free edge is shorter
## at the two corners. An asymmetric heel prevents five identical arches.
static func _form(guide:PackedVector3Array,digit:int,r:float,u:float,v:float) -> Vector3:
	const HEEL:=[15.51,16.18,15.03,12.53,17.52]
	const NOSE:=[2.12,2.38,2.54,2.22,2.74]
	const SPAN:=[.545,.548,.526,.521,.557]
	const LEAN:=[-.116,.078,.147,.124,-.112]
	var side:=absf(u)
	var sq:=u*u
	var width:float=r*SPAN[digit]
	var edge:=.928+.56*v*exp(-v*3.2)+.017*sin(v*PI)-.067*smoothstep(.817,1.,v)
	var axis:float=LEAN[digit]*(v-.38)
	var x:float=width*(edge*u)+axis
	var proximal:float=HEEL[digit]-1.264*sq-.43*sq*sq-.56*sq*sq*sq*sq+LEAN[digit]*u*1.95
	var distal:float=NOSE[digit]+.187*sq+.812*sq*sq+LEAN[digit]*u*2.85+.034*sin(u*7.+digit*1.7)
	var z:=lerpf(proximal,distal,v)
	var guide_y:=_skin(guide,x,z)
	# Compress into the lateral walls, leave a natural proud center and
	# distinguish the eponychial lip from the harder plate underneath.
	var fold:=.19*exp(-pow((v-.046)/.027,2.))
	var moon:=.067*exp(-pow((v-.188)/.085,2.))
	var rim:=.119*smoothstep(.923,.985,v)-.088*smoothstep(.986,1.,v)
	var h:=.371+fold+moon+rim+.043*sin(v*PI)
	h-=.259*smoothstep(.74,1.,side)
	h-=.285*(1.-smoothstep(.0,.046,v))
	h+=.036*u*sin(v*PI+digit)
	h+=.045*(1.-sq)*smoothstep(.61,.96,v)
	h+=.017*sin(u*14.+digit*.65)*smoothstep(.1,.32,v)
	h-=.057*exp(-pow((v-.097)/.047,2.))
	return Vector3(x,guide_y+maxf(.105,h),z)

static func build(h:Node3D,base:Vector3,tip:float,r:float,bone:int) -> void:
	var digit:int=(bone-3)/3
	var guide:=_chart(h,base,tip,digit)
	var begin:int=h._vertices.size()
	var points:=PackedVector3Array()
	var anchor:=base+Vector3.FORWARD*(tip*.001)
	for v:float in STEPS:
		for k in N:
			var u:=float(k)*2./float(N-1)-1.
			points.append(_form(guide,digit,r,u,v))
	for j in STEPS.size():
		var v:float=STEPS[j]
		for k in N:
			var i:=j*N+k
			var du:=points[i+1 if k+1<N else i]-points[i-1 if k>0 else i]
			var dv:=points[i+N if j+1<STEPS.size() else i]-points[i-N if j>0 else i]
			var up:=du.cross(dv).normalized()
			var u:=float(k)/float(N-1)
			var tint:=Color.WHITE.lerp(EDGE,smoothstep(.629,1.,absf(2.*u-1.))*.94)
			tint=tint.lerp(CUTICLE,1.-smoothstep(.0,.125,v))
			tint=tint.lerp(EDGE,(.255+.17*sin(11.*u+digit*.63))*smoothstep(.928,.98,v))
			h._vert(anchor+points[i]*.001,up,tint,bone)
			h._uv[begin+i]=Vector2(u,v)
			h._tangent(begin+i,du.normalized(),1.)
			if j+1<STEPS.size() and k+1<N:
				var a:=begin+i
				h._indices.append_array(PackedInt32Array([a,a+N,a+1,a+1,a+N,a+N+1]))
	# Extrude the perimeter gently into the nail fold. The border is a
	# separate strip so that the rolled edge keeps a glint of its own.
	var rail:=PackedInt32Array()
	for k in N:
		rail.append(k)
	for j in range(1,STEPS.size()):
		rail.append(j*N+N-1)
	for k in range(N-2,-1,-1):
		rail.append((STEPS.size()-1)*N+k)
	for j in range(STEPS.size()-2,0,-1):
		rail.append(j*N)
	var foot:int=h._vertices.size()
	var count:=rail.size()
	for j in count:
		var b:=rail[j]
		var at:=points[b]
		var across:Vector3=points[rail[(j+1)%count]]-points[rail[posmod(j-1,count)]]
		var normal:=across.cross(Vector3.UP).normalized()
		var uv:Vector2=h._uv[begin+b]
		var under:=Vector3(at.x,_skin(guide,at.x,at.z)-.206,at.z)-normal*.048
		var soft:=normal.lerp(h._normals[begin+b],.39).normalized()
		h._vert(anchor+at*.001,soft,EDGE,bone)
		h._vert(anchor+under*.001,normal,EDGE.darkened(.186),bone)
		var a:=foot+2*j
		h._uv[a]=uv
		h._uv[a+1]=uv
		h._tangent(a,across.normalized(),-1.)
		h._tangent(a+1,across.normalized(),-1.)
		var next:=foot+2*((j+1)%count)
		h._indices.append_array(PackedInt32Array([a,next,next+1,a,next+1,a+1]))
