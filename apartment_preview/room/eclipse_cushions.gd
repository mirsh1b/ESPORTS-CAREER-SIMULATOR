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

static func _embroidery(d,cover:Cover) -> void:
	# Tone-on-tone crescent, centred below the cutout.
	var crescent:=PackedVector3Array()
	for j in 33:
		var a:=TAU*j/32.
		var arc:=Vector2(cos(a),sin(a))
		for offset:float in [0.,1.]:
			var uv:=arc*(1.-.23*offset)+Vector2(.18,.13)*offset
			crescent.append(cover.point(.137*uv.x,.3*uv.y)-Z*.00125)
	d.drape(crescent,2,"starter_thread",Color("626168"),Rect2(0,0,.04,.45))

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
