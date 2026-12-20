extends "res://apartment_preview/room/kit.gd"

## Equipment dimensions below are in millimetres. Keep all geometry in
## metres after crossing this small helper layer (no scaled skeletons).
const ZINC := Color("cdc8b6")
const STEEL := Color("acaea9")
const INK := Color("262831")
const WARM := Color("ded6bd")
const SLOT := Color("3c4444")
const BLUE := Color("416d9e")
const COPPER := Color("b97640")
const GOLD := Color("cda461")
const BOARD := Color("238162")
const CREAM := Color("dfd8bc")
const BLACK := Color("242627")
const CLASSIC := Color("a99f83")

const PSU := Rect2(8,8,1024,532)
const DISK := Rect2(1050,8,982,672)
const SPINDLE := Rect2(8,561,412,412)
const INTAKE := Rect2(434,561,594,410)
const HONEYCOMB := Rect2(8,988,1024,535)
const DVD := Rect2(1048,696,984,488)
const DDR := Rect2(1048,1200,984,188)
const VIDEO := Rect2(1056,1404,975,116)

func mm(x: float, y: float, z: float) -> Vector3:
	return Vector3(x,y,z)*.001

func block(x: float,y: float,z: float, w:float,h:float,depth:float,
		color:Color = ZINC,id: String = "zinc",r:=.0) -> void:
	box(mm(x,y,z),mm(w,h,depth),id,color,r*.001)

func wire(points: PackedVector3Array, radius: float, color: Color, corners:=3, id:="pc_cable",sides:=6,flat:=1.) -> void:
	var metric := PackedVector3Array()
	for p in points: metric.append(p*.001)
	tube(metric,.001*radius,id,color,sides,corners,flat)

func sticker(p:Vector3,w:float,h:float,r:Rect2,dir:=RIGHT,down:=-UP,ink:=WHITE) -> void:
	var page := Vector2(2048,1536)
	var region := Rect2((r.position+Vector2(3,3))/page,(r.size-Vector2(6,6))/page)
	panel(p*.001,dir*(w*.001),down*(h*.001),"factory",ink,region)

func bolt(x:float,y:float,z:float,size:=2.8,face:=FRONT, hull:=STEEL, shade_slot:=INK) -> void:
	var p := mm(x,y,z)
	var tip := p+face*(size*.39*.001)
	cylinder(p,tip,size*.001,"metal",hull,9,size*.00078)
	if size<1.6: return
	var axes := _ring_basis(face)
	var spin := rng.randf_range(-.62,.92)
	var a := axes.x.rotated(face,spin)*size*.001
	var b := face.cross(a)
	var c := tip+face*.00015
	panel(c,a*.88,-b*.23,"pc_cable",shade_slot)
	panel(c,a*.23,-b*.88,"pc_cable",shade_slot)

## Punch a radiused slot into the actual sheet. Tiling these cells gives a
## single flange with a hollow rolled lip, two faces and a visible cut edge.
## The source millimetre system follows the same axes as the PC housing.
func punched(x:float, y:float, z:float, w:float, h:float, hole:float, height:float,
		thickness:float, tint:Color, unfold:=.0) -> void:
	var radius:=height*.5
	var stretch:=(hole-height)*.5
	var half_t:=.5*thickness
	var die:=minf(.42,.34*thickness)
	assert(w>hole+die*3. and h>height+die*3. and stretch>=0.)
	var b:=_batch("zinc")
	var offset:=b.points.size()
	var bands:=7
	var ring_points:=8 if stretch==0. else 10
	var fresh:=tint.lerp(Color("f9f9e9"),.39)
	var edge:=tint.lerp(Color("817c6c"),.57)
	var inside:=tint.lerp(Color("767c80"),.27)
	for j in ring_points:
		var halfway:=ring_points>>1
		var side:=1. if j<halfway else -1.
		var a:=PI*.25*(j%halfway-2)+(PI if side<0. else 0.)
		var d:=Vector3(cos(a),sin(a),0.)
		var radial:=d/maxf(absf(d.x),absf(d.y))
		var key:=Vector3(x+stretch*side,y,z)
		var outer:=key+radial*Vector3(.5*w-stretch,.5*h,0.)
		var rim:=key+d*radius
		for layer in bands:
			var p:=outer
			var n:=FRONT
			var hue:=tint
			match layer:
				0: p+=FRONT*half_t
				1:
					p=rim+d*(die*1.76)+FRONT*(half_t+unfold)
					n=(FRONT-d*.17).normalized()
				2:
					p=rim+d*(die*.31)+FRONT*(half_t-.13*die+unfold)
					n=(FRONT-d*.74).normalized()
					hue=fresh
				3:
					p=rim+FRONT*(half_t-die+unfold)
					n=-d
					hue=edge
				4:
					p=rim-FRONT*(half_t-.38*die-unfold)
					n=(-d-FRONT*.27).normalized()
					hue=edge
				5:
					p=rim+d*die-FRONT*(half_t-unfold)
					n=(-FRONT-d*.31).normalized()
					hue=inside
				6:
					p-=FRONT*half_t
					n=-FRONT
					hue=inside
			var tangent:=RIGHT-n*n.x
			if tangent.length_squared()<.001:
				tangent=d.cross(FRONT)
			b.add(_place*(p*.001),_place.basis*n,_place.basis*tangent.normalized(),
				Vector2(p.x,-p.y)/192.,hue)
		var first:=offset+j*bands
		var following:=offset+((j+1)%ring_points)*bands
		for i in bands-1:
			b.face(first+i,first+i+1,following+i+1,following+i)
