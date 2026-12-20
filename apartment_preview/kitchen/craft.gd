## Small geometry atelier for this room only. Measurements in metres.
## Merge surfaces by material and moving part as we go. The whole kitchen
## needs no external meshes and the individual props don't tick.
extends RefCounted
const Print=preload("res://apartment_preview/kitchen/print.gd")

class Batch:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	func add(p:Vector3,n:Vector3,t:Vector2):
		points.append(p)
		normals.append(n)
		uv.append(t)
	func quad(a:int,b:int,c:int,d:int):
		# Godot faces are clockwise.
		indices.append(a)
		indices.append(c)
		indices.append(b)
		indices.append(a)
		indices.append(d)
		indices.append(c)
	func ring_quad(a:int,b:int,c:int,d:int,starts_at_axis:bool,ends_at_axis:bool):
		# A pole has angular UVs but no circumference. Preserve the same
		# normal and UV at each wedge; emit only its non-zero triangle.
		if not starts_at_axis:
			indices.append(a)
			indices.append(c)
			indices.append(b)
		if not ends_at_axis:
			indices.append(a)
			indices.append(d)
			indices.append(c)
	func surface(mesh:ArrayMesh, material:Material):
		if indices.size()==0:
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count()-1,material)

var materials := {}
var batches := {}

