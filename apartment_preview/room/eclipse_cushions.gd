extends RefCounted
## Two independent memory-foam cushions. Local zero lies on the mounting
## plane, so pressure compresses them toward the shell without moving a seam.
const Z:=Vector3.BACK
const HIDE:="eclipse_nappa"
const SUEDE:="eclipse_suede"
const SILVER:=Color("d4d0e7")
const IVORY:=Color("eeeef5")
const INK:=Color("272836")
const FACE:=Color("50505f")
const THREAD:="starter_thread"
const NX:=64
const NY:=40

static func build(d,head:bool) -> Node3D:
	var frame:Node3D=d.root
	var pad:=Node3D.new()
	pad.name="NeckPillow" if head else "LumbarPillow"
	pad.position=Vector3(0,1.006,.205) if head else Vector3(0,.622,.121)
	pad.rotation.x=.11 if head else .058
	frame.add_child(pad)
	d.root=pad
	var grid:=PackedVector3Array()
	var dyes:=PackedColorArray()
	for j in NY+1:
		var angle:=j*TAU/NY
		for i in NX+1:
			var u:=i*2./NX-1.
			var a:=absf(u)
			grid.append(_point(u,angle,head))
			if head:
				var hollow:=exp(-pow(u*3.1,2.))*maxf(0.,sin(angle))
				var nap:=.08*sin(angle)+.09*exp(-pow((a-.58)*4.2,2.))
				var edging:=smoothstep(.66,.73,a)*(1.-smoothstep(.83,.94,a))
				dyes.append(FACE.lerp(SILVER,edging).darkened(.28*hollow+.18*pow(a,6.)-nap))
				continue
			var inset:=smoothstep(.65,.73,a)*(1.-smoothstep(.87,.97,a))
			var crease:=exp(-pow((a-.625)*33.,2.))
			var shade:=.22*crease+.19*pow(a,9.)+.14*absf(sin(angle))
			dyes.append(FACE.lerp(IVORY,inset).darkened(shade))
	d.drape(grid,NX+1,SUEDE,FACE,Rect2(0,0,.91,.85),false,dyes)
	if not head:
		for sign_x:float in [-1.,1.]:_binding(d,sign_x)
	# Roll the edge around the whole pillow, including the two turned ends.
	var welt:=PackedVector3Array()
	for i in NX+1:welt.append(grid[10*(NX+1)+i])
	for i in range(NX,-1,-1):welt.append(grid[30*(NX+1)+i])
	welt.append(welt[0])
	d.tube(welt,.0015 if head else .0021,HIDE,Color("1c1c21") if head else INK,7)
	if head:_neck_seam(d)
	else:_channels(d)
	d._flush(pad.name)
	d.root=frame
	return pad

# A second row of tonal stitching on the front face, just inside the welt.
static func _neck_seam(d) -> void:
	# A satin crescent sewn into the front face. Sample the neck profile
	# so both horns follow the dip in the cushion as the player sits down.
	var crescent:=PackedVector3Array()
	for j in 33:
		var a:=TAU*j/32.
		var arc:=Vector2(cos(a),sin(a))
		for offset:float in [0.,1.]:
			var uv:=arc*(1.-.24*offset)+Vector2(.19,.13)*offset
			crescent.append(_neck(.17*uv.x,.286*uv.y)-Z*.0018)
	d.drape(crescent,2,THREAD,IVORY,Rect2(0,0,.04,.45))
	for side:float in [-1.,1.]:
		var edge:=PackedVector3Array()
		for j in 41:
			var a:=TAU*j/40.
			edge.append(_neck(side*.69,a)+Vector3(0,sin(a),-cos(a))*.001)
		d.tube(edge,.0017,HIDE,INK,7)
	for angle:float in [-1.22,1.22]:
		var offset:=Vector3(0,sin(angle),-cos(angle))*.00095
		for i in NX:
			var u:float=(2.*i-NX)/NX
			var start:=_neck(u,angle)+offset
			var stop:=_neck(u+2./NX,angle)+offset
			d.cylinder(start,start.lerp(stop,.57),.00048,THREAD,Color("85828a"),5,-1.,false)

