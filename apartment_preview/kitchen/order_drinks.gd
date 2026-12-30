extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const Drinks=preload("res://apartment_preview/kitchen/drinks.gd")
const Print=preload("res://apartment_preview/kitchen/print.gd")
const Paper=preload("res://apartment_preview/kitchen/paper.gd")
static var palettes:Dictionary={}
static var common:Dictionary={}

static func _lager(dark:bool) -> String:
	var blue:="113471" if dark else "91211c"
	var paper:="dfe9fe" if dark else "ffdb89"
	var title:="БАЛТИКА" if dark else "ЖИГУЛЕВСКОЕ"
	var s:='<svg width="1024" height="648" xmlns="http://www.w3.org/2000/svg">'
	s+='<rect width="1024" height="648" fill="#'+paper+'"/>'
	s+='<path d="M0 0H1024V172Q512 96 0 172ZM0 481Q512 538 1024 481V648H0Z" fill="#'+blue+'"/>'
	for y in [23,34,601,613]:
		s+='<path d="M0 %dH1024" stroke="#dcaa55" stroke-width="4"/>'%y
	s+='<ellipse cx="512" cy="158" rx="98" ry="104" fill="#'+blue+'" stroke="#da9c46" stroke-width="9"/>'
	if dark:
		s+=Drinks.word("3",465,91,94,117,"#ffffff")
		for i in 3:
			s+='<path d="M385 %d q35 -26 67 0t64 0t64 0t62 0" fill="none" stroke="#214c99" stroke-width="9"/>'%(410+i*23)
	else:
		for i in 9:
			s+='<path d="M512 217V105m0 %d l-29 -22m29 22l29 -22" fill="none" stroke="#fbd664" stroke-width="7"/>'%(i*11)
	s+=Print.ink(title,317,284,390,64,blue,1.8,-1.,2.)
	s+=Print.ink("СВЕТЛОЕ",415,368,194,20,blue,1.45)
	s+=Drinks.word("450 ML",450,551,124,21,"#fff4d1")
	for i in 20:
		s+='<path d="M58 %d h%d M820 %d h%d" stroke="#%s" stroke-width="3"/>'%[202+i*10,107+i*57%70,202+i*10,112+i*68%55,blue]
	return s+"</svg>"

static func _variant(c:Craft,id:String):
	if id=="cherry":
		var label:=Drinks.garage_label(true).replace("ffdb6a","bd2348").replace("121e34","320d25").replace("ffec96","ffe5d4")
		c.svg("garage_label",label,.45,.04,true)
		c.svg("garage_neck",Drinks.neck_label(true).replace("ffdb6a","dc3451"),.42,.04,true)
		c.swatch("lemonade","571026",.18)
		c.swatch("honey_base","48172bb2",.23,.09)
		c.swatch("cap_gold","e63257",.24,.32)
		c.swatch("twist_cap","4a0f26",.28,.45)
	elif id in ["baltika","zhiguli"]:
		c.svg("flash_wrap",_lager(id=="baltika"),.34,.28)
		c.swatch("tin_blue","ceb279",.28,.4)
	elif id in ["orange","berry","ice"]:
		var hues:Array={"orange":["ff6917","ffad17","fff2b0","791a0b","49130a","ffcea2"],
			"berry":["df1b51","fd493c","ffc1cc","59153d","300f27","ff8a86"],
			"ice":["2fbbba","6fe8cf","e1fff4","11798a","11576b","96fff4"]}[id]
		var art:=Drinks.flash_label({"orange":"ORANGE","berry":"BERRY","ice":"ICE"}[id])
		var base:=["087bd9","23cbef","b9f1fb","213656","101829","69deff"]
		for i in base.size(): art=art.replace(base[i],hues[i])
		art=art.replace("182544",hues[3]).replace("2f5492",hues[0]).replace("0596da",hues[0]).replace("4686c3",hues[1])
		c.svg("flash_wrap",art,.32,.22)
		c.swatch("tin_blue",hues[3],.3,.27)

static func build(c:Craft,n:Node3D,id:String):
	if common.is_empty():
		var ink:=Craft.new()
		Drinks.inks(ink)
		Paper.bake(ink)
		ink.swatch("butter","fff3c9")
		common=ink.materials
	if not palettes.has(id):
		var palette:=Craft.new()
		palette.materials=common.duplicate()
		_variant(palette,id)
		palettes[id]=palette.materials
	c.materials.merge(palettes[id],true)
	var bottle:=id in ["beer","cherry","wine"]
	var parts:=Drinks.garage(c,n) if bottle else Drinks.flash(c,n,true,id=="ultra")
	parts.cap_home=parts.cap.transform
	n.set_meta("beverage",parts)
