## Original packaging studies, modelled here to scale. Vector artwork is
## unwrapped over the cylinders, not a floating UI overlay or game asset.
extends RefCounted
const Paper=preload("res://apartment_preview/kitchen/paper.gd")

const Liquid=preload("res://apartment_preview/kitchen/liquid.gd")
const Fizz=preload("res://apartment_preview/kitchen/effervescence.gd")
const Craft = preload("res://apartment_preview/kitchen/craft.gd")
# Orientation of the crimped top does not have to align with the artwork.
const TAB_YAW:=-.669

# A little sign painter's alphabet, cut on a 7 x 10 grid.
const TYPE := {
	"A":"M0 10 2 0H5L7 10H4.7L4.4 8H2.6L2.3 10ZM2.8 6.1H4.2L3.5 2Z",
	"B":"M0 0H5.4L6.6 1.2V4L5.5 4.9 6.8 6V8.6L5.4 10H0ZM2.3 2V4H4.2V2ZM2.3 5.9V8H4.4V5.9Z",
	"C":"M1.3 0H5.6L7 1.4V3.7H4.6V2.1H2.4V7.9H4.6V6.2H7V8.6L5.6 10H1.3L0 8.7V1.3Z",
	"D":"M0 0H5L7 2V8L5 10H0ZM2.4 2V8H4L4.6 7.4V2.6L4 2Z",
	"E":"M0 0H6.7V2.1H2.4V4H6V6H2.4V7.9H6.7V10H0Z",
	"F":"M0 0H7V2.1H2.4V4.25H6.1V6.3H2.4V10H0Z",
	"G":"M1.4 0H5.6L7 1.4V3H4.7V2.1H2.4V7.9H4.7V6H3.5V4.3H7V8.6L5.6 10H1.4L0 8.6V1.4Z",
	"H":"M0 0H2.4V3.9H4.6V0H7V10H4.6V6H2.4V10H0Z",
	"I":"M.7 0H6.3V2H4.7V8H6.3V10H.7V8H2.3V2H.7Z",
	"J":"M1 0H7V8.6L5.6 10H1.2L0 8.8V6.6H2.3V8H4.6V2H1Z",
	"K":"M0 0H2.4V3.8L4.6 0H7L4.1 4.8 7 10H4.5L2.4 6V10H0Z",
	"L":"M0 0H2.4V7.9H7V10H0Z",
	"M":"M0 0H2.2L3.5 3.2 4.8 0H7V10H4.9V4.4L3.5 7.4 2.1 4.4V10H0Z",
	"N":"M0 0H2.25L4.8 5V0H7V10H4.8L2.2 5V10H0Z",
	"O":"M1.4 0H5.6L7 1.4V8.6L5.6 10H1.4L0 8.6V1.4ZM2.4 2V8H4.6V2Z",
	"P":"M0 0H5.6L7 1.4V5.5L5.6 6.9H2.4V10H0ZM2.4 2V4.9H4.6V2Z",
	"R":"M0 0H5.6L7 1.4V5.1L5.3 6.7 7 10H4.4L2.8 6.7H2.4V10H0ZM2.4 2V4.7H4.6V2Z",
	"S":"M1.4 0H7V2.1H2.4V3.7L5.6 4.25 7 5.5V8.6L5.6 10H0V7.9H4.6V6.3L1.4 5.75 0 4.5V1.4Z",
	"T":"M0 0H7V2.1H4.7V10H2.3V2.1H0Z",
	"U":"M0 0H2.4V7.9H4.6V0H7V8.6L5.6 10H1.4L0 8.6Z",
	"V":"M0 0H2.4L3.5 7.3 4.6 0H7L5 10H2Z",
	"W":"M0 0H2V5.8L3.5 2.6 5 5.8V0H7V10H4.8L3.5 6.8 2.2 10H0Z",
	"X":"M0 0H2.5L3.5 2.6 4.5 0H7L4.9 5 7 10H4.5L3.5 7.4 2.5 10H0L2.1 5Z",
	"Y":"M0 0H2.4L3.5 3.6 4.6 0H7L4.7 6.3V10H2.3V6.3Z",
	"0":"M1.4 0H5.6L7 1.4V8.6L5.6 10H1.4L0 8.6V1.4ZM2.4 2V8H4.6V2Z",
	"1":"M.8 2 3.4 0H5V8H6.7V10H.6V8H2.7V3L1.7 3.6Z",
	"2":"M0 0H5.5L7 1.5V4.5L2.5 7.4V8H7V10H0V6.1L4.5 3.3V2.1H0Z",
	"3":"M0 0H5.6L7 1.4V4L5.9 5 7 6V8.6L5.6 10H0V8H4.6V6H1.7V4H4.6V2H0Z",
	"4":"M0 0H2.3V4.8H4.2V0H6.5V4.8H7V7H6.5V10H4.2V7H0Z",
	"5":"M0 0H7V2.1H2.3V3.8H5.6L7 5.2V8.6L5.6 10H0V7.9H4.6V5.8H0Z",
	"7":"M0 0H7V2L3.6 10H1L4.6 2H0Z",
	"8":"M1.4 0H5.6L7 1.4V4L5.9 5 7 6V8.6L5.6 10H1.4L0 8.6V6L1.1 5 0 4V1.4ZM2.3 2V4H4.7V2ZM2.3 6V8H4.7V6Z",
	"+":"M2.5 1H4.5V4H7V6H4.5V9H2.5V6H0V4H2.5Z"
}