func swatch(key:String, hex:String, rough:float=.62, metal:float=0., glow:float=0., two_sided:bool=false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = metal
	if m.albedo_color.a<.999:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	if two_sided:
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if glow > 0.:
		m.emission_enabled=true
		m.emission=m.albedo_color
		m.emission_energy_multiplier=glow
	materials[key]=m
	return m

func texture(key:String, tex:Texture2D, rough:float=.54, metal:float=.0, cutout:bool=false) -> StandardMaterial3D:
	var m:=swatch(key,"ffffff",rough,metal)
	m.albedo_texture=tex
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if cutout:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold=.4
	return m

func svg(key:String,source:String,rough:float=.6,metal:float=.0,cutout:bool=false,scale:float=1.) -> StandardMaterial3D:
	var art:=Image.new()
	if art.load_svg_from_string(source,scale)!=OK:
		push_warning("Kitchen: unable to bake vector artwork: "+key)
		return swatch(key,"e0d9bd")
	art.generate_mipmaps()
	return texture(key,ImageTexture.create_from_image(art),rough,metal,cutout)

func part(parent:Node3D,title:String,at:Vector3=Vector3.ZERO,turn:float=0.) -> Node3D:
	var n:=Node3D.new()
	n.name=title
	n.position=at
	n.rotation.y=turn
	parent.add_child(n)
	return n

func collider(parent:Node3D,at:Vector3,extent:Vector3,title:String="KitchenSolid") -> StaticBody3D:
	var body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var cast:=BoxShape3D.new()
	cast.size=extent
	body.name=title
	shape.shape=cast
	body.add_child(shape)
	body.position=at
	parent.add_child(body)
	return body

func _batch(parent:Node3D,key:String) -> Batch:
	if not batches.has(parent):
		batches[parent]={}
	var slot:Dictionary=batches[parent]
	if not slot.has(key):
		slot[key]=Batch.new()
	return slot[key]

func bake():
	for n:Node3D in batches.keys():
		var mesh:=ArrayMesh.new()
		for key:String in batches[n]:
			if not materials.has(key):
				push_warning("Kitchen: missing material "+key)
				swatch(key,"f543b2")
			batches[n][key].surface(mesh,materials[key])
		var item:=MeshInstance3D.new()
		item.mesh=mesh
		item.name="Craft"
		n.add_child(item)
	batches.clear()

## Slightly rounded boxes with smooth bevel highlights. r=0 is an efficient
## flat six-sided prism; r>0 controls only radius, not total outside dimensions.
func box(n:Node3D,p:Vector3,size:Vector3,key:String,r:float=0.,basis:Basis=Basis.IDENTITY,res:int=1):
	var b:=_batch(n,key)
	var half:=size*.5
	var radius:=minf(r,minf(minf(half.x,half.y),half.z)*.995)
	var core:=half-Vector3.ONE*radius
	var count:=2 if radius<=0. else 2+2*res
	for d in 3:
		var u:=(d+1)%3
		var v:=(d+2)%3
		var face:=Vector3.ZERO
		for s:int in [-1,1]:
			var k:=b.points.size()
			face[d]=s
			for i in count:
				var a:float=_axis(i,half[v],radius,res)
				for j in count:
					var f:float=_axis(j,half[u],radius,res)
					var w:=Vector3.ZERO
					w[d]=s*half[d]
					w[u]=s*f
					w[v]=a
					var normal:=face
					if radius>0.:
						var home:=w.clamp(-core,core)
						normal=(w-home).normalized()
						w=home+normal*radius
					b.add(p+basis*w,basis*normal,Vector2(.5+f/size[u],.5-a/size[v]))
					if i>0 and j>0:
						var t:=k+i*count+j
						b.quad(t-count-1,t-count,t,t-1)

func _axis(i:int,h:float,r:float,res:int) -> float:
	if r<=0.:
		return -h if i==0 else h
	if i<=res:
		return -h+r*float(i)/float(res)
	return h-r+r*float(i-res-1)/float(res)

## Surface of revolution: profile is a sequence of Vector2(radius,height)
## pairs. Start at the underside centre and wind up the outside and down the
## inside. A smaller arc creates curved labels with undistorted UVs.
## Enamel bands can share the same millimetre-accurate profile rather than
## floating over the body. Map each starting point index to its stripe.
func lathe(n:Node3D,p:Vector3,profile:Array,key:String,seg:int=24,basis:Basis=Basis.IDENTITY,arc:float=TAU,faceted:bool=false,soft:bool=false,bands:Dictionary={}):
	if profile.size()<2:
		return
	var b:=_batch(n,key)
	var low:float=profile[0].y
	var high:=low
	for pt:Vector2 in profile:
		low=minf(low,pt.y)
		high=maxf(high,pt.y)
	var h:=maxf(high-low,.0000001)
	var ring:=PackedVector3Array()
	for i in range(seg+1):
		var a:float=(float(i)/seg-.5)*arc
		ring.append(basis*Vector3(sin(a),0,cos(a)))
	for k in range(1,profile.size()):
		var f:Vector2=profile[k-1]
		var t:Vector2=profile[k]
		if f==t or (f.x==0. and t.x==0.):
			continue
		var d:Vector2=(t-f).normalized()
		if not bands.is_empty():
			b=_batch(n,bands.get(k-1,key))
		var before:=d
		var after:=d
		# Average tangents along a turned curve, but retain sharp breaks at
		# the base, raised rim or the lip of an opening.
		if soft and k>=2:
			var under:Vector2=(f-profile[k-2]).normalized()
			if under.dot(d)>.58:
				before=(under+d).normalized()
		if soft and k+1<profile.size():
			var above:Vector2=(profile[k+1]-t).normalized()
			if above.dot(d)>.58:
				after=(d+above).normalized()
		for i in range(seg+1):
			var dir:=ring[i]
			var normal:Vector3=(dir*before.y-basis.y*before.x)
			var u:=float(i)/seg
			var idx:=b.points.size()
			if faceted and i<seg:
				var other:=ring[i+1]
				normal=((dir+other).normalized()*d.y-basis.y*d.x)
				b.add(p+dir*f.x+basis.y*f.y,normal,Vector2(u,(high-f.y)/h))
				b.add(p+other*f.x+basis.y*f.y,normal,Vector2(float(i+1)/seg,(high-f.y)/h))
				b.add(p+other*t.x+basis.y*t.y,normal,Vector2(float(i+1)/seg,(high-t.y)/h))
				b.add(p+dir*t.x+basis.y*t.y,normal,Vector2(u,(high-t.y)/h))
				b.ring_quad(idx,idx+1,idx+2,idx+3,f.x==0.,t.x==0.)
			elif not faceted:
				b.add(p+dir*f.x+basis.y*f.y,normal,Vector2(u,(high-f.y)/h))
				var tip:=dir*after.y-basis.y*after.x if soft else normal
				b.add(p+dir*t.x+basis.y*t.y,tip,Vector2(u,(high-t.y)/h))
				if i>0:
					b.ring_quad(idx-2,idx,idx+1,idx-1,f.x==0.,t.x==0.)

func turned(n:Node3D,p:Vector3,profile:Array,key:String,seg:int=24,bands:Dictionary={},basis:Basis=Basis.IDENTITY):
	lathe(n,p,profile,key,seg,basis,TAU,false,true,bands)

## Thin pressed tin folds around a cap lip. A profile stores
## (minimum radius, height, depth of corrugation) in metres. Use
## the actual angular derivative so the flutes reflect independently.
func crimp(n:Node3D,p:Vector3,profile:Array,flutes:int,key:String,bands:Dictionary={}):
	var steps:=flutes*4
	for j in range(1,profile.size()):
		var low:Vector3=profile[j-1]
		var high:Vector3=profile[j]
		var b:=_batch(n,bands.get(j-1,key))
		for k in range(steps+1):
			var phase:=TAU*float(k)/steps
			var axis:=Vector3(sin(phase),0,cos(phase))
			var lateral:=Vector3(axis.z,0,-axis.x)
			var corrugation:=.5+.5*cos(flutes*phase)
			var slope:=-.5*flutes*sin(flutes*phase)
			var bottom:=low.x+low.z*corrugation
			var top:=high.x+high.z*corrugation
			var along:=axis*(top-bottom)+Vector3.UP*(high.y-low.y)
			var lower:=(lateral*bottom+axis*low.z*slope).cross(along)
			var upper:=(lateral*top+axis*high.z*slope).cross(along)
			var u:=float(k)/steps
			var idx:=b.points.size()
			b.add(p+axis*bottom+Vector3.UP*low.y,lower.normalized(),Vector2(u,1.))
			b.add(p+axis*top+Vector3.UP*high.y,upper.normalized(),Vector2(u,0.))
			if k>0:
				b.quad(idx-2,idx,idx+1,idx-1)

## A continuous rolled lip with two independent elliptical radii: the
## centred opening and the cross-section of the actual rolled material.
func loop(n:Node3D,p:Vector3,radii:Vector2,section:Vector2,key:String,turns:int=24,rows:int=8,basis:Basis=Basis.IDENTITY):
	var b:=_batch(n,key)
	var start:=b.points.size()
	for i in rows+1:
		var v:=float(i)/rows
		var c:=cos(TAU*v)
		var s:=sin(TAU*v)
		for j in turns+1:
			var u:=float(j)/turns
			var x:=sin(TAU*u)
			var z:=cos(TAU*u)
			var radial:=Vector3(x*radii.y,0,z*radii.x).normalized()
			var middle:=Vector3(x*radii.x,0,z*radii.y)
			var point:=middle+radial*(section.x*c)+Vector3.UP*(section.y*s)
			var normal:=(radial*(section.y*c)+Vector3.UP*(section.x*s)).normalized()
			b.add(p+basis*point,basis*normal,Vector2(u,1.-v))
			if i>0 and j>0:
				var k:=start+i*(turns+1)+j
				b.quad(k-turns-2,k-turns-1,k,k-1)

func cyl(n:Node3D,p:Vector3,r:float,h:float,key:String,seg:int=20,basis:Basis=Basis.IDENTITY,top:float=-1.):
	var r2:=top if top>=0. else r
	lathe(n,p,[Vector2(0,-h*.5),Vector2(r,-h*.5),Vector2(r2,h*.5),Vector2(0,h*.5)],key,seg,basis)

func rod(n:Node3D,a:Vector3,d:Vector3,r:float,key:String,seg:int=10,r2:float=-1.):
	var length:=a.distance_to(d)
	if length<.00001:
		return
	var up:=(d-a)/length
	var right:=up.cross(Vector3.FORWARD if absf(up.z)<.95 else Vector3.UP).normalized()
	cyl(n,(a+d)*.5,r,length,key,seg,Basis(right,up,right.cross(up)),r2)

func pipe(n:Node3D,points:Array,r:float,key:String,seg:int=10,round_joints:bool=false):
	for i in range(1,points.size()):
		rod(n,points[i-1],points[i],r,key,seg)
		if round_joints and i<points.size()-1:
			egg(n,points[i],Vector3.ONE*r,key,seg,5)

## One swept surface, with a transported local frame. Used where a bent
## pipe or handle would otherwise have visible breaks between cylinders.
func tube(n:Node3D,path:Array,r:float,key:String,seg:int=10,radii:Array=[],caps:bool=true):
	if path.size()<2:
		return
	var b:=_batch(n,key)
	var start:=b.points.size()
	var previous:Vector3=(path[1]-path[0]).normalized()
	var side:=previous.cross(Vector3.FORWARD if absf(previous.z)<.95 else Vector3.UP).normalized()
	var caps_basis:Array[Basis]=[]
	for i in path.size():
		var before:=maxi(0,i-1)
		var after:=mini(path.size()-1,i+1)
		var tangent:Vector3=path[after]-path[before]
		var axis:=tangent.normalized()
		if i>0:
			side=Quaternion(previous,axis)*side
		var back:=side.cross(axis).normalized()
		side=axis.cross(back).normalized()
		if caps and (i==0 or i==path.size()-1):
			caps_basis.append(Basis(side,axis,back))
		previous=axis
		var radius:float=r if radii.is_empty() else radii[i]
		var taper:float=0. if radii.is_empty() else (radii[after]-radii[before])/maxf(.00001,tangent.length())
		for j in seg+1:
			var u:=float(j)/seg
			var normal:=side*sin(TAU*(u-.5))+back*cos(TAU*(u-.5))
			b.add(path[i]+normal*radius,(normal-axis*taper).normalized(),Vector2(u,1.-float(i)/(path.size()-1)))
			if i>0 and j>0:
				var k:=start+i*(seg+1)+j
				b.quad(k-seg-2,k-seg-1,k,k-1)
	if caps:
		lathe(n,path[0],[Vector2.ZERO,Vector2(r if radii.is_empty() else radii[0],0)],key,seg,caps_basis[0])
		lathe(n,path[-1],[Vector2(r if radii.is_empty() else radii[-1],0),Vector2.ZERO],key,seg,caps_basis[1])

func egg(n:Node3D,p:Vector3,radii:Vector3,key:String,seg:int=12,rows:int=8,basis:Basis=Basis.IDENTITY):
	var b:=_batch(n,key)
	var start:=b.points.size()
	for i in range(rows+1):
		var v:=float(i)/rows
		var y:=(v-.5)*PI
		for j in range(seg+1):
			var u:=float(j)/seg
			var x:=TAU*(u-.5)
			var a:=Vector3(sin(x)*cos(y),sin(y),cos(x)*cos(y))
			b.add(p+basis*(a*radii),basis*((a/radii).normalized()),Vector2(u,1.-v))
			if i>0 and j>0:
				var t:=start+i*(seg+1)+j
				b.ring_quad(t-seg-2,t-seg-1,t,t-1,i==1,i==rows)

## Vertices bottom left, bottom right, top right, top left from the front.
func quad(n:Node3D,a:Vector3,b:Vector3,c:Vector3,d:Vector3,key:String,rect:Rect2=Rect2(0,0,1,1)):
	var s:=_batch(n,key)
	var norm:=(b-a).cross(d-a).normalized()
	var i:=s.points.size()
	s.add(a,norm,Vector2(rect.position.x,rect.end.y))
	s.add(b,norm,rect.end)
	s.add(c,norm,Vector2(rect.end.x,rect.position.y))
	s.add(d,norm,rect.position)
	s.quad(i,i+1,i+2,i+3)

func triangle(n:Node3D,a:Vector3,b:Vector3,c:Vector3,key:String):
	var s:=_batch(n,key)
	var normal:=(b-a).cross(c-a).normalized()
	var i:=s.points.size()
	s.add(a,normal,Vector2.ZERO)
	s.add(b,normal,Vector2.RIGHT)
	s.add(c,normal,Vector2.ONE)
	s.indices.append(i)
	s.indices.append(i+2)
	s.indices.append(i+1)

func card(n:Node3D,p:Vector3,size:Vector2,key:String,basis:Basis=Basis.IDENTITY):
	var dx:=basis.x*size.x*.5
	var dy:=basis.y*size.y*.5
	quad(n,p-dx-dy,p+dx-dy,p+dx+dy,p-dx+dy,key)

func lettering(n:Node3D,p:Vector3,copy:String,height:float,color:String,basis:Basis=Basis.IDENTITY):
	var key:="type_" + str((copy + color).hash())
	var glyphs:=Print.block(copy,color)
	if not materials.has(key):
		svg(key,glyphs.svg,.62,.03,true,1.25)
	var h:float=height*glyphs.rows
	card(n,p,Vector2(h*glyphs.ratio,h),key,basis)
