extends RefCounted
## Ломаные блики и фаски кубка нарисованы командами CanvasItem.
const FACE := preload("res://assets/ui/title_arena/fonts/barlow/BarlowCondensed_700Bold_Italic.ttf")
const GOLD := ["894024","f59032","ffe8ac","fffcef","d28a3a","6e3e1f","b76720","ffe4a0","fffbe6","c3853b","865321","312221","4d301b","cd7931","ffcf62","ff983c","a1441e","763b20","f3ae5a","ffe4a6","fff6c1","d5832d","673718","793914","ffb647"]
const CARBON := ["ffae5e","86512d","2a3241","3c5267","0d1729","192332","070e19","0d1421","19273b","202e3d","0a101d","161d29","0a101b","0a0e17","161f2a","16233c","0c1523","222c3c","46546a","8ea8bf","233045","0c1529","181d29","5a392d","f6a15d"]
const STEEL := ["fbac60","423a39","6f859c","f2fcff","a4c6de","365170","576b80","b5c8d1","f7fdff","d3e2ef","5c7084","212d40","1f2c3c","2e435a","697882","627c92","283f5c","0f1926","526780","adbac0","fae1b5","775646","292b37","616068","fee0ac"]
const EDGES := [-1.,-.976,-.942,-.91,-.854,-.827,-.74,-.70,-.668,-.58,-.514,-.384,-.18,.06,.22,.33,.41,.62,.666,.715,.76,.82,.904,.969,1.]
const X := 1510.
static func v(x:float,y:float) -> Vector2:
	return Vector2(X+x,y)

static func plate(g, coordinates:Array, colors:Array, side:float=1.) -> void:
	var p := PackedVector2Array()
	var shade := PackedColorArray()
	for i in range(0,coordinates.size(),2):
		p.append(v(coordinates[i]*side,coordinates[i+1]))
		shade.append(Color(colors[(i>>1)%colors.size()]))
	g.draw_polygon(p,shade)

static func ring(g, y:float, y2:float, r:float, r2:float, curve:float, curve2:float, metal:Array, hi:float=1., lo:float=1.) -> void:
	for i in range(EDGES.size()-1):
		var a:float=EDGES[i]
		var b:float=EDGES[i+1]
		var l := Color(metal[i])
		var rgt := Color(metal[i+1])
		var pts := PackedVector2Array([v(a*r,y+(1.-a*a)*curve),v(b*r,y+(1.-b*b)*curve),v(b*r2,y2+(1.-b*b)*curve2),v(a*r2,y2+(1.-a*a)*curve2)])
		var colors := PackedColorArray([l*Color(hi,hi,hi),rgt*Color(hi,hi,hi),rgt*Color(lo,lo,lo),l*Color(lo,lo,lo)])
		g.draw_polygon(pts,colors)

static func edge(g, xy:Array, color:String, width:float, side:float=1.) -> void:
	var p := PackedVector2Array()
	for i in range(0,xy.size(),2):
		p.append(v(xy[i]*side,xy[i+1]))
	g.draw_polyline(p,Color(color),width,true)

static func handles(g,side:float) -> void:
	# Two swept, cut-through wings: central spine, inner and outer reflective bevels.
	var light := "fff3d4" if side<0 else "ffebac"
	plate(g,[179,237,411,191,390,259,173,295],["944211","ffdf81","724122","bd6319"],side)
	plate(g,[411,191,390,259,298,474,266,451],["ffdc9b","5e3924","f99526","cc6e28"],side)
	plate(g,[264,414,298,474,90,620,66,566],["fffac5","e07c24","522719","ffecaa"],side)
	plate(g,[183,240,395,205,345,249,167,278],["fffbef","ffcf64","eba55a","65391f"],side)
	plate(g,[395,205,312,433,267,416,330,244],["fff9c1","ab541e","ad5b2b","77471e"],side)
	plate(g,[312,433,261,417,78,548,86,591],["ffeaac","82431d","a7501b","ffcf6d"],side)
	plate(g,[178,263,368,223,352,237,165,276],["623313","3c271d","fcc378","81431e"],side)
	plate(g,[353,236,369,222,286,428,266,428],["4b2b13","9b511f","f9933c","e3964e"],side)
	plate(g,[265,424,285,426,93,562,76,555],["e5721a","824214","fecc72","a4591a"],side)
	edge(g,[185,236,411,191,298,474,90,620],light,2.4,side)
	edge(g,[182,275,353,237,267,428,65,568],"ffe0a2",2.,side)
	edge(g,[275,437,321,403,401,210],"ffe9b791",2.4,side)
	edge(g,[163,276,345,246,268,419],"ff8d3599",2.8,side)
	# Slim winglet.
	plate(g,[177,311,290,286,192,435,160,452],["ffd990","784f2a","ffeab2","c6722b"],side)
	plate(g,[177,316,275,294,179,401,166,390],["37271b","754522","ee9534","2a1820"],side)
	edge(g,[172,310,290,286,192,435],"ffe7a7",2.5,side)