static func word(copy:String,x:float,y:float,w:float,h:float,ink:String,italic:float=0.,space:float=1.) -> String:
	var advance:=7.+space
	var sx:=w/maxf(copy.length()*advance-space,.1)
	var result:='<g transform="translate(%f %f) skewX(%f) scale(%f %f)" fill="%s" fill-rule="evenodd">'%[x,y,italic,sx,h*.1,ink]
	for i in copy.length():
		if TYPE.has(copy[i]):
			result+='<path transform="translate(%f 0)" d="%s"/>'%[advance*i,TYPE[copy[i]]]
	return result+'</g>'

static func garage_label(cherry:=false) -> String:
	var s:="""<svg width="490" height="580" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 490 580">
	<path d="M245 5 444 89 473 148V424L411 499 245 575 79 499 17 424V148L46 89Z" fill="#121e34"/>
	<path d="M245 14 436 95 465 153V420L406 492 245 566 84 492 25 420V153L54 95Z" fill="#ffdb6a"/>
	<path d="M245 36 420 107 448 160V414L396 480 245 545 94 480 42 414V160L70 107Z" fill="none" stroke="#1b2840" stroke-width="9"/>
	<path d="M22 208Q245 171 468 208V377Q245 354 22 377Z" fill="#121e34"/>
	<path d="M30 212Q245 179 460 212M30 367Q245 344 460 367" fill="none" stroke="#f3bd38" stroke-width="3"/>
	<g transform="translate(245 110) rotate(13)">
	<path d="M-57 -2A57 57 0 0 0 57 -2Z" fill="#fff3ac" stroke="#1b2840" stroke-width="7"/>
	<path d="M0 -3 0 47M0 -3 37 31M0 -3 -37 31" fill="none" stroke="#172747" stroke-width="5"/>
	<path d="M-8 -10Q-35 -53 -77 -43Q-49 -6 -8 -10M0 -12Q28 -56 65 -52Q53 -18 0 -12" fill="#172747"/>
	</g>
	<path d="M90 173H167M328 173H400M65 405H110M380 405H425" stroke="#172747" stroke-width="6"/>
	<path d="M122 473H368M176 504H314" stroke="#172747" stroke-width="4"/>"""
	if cherry:
		s+='<ellipse cx="245" cy="122" rx="84" ry="52" fill="#ffdb6a"/><path d="M217 143Q240 125 262 73Q255 107 271 143" stroke="#35172a" stroke-width="7" fill="none"/><circle cx="218" cy="144" r="20" fill="#571229"/><circle cx="270" cy="144" r="22" fill="#7b112e"/>'
	s+=word("GARAGE",39,236,412,89,"#e7ab3a",0.,.66)
	s+=word("GARAGE",39,231,412,89,"#ffec96",0.,.66)
	s+=word("HARD DRINK",123,382,244,31,"#182841",0.,1.5)
	s+=word("CHERRY" if cherry else "LEMON",146,427,198,32,"#fff4d2" if cherry else "#182841",0.,2.2)
	s+=word("18+",212,476,66,21,"#182841")
	return s+'</svg>'

