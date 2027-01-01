extends RefCounted
## Patterns for the four chair backs. Local front is -Z. The seam at
## +/-5/8 of the pattern follows the bolsters as the foam compresses.
const THREAD:="starter_thread"
const F:=Vector3.FORWARD
const JOIN:=.625
const QUILT_ROWS:=[7,10,13]
const CORE:=[Color.BLACK,Color("30313b"),Color("393e48"),Color("322f40"),Color("35353c")]
const FLANK:=[Color.BLACK,Color("21202a"),Color("242931"),Color("201e2c"),Color("202027")]

var tier:int
var head:bool

func _init(level:int,neck:bool) -> void:
	tier=level
	head=neck

# x is the half-width at this elevation, y/z the bottom and top edges.
func _pattern(t:float,v:float) -> Vector3:
	var end:=pow(t,4.)
	if not head:
		match tier:
			1:return Vector3(.162-.006*v,-.086+.019*end,.062-.015*t*t-.014*end)
			2:return Vector3(.157-.014*v,-.092+.021*end,.092-.028*t*t-.011*end)
			_:return Vector3(.161-.012*v+.006*v*v,-.107+.025*end,.135-.058*t*t-.018*end)
	match tier:
		1:
			var flare:=smoothstep(.15,.83,t)
			return Vector3(.153,-.041-.014*flare+.025*end,.044+.023*flare-.026*end)
		2:
			return Vector3(.137+.006*v,-.048-.009*t*t+.029*end,.066-.013*t*t-.018*end)
		3:
			return Vector3(.143+.009*v,-.055+.024*end,.075-.027*exp(-7.*t*t)-.023*end)
		_:
			# The arc is cut out of the top of a wide headrest, with a
			# continuous lower ridge that supports the nape.
			var arc:=exp(-pow(t/.37,2.4))
			return Vector3(.165+.011*v,-.069-.009*t*t+.028*end,.080-.074*arc-.038*end)

# Backing depth measured from each chair's local mounting plane.
func _back(t:float) -> float:
	if not head:
		if tier==4:return .020-.065*t*t-.009*smoothstep(.72,.93,t)
		return .040-.065*t*t
	match tier:
		1:return .040-.032*t*t
		2:return .040-.063*t*t-.013*smoothstep(.42,.7,t)
		3:return .046-.071*t*t-.013*smoothstep(.42,.7,t)
		_:return .021-.056*t*t

func _face(t:float,v:float) -> float:
	if head:
		match tier:
			1:return -.044-.020*t*t+.012*v*v
			2:return -.046-.035*t*t+.011*v*v
			3:return -.052-.042*t*t+.009*v*v
			_:return -.070-.026*t*t+.012*v*v+.010*exp(-12.*t*t)*v
	var z:=-.050-.031*t*t+.016*v+.025*v*v
	if tier==4:z-=.029
	return z

func point(u:float,v:float,front:=true) -> Vector3:
	var t:=absf(u)
	var cut:=_pattern(t,v)
	# Roll the outside corners, keep the middle of the face broad.
	var span:=u*(1.16-.16*t*t)
	var sweep:=(.072 if head else -.105)*(1.-v*v)
	if head and tier==3:sweep+=.12*v
	if head and tier==4:sweep+=.12*(1.-v*v)
	span*=1.-sweep*(1.-t*t)
	var x:=cut.x*span*(1.-.062*v*v)
	if tier==4 and not head and v>0.:x=cut.x*span
	var y:=lerpf(cut.y,cut.z,.5+.5*v)
	if tier==4 and not head:y+=.044*minf(t,JOIN)*(1.-v*v)
	var back:=_back(absf(span))
	var face:=_face(absf(span),v)
	var radius:=pow(maxf(0.,(1.-pow(t,9.))*(1.-pow(v,6.))),.42)
	var seam:=lerpf(back,face,.54)
	var z:=lerpf(seam,face if front else back,radius)
	if front:
		# Depress the foam under each stitched join. The small pulls are
		# concentrated near the join, never across the centre of the face.
		var ditch:=exp(-pow((t-JOIN)*30.,2.))
		var pull:=sin(17.*v+7.*u+sin(11.*v))*exp(-pow((t-JOIN)*8.,2.))
		z+=radius*(.005*ditch+.0018*pull)
	return Vector3(x,y,z)

