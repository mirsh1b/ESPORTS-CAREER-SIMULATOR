extends RefCounted

const PALETTE := [["#fffbd6", "#ffdb80", "#c6862f", "#784317", "#392012"], ["#dcffff", "#70fce1", "#19b8ad", "#095a64", "#062734"], ["#fff2dc", "#ff9965", "#ff5f38", "#a82728", "#421520"], ["#f5eaff", "#d6abff", "#9361ed", "#5921a5", "#281443"], ["#e1faff", "#81ceff", "#4a89fa", "#2747ab", "#0f2040"], ["#fff4fa", "#ff99cb", "#f04e97", "#9c205d", "#401332"]]
const ICONS := {
	"cross": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM12 1V7M12 17V23M1 12H7M17 12H23M12 11V13",
	"laurel": "M3 5L8 16L12 8L16 16L21 5M7 21H17",
	"trophy": "M6 3H18V9C18 17 6 17 6 9Z M6 5H2Q2 12 7 11 M18 5H22Q22 12 17 11 M12 15V20 M7 21H17",
	"star": "M12 2L15 9L22 9L16.5 14L18.5 21L12 17L5.5 21L7.5 14L2 9L9 9Z",
	"arrow": "M3 12H21M14 5L21 12L14 19",
	"diag": "M5 19L19 5M6 5H19V18",
	"arrowL": "M20 12H4M11 5L4 12L11 19",
	"refresh": "M20 10A8.5 8.5 0 1 0 19 17M20 4V10H14",
	"mail": "M2 5H22V19H2ZM2 6L12 14L22 6",
	"home": "M3 10L12 3L21 10V21H15V14H9V21H3Z",
	"check": "M4 13L9 18L20 6",
	"target": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM12 1V7M12 17V23M1 12H7M17 12H23M12 11V13",
	"shield": "M12 2L21 5V11Q21 18 12 22Q3 18 3 11V5ZM8 12L11 15L16 9",
	"chart": "M3 20V4M3 20H22M6 15L11 10L15 13L22 5M16 5H22V11",
	"clock": "M21 12A9 9 0 1 1 3 12A9 9 0 1 1 21 12ZM12 6V12L16 14",
	"team": "M15 8A4 4 0 1 1 7 8A4 4 0 1 1 15 8ZM3 21V19Q3 14 11 14Q19 14 19 19V21M18 5Q23 8 18 11M20 14Q23 15 23 19",
	"medal": "M18 15A6 6 0 1 1 6 15A6 6 0 1 1 18 15ZM8 10L3 3H9L13 9M12 7L15 3H21L16 10M12 13V17M10 15H14",
	"lock": "M5 10H19V21H5ZM8 10V7A4 4 0 0 1 16 7V10M12 14V17",
	"grid": "M3 3H10V10H3ZM14 3H21V10H14ZM3 14H10V21H3ZM14 14H21V21H14Z",
	"bolt": "M14 2L4 14H11L10 22L20 9H13Z",
	"up": "M3 17L12 9L21 17M3 10L12 2L21 10",
	"x": "M5 5L19 19M5 19L19 5",
	"flag": "M5 22V3Q9 0 13 3T21 3V14Q17 17 13 14T5 14",
	"book": "M4 3H20V21H4ZM8 3V21M12 8H17M12 12H16",
	"pin": "M7 3H17L16 11L20 15H4L8 11ZM12 15V22",
	"map": "M3 5L9 3L15 5L21 3V19L15 21L9 19L3 21ZM9 3V19M15 5V21",
	"plus": "M4 12H20M12 4V20",
	"crown": "M3 6L7 11L12 4L17 11L21 6L19 18H5ZM6 21H18"
}

const SOLID := {
	"cross":"M-40 -9H-10V-39H10V-9H40V10H10V40H-10V10H-40Z M0 -10L-10 0L0 10L10 0Z",
	"laurel":"M-42 -24H-27L-17 6L-6 -19H6L17 6L27 -24H42L23 24H11L0 0L-11 24H-23Z",
	"crown":"M-40 -22L-21 -10L0 -35L21 -10L40 -22L30 15L-30 15Z M-28 21H28L26 27H-26Z",
	"up":"M-35 -5L0 -38L35 -5V11L0 -17L-35 11ZM-31 16L0 -9L31 16V31L0 9L-31 31Z",
	"bolt":"M7 -42L-31 5L-9 5L-20 41L32 -10H8L24 -42Z",
	"shield":"M0 -39L35 -27L30 9L0 39L-30 9L-35 -27Z M0 -25L-20 -17L-17 4L0 21L17 4L20 -17Z",
	"trophy":"M-24 -32H24L19 -4Q17 10 5 13V25H19V32H-19V25H-5V13Q-18 10 -19 -4Z M-27 -25H-38Q-38 -5 -24 0 M27 -25H38Q38 -5 24 0"
}
const CUBE := "<path fill='#c6a9ff' d='M1 6 12 0l11 6-11 6zM2 9l9 5v10l-9-5zM13 14l9-5v10l-9 5z'/>"
var cache: Dictionary={}