static func neck_label(cherry:=false) -> String:
	var s:="""<svg width="290" height="192" xmlns="http://www.w3.org/2000/svg">
	<path d="M0 0H290V129L145 188 0 129Z" fill="#172747"/>
	<path d="M8 6H282V123L145 178 8 123Z" fill="#ffdb6a"/>
	<path d="M13 18H277V64H13Z" fill="#172747"/>
	<path d="M25 121 145 168 265 121" fill="none" stroke="#172747" stroke-width="7"/>"""
	s+=word("HARD DRINK",32,26,226,28,"#fff5b0")
	s+=word("CHERRY" if cherry else "LEMON",44,75,202,37,"#fff4d2" if cherry else "#192744",0.,2.6)
	return s+'</svg>'

static func flash_label(flavour:="ULTRA ENERGY") -> String:
	var s:="""<svg width="1024" height="648" xmlns="http://www.w3.org/2000/svg">
	<defs><linearGradient id="can" x1="0%" y1="0%" x2="95%" y2="100%"><stop offset="0" stop-color="#213656"/><stop offset="0.5" stop-color="#101829"/><stop offset="1" stop-color="#182544"/></linearGradient></defs>
	<rect width="1024" height="648" fill="url(#can)"/>
	<path d="M0 9H1024M0 634H1024" stroke="#4686c3" stroke-width="6"/>
	<path d="M762 0H570L315 339H485L384 648 713 253H525Z" fill="#087bd9"/>
	<path d="M666 0H594L344 328H506L418 604 673 272H505Z" fill="#23cbef"/>
	<path d="M634 0H608L370 318H524L450 549 633 286H480Z" fill="#b9f1fb"/>
	<path d="M267 110 486 0H385ZM799 398 541 648H676Z" fill="#2f5492"/>
	<path d="M721 100 635 215 802 121 694 251M235 499 366 417 266 568" fill="none" stroke="#00a0d0" stroke-width="9"/>
	<path d="M264 215 782 172 730 390 229 438Z" fill="#0c1631"/>
	<g transform="rotate(-5 512 316)">"""
	s+=word("FLASH",331,246,398,96,"#0596da",-14.,.45)
	s+=word("FLASH",327,238,398,96,"#f9fcff",-14.,.45)
	s+=word(flavour,357,354,317,31,"#69deff",-10.,1.4)
	s+='</g>'
	s+=word("FLASH",432,65,161,33,"#9edfff",-10.)
	s+=word("450 ML",450,586,124,20,"#c6def9",-8.,2.)
	s+=word(flavour,810,154,168,24,"#b2cee9")
	s+=word("FLASH",79,92,124,43,"#7191c2",-12.)
	for i in range(20):
		var length:=118+(i*91)%76
		s+='<path d="M813 %d h%d M53 %d h%d" stroke="#7483a3" stroke-width="4"/>'%[198+i*11,length,167+i*12,length-35]
	s+='<rect x="813" y="459" width="166" height="99" rx="3" fill="#d2dfed"/>'
	for i in range(38):
		s+='<rect x="%d" y="470" width="%d" height="77" fill="#131b2b"/>'%[819+i*4,1+((i*13)%5)%3]
	return s+'</svg>'

