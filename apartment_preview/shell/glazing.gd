extends RefCounted
## Low winter humidity on the cool perimeter of the old double window.
## No screen-space textures, transparent fog shells, timers, particles or
## extra materials. The centre is the same clear glazing as the original.
const Batch:=preload("res://apartment_preview/shell/batch.gd")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const CLEAR:=Color(.56,.74,.81,.13)
const HAZE:=Color(.77,.862,.899,.47)
const MIST:=Color(.808,.905,.942,.34)
const SPARK:=Color(.91,.967,.99,.73)
const COOL:=Color(.269,.486,.551,.21)

# Almost all variation is near the putty. Concentrate vertices there while
# keeping the panes one contiguous, indexed layer, even on the vent.
static func _row(width:float) -> PackedFloat32Array:
	var pts:=PackedFloat32Array([0.0])
	for gap:float in [.005,.011,.019,.032,.049,.071,.101]:
		if gap*2.+.035<width:
			pts.append(gap)
	var count:=pts.size()
	var edge:=pts[count-1]
	var span:=width-2.*edge
	var divisions:=maxi(1,ceili(span/.043))
	for j in range(1,divisions):
		pts.append(edge+span*j/divisions)
	for j in range(count-1,-1,-1):
		pts.append(width-pts[j])
	return pts

static func _mist(x:float,y:float,w:float,h:float,phase:float) -> Color:
	var edge:=minf(x,w-x)
	var breathe:=.68+.21*sin(x*71.7+phase)+.093*sin(x*182.2+phase*.47)
	var fine:=1.-smoothstep(.0,.015+.009*breathe,y)
	var bottom:=1.-smoothstep(.0,.066+.042*breathe,y)
	var top:=1.-smoothstep(.0,.036+.019*breathe,h-y)
	var border:=(1.-smoothstep(.0,.028+.014*sin(y*34.8+phase),edge))
	var local:=1.-smoothstep(.0,.169,Vector2(edge,y*.943).length())
	var power:=.164*fine+.585*bottom+.253*top+.385*border+.61*local
	return CLEAR.lerp(HAZE,clampf(power*breathe+.329*local,.0,1.))

static func add(g:Batch,lo:Vector3,hi:Vector3,seed_id:int) -> void:
	var surf:=g.surface("glass")
	var w:=hi.x-lo.x
	var h:=hi.y-lo.y
	var xs:=_row(w)
	var ys:=_row(h)
	var salt:=float(seed_id)*.00371
	var start:=surf.vertices.size()
	var n:=xs.size()
	for j in ys.size():
		var y:=ys[j]
		for i in xs.size():
			var x:=xs[i]
			surf.vertices.append(lo+Vector3(x,y,0.))
			surf.uv.append(Vector2(x,y))
			surf.colors.append(_mist(x,y,w,h,salt))
			surf.normals.append(Z)
			if i==n-1 or j==ys.size()-1: continue
			var a:=start+j*n+i
			surf.indices.append_array(PackedInt32Array([a,a+n+1,a+1,a,a+n,a+n+1]))
	var dice:=RandomNumberGenerator.new()
	dice.seed=770617+seed_id
	var count:=ceili(w*28.)
	for j in count:
		var low:=dice.randf()
		var x:=dice.randf_range(.011,w-.011)
		var y:=.009+.078*low*low
		var r:=dice.randf_range(.00058,.00203)
		var tall:=r*dice.randf_range(1.11,2.4)
		var p:=lo+X*x+Y*y+Z*.00019
		if j%5==1:
			var size:=minf(h-y-.008,dice.randf_range(.013,.052))
			var tip:=p+Y*size+X*(.0011*sin(x*65.+salt))
			surf.quad(p-X*.00108,p+X*.00108,tip+X*.00042,tip-X*.00042,Z,
				Color(.59,.704,.741,.163),Color(.82,.886,.933,.013))
		_bead(surf,p,r,tall)
	for j in ceili(h*12.):
		var x:=dice.randf_range(.007,.032)
		if j%2==0:x=w-x
		var y:=dice.randf_range(.014,h-.014)
		var p:=lo+X*x+Y*y+Z*.00019
		var r:=dice.randf_range(.00064,.00131)
		_bead(surf,p,r,r*dice.randf_range(1.02,1.64))

static func _bead(surf:Batch.FaceBatch,p:Vector3,w:float,h:float) -> void:
	const SIDES:=7
	var base:=surf.vertices.size()
	surf.vertices.append(p+Z*w*.39-Y*h*.152)
	surf.normals.append(Z)
	surf.uv.append(Vector2(.5,.5))
	surf.colors.append(Color(.599,.747,.826,.107))
	for i in SIDES:
		var a:=TAU*i/SIDES
		var side:=cos(a)
		var up:=sin(a)
		var right:=side*w*(1.-up*.27)
		surf.vertices.append(p+Vector3(right,up*h,.0))
		surf.normals.append(Vector3(side*.41,up*.55,1.).normalized())
		surf.uv.append(Vector2(.5+side*.5,.5+up*.5))
		surf.colors.append(SPARK if i==2 else (MIST if i<4 and i>0 else COOL))
		surf.indices.append_array(PackedInt32Array([base,base+(i+1)%SIDES+1,base+i+1]))
