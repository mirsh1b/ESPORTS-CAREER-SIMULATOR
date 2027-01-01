extends RefCounted
## Two independent memory-foam cushions. Local zero lies on the mounting
## plane, so pressure compresses them toward the shell without moving a seam.
const Z:=Vector3.BACK
const HIDE:="eclipse_nappa"
const SUEDE:="eclipse_suede"
const Cover:=preload("res://apartment_preview/room/seat_cover.gd")

static func build(d,head:bool) -> Node3D:
	var frame:Node3D=d.root
	var pad:=Node3D.new()
	pad.name="NeckPillow" if head else "LumbarPillow"
	pad.position=Vector3(0,1.025,.208) if head else Vector3(0,.571,.122)
	pad.rotation.x=.11 if head else .058
	frame.add_child(pad)
	d.root=pad
	var cover:=Cover.new(4,head)
	cover.sew(d,SUEDE,HIDE)
	if head:_embroidery(d,cover)
	d._flush(pad.name)
	d.root=frame
	return pad

# Follow the concave face one letter stroke at a time. In particular,
# the baseline must stay level as the upper edge rises towards the wings.
const GLYPHS:={
	"E":[[7,0,0,0,0,9,7,9],[0,4.5,6,4.5]],
	"C":[[7,0,1.5,0,0,1.5,0,7.5,1.5,9,7,9]],
	"L":[[0,0,0,9,7,9]],
	"I":[[3.5,0,3.5,9]],
	"P":[[0,9,0,0,6,0,7,1,7,4,6,5,0,5]],
	"S":[[7,0,1,0,0,1,0,3.5,1,4.5,6,4.5,7,5.5,7,8,6,9,0,9]]
}

static func _embroidery(d,cover:Cover) -> void:
	var word:="ECLIPSE"
	for i in word.length():
		for stroke:Array in GLYPHS[word[i]]:
			var prev:=Vector3.ZERO
			for j in range(0,stroke.size(),2):
				var x:float=(12.*(i-3)+stroke[j]-3.5-.16*(stroke[j+1]-4.5))*.00122
				var y:float=-.031+(.0045-.001*stroke[j+1])*1.22
				var u:=-x/.165
				var v:=0.
				for step in 3:
					var lo:=cover.point(u,-1.).y
					var hi:=cover.point(u,1.).y
					v=remap(y,lo,hi,-1.,1.)
					u+=(-x-cover.point(u,v).x)/.165
				var p:=cover.point(u,v)-Z*.001
				if j>0:
					var dir:=prev.direction_to(p)
					d.panel((prev+p)*.5,p-prev+dir*.00135,dir.cross(-Z)*.00165,
						"starter_thread",Color("c5c3c6"))
				prev=p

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