## Black and gold edition. The drawn pulse, brushed foil and the lettering
## are UV artwork on the cylinder, including a different shoulder and lip.
const GOLD_PATH:="M0 0H1536V310L1370 270 1232 345 1125 227 979 382 865 141 734 352 625 255 557 314 441 180 317 359 156 285 0 310Z"
const PULSE_PATH:="M310 359 620 326 680 258 705 325 770 92 808 178 810 313 847 225 895 332 918 313 1238 350 918 382 888 395 859 348 772 608 736 427 710 515 663 378 646 395Z"

static func ultra_label() -> String:
	var s:="""<svg width="1536" height="1060" xmlns="http://www.w3.org/2000/svg">
	<defs>
	<linearGradient id="alloy" x1="0%" y1="0%" x2="100%" y2="0%">
	<stop offset="0" stop-color="#b28243"/><stop offset=".32" stop-color="#d8ae68"/>
	<stop offset=".42" stop-color="#ecd59d"/><stop offset=".51" stop-color="#d0a557"/>
	<stop offset=".61" stop-color="#e2bb78"/><stop offset=".88" stop-color="#c39352"/>
	<stop offset="1" stop-color="#b28243"/></linearGradient>
	<linearGradient id="silver" x1="0%" y1="17%" x2="100%" y2="14%">
	<stop offset=".04" stop-color="#b8b8b3"/><stop offset=".20" stop-color="#f8f8f4"/>
	<stop offset=".4" stop-color="#707379"/><stop offset=".71" stop-color="#e2e4e6"/>
	<stop offset="1" stop-color="#9c9b9d"/></linearGradient>
	</defs>
	<rect width="1536" height="1060" fill="#141414"/>
	<path d='"""+GOLD_PATH+"""' fill="url(#alloy)"/>"""
	# Fine uninterrupted vertical lines retain a brushed-metal grain up close.
	var rng:=RandomNumberGenerator.new()
	rng.seed=17718
	for j in 198:
		var x:=rng.randi_range(342,1189)
		var ink:="#fff6d0" if j%2==0 else "#774518"
		s+='<path d="M%d 0V207" stroke="%s" stroke-width="%d" stroke-opacity=".10"/>'%[x,ink,rng.randi_range(1,3)]
	s+="""
	<path d="M399 367 518 160 534 213 541 151 618 344 690 320 832 52 895 187 916 171 1019 351 1090 228 1150 355 1286 347 1176 405 1035 598 1012 555 1001 593 925 424 841 335 721 505 653 673 644 633 630 645 516 371Z"
	fill="url(#silver)" stroke="#252529" stroke-width="9"/>
	<path d="M460 363 531 213 554 480 525 391 503 430ZM557 355 621 417 641 491ZM768 329 839 64 808 316ZM872 362 960 454 976 512Z" fill="#333336"/>
	<path d='"""+PULSE_PATH+"""'
	fill="#f6f7f4" stroke="#18181a" stroke-width="9" stroke-linejoin="miter"/>
	<path d="M401 356 627 337 679 277 695 326 676 309 633 352Z" fill="#d2d3d4"/>
	<path d="M817 503 865 350 851 368Z" fill="#c6c7c9"/>
	<path d="M0 1041H1536" stroke="#242222" stroke-width="7"/>
	"""
	s+=word("FLASH",501,704,538,107,"#f8f8f5",0.,.26)
	s+=word("UP",964,672,64,23,"#d1a353",0.,.86)
	s+=word("ENERGY",602,834,337,29,"#d4ac66",0.,3.2)
	s+=word("ULTRA",641,924,254,51,"#e2bf80",0.,2.85)
	# Fine back-of-pack type bars and a matte stock label on the far side.
	for i in 37:
		var y:=462+i*11
		s+='<path d="M77 %dh%dM1225 %dh%d" stroke="#82745f" stroke-width="4"/>'%[y,rng.randi_range(150,264),y,rng.randi_range(130,231)]
	s+=word("FLASH UP",93,400,234,37,"#d4ac66")
	s+=word("ULTRA",1262,396,136,35,"#d4ac66")
	s+='<rect x="1257" y="907" width="170" height="92" fill="#e1dfd0"/>'
	for i in 45:
		s+='<path d="M%d 914V986" stroke="#191919" stroke-width="%d"/>'%[1265+i*3,rng.randi_range(1,3)]
	return s+'</svg>'