func _thread(side:int) -> Color:
	match tier:
		1:return Color("ab2632")
		2:return Color("b4b8bf")
		3:return Color("7962e2") if side>0 else Color("da346c")
		_:return Color("94919b")

func sew(d,cloth:String,trim:String) -> void:
	var nx:=64 if tier==4 else 48
	var ny:=20 if tier==4 else 16
	var cols:=nx+1
	var join_col:=roundi(JOIN*nx*.5)
	var quilt:=tier==4 and not head
	var grid:=PackedVector3Array()
	var colors:=PackedColorArray()
	for j in 2*ny+1:
		var v:=-cos(PI*j/ny)
		for i in cols:
			var u:=i*2./nx-1.
			var t:=absf(u)
			var p:=point(u,v,j<=ny)
			var core:=1.-smoothstep(JOIN-.04,JOIN+.01,t)
			var color:Color=FLANK[tier].lerp(CORE[tier],core)
			var shade:=.31*exp(-pow((t-JOIN)*31.,2.))+.18*pow(absf(v),8.)
			if j>ny:shade+=.23
			elif quilt and j in QUILT_ROWS and t<JOIN:
				shade+=.26
				p.z+=.0045
			grid.append(p)
			color=color.darkened(shade)
			# The suede shader uses alpha as a mask for the breathable inset.
			if cloth=="eclipse_suede":color.a=core if not head else 0.
			colors.append(color)
	d.drape(grid,cols,cloth,CORE[tier],Rect2(0,0,1.35,1.7),false,colors)
	var edge:=PackedVector3Array()
	for i in nx:edge.append(grid[i])
	for j in ny:edge.append(grid[j*cols+nx])
	for i in range(nx,0,-1):edge.append(grid[ny*cols+i])
	for j in range(ny,0,-1):edge.append(grid[j*cols])
	edge.append(edge[0])
	d.tube(edge,.00155,trim,Color("16171c"),6)
	if quilt:
		for row in QUILT_ROWS:
			var seam:=PackedVector3Array()
			for i in range((nx>>1)-join_col,(nx>>1)+join_col+1):
				seam.append(grid[row*cols+i]+F*.00065)
			d.tube(seam,.00085,trim,Color("1d1d23"),5)
	for side:int in [-1,1]:
		var col:=(nx>>1)+side*join_col
		var cord:=PackedVector3Array()
		var stitches:=PackedVector3Array()
		for j in ny+1:
			cord.append(grid[j*cols+col]+F*.0006)
			stitches.append(grid[j*cols+col+side]+F*.00065)
		var tint:=_thread(side)
		d.tube(cord,.00165 if tier<4 else .0012,trim,tint if tier!=2 else Color("262732"),7)
		for j in ny:
			var a:=stitches[j]
			var b:=stitches[j+1]
			var count:=maxi(1,roundi(a.distance_to(b)/.006))
			for k in count:
				var p:=a.lerp(b,float(k)/count)
				d.cylinder(p,a.lerp(b,(k+.62)/count),.00047,THREAD,tint,4,-1.,false)

func stripes(d) -> void:
	for i in [-1,0,1]:
		var mark:=PackedVector3Array()
		for j in 5:
			var v:=(j-2.)*.5
			for dx:float in [-.021,.021]:
				mark.append(point(i*.088+dx-v*.030,v*.158)+F*.00085)
		d.drape(mark,2,THREAD,Color("c5c6ce"),Rect2(0,0,.03,.08))