static func _soft(x:float) -> float:
	return signf(x)*pow(absf(x),.72)

static func _point(u:float,angle:float,head:bool) -> Vector3:
	if head:return _neck(u,angle)
	var t:=absf(u)
	var vertical:=_soft(sin(angle))
	var front:=_soft(cos(angle))
	var end:=sqrt(maxf(0.,1.-pow(t,8.)))
	var join:=exp(-pow((t-.625)*31.,2.))
	var pull:=sin(15.*angle+2.7*t)*exp(-pow((t-.665)*10.,2.))
	var height:=.097-.016*t*t
	var depth:=.049-.021*t*t
	var width:=.169-.009*vertical*end
	var arc:=-.049*t*t-.012*smoothstep(.72,.875,t)
	var y:=vertical*end*(height-.004*join+.0016*pull)-.014*t*t
	var z:=arc-.025-front*end*(depth-.0045*join+.0014*pull)
	z+=.006*exp(-pow((t-.3125)*21.,2.))*maxf(front,0.)
	z-=.007*(1.-t*t)*maxf(front,0.)*(1.-vertical*vertical)
	return Vector3(u*width,y,z)

# An uninterrupted black cover. Lower the centre of the upper edge and
# turn the two lobes towards the neck, keeping the lower edge continuous.
static func _neck(u:float,angle:float) -> Vector3:
	var t:=absf(u)
	var end:=sqrt(maxf(0.,1.-pow(t,3.8)))
	var wing:=exp(-pow((t-.62)*4.7,2.))
	var cradle:=exp(-pow(t*3.55,2.))
	var v:=sin(angle)
	var f:=cos(angle)
	var y:=end*(.092+.015*wing)*v+.011*wing-.012*cradle*(1.+v)
	var z:=-.033-.041*t*t-end*(.055+.009*wing)*f
	z+=.019*cradle*maxf(0.,f)*(.7+.3*v)
	z+=.0013*sin(13.*angle+u*5.)*wing*absf(v)
	return Vector3(u*.149,y,z)

# Black elastic passes over the headrest and back through each shoulder slot.
static func straps(d,seat) -> void:
	for side:float in [-1.,1.]:
		var band:=PackedVector3Array()
		var rows:Array[PackedVector3Array]=[]
		for j in range(52,73):
			var row:=PackedVector3Array()
			for i in 7:
				var x:=32.+side*(15.+(i-3.)*.86)
				var p:Vector3=seat._skin(x,j,false)
				if j<59:p.z=minf(p.z,.203+.004*(j-52))
				row.append(p-Z*.004)
			rows.append(row)
		for j in range(72,51,-1):
			var row:=PackedVector3Array()
			for i in 7:
				var x:=32.+side*(15.+(i-3.)*.86)
				row.append(seat._skin(x,j,true)+Z*.004)
			rows.append(row)
		rows.append(rows[0])
		for row in rows:band.append_array(row)
		d.drape(band,7,HIDE,Color("222328"),Rect2(0,0,.13,2.3))
		for edge in [0,6]:
			var seam:=PackedVector3Array()
			for row in rows:seam.append(row[edge])
			d.tube(seam,.0012,HIDE,Color("3b3b40"),5)

static func _binding(d,side:float) -> void:
	var cord:=PackedVector3Array()
	var stitch:=PackedVector3Array()
	for i in 65:
		var angle:=TAU*i/64.
		var outward:=Vector3(0,sin(angle),-cos(angle))
		cord.append(_point(side*.625,angle,false)+outward*.001)
		stitch.append(_point(side*.569,angle,false)+outward*.0011)
	d.tube(cord,.0019,HIDE,INK,7)
	for i in 64:
		d.cylinder(stitch[i],stitch[i].lerp(stitch[i+1],.58),.00062,THREAD,SILVER,5,-1.,false)

static func _channels(d) -> void:
	for side:float in [-1.,1.]:
		var dart:=PackedVector3Array()
		for j in 35:
			var a:=(j-17.)*.064
			dart.append(_point(side*.3125,a,false)-Z*.001)
		d.tube(dart,.00125,HIDE,INK,6)