static func ultra_top() -> String:
	var s:='<svg width="1040" height="91" xmlns="http://www.w3.org/2000/svg"><rect width="1040" height="91" fill="#181818"/>'
	s+=word("+22",350,27,83,41,"#e6bb73",-5.)
	s+='<path d="M445 68 474 27" stroke="#d7ae6b" stroke-width="7"/><g stroke="#d7ae6b" stroke-width="5" fill="none"><circle cx="448" cy="33" r="6"/><circle cx="471" cy="59" r="6"/></g>'
	s+=word("CAFFEINE",494,35,194,29,"#dbaf6d",0.,2.)
	return s+'</svg>'

static func _foil_grain(gold:StandardMaterial3D):
	# Brushed gold, bright pulse and matte black ink occupy different
	# roughness ranges. Reuse the printed paths, so the finish follows
	# the edge of the artwork all the way around a cylinder.
	var svg:='<svg width="1536" height="1060" xmlns="http://www.w3.org/2000/svg"><rect width="1536" height="1060" fill="#e1e1e1"/>'
	svg+='<path d="%s" fill="#7f7f7f"/>'%GOLD_PATH
	var grain:=RandomNumberGenerator.new()
	grain.seed=30229
	for j in 175:
		svg+='<path d="M%d 0V196" stroke="#bababa" stroke-width="%d" stroke-opacity=".44"/>'%[grain.randi_range(0,1536),grain.randi_range(1,4)]
	svg+='<path d="%s" fill="#a2a2a2"/></svg>'%PULSE_PATH
	var mask:=Image.new()
	if mask.load_svg_from_string(svg,.375)!=OK:
		return
	mask.convert(Image.FORMAT_L8)
	mask.generate_mipmaps()
	gold.roughness_texture=ImageTexture.create_from_image(mask)
	gold.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED

static func inks(c:Craft):
	c.svg("garage_label",garage_label(),.49,.03,true)
	c.svg("garage_neck",neck_label(),.52,.04,true)
	c.svg("flash_wrap",flash_label(),.34,.18)
	var gold:=c.svg("ultra_wrap",ultra_label(),.48,.21)
	gold.metallic_specular=.34
	_foil_grain(gold)
	c.svg("ultra_top",ultra_top(),.32,.19)
	c.swatch("lemonade","efcf73",.27,.0)
	c.swatch("honey_base","728462a8",.17,.08)
	c.swatch("lemon_glass","b8d2c232",.16,.16)
	c.swatch("glass_bead","9fb59b62",.17,.04)
	c.swatch("twist_cap","1a2a45",.26,.36)
	c.swatch("cap_gold","e6b851",.27,.36)
	c.swatch("tin","bbc3cc",.26,.6)
	c.swatch("tin_dark","76818c",.35,.53)
	c.swatch("tin_blue","162647",.3,.27)
	c.swatch("pull_hole","0d1724",.71,.12)