func _render(key: String,body: String,extent: int,view: String) -> Texture2D:
	var im:=Image.new()
	var svg:="<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='%s'>%s</svg>"%[extent,extent,view,body]
	if im.load_svg_from_string(svg)!=OK: return null
	im.generate_mipmaps()
	cache[key]=ImageTexture.create_from_image(im)
	return cache[key]

func icon(k: String) -> Texture2D:
	if cache.has(k): return cache[k]
	var body:="<path d='%s' stroke='#ffffff' fill='none' stroke-linejoin='round' stroke-linecap='round' stroke-width='1.8'/>"%ICONS.get(k,"")
	return _render(k,CUBE if k=="cube" else body,96,"0 0 24 24")

func _poly(n: int,r: int,b: int=0) -> String:
	var d:="M"
	for i in n:
		var a:=TAU*i/n
		var radius:=b if b and i%2 else r
		d+="%.3f %.3f "%[sin(a)*radius,-cos(a)*radius]
	return d+"Z"

func _grad(id: String,colors: Array,wide:=false) -> String:
	var d:="<linearGradient id='%s' x1='0%%' y1='0%%' x2='%d%%' y2='100%%'>"%[id,95 if wide else 30]
	for i in colors.size():
		d+="<stop offset='%.3f' stop-color='%s'/>"%[float(i)/(colors.size()-1),colors[i]]
	return d+"</linearGradient>"

func _path(d: String,f: String,s: String="none",w: float=1) -> String:
	return "<path d='%s' fill='%s' stroke='%s' stroke-width='%s' fill-rule='evenodd' stroke-linejoin='round'/>"%[d,f,s,w]

func badge(k: String,h: int) -> Texture2D:
	var key:=k+str(h)
	if cache.has(key): return cache[key]
	var p: Array=PALETTE[h]
	var n:=int([6,8,5,12,4,10][h])
	var r:=99 if n==4 else 88
	var metal:="url(#metal)"
	var light:="url(#light)"
	var edge:="url(#edge)"
	var d:="<defs>"+_grad("metal",[p[0],p[1],p[2],p[0],p[1],p[3],p[1]],true)+_grad("fill",[p[3],p[4],"#091021",p[3]])
	d+=_grad("light",["#ffffff",p[0],p[1],p[2]])+_grad("edge",[p[0],p[2],p[3],p[1],p[0]],true)+"</defs>"
	d+=_path(_poly(n,r+6),p[4],edge,1.8)+_path(_poly(n,r),edge,p[0],1.7)
	var x:=sin(TAU/n)
	var y:=-cos(TAU/n)
	for j in n:
		d+="<g transform='rotate(%f)'>"%[360.0*j/n]
		d+=_path("M0 -%dL%f %fL%f %fL0 -60Z"%[r,r*x,r*y,60*x,60*y],[light,metal,edge][j%3])
		d+="<g opacity='.63'>"+_path("M0 -%dL%f %fL0 -60Z"%[r,60*x,60*y],p[3])+"</g></g>"
	d+=_path(_poly(n,66),"url(#fill)",p[1],2)+_path(_poly(n,58),"none",p[2],0.9)
	for i in 18:
		d+="<g opacity='.2' transform='rotate(%d)'>"%[20*i]+_path("M0 0L-8 -47H0Z",light)+"</g>"
	d+="<g transform='scale(%s)'>"%[0.83 if n==4 else 1.0]
	if k in SOLID or k=="star":
		d+=_path(_poly(10,40,19) if k=="star" else SOLID[k],light,p[0])
		if k=="shield": d+=_path(_poly(4,11),metal)
		if k=="crown": d+=_path(_poly(4,9),p[3])
	else:
		d+="<path transform='translate(-41 -41) scale(3.4167)' d='%s' stroke='%s' fill='none' stroke-width='2.4' stroke-linecap='round' stroke-linejoin='round'/>"%[ICONS[k],light]
	d+="</g><g transform='translate(52 -52)'>"+_path(_poly(8,16,3),"white")+"</g><g transform='translate(-69 31) scale(.63)'>"+_path(_poly(8,17,3),p[0])+"</g>"
	return _render(key,d,448,"-110 -110 220 220")
