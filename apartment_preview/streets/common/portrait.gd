extends RefCounted
## Coordinates in the 1536 x 1024 atlas. Registration at the eyes and chin
## leaves the ears and the back of the skull free for separate geometry.
const EYES := [Vector2(263,187),Vector2(770,195),Vector2(1288,184),
	Vector2(262,703),Vector2(774,695),Vector2(1287,688)]
const SCALE := [2630.,2560.,2590.,2530.,2690.,2580.]
const JAW := [1.,.927,1.04,.91,1.03,1.]
const BRIDGE := [1.,.87,1.08,.88,.84,1.09]
const EAR := [Vector2(53,240),Vector2(578,251),Vector2(1078,249),
	Vector2(76,759),Vector2(571,754),Vector2(1078,750)]
const COLS := 49
const PROFILE := [
	# Height relative to eyes, front, lateral radius, temple depth.
	Vector4(-.116,.065,.016,.045),Vector4(-.111,.08,.033,.036),
	Vector4(-.101,.086,.045,.02),Vector4(-.091,.084,.052,.009),
	Vector4(-.081,.084,.058,.001),Vector4(-.075,.088,.061,.0),
	Vector4(-.07,.089,.063,.0),Vector4(-.065,.089,.064,.0),
	Vector4(-.058,.087,.066,.0),Vector4(-.05,.087,.068,.0),
	Vector4(-.045,.088,.069,.0),Vector4(-.042,.088,.07,.0),
	Vector4(-.038,.088,.07,.0),Vector4(-.034,.088,.071,.0),
	Vector4(-.029,.088,.072,.0),Vector4(-.021,.088,.073,.0),
	Vector4(-.012,.087,.074,.0),Vector4(-.006,.086,.074,.0),
	Vector4(0,.086,.074,.0),Vector4(.006,.086,.073,.0),
	Vector4(.013,.089,.073,.0),Vector4(.02,.09,.074,.0),
	Vector4(.038,.088,.075,.0),Vector4(.064,.08,.072,.0),
	Vector4(.082,.064,.065,.0),Vector4(.095,.03,.046,.0)]

static func _bell(x: float, y: float) -> float:
	return exp(-x*x-y*y)

static func build(batch: RefCounted, face: int) -> void:
	var start: int = batch.points.size()
	for row: Vector4 in PROFILE:
		var y := row.x
		var jaw := lerpf(JAW[face],1.,smoothstep(-.105,-.017,y))
		for j in COLS:
			# Uniform spacing at the bridge, tighter spacing at the temples.
			var a := PI*(float(j)/(COLS-1)-.5)
			var z := row.z*jaw*sin(a)
			var x := lerpf(row.w,row.y,pow(maxf(0.,cos(a)),.73))
			var lateral := absf(z)
			var nose := z/(.014 if face==4 else .011)
			x += BRIDGE[face]*(.014*_bell(nose,(y+.023)/.027)+.017*_bell(nose,(y+.037)/.009))
			x += .008*_bell((lateral-.012)/.007,(y+.041)/.006)
			x -= .006*_bell((lateral-.032)/.019,y/.011)
			x += .004*_bell((lateral-.037)/.02,(y+.022)/.015)
			x += .003*_bell(z/.021,(y+.065)/.004)+.003*_bell(z/.02,(y+.075)/.004)
			# Reduce stretching at grazing angles. Keep the lip and eye landmarks fixed.
			var u := z-signf(z)*maxf(0.,absf(z)-.056)*.25
			var uv: Vector2 = (EYES[face]+Vector2(-u,-y)*SCALE[face])/Vector2(1536,1024)
			batch.add(Vector3(x,y,z),Vector3.RIGHT,uv)
	for i in PROFILE.size():
		for j in COLS:
			var p := start+i*COLS+j
			var across: Vector3 = batch.points[p+int(j<COLS-1)]-batch.points[p-int(j>0)]
			var up: Vector3 = batch.points[p+COLS*int(i<PROFILE.size()-1)]-batch.points[p-COLS*int(i>0)]
			batch.normals[p] = up.cross(across).normalized()
			if i and j: batch.quad(p-COLS-1,p-1,p,p-COLS)
	# Close the under-chin and jaw up to the neck using the rim vertices.
	for i in PROFILE.size():
		var left := start+i*COLS
		var right := left+COLS-1
		var rear: int = batch.points.size()
		for j in 17:
			var a := PI*j/16.
			var at: Vector3 = batch.points[right]
			var taper := smoothstep(-.116,-.054,at.y)
			var r := .019+.06*taper
			var n := Vector3(-sin(a),taper-1.,cos(a)).normalized()
			at.x -= r*sin(a)
			at.z *= cos(a)
			batch.add(at,n,batch.uv[right] if j<8 else batch.uv[left])
			if i and j: batch.quad(rear+j-18,rear+j-1,rear+j,rear+j-17)

static func ear_uv(point: Vector3, face: int) -> Vector2:
	var offset := Vector2((point.x+.002)*1420.+(point.y+.021)*330.,-(point.y+.021)*1950.)
	return (EAR[face]+offset)/Vector2(1536,1024)