static func garage(c:Craft,n:Node3D,detail:bool=true) -> Dictionary:
	# Returnable 0.44 l bottle. Back-facing walls, foot and thickened lip
	# give the clear glass visible thickness even after the last sip.
	var liquor:=c.part(n,"Lemon")
	c.turned(liquor,Vector3.ZERO,Liquid.initial(),"lemonade",Liquid.RES)
	c.turned(n,Vector3.ZERO,[Vector2(0,.0027),Vector2(.016,.0024),Vector2(.024,.001),Vector2(.027,0),
		Vector2(.030,.0008),Vector2(.032,.0047),Vector2(.032,.006),Vector2(.031,.01),Vector2(.029,.012)],"honey_base",40)
	c.turned(n,Vector3.ZERO,[Vector2(.0307,.0025),Vector2(.0329,.0085),Vector2(.033,.137),Vector2(.032,.145),Vector2(.029,.153),
		Vector2(.021,.164),Vector2(.0173,.172),Vector2(.0154,.182),Vector2(.013,.215),Vector2(.0123,.228),
		Vector2(.0125,.237),Vector2(.0142,.240),Vector2(.0142,.244),Vector2(.012,.245),Vector2(.0095,.244),Vector2(.0092,.237),
		Vector2(.0101,.223),Vector2(.0116,.212),Vector2(.0128,.195),Vector2(.01345,.182),Vector2(.0153,.171),
		Vector2(.0184,.164),Vector2(.0277,.151),Vector2(.0306,.144),Vector2(.03135,.138),Vector2(.03135,.012),Vector2(.0294,.006)],"lemon_glass",40)
	c.turned(n,Vector3.ZERO,[Vector2(.0119,.228),Vector2(.0136,.229),Vector2(.014,.230),Vector2(.014,.232),Vector2(.0134,.233),Vector2(.012,.234)],"glass_bead",40)
	c.turned(n,Vector3.ZERO,[Vector2(.0128,.238),Vector2(.0143,.239),Vector2(.0147,.24),Vector2(.0148,.2437),Vector2(.0143,.2447),
		Vector2(.013,.245),Vector2(.010,.245),Vector2(.0095,.244)],"glass_bead",40)
	c.lathe(n,Vector3.ZERO,[Vector2(.0337,.022),Vector2(.0337,.134)],"garage_label",36,Basis.IDENTITY,2.54)
	c.lathe(n,Vector3.ZERO,[Vector2(.0182,.171),Vector2(.016,.183),Vector2(.0135,.213)],"garage_neck",32,Basis.IDENTITY,2.96)
	Paper.wrap(c,n,Vector3(0,.076,0),"back",.03365,.076,1.68,PI,18)
	var cap:=c.part(n,"TwistOff",Vector3(0,.241,0))
	# Actual pressed folds. The lacquered band follows each of the 21
	# crimps; the soft sealing disc sits under the crown, not in the neck.
	c.crimp(cap,Vector3.ZERO,[
		Vector3(.0146,-.00226,.00118),Vector3(.0148,-.00208,.00103),Vector3(.0147,-.00140,.00115),
		Vector3(.0148,-.00056,.00094),Vector3(.0148,.00214,.00073),Vector3(.0146,.00449,.00028),
		Vector3(.0137,.00568,0),Vector3(.0127,.00612,0)],21,"twist_cap",{2:"cap_gold"})
	c.turned(cap,Vector3.ZERO,[Vector2(.0127,.00612),Vector2(.0118,.0063),Vector2(.0104,.00605),Vector2(.0094,.00596),Vector2(0,.00596)],"twist_cap",36,{2:"cap_gold"})
	c.cyl(cap,Vector3(0,.00458,0),.0138,.00044,"cap_gold",24)
	c.cyl(cap,Vector3(0,.00429,0),.0119,.00045,"butter",24)
	if detail:
		_heel(c,n)
		_crown(c,cap)
		_dew(c,n,.0338,.014,.134,82013)
	return {"cap":cap,"liquid":liquor,"lip":.245,"grip":.078}

static func _heel(c:Craft,n:Node3D):
	# A split mould leaves two fine seams outside the paper label.
	for side:float in [-1.,1.]:
		var f:=Basis(Vector3.UP,1.536*side)
		var track:Array=[]
		for yz:Vector2 in [Vector2(.010,.033),Vector2(.137,.033),Vector2(.145,.032),Vector2(.153,.029),
				Vector2(.164,.021),Vector2(.172,.0173),Vector2(.182,.0154),Vector2(.215,.013),Vector2(.228,.0123)]:
			track.append(f*Vector3(0,yz.x,yz.y))
		c.tube(n,track,.00026,"glass_bead",5,[],false)
	c.loop(n,Vector3.UP*.009,Vector2(.0327,.0327),Vector2(.00062,.00090),"glass_bead",38,6)
	c.loop(n,Vector3.UP*.24162,Vector2(.00925,.00925),Vector2(.00023,.0016),"glass_bead",34,6)
	# Locating points and worn tooling marks around the heel.
	for i in 12:
		var b:=Basis(Vector3.UP,-1.34+.055*i)
		var bulb:=.00096 if i%4==0 else .00064
		c.egg(n,b*Vector3(0,.0142,.033),Vector3(.00045,bulb,.00036),"glass_bead",5,4,b)
	for j in 35:
		var angle:=j*TAU/35.
		var b:=Basis(Vector3.UP,angle)
		c.box(n,b*Vector3(0,.0036,.03172),Vector3(.00059,.00173,.00021),"glass_bead",0.,b*Basis(Vector3.RIGHT,.46))

