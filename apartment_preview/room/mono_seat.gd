extends RefCounted
## Tailored parts of the Mono bucket. Positions are relative to the existing
## moving seat, except for the die-cast spokes which stay with the rolling base.
const Cover:=preload("res://apartment_preview/room/seat_cover.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const HIDE:="mono_hide"
const SUEDE:="mono_suede"
const BLACK:=Color("171920")
const SLATE:=Color("434752")
const SILVER:=Color("abb2bc")
const BONE:=Color("d4d5d9")

static func stitch(d,path:PackedVector3Array,tint:Color) -> void:
	for i in path.size()-1:
		d.cylinder(path[i],path[i].lerp(path[i+1],.58),.00055,"starter_thread",tint,4,-1.,false)

static func _pillow(d,head:bool) -> void:
	var center:=Vector3(0,1.108,.209) if head else Vector3(0,.561,.117)
	d.push(center,Basis(X,.10 if head else -.075))
	var cover:=Cover.new(2,head)
	cover.sew(d,SUEDE,HIDE)
	if head:cover.stripes(d)
	d.pop()

static func pads(d,seat) -> void:
	# A broad elastic band follows both shoulders around the headrest.
	var band:=PackedVector3Array()
	for j in 5:
		var row:=63.+j*.8
		for i in range(42,65):band.append(seat._skin(i,row,false)-Z*.002)
		for i in range(64,-1,-1):band.append(seat._skin(i,row,true)+Z*.002)
		for i in range(23):band.append(seat._skin(i,row,false)-Z*.002)
	d.drape(band,111,SUEDE,Color("3c3d44"),Rect2(0,0,4,.21))
	d.box(Vector3(0,1.128,.333),Vector3(.058,.041,.009),"rubber",BLACK,.004)
	for s:float in [-1.,1.]:
		d.box(Vector3(.019*s,1.128,.338),Vector3(.007,.03,.004),"metal",SLATE,.001)
		var line:=PackedVector3Array()
		for j in range(5,41):
			var x:=s*(19.-5.*smoothstep(27.,40.,j))
			line.append(seat._skin(32.+x,j,true)+Z*.001)
		stitch(d,line,Color("9298a4"))
	for i in [-1,0,1]:
		var mark:=PackedVector3Array()
		for j in 7:
			for dx in [-.84,.84]:
				mark.append(seat._skin(32.+i*3.3+dx+(3.-j)*.37,39.-j*.84,true)+Z*.0012)
		d.drape(mark,2,"starter_thread",BONE,Rect2(0,0,.03,.10))
	_pillow(d,true)
	_pillow(d,false)

static func bolster_seams(d,points:PackedVector3Array,cols:int) -> void:
	for s in [-1,1]:
		var edge:=PackedVector3Array()
		var thread:=PackedVector3Array()
		for j in range(10,44):
			var k:int=j*cols+32+s*18
			edge.append(points[k]-Z*.0008)
			thread.append(points[k+s]-Z*.0009)
		d.tube(edge,.00145,HIDE,BLACK,6)
		stitch(d,thread,Color("9498a3"))
	for j in [22,28,34,40]:
		var seam:=PackedVector3Array()
		for i in range(14,51):seam.append(points[j*cols+i]-Z*.0007)
		d.tube(seam,.0011,HIDE,BLACK,6)
		var thread:=PackedVector3Array()
		for i in range(16,49):thread.append(points[(j+1)*cols+i]-Z*.001)
		stitch(d,thread,Color("858b97"))
	# Continue the three strokes embroidered on the neck pad across the
	# ivory shoulder wings. The tape follows the rolled edge of the shell.
	for s in [-1,1]:
		for stripe in 3:
			var tape:=PackedVector3Array()
			for i in 7:
				var k:int=(39+stripe*3)*(cols)+32+s*(25+i)
				var slant:=i*.33
				k+=floori(slant)*cols
				var t:=fposmod(slant,1.)
				for offset in [0,cols]:
					tape.append(points[k+offset].lerp(points[k+offset+cols],t)-Z*.0014)
			d.drape(tape,2,"starter_thread",SLATE if stripe==0 else BLACK,Rect2(0,0,.08,.28))

static func port(d,tunnel:PackedVector3Array,count:int) -> void:
	var shell:=PackedVector3Array()
	var colors:=PackedColorArray()
	for t:float in [0.,.12,.42,.65,.88,1.]:
		for i in count:
			shell.append(tunnel[i].lerp(tunnel[i+count],t))
			colors.append(SLATE.darkened(.64*sin(PI*t)))
	d.drape(shell,count,HIDE,SLATE,Rect2(0,0,1,.25),true,colors)
	for side in 2:
		# Start halfway down a straight, rounding the corners of the bezel.
		var rim:=PackedVector3Array()
		for i in count-1:
			var k:=(i+4)%(count-1)+side*count
			rim.append(tunnel[k].lerp(tunnel[k+1],.22))
			rim.append(tunnel[k].lerp(tunnel[k+1],.78))
		rim.append(rim[0])
		rim.append(rim[1])
		d.tube(rim,.010,"rubber",BLACK,12)
		for k in rim.size():rim[k]+=Z*(.006 if side else -.006)
		d.tube(rim,.0055,"metal",Color("8a909a"),10)


static func spoke(d) -> void:
	var tip:=Vector3(0,.081,.26)
	var root:=Vector3(0,.138,.025)
	d.push((root+tip)*.5,Basis.looking_at(tip-root,Y))
	d.box(Vector3.ZERO,Vector3(.045,.033,.264),"case_powder",Color("3c404a"),.009)
	d.box(Y*.016,Vector3(.025,.003,.258),"metal",SILVER,.0014)
	d.box(Y*.018,Vector3(.014,.002,.26),"rubber",BLACK,.0009)
	d.pop()
	d.cylinder(tip-Y*.025,tip+Y*.018,.022,"metal",SLATE,24)
	d.ring(tip+Y*.012,Y,.022,.0015,"metal",SILVER,24,6)
