## Single physical sheet of carton, labels and enamel decals. Opaque backgrounds
## let mipmaps retain fine strokes on a little folded note at room distance.
extends RefCounted
const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Print=preload("res://apartment_preview/kitchen/print.gd")

const RECTS:={
	"note":Rect2(0,0,352,432),
	"dairy":Rect2(352,0,256,432),
	"badge":Rect2(608,0,416,144),
	"dial":Rect2(608,144,416,190),
	"soap":Rect2(608,334,416,98),
	"preserves":Rect2(0,432,340,136),
	"pickle":Rect2(340,432,340,136),
	"brine":Rect2(680,432,344,136),
	"ЧАЙ":Rect2(0,568,340,180),
	"КОФЕ":Rect2(340,568,340,180),
	"САХАР":Rect2(680,568,344,180),
	"back":Rect2(0,748,200,276),
	"side":Rect2(200,748,170,276),
	"garlic":Rect2(370,748,325,138),
	"pepper":Rect2(370,886,325,138),
	"lemon":Rect2(695,748,329,138),
	"oil":Rect2(695,886,329,138),
}

static func _slip() -> String:
	var s:='<rect width="352" height="432" fill="#e7d7a1"/>'
	s+='<path d="M58 0V432 M62 0V432" stroke="#be8264" stroke-width="2"/>'
	for i in 10:
		s+='<path d="M0 %dH352" stroke="#688790" opacity=".48" stroke-width="2"/>'%(52+i*42)
	s+='<g transform="rotate(-3 174 224)">'
	s+=Print.ink("ХЛЕБ",105,112,159,57,"313848",1.58,-10.)
	s+=Print.ink("МОЛОКО",88,196,226,56,"303745",1.64,-11.)
	s+=Print.ink("ЧАЙ",109,281,107,55,"2b3f53",1.55,-13.)
	s+='<path d="M74 239Q179 206 317 217 M112 234Q201 230 295 214" fill="none" stroke="#434968" stroke-width="5"/>'
	s+='</g><path d="M273 432H352V376Z" fill="#c6b382"/><path d="M274 432 352 376 303 384Z" fill="#f3e8b3"/>'
	return s

static func _dairy() -> String:
	var s:="""<rect width="256" height="432" fill="#f1eed6"/>
	<path d="M0 0H256V45H0ZM0 393H256V432H0Z" fill="#2f7894"/>
	<path d="M0 50H256M0 380H256" stroke="#3d8997" stroke-width="5"/>
	<path d="M0 191H256V325H0Z" fill="#226282"/>
	<circle cx="127" cy="111" r="44" fill="#e2aa52"/>
	<path d="M0 145Q88 96 205 151L256 143V193H0Z" fill="#90b29e"/>
	<path d="M0 169Q120 129 256 178V197H0Z" fill="#56989c"/>
	<path d="M22 170Q101 129 147 165T256 160V191H1Z" fill="#447289"/>
	<path d="M159 145V116L188 91 215 118V146Z" fill="#fff5cf"/>
	<path d="M152 116 188 85 223 116 220 123 188 97 155 124Z" fill="#385469"/>
	<path d="M172 125H181V137H172ZM194 125H203V137H194Z" fill="#447289"/>
	<path d="M0 207H256M0 269H256" stroke="#bbd8c6" stroke-width="3"/>"""
	s+=Print.ink("МОЛОКО",21,222,215,34,"fffbe9",2.0)
	s+=Print.ink("ПАСТЕРИЗОВАННОЕ",28,285,200,15,"e6edda",1.52)
	s+=Print.ink("1 Л",173,340,49,22,"205775",1.9)
	s+='<path d="M24 349H139 M24 356H117" stroke="#446578" stroke-width="4"/>'
	return s

