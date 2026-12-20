extends RefCounted
## Small signs of daily use in the Khrushchyovka's combined bathroom.
## Static dressing only; no new collision, switch, texture, light, animation or timer.
## Its surfaces are emitted into the existing washroom batches.
const Batch:=preload("res://apartment_preview/shell/batch.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const SOAP_DUST:=Color(.524,.488,.376,.19)
const OXIDE:=Color(.349,.446,.338,.37)
const PALE_MINERAL:=Color(.849,.814,.751,.42)
const MOIST:=Color(.40,.402,.350,.17)
var g:Batch

func build(batch:Batch) -> void:
	g=batch
	var initial:Dictionary={}
	for key in g._surfaces:initial[key]=g.surface(key).indices.size()
	_bath_bridge()
	_basin_details()
	_mineral_traces()
	_metal_caps()
	_filter_tiny_face_pairs(initial)

func _filter_tiny_face_pairs(initial:Dictionary) -> void:
	# Round profile strips contain paired vertices at two exact tangents.
	# Drop only the zero-area faces appended by this dressing, leaving the
	# upstream D mesh arrays and every visible surface untouched.
	for name in g._surfaces:
		var surf:=g.surface(name)
		var start:int=initial.get(name,0)
		if surf.indices.size()<=start:continue
		var faces:=surf.indices.slice(0,start)
		for j in range(start,surf.indices.size(),3):
			var a:=surf.vertices[surf.indices[j]]
			var b:=surf.vertices[surf.indices[j+1]]
			var c:=surf.vertices[surf.indices[j+2]]
			if a.is_finite() and b.is_finite() and c.is_finite() and (b-a).cross(c-a).length_squared()>=1.e-21:
				faces.append_array(surf.indices.slice(j,j+3))
		surf.indices=faces

func _bath_bridge() -> void:
	# Two underside bearers rest over the rolled porcelain. One board was
	# replaced after the others, so the four slats are not identical.
	var center:=Vector3(6.009,.5845,5.130)
	var frame:=Basis(Y,deg_to_rad(-2.2))
	for row in range(4):
		var place:=float(row)-1.5
		var b:=center+frame.x*.0579*place+Y*(.013+.00075*place)
		var length:=.685+.004*absf(place)
		g.rounded_box(b,Vector3(.053,.020,length),.0035,"oak" if row!=2 else "walnut",frame,3)
		# Water wears the corners and leaves the end grain slightly darker.
		for end in [-1.,1.]:
			var end_p:Vector3=b+frame.z*(length*.497*end)+Y*.007
			g.feather(end_p-frame.x*.026,end_p+frame.x*.026,-frame.z*(.027*end),.20)
	for side in [-1.,1.]:
		var bearing:=center+frame.z*(float(side)*.269)-Y*.0019
		g.rounded_box(bearing,Vector3(.229,.009,.037),.002,"brass_worn",frame,2)
		for j in 4:
			var p:=bearing+frame.x*(.0579*(float(j)-1.5))+Y*(.025+float(j)*.00075)
			g.tube(p,p+Y*.0006,.0023,"steel_old",8)
			g.bar(p-X*.0015+Y*.0007,p+X*.0015+Y*.0007,.00046,.00028,"iron")
	# Three drainage grooves in the old glazed soap dish. The head of the
	# cake has rounded off with use; the soap holds a muted ochre highlight.
	var dish:=center+Vector3(.031,.029,.141)
	var r:=Basis(Y,deg_to_rad(13.2))
	g.rim(dish,[
		Vector4(.101,.068,.001,.012),Vector4(.108,.076,.006,.014),
		Vector4(.108,.077,.016,.015),Vector4(.104,.074,.019,.013),
		Vector4(.093,.063,.019,.010),Vector4(.085,.056,.010,.009)
	],"ceramic",3,r)
	g.rounded_box(dish+Y*.007,Vector3(.086,.004,.058),.0017,"ivory",r,2)
	for j in range(3):
		var ridge:=dish+r.z*(.012*(float(j)-1.))+Y*.011
		g.rounded_box(ridge,Vector3(.072,.0024,.0032),.001,"enamel",r,2)
	var soap:=dish+Y*.020+r.x*.008
	g.rim(soap,[
		Vector4(.080,.047,-.010,.012),Vector4(.084,.051,-.006,.013),
		Vector4(.084,.049,.004,.013),Vector4(.078,.046,.009,.011),
		Vector4(.065,.033,.011,.010)
	],"wheat",4,r)
	g.spot(dish+Y*.0009,r.x*.075,r.z*.059,.26,16)
	for j in range(4):
		var track:=soap+r.z*(.0045*(float(j)-1.5))+Y*.0111
		g.feather(track-r.x*.019,track+r.x*.018,r.z*.0011,.10)

func _basin_details() -> void:
	var drain:=Vector3(5.788,.71115,3.456)
	# Drilled perforations sit on the outlet, not painted on the porcelain.
	g.tube(drain,drain+Y*.00028,.0127,"chrome",18)
	for i in range(6):
		var a:=TAU*i/6. +.33
		var p:=drain+Vector3(.0081*cos(a),.00031,.0081*sin(a))
		g.tube(p,p+Y*.00045,.00183,"iron",7)
	var center:=drain+Y*.00036
	g.tube(center,center+Y*.00036,.00214,"ebony",9)
	# The studs around both hot and cold valves are narrow cap washers, each
	# with a real slot rather than a black rectangle stuck to the tile.
	for side in [-1.,1.]:
		var f:=Vector3(5.788+.076*float(side),.849,3.308)
		g.tube(f,f+Y*.0011,.0215,"brass_worn",18,.0204)
		g.tube(f+Y*.0012,f+Y*.0025,.0199,"chrome",18,.0190)
		var aft:=f+Z*.019
		g.feather(aft-X*.014,aft+X*.014,Z*.018,.14)

func _mineral_traces() -> void:
	# Patchy limescale at the caulk is a sparse, fading ribbon, not a crisp
	# painted stripe. Existing alpha contact material and indexing are reused.
	var surface:=g.surface("occlusion")
	for i in range(74):
		var ax:=5.325+float(i)*.0196
		var bx:=ax+.0196
		var waves:=[sin(ax*13.9)+.6*sin(ax*35.7),sin(bx*13.9)+.6*sin(bx*35.7)]
		var z:=5.475
		var a:=Vector3(ax,.58225,z)
		var b:=Vector3(bx,.58225,z)
		var c:=Vector3(bx,.5817,z-.020-absf(waves[1])*.011)
		var d:=Vector3(ax,.5817,z-.020-absf(waves[0])*.011)
		var strong:=smoothstep(-.86,.94,waves[0])
		var col:=MOIST.lerp(SOAP_DUST,strong)
		col.a*=.16+.94*strong
		surface.quad(a,b,c,d,Y,col,Color(col.r,col.g,col.b,0.0))
	# Specks on the cast-iron fittings; the damaged plating varies in size and
	# angle. No normal offset large enough to give a floating silhouette.
	for j in range(13):
		var side:=1. if j%2==0 else -1.
		var target:=Vector3(6.417+.087*side,.947,5.4974)
		var a:=float(j)*2.399963
		var arm:=.031+float(j%4)*.00285
		var p:=target + Vector3(cos(a)*arm,sin(a)*arm,.0)
		_mark(surface,p,.002+.0004*(j%3),.007+.001*(j%4),a,(PALE_MINERAL if j%5<2 else OXIDE))

func _mark(surface:Batch.FaceBatch,p:Vector3,w:float,h:float,angle:float,shade:Color) -> void:
	var frame:=Basis(Z,angle)
	var a:=frame.x*w
	var b:=frame.y*h
	var to:=Color(shade.r,shade.g,shade.b,0.)
	surface.quad(p-a*.68-b,p+a*.47-b,p+a+b*.63,p-a*.55+b,Z,shade,to)

func _metal_caps() -> void:
	# A stack of pressed clamp collars on the exposed cold/warm risers.
	# Front facing nuts live inside the original pipe's closed fit envelope.
	for line in [Vector3(6.516,1.825,3.326),Vector3(6.586,1.825,3.326)]:
		for dy in [.006,.041]:
			var c:Vector3=line+Y*float(dy)
			g.tube(c,c+Y*.003,.0192,"steel_old",12,.0190)
		var stop:Vector3=line+Vector3(0,.026,.0143)
		g.tube(stop,stop+Z*.0066,.0048,"steel",6,.0043)
		g.tube(stop+Z*.0065,stop+Z*.0071,.0024,"copper",8)
