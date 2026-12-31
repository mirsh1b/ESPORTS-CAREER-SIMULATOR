extends RefCounted
## Cut two panels to the same outline. They meet along a continuous welt,
## including the sides, instead of gathering into a point at either end.
const Z:=Vector3.BACK
const THREAD:="starter_thread"
const FACE:=[Color.BLACK,Color("34333b"),Color("484a51"),Color("393541"),Color("33333a")]
const EDGE:=[Color.BLACK,Color("732530"),Color("242733"),Color("24222d"),Color("1e1e23")]

var tier:int
var head:bool
var width:float
var height:float
var depth:float
var bend:float
var inset:float

func _init(level:int,neck:bool) -> void:
	tier=level
	head=neck
	width=[0.,.148,.132,.134,.143][tier] if head else [0.,.166,.161,0.,.17][tier]
	height=[0.,.061,.059,.067,.109][tier] if head else [0.,.086,.092,0.,.107][tier]
	depth=[0.,.044,.047,.05,.051][tier] if head else [0.,.046,.048,0.,.052][tier]
	bend=[0.,.031,.057,.063,.045][tier] if head else [0.,.058,.056,0.,.055][tier]
	inset=depth-([0.,.04,.04,.046,.021][tier] if head else [0.,.04,.04,0.,.021][tier])

# u, v are coordinates on the flat pattern. Only the front panel carries
# compression folds. Leave the back smooth where it rests on the seat.
func point(u:float,v:float,front:=true) -> Vector3:
	var t:=absf(u)
	var corner:=pow(t,6.)
	var x:=width*u*sqrt(1.-.24*pow(v,4.))
	var y:=height*v*sqrt(1.-.41*pow(t,4.))
	var z:=-inset-bend*t*t
	var loft:=pow(maxf(0.,(1.-corner)*(1.-v*v)),.46)
	var fill:=depth
	if head and tier==4:
		# Keep the entire lower bridge. Only the upper rim descends
		# into a deep U between the rounded lateral supports.
		var cut:=.098/(1.+pow(t/.43,3.8))
		y-=cut*(.5+.5*v)
		x*=1.-.046*v
		loft=pow(maxf(0.,(1.-corner)*(1.-v*v)),.36)
		if front:fill-=.012*exp(-pow(u*2.9,2.))+.024*t*t
	elif head:
		var dip:=exp(-pow(t*2.85,2.))
		if tier==1:
			y-=.014*dip*v
		else:
			y-=.007*dip*(.55+v) if tier==2 else .013*dip*(.85+v)
			z-=.014*smoothstep(.43,.75,t)
		if front:fill-=.009*dip+.021*t*t
	else:
		x*=1.-.055*v
		y-=.012*t*t
		if tier==4:z-=.011*smoothstep(.64,.86,t)
		if front:
			fill-=.036*t*t+.01*v
			fill-=.009*exp(-pow((t-.53)*15.,2.))*(1.-v*v)
	# Short, staggered pulls where the cover turns under the piping.
	if front:
		var gather:=sin(u*32.+v*4.+sin(13.*u+v))*smoothstep(.48,.97,absf(v))
		gather+=sin(13.*v+u*5.+sin(7.*v))*smoothstep(.56,.95,t)
		fill+=(.007 if tier==1 else .005)*gather
	z+=(-fill if front else depth)*loft
	return Vector3(x,y,z)

func sew(d,cloth:String,trim:String) -> void:
	var nx:=64 if tier==4 else 48
	var ny:=20 if tier==4 else 16
	var grid:=PackedVector3Array()
	var colors:=PackedColorArray()
	for j in 2*ny+1:
		var v:=-cos(PI*j/ny)
		for i in nx+1:
			var u:=sin(PI*(float(i)/nx-.5))
			grid.append(point(u,v,j<=ny))
			var hem:=maxf(absf(u),absf(v))
			var shade:=.19*smoothstep(.83,1.,hem)+.09*maxf(-v,0.)
			if not head:shade+=.3*exp(-pow((absf(u)-.53)*15.,2.))*(1.-v*v)
			if j>ny:shade+=.2
			colors.append(FACE[tier].darkened(shade))
	d.drape(grid,nx+1,cloth,FACE[tier],Rect2(0,0,1.15,1.55),false,colors)
	var edge:=PackedVector3Array()
	for i in nx:edge.append(grid[i])
	for j in ny:edge.append(grid[j*(nx+1)+nx])
	for i in range(nx,0,-1):edge.append(grid[ny*(nx+1)+i])
	for j in range(ny,0,-1):edge.append(grid[j*(nx+1)])
	edge.append(edge[0])
	d.tube(edge,.00155,trim,EDGE[tier],7)
	if not head:
		for side in [-1,1]:
			var dart:=PackedVector3Array()
			var col:int=(nx>>1)+side*roundi(nx*.18)
			for j in range(2,ny-1):dart.append(grid[j*(nx+1)+col]-Z*.0005)
			d.tube(dart,.00095,trim,Color("1b1b20"),6)
	# Topstitch just inside the two long edges of the front panel.
	for side:float in [-1.,1.]:
		for i in range(5,nx-5):
			var a:=grid[(1 if side<0. else ny-1)*(nx+1)+i]
			var b:=grid[(1 if side<0. else ny-1)*(nx+1)+i+1]
			var lift:=Vector3(0,side,-.5)*.0004
			d.cylinder(a+lift,a.lerp(b,.55)+lift,.0004,THREAD,Color("66646a"),4,-1.,false)

func stripes(d) -> void:
	for i in [-1,0,1]:
		var mark:=PackedVector3Array()
		for j in 5:
			var v:=(j-2.)*.5
			for dx:float in [-.0024,.0024]:
				var u:float=(i*.01+dx-v*.003)/width
				mark.append(point(u,v*.008/height)-Z*.001)
		d.drape(mark,2,THREAD,Color("b1b2b9"),Rect2(0,0,.03,.08))