static func _badge() -> String:
	var s:="""<rect width="416" height="144" fill="#494f4e"/>
	<path d="M12 12H404V132H12Z" stroke="#c1bba2" stroke-width="4" fill="none"/>
	<path d="M34 79H96 M65 48V110 M43 57 87 101 M43 101 87 57" fill="none" stroke="#e4d6ae" stroke-width="8"/>
	<circle cx="65" cy="79" r="12" fill="#f7ebbf"/>"""
	s+=Print.ink("ПОЛЮС",119,48,258,58,"f3eac9",1.85,-5.,3.8)
	return s

static func _dial() -> String:
	var s:='<rect width="416" height="190" fill="#282b28"/><rect x="14" y="13" width="388" height="164" fill="#171c19"/>'
	var segments:=["bc","acdefg","abdeg","abc"]
	var bars:=["M6 4H47","M50 10V50","M50 65V106","M6 112H47","M3 65V106","M3 10V50","M6 58H47"]
	for i in 4:
		s+='<g transform="translate(%d 37)" stroke-width="10" stroke-linecap="square">'%[48,119,235,306][i]
		for j in 7:
			var lit:bool=segments[i].contains("abcdefg"[j])
			s+='<path d="%s" stroke="#%s"/>'%[bars[j],"ffa33a" if lit else "422e20"]
		s+='</g>'
	s+='<path d="M205 66V80 M205 106V120" stroke="#f5912d" stroke-width="13"/>'
	return s

static func _pantry(key:String) -> String:
	var index:=["preserves","pickle","brine","garlic","pepper","oil","lemon"].find(key)
	var names:=["ВИШНЯ","ОГУРЦЫ","ГОРЧИЦА","УКРОП","ПЕРЕЦ","МАСЛО","ЛИМОН"]
	var colors:=["913f37","415e49","b18436","536c50","9b4a2d","bd8b3b","54667b"]
	var base:String=colors[index]
	var s:='<rect width="344" height="138" fill="#efe4b6"/>'
	s+='<path d="M0 11H344 M0 126H344" stroke="#%s" stroke-width="8"/>'%base
	s+='<path d="M0 23H344 M0 114H344" stroke="#%s" stroke-width="3"/>'%base
	s+='<g transform="translate(49 73) rotate(-17)">'
	if key=="preserves":
		s+='<circle cx="-10" cy="10" r="16" fill="#a02a34"/><circle cx="13" cy="3" r="13" fill="#bc4038"/>'
		s+='<path d="M-11 0Q-8 -17 13 -25Q19 -14 14 -5 M12 -23Q-10 -33 -11 -19" fill="none" stroke="#506436" stroke-width="6"/>'
	elif key=="pickle":
		s+='<rect x="-16" y="-33" width="33" height="63" rx="13" fill="#5c7341"/><path d="M-7 -26V20 M4 -23V17" stroke="#a1af68" stroke-width="4"/>'
	else:
		s+='<path d="M-14 -24H14V-13L26 0V26H-26V0L-14 -13Z" fill="#%s"/>'%base
		s+='<path d="M-15 -28H15 M-16 7H16 M-16 14H12" stroke="#574435" stroke-width="6"/>'
	s+='</g>'
	s+=Print.ink(names[index],94,49,188,42,"494233",1.82,-3.)
	return s

static func _tin(key:String) -> String:
	var s:="""<rect width="344" height="180" fill="#e7d5a5"/>
	<path d="M26 23H315V156H26Z" stroke="#925d37" stroke-width="7" fill="none"/>
	<path d="M34 31H308V148H34Z" stroke="#9e6846" stroke-width="3" fill="none"/>
	<path d="M111 51H221M111 128H221" stroke="#945339" stroke-width="5"/>"""
	var wide:=key.length()*45.
	s+=Print.ink(key,170.-wide*.5,64,wide,51,"4e382a",1.74)
	return s