static func _crown(c:Craft,cap:Node3D):
	# Printed slice of lemon. Geometry shares the cap ink and does not
	# change the calibrated outer diameter of the finger contact.
	var hub:=Vector3(0,.006085,-.00165)
	for i in 6:
		var a:=PI*(float(i)/6.)+.057
		var b:=PI*(float(i+1)/6.)-.057
		var pa:=Vector3(cos(a),0,sin(a))
		var pb:=Vector3(cos(b),0,sin(b))
		var mid:=(pa+pb).normalized()
		var tail:=hub+mid*.00086
		c.quad(cap,tail,hub+pb*.00533,hub+mid*.0056,hub+pa*.00533,"cap_gold")
	for i in 18:
		var a:=PI*float(i)/18.
		var b:=PI*float(i+1)/18.
		var pa:=Vector3(cos(a),0,sin(a))
		var pb:=Vector3(cos(b),0,sin(b))
		c.quad(cap,hub+pa*.00607,hub+pb*.00607,hub+pb*.00672,hub+pa*.00672,"cap_gold")
	c.quad(cap,hub+Vector3(-.00668,0,-.00072),hub+Vector3(-.00668,0,-.00018),
		hub+Vector3(.00668,0,-.00018),hub+Vector3(.00668,0,-.00072),"cap_gold")

static func flash(c:Craft,n:Node3D,detail:bool=true,ultra:bool=false) -> Dictionary:
	var flange:=Basis(Vector3.UP,TAB_YAW)
	c.turned(n,Vector3.ZERO,[Vector2(0,.003),Vector2(.021,.003),Vector2(.024,.0005),Vector2(.026,0),Vector2(.027,.0015),
		Vector2(.027,.004),Vector2(.031,.007),Vector2(.03295,.009)],"tin",48)
	c.lathe(n,Vector3.ZERO,[Vector2(.03295,.009),Vector2(.03295,.151)],"ultra_wrap" if ultra else "flash_wrap",48)
	c.turned(n,Vector3.ZERO,[Vector2(.03295,.151),Vector2(.0322,.153),Vector2(.029,.157),Vector2(.027,.1595),Vector2(.026,.162)],"ultra_top" if ultra else "tin_blue",48)
	c.turned(n,Vector3.ZERO,[Vector2(.026,.161),Vector2(.027,.1615),Vector2(.027,.164),Vector2(.0265,.1646),Vector2(.025,.1647),
		Vector2(.0246,.164),Vector2(.024,.160),Vector2(.022,.1595),Vector2(.020,.1595)],"tin",48,{7:"tin_dark"},flange)
	_aperture(c,n,flange)
	var seal:=c.part(n,"ScoredPanel",flange*Vector3(0,.1602,.004),TAB_YAW)
	c.egg(seal,Vector3(0,-.00039,.007),Vector3(.00883,.00035,.00743),"tin",26,6)
	var cap:=c.part(n,"PullRing",flange*Vector3(0,.1611,.0005),TAB_YAW)
	# Closed metal loop around an actual opening instead of a flat decal.
	c.loop(cap,Vector3(0,0,-.0103),Vector2(.0051,.006),Vector2(.00148,.00122),"tin",24,8)
	c.box(cap,Vector3(0,0,-.0024),Vector3(.011,.0016,.008),"tin",.00068)
	c.box(cap,Vector3(0,0,.003),Vector3(.008,.0016,.0065),"tin",.00075)
	c.cyl(n,Vector3(0,.1621,0),.002,.00085,"tin_dark",12)
	if detail:
		_stamps(c,n,cap,flange)
		_dew(c,n,.0331,.014,.143,4701 if ultra else 1204)
	var spec:={"cap":cap,"seal":seal,"lip":.164,"grip":.086,"flange":flange}
	if detail:
		spec["brew"]=Fizz.build(c,n,ultra)
	return spec