static func paint(g) -> void:
	# Foot and stacked tapered base.
	g.glow(1510,801,372,136,Color("#eb822e77"))
	for side in [-1,1]:
		handles(g,side)
	ring(g,873,889,243,243,15,16,CARBON)
	ring(g,864,875,239,243,15,15,GOLD,.7,1.15)
	ring(g,807,865,219,239,15,15,CARBON,1.5,.76)
	ring(g,797,807,206,219,15,15,STEEL,.71,.37)
	ring(g,789,798,205,206,14,15,GOLD,1.25,.78)
	ring(g,771,789,159,205,11,14,CARBON,1.55,.65)
	ring(g,762,771,156,159,10,11,GOLD,.6,1.2)
	# Broad inscription surface.
	plate(g,[-124,821,124,821,127,871,-127,871],["966637","ffdf95","925624","ad713a"])
	plate(g,[-122,823,122,823,125,869,-125,869],["1b2029","131924","0b1321","1c2330"])
	for x in [-111,111]:
		g.draw_circle(v(x,846),2.45,Color("#f9c978"))
	g.draw_string(FACE,v(-110,855),"ESPORTS CAREER SIMULATOR",HORIZONTAL_ALIGNMENT_CENTER,220,18,Color("#f5d490"))
	# Ribbed stem.
	ring(g,727,762,90,156,9,10,GOLD,1.,.51)
	ring(g,692,727,63,90,5,9,GOLD,.51,1.4)
	ring(g,658,692,56,63,6,5,GOLD,.69,.56)
	ring(g,579,658,98,56,18,6,GOLD,1.2,.62)
	for side in [-1,1]:
		plate(g,[9,617,56,603,26,685,65,740,4,753],["351916","b45d24","cc7828","854717","f79d33"],side)
		edge(g,[51,615,23,679,61,742],"fff1a668",2,side)
	ring(g,648,667,68,67,6,6,CARBON,.9,1.85)
	ring(g,645,650,67,68,6,6,GOLD,1.9,1.)
	ring(g,665,670,67,67,6,6,GOLD,.65,1.5)
	ring(g,595,611,111,105,14,14,CARBON,.8,1.8)
	ring(g,586,595,115,111,14,14,GOLD,1.65,.9)
	# Mirror-gold bowl with engraved flutes, two slanting obsidian inserts.
	ring(g,530,586,167,115,25,14,GOLD,.78,1.15)
	ring(g,458,530,199,167,31,25,GOLD,.64,.78)
	ring(g,262,458,245,199,30,31,GOLD,1.,.64)
	ring(g,220,262,250,245,26,30,GOLD,.56,1.)
	for side in [-1,1]:
		plate(g,[231,291,196,462,161,533,74,598,128,508],["fff3b1","ffd48a","7e4018","ffac43","b35812"],side)
		plate(g,[205,320,172,470,100,552,157,411],["6f3a18","cf812f","faab49","915724"],side)
		plate(g,[215,456,175,541,94,624,70,630,74,610,137,525],["9b6224","ffb44a","cc671a","fff8cc","fda233","ffde85"],side)
		edge(g,[216,453,176,540,95,625],"fff2ca",2.4,side)
		edge(g,[236,272,198,462,163,531,107,594],"ffedb9",1.3,side)
		for i in range(5):
			var x := 135+12*i
			edge(g,[x,293,x-19,425,x-74,535],"ffefa639",1.25,side)
	# Central dark kite. Its crest aligns with the typographic lockup.
	plate(g,[-156,273,156,273,128,443,0,571,-128,443],["fce696","faaf41","995020","fffaba","aa612b"])
	plate(g,[-149,276,149,276,122,439,0,562,-122,439],["101721","292c34","0a0f1b","070b12","283443"])
	plate(g,[-146,277,0,287,0,558,-119,440],["596372","1f2b36","13171f","14202b"])
	plate(g,[0,287,146,277,119,440,0,558],["172332","292d31","090f19","05080e"])
	edge(g,[-129,289,-105,427,0,532,105,427,129,289],"b79867",1.7)
	edge(g,[-118,302,-96,424,0,516,96,424,118,302],"74532f",1.)
	plate(g,[-68,343,-31,360,0,315,31,360,68,343,51,385,-51,385],["f28a2f","ffc774","fff8c6","f19a2c","ffe69c","d5811f","ffd969"])
	plate(g,[-56,353,-16,372,0,344,16,372,56,353,49,379,-49,379],["ffed9e","fbb437","f07617","db7518","fdb54e","d08a27","e5811a"])
	edge(g,[-46,392,46,392],"ffe3a3",3.9)
	g.draw_string(FACE,v(-85,471),"ECS",HORIZONTAL_ALIGNMENT_CENTER,170,95,Color("#ffdd93"))
	# Crown lip.
	ring(g,173,188,270,270,25,27,GOLD,1.45,.95)
	ring(g,188,199,270,258,27,27,GOLD,.74,.34)
	ring(g,199,226,258,251,27,28,CARBON,1.2,1.95)
	ring(g,226,239,254,248,28,29,GOLD,1.36,.74)
	ring(g,239,246,248,246,29,30,GOLD,.5,1.2)
	for side in [-1,1]:
		edge(g,[270,173,200,184,100,194,0,198],"fff3c9",2.45,side)
		edge(g,[249,239,166,255,86,264,0,268],"ffefae",1.25,side)
		edge(g,[235,214,115,234,0,239],"efb96c",1.3,side)
		g.flash(1510+side*411,191,55,Color("#ffe6a3"))
	g.flash(1267,178,132,Color("#ffe5a7"))
	g.flash(1625,253,47,Color("#fff2c2"))
	g.flash(1710,448,61,Color("#ffcb61"))
	g.flash(1353,774,59,Color("#ffd689"))