static func _back() -> String:
	var s:="""<rect width="200" height="276" fill="#e7c365"/>
	<path d="M13 14H187V262H13Z" fill="none" stroke="#172643" stroke-width="5"/>
	<path d="M13 22H187V61H13Z" fill="#1e2b43"/>
	<rect x="85" y="177" width="90" height="63" fill="#f4eac4"/>
	<circle cx="50" cy="205" r="25" stroke="#1b263b" stroke-width="5" fill="none"/>"""
	s+=Print.ink("ЛИМОН",42,32,115,18,"ffec9b",1.8)
	s+=Print.ink("18",32,195,27,19,"1b2944",1.8)
	s+='<path d="M61 204H72M66 199V210" stroke="#1b2944" stroke-width="4"/>'
	for i in 10:
		s+='<path d="M28 %dh%d" stroke="#464140" stroke-width="%d"/>'%[76+i*9,108+(i*19)%39,3+(i%2)]
	for j in 24:
		s+='<path d="M%d 182V227" stroke="#142331" stroke-width="%d"/>'%[91+j*3,1+(j*5%3)]
	return s

static func _side() -> String:
	var s:='<rect width="170" height="276" fill="#ece7cf"/><path d="M0 15H170 M0 250H170" stroke="#356689" stroke-width="17"/>'
	s+=Print.ink("МОЛОКО",15,38,140,21,"3b6581",1.9)
	for i in 12:
		s+='<path d="M20 %dh%d" stroke="#406578" stroke-width="3"/>'%[77+i*9,93+(i*29)%40]
	s+='<path d="M22 196H146 M22 209H130M22 224H145" stroke="#356689" stroke-width="5"/>'
	return s

static func _soap() -> String:
	var s:='<rect width="416" height="98" fill="#f7e7b5"/><path d="M0 8H416 M0 89H416" stroke="#36796d" stroke-width="7"/>'
	s+=Print.ink("ДЛЯ ПОСУДЫ",44,32,328,32,"245348",2.,-7.)
	return s

static func bake(c:Craft):
	var atlas:='<svg width="1024" height="1024" xmlns="http://www.w3.org/2000/svg">'
	for key:String in RECTS:
		var r:Rect2=RECTS[key]
		atlas+='<g transform="translate(%d %d)">'%[r.position.x,r.position.y]
		match key:
			"note":atlas+=_slip()
			"dairy":atlas+=_dairy()
			"badge":atlas+=_badge()
			"dial":atlas+=_dial()
			"soap":atlas+=_soap()
			"ЧАЙ","КОФЕ","САХАР":atlas+=_tin(key)
			"back":atlas+=_back()
			"side":atlas+=_side()
			_:atlas+=_pantry(key)
		atlas+='</g>'
	var m:=c.svg("labels",atlas+"</svg>",.59,.01)
	m.texture_repeat=false

static func region(key:String) -> Rect2:
	var r:Rect2=RECTS[key]
	var safe:=r.grow(-6.)
	return Rect2(safe.position/1024.,safe.size/1024.)

static func flat(c:Craft,n:Node3D,p:Vector3,size:Vector2,key:String,basis:Basis=Basis.IDENTITY):
	var x:=basis.x*size.x*.5
	var y:=basis.y*size.y*.5
	c.quad(n,p-x-y,p+x-y,p+x+y,p-x+y,"labels",region(key))

static func wrap(c:Craft,n:Node3D,p:Vector3,key:String,radius:float,height:float,span:float,angle:float=0.,steps:int=12):
	var uv:=region(key)
	var up:=Vector3.UP*.5*height
	for i in steps:
		var a:=float(i)/steps
		var b:=float(i+1)/steps
		var start:=p+Basis(Vector3.UP,angle+span*(a-.5)).z*radius
		var end:=p+Basis(Vector3.UP,angle+span*(b-.5)).z*radius
		var segment:=Rect2(uv.position.x+a*uv.size.x,uv.position.y,uv.size.x/steps,uv.size.y)
		c.quad(n,start-up,end-up,end+up,start+up,"labels",segment)