static func _aperture(c:Craft,n:Node3D,flange:Basis):
	# Real offset opening cut through the lid. A flared recess leaves
	# room underneath for the scored oval as the ring folds it inward.
	var prev_outer:=Vector3.ZERO
	var prev_cut:=Vector3.ZERO
	var prev_inside:=Vector3.ZERO
	for i in 49:
		var angle:=TAU*(float(i)/48.-.5)
		var x:=sin(angle)
		var z:=cos(angle)
		var outer:=flange*Vector3(.020*x,.1595,.020*z)
		var cut:=flange*Vector3(.009*x,.1595,.011+.0076*z)
		var inside:=flange*Vector3(.0159*x,.1443,.0067+.0141*z)
		if i>0:
			c.quad(n,prev_outer,outer,cut,prev_cut,"tin")
			c.quad(n,prev_cut,cut,inside,prev_inside,"pull_hole")
		prev_outer=outer
		prev_cut=cut
		prev_inside=inside
	c.cyl(n,Vector3(0,.1438,0),.023,.0012,"pull_hole",28)

static func _stamps(c:Craft,n:Node3D,cap:Node3D,flange:Basis):
	# A double press around the rolled rim, a scored seam and a
	# rivet with a recessed centre. Height is below the fingertip contact.
	c.loop(n,Vector3.UP*.15953,Vector2(.01956,.01956),Vector2(.00033,.00016),"tin",40,6)
	c.loop(n,Vector3.UP*.15964,Vector2(.02261,.02261),Vector2(.00029,.00012),"tin_dark",40,6)
	c.loop(n,flange*Vector3(0,.15954,.011),Vector2(.00932,.00791),Vector2(.00019,.00013),"tin",30,6,flange)
	c.turned(n,Vector3.ZERO,[Vector2(.00148,.16236),Vector2(.00153,.16254),Vector2(.0013,.16264),
		Vector2(.001,.16267),Vector2(.00059,.16241),Vector2(0,.16238)],"tin",16)
	# Roll the edge of the pull tab. It stays one rigid object while
	# rotating about the rivet, so the index fingertip never slides.
	for s in [-1,1]:
		var edge:=[Vector3(.0036*s,.00047,.0056),Vector3(.0044*s,.0006,.0028),
			Vector3(.0051*s,.00062,.0002),Vector3(.0049*s,.00065,-.0046),Vector3(.0044*s,.00058,-.006)]
		c.tube(cap,edge,.00034,"tin",6,[],false)
	c.loop(cap,Vector3(0,.00107,-.0103),Vector2(.00513,.00607),Vector2(.00042,.00019),"tin",20,6)
	# A shallow crease on the opposite side of the lever makes room
	# under it for a fingernail.
	for side:float in [-1.,1.]:
		var loop:=[]
		for j in 17:
			var a:=.024+float(j)*.113
			loop.append(flange*Vector3(.01035*sin(a)*side,.15956,-.0103-.00754*cos(a)))
		c.tube(n,loop,.00017,"tin",5,[],false)

static func _dew(c:Craft,n:Node3D,radius:float,lo:float,hi:float,pattern:int):
	var rng:=RandomNumberGenerator.new()
	rng.seed=pattern
	for i in 33:
		var angle:=rng.randf_range(-2.2,2.2)
		if absf(angle)<.8:
			continue
		var b:=Basis(Vector3.UP,angle)
		var r:=rng.randf_range(.0004,.00125)
		c.egg(n,b*Vector3(0,rng.randf_range(lo,hi),radius),Vector3(r,r*1.35,r*.61),"glass_bead",6,4,b)
