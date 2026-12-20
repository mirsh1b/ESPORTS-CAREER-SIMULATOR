## Table by the kitchen window. Local +Z points into the room, +X toward
## the window; the plates and print use the same metre-scale coordinates.
extends RefCounted

const Craft=preload("res://apartment_preview/kitchen/craft.gd")
const W=preload("res://apartment_preview/kitchen/wares.gd")
const Weather=preload("res://apartment_preview/kitchen/patina.gd")
const Print=preload("res://apartment_preview/kitchen/print.gd")

var c:Craft
var n:Node3D
const TOP:=.746
const HORIZONTAL:=Basis(Vector3(1.,0.,0.),Vector3(0.,0.,-1.),Vector3(0.,1.,0.))

func build(parent:Node3D,craft:Craft):
	c=craft
	n=c.part(parent,"Breakfast",Vector3(4.01,0,.92),PI*.5)
	c.collider(n,Vector3(0,.37,.277),Vector3(.948,.744,.511),"Table")
	_texture()
	_table()
	_stool(-.412,.296,-.143)
	_stool(.399,.319,.115)
	_breakfast()
	_radio()
	_clock()
	_almanac()
	_finished_table()

func _texture():
	c.swatch("toast","be853e",.81)
	c.swatch("porous","d6ae6e",.78)
	c.swatch("pulp","e5c886",.84)
	c.swatch("cream_cheese","ddba59",.62)
	c.swatch("paper_fold","bebba1",.85)
	c.swatch("sagechair","63775c",.58)
	c.swatch("oak_dark","6f4224",.68)
	c.swatch("clock","ede0bb",.56)
	c.swatch("clockred","a43d23",.36)
	c.swatch("dials","5a432f",.59)
	c.swatch("thread","dcd2ae",.86)
	# Faded oilcloth runner, including little breaks in the weave.
	var s:="""<svg width="512" height="864" xmlns="http://www.w3.org/2000/svg">
	<rect x="0" y="0" width="512" height="864" fill="#dbcea9"/>"""
	for i in 12:
		s+='<path d="M%d 0V864" fill="none" stroke="#ae4e36" stroke-opacity=".38" stroke-width="24"/>'%[i*48-10]
		s+='<path d="M%d 0V864" fill="none" stroke="#96432b" stroke-width="2"/>'%[i*48+9]
	for i in 20:
		s+='<path d="M0 %dH512" fill="none" stroke="#b04631" stroke-opacity=".39" stroke-width="24"/>'%[i*48]
		s+='<path d="M0 %dH512" fill="none" stroke="#81371e" stroke-width="2"/>'%[i*48+18]
	for i in 164:
		s+='<path d="M%d 0V864M0 %dH512" stroke="#f8efda" stroke-opacity=".17" stroke-width="1"/>'%[i*4,i*6]
	s+='<path d="M8 0V864M504 0V864M0 846H512M0 832H512" stroke="#aa5039" stroke-width="5"/>'
	s+='</svg>'
	var mat:=c.svg("checker",s,.62)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	c.svg("scores",_paper(),.86)
	c.svg("date",_calendar(),.84)
	c.svg("old_clock",_clock_face(),.63)
	c.svg("air_waves",_band(),.52)

func _paper() -> String:
	# Newspaper, small-scale body copy under a hand-cut masthead. The grid
	# and row data stay within the page even on the curled outer corner.
	var s:="""<svg width="736" height="1030" xmlns="http://www.w3.org/2000/svg">
	<rect width="736" height="1030" fill="#ded7bf"/>
	<path d="M32 46H704 M32 155H704 M32 194H704 M32 971H704" stroke="#383f3d" stroke-width="5"/>
	<path d="M32 22H704 M31 966H704" stroke="#384143" stroke-width="2"/>
	<path d="M33 251H395V453H33Z" fill="#777d76"/>
	<path d="M46 441 93 284H319L382 441ZM168 441 191 284M66 353H351M167 349H236" fill="none" stroke="#d7d0b1" stroke-width="5"/>
	<ellipse cx="198" cy="353" rx="39" ry="24" fill="none" stroke="#d7d0b1" stroke-width="5"/>"""
	s+=Print.ink("СПОРТ",43.,66.,334.,68.,"343d40",2.5,-8.)
	s+=Print.ink("ЗА НЕДЕЛЮ",410.,82.,272.,38.,"963b2b",1.9,-6.)
	s+=Print.ink("МАТЧИ   •   ТУРНИРЫ   •   ИТОГИ",54.,166.,565.,17.,"384446")
	s+=Print.ink("ТАБЛИЦА ЛИГИ",433.,220.,249.,26.,"474539",2.)
	s+=Print.ink("ПОСЛЕ ФИНАЛА",42.,218.,282.,23.,"414540",2.)
	for i in 13:
		var y:=263+i*16
		s+='<path d="M424 %dH700" stroke="#5d655b" stroke-width="2"/>'%y
		s+=Print.ink(str(i+1),430.,y+4.,11. if i<9 else 22.,9.,"43453e",1.3)
		s+='<path d="M463 %d h%d" stroke="#5d655b" stroke-width="5"/>'%[y+8,78+i*17%52]
		for j in 3:
			s+=Print.ink(str(38-i*2+j*3),592.+38.*j,y+4.,22.,9.,"474b46",1.25)
	for col in 3:
		for i in 35:
			var x:=33+col*229
			var y:=493+i*13
			var length:=184+(14*i+col*21)%28
			if i%8==7:
				length-=41
			s+='<path d="M%d %d h%d" fill="none" stroke="#6b6b5b" stroke-width="5" stroke-dasharray="17 4 25 4 9 3 21 5"/>'%[x,y,length]
	s+='<path d="M32 518H704" stroke="#8c896d" opacity=".3" stroke-width="3"/>'
	return s+"</svg>"

func _clock_face() -> String:
	var s:="""<svg width="512" height="512" xmlns="http://www.w3.org/2000/svg">
	<circle cx="256" cy="256" r="254" fill="#efdfbc"/>"""
	for i in 60:
		var width:=5 if i%5==0 else 2
		s+='<path transform="rotate(%d 256 256)" d="M256 12V%d" stroke="#423428" stroke-width="%d"/>'%[i*6,39 if i%5==0 else 23,width]
	for h in range(1,13):
		var angle:=h*TAU/12.
		var w:=55. if h>=10 else 30.
		s+=Print.ink(str(h),256.+sin(angle)*179.-w*.5,235.-cos(angle)*179.,w,42.,"413528",1.52)
	s+=Print.ink("ВЕСНА",209.,152.,94.,16.,"8c6543",1.25,-8.)
	s+=Print.ink("КВАРЦ",220.,343.,72.,11.,"947046",1.1)
	return s+"</svg>"

func _band() -> String:
	var s:="""<svg width="580" height="103" xmlns="http://www.w3.org/2000/svg">
	<rect width="580" height="103" fill="#5a4833"/>
	<path d="M0 26H580 M0 82H580" stroke="#e8c585" stroke-width="3"/>"""
	for i in 80:
		s+='<path d="M%d 79V%d" stroke="#cdb279" stroke-width="2"/>'%[8+7*i,60 if i%10 else 49]
	for i in 8:
		s+=Print.ink(str(91+i*2),12.+69.*i,31.,32.,15.,"e8d1a0",1.4)
	s+='<path d="M189 4V99" stroke="#ec6545" stroke-width="6"/>'
	return s+"</svg>"

func _calendar() -> String:
	var s:="""<svg width="420" height="546" xmlns="http://www.w3.org/2000/svg">
	<rect width="420" height="546" fill="#e1d8bd"/>
	<path d="M0 0H420V240H0Z" fill="#88a4a5"/>
	<circle cx="276" cy="70" r="39" fill="#f3cf92"/>
	<path d="M0 121 103 76 177 115 274 80 350 125 420 67V198H0Z" fill="#668585"/>
	<path d="M0 161Q93 117 202 141T420 121V249H0Z" fill="#d2c19a"/>
	<path d="M219 140 332 140 320 105 232 105Z" fill="#7f5038"/>
	<path d="M234 139H321V181H234Z" fill="#ab774c"/>
	<path d="M246 150H261V167H246ZM279 150H302V167H279Z" fill="#f6d891"/>
	<path d="M0 209Q180 140 420 208V254H0Z" fill="#e8e2ce"/>"""
	for i in 8:
		var px:float=28.+43.*i
		if px>230.:
			px+=82.
		var t:float=36.+43.*sin(.75*i)
		s+='<path transform="translate(%f %f)" d="M0 10 -25 101 -12 96 -39 143 -25 141 -46 182H41L18 141 31 146 12 96 24 96Z" fill="#3b5d54"/>'%[px,t]
	s+=Print.ink("ЯНВАРЬ",23.,269.,176.,27.,"3a4b41",1.62)
	s+=Print.ink("2027",294.,269.,95.,27.,"954431",1.62)
	for i in 31:
		var cell:=i+4
		var col:=cell%7
		var row:=floori(cell/7.)
		s+=Print.ink(str(i+1),34.+col*55.,322.+row*36.,27. if i>=9 else 13.,21.,"943622" if col>=5 else "544737",1.57)
	s+='<path d="M14 303H403 M14 508H403" stroke="#86744e" stroke-width="2"/>'
	return s+"</svg>"

func _table():
	for x in [-.421,.421]:
		for z in [.08,.478]:
			c.box(n,Vector3(x,.357,z),Vector3(.052,.705,.052),"oak",.004)
			c.box(n,Vector3(x,.016,z),Vector3(.054,.029,.054),"oak_dark",.003)
			c.box(n,Vector3(x,.532,z),Vector3(.054,.014,.054),"cherry",.004)
		c.box(n,Vector3(x,.665,.278),Vector3(.029,.086,.40),"oak",.003)
	for z in [.082,.47]:
		c.box(n,Vector3(0,.665,z),Vector3(.84,.088,.026),"oak",.003)
	c.box(n,Vector3(0,.727,.275),Vector3(.96,.038,.516),"birch",.007)
	c.box(n,Vector3(0,.729,.532),Vector3(.949,.012,.006),"cherry",.002)
	c.box(n,Vector3(0,.661,.488),Vector3(.543,.073,.018),"cherry",.004)
	c.rod(n,Vector3(0,.657,.493),Vector3(0,.657,.512),.01,"brass",10)
	c.egg(n,Vector3(0,.657,.513),Vector3(.019,.019,.012),"oak_dark",12,6)
	# Uneven hems and rounded drop over the edge rather than a flat board.
	const LEFT:=-.416
	const WIDTH:=.418
	const COUNT:=36
	for i in COUNT:
		var u:=float(i)/COUNT
		var v:=float(i+1)/COUNT
		var x1:=LEFT+WIDTH*u
		var x2:=LEFT+WIDTH*v
		var a:=.0026*sin(29.*u)+.0023*cos(18.*u)
		var b:=.0026*sin(29.*v)+.0023*cos(18.*v)
		var q1:=Vector3(x1,TOP+.0015,.527)
		var q2:=Vector3(x2,TOP+.0015,.527)
		var r1:=Vector3(x1,TOP-.008,.536)
		var r2:=Vector3(x2,TOP-.008,.536)
		c.quad(n,q1,q2,Vector3(x2,TOP+.0015,.022),Vector3(x1,TOP+.0015,.022),"checker",Rect2(u,0,v-u,.71))
		c.quad(n,r1,r2,q2,q1,"checker",Rect2(u,.71,v-u,.023))
		var low1:=Vector3(x1,TOP-.174+a*1.6,.544+a*1.87)
		var low2:=Vector3(x2,TOP-.174+b*1.6,.544+b*1.87)
		c.quad(n,low1,low2,r2,r1,"checker",Rect2(u,.733,v-u,.267))
		c.rod(n,low1,low2,.0012,"thread",5)

func _stool(x:float,z:float,yaw:float):
	var top:=Vector3(x,.429,z)
	var rot:=Basis(Vector3.UP,yaw)
	for sx in [-1,1]:
		for sz in [-1,1]:
			var foot:=Vector3(x,0,z)+rot*Vector3(sx*.121,0,sz*.121)
			var end:=top+rot*Vector3(sx*.10,-.013,sz*.10)
			c.rod(n,foot+Vector3(0,.015,0),end,.013,"oak",10,.019)
			c.cyl(n,foot+Vector3(0,.012,0),.0145,.024,"rubber",8)
		c.rod(n,top+rot*Vector3(sx*.115,-.299,-.113),top+rot*Vector3(sx*.115,-.299,.113),.009,"cherry",8)
		c.rod(n,top+rot*Vector3(-.114,-.244,sx*.112),top+rot*Vector3(.114,-.244,sx*.112),.009,"cherry",8)
	c.box(n,top,Vector3(.299,.028,.299),"oak_dark",.009,rot)
	c.box(n,top+Vector3(0,.019,0),Vector3(.304,.03,.304),"sagechair",.014,rot,2)
	c.box(n,top+Vector3(0,.016,0),Vector3(.306,.006,.306),"moss",.003,rot)
	c.collider(n,Vector3(x,.217,z),Vector3(.311,.444,.311),"Stool")

func _slice(at:Vector3,rot:Basis,cheese:bool):
	# Tin loaf with rounded shoulders and a shallow crease below its crown.
	# The cut face and outer crust meet; no rectangular overlays.
	var shape:=[
		Vector2(-31,46),Vector2(-16,47),Vector2(5,47),Vector2(29,46),
		Vector2(38,45),Vector2(41,42),Vector2(42,35),Vector2(42,11),
		Vector2(42,-5),Vector2(41,-17),Vector2(42,-21),Vector2(45,-23),
		Vector2(46,-29),Vector2(45,-34),Vector2(42,-39),Vector2(36,-43),
		Vector2(19,-47),Vector2(0,-48),Vector2(-16,-47),Vector2(-30,-45),
		Vector2(-40,-41),Vector2(-45,-35),Vector2(-46,-29),Vector2(-45,-23),
		Vector2(-42,-20),Vector2(-41,-18),Vector2(-41,8),Vector2(-42,32),
		Vector2(-41,40),Vector2(-37,44)]
	var previous:=PackedVector3Array()
	var centers:=[-.0094,-.007,.0065,.009,.00995]
	var sizes:=[.945,1.,1.,.959,.913]
	for i in centers.size():
		var layer:=PackedVector3Array()
		for j in shape.size():
			var q:Vector2=shape[j]*(sizes[i]*.001)
			var height:float=centers[i]+.00028*sin(j*4.68+i*.23)
			layer.append(at+rot*Vector3(q.x,height,q.y))
		for j in layer.size():
			var k:=(j+1)%layer.size()
			if i==0:
				c.triangle(n,layer[k],layer[j],at-rot.y*.0094,"pulp")
			else:
				c.quad(n,previous[j],previous[k],layer[k],layer[j],"toast")
			if i==centers.size()-1:
				c.triangle(n,layer[j],layer[k],at+rot.y*.0102,"pulp")
		previous=layer
	if cheese:
		var spin:=rot*Basis(Vector3.UP,-.14)
		var slice_at:=at+rot*Vector3(.002,.012,.003)
		c.box(n,slice_at,Vector3(.074,.004,.072),"cream_cheese",.0011,spin)
		for i in 6:
			var spot:=spin*Vector3(sin(1.7*i)*.028,.002,cos(1.11*i)*.027)
			var r:=.0016+.0011*sin(i*3.67)
			c.egg(n,slice_at+spot,Vector3(r,.00013,r*.79),"porous",8,4,spin)
	else:
		for j in 34:
			var crumb:=rot*Vector3(.034*sin(4.57*j),.01008,.039*cos(2.94*j))
			var r:=.0014+.00071*sin(j*3.6)
			c.egg(n,at+crumb,Vector3(r,.00032,r*1.25),"porous",6,4,rot)

func _breakfast():
	var p:=Vector3(-.22,TOP+.002,.321)
	W.plate(c,n,p,.112,"dark_blue")
	# The upper slice rests on both the plate edge and the other slice.
	for i in 2:
		var s:=1 if i==0 else -1
		var at:=p+Vector3(.037*s,.025+.0115*i,-.003*i)
		var rot:=Basis(Vector3.BACK,.13)*Basis(Vector3.UP,.24*s)
		_slice(at,rot,i==1)
	var mug:=Vector3(-.077,TOP+.002,.173)
	W.cup(c,n,mug,"glaze","fadedblue",.81,true)
	W.spoon(c,n,Vector3(-.082,TOP+.002,.365),-.085)
	# Old porcelain sugar bowl with a coloured band under the lip.
	var pot:=Vector3(-.255,TOP+.002,.13)
	W.shade(c,n,pot,.149,.154)
	c.turned(n,pot,[Vector2(.043,.001),Vector2(.051,.014),Vector2(.052,.062),Vector2(.050,.067),Vector2(.046,.074),Vector2(.043,.077),Vector2(0,.075)],"bone",26,{3:"berry"})
	c.turned(n,pot,[Vector2(.046,.075),Vector2(.046,.081),Vector2(.025,.092),Vector2(0,.095)],"glaze",26)
	c.egg(n,pot+Vector3(0,.101,0),Vector3(.012,.009,.012),"fadedblue",11,5)
	for i in 13:
		var x:float=-.34+sin(7.23*i)*.044
		var z:float=.345+cos(4.08*i)*.074
		if x>-.315 and z<.393:
			continue
		c.egg(n,Vector3(x,TOP+.0036,z),Vector3(.0018,.0016,.0032),"toast",6,4)
	# A folded sports paper with the top sheet coming away at a corner.
	var sheet:=Vector3(.216,TOP+.004,.312)
	var r:=Basis(Vector3.UP,-.138)
	# The sheet centre is 4 mm high; contact belongs on the tabletop.
	Weather.soft(c,n,Vector3(sheet.x,TOP+.00048,sheet.z),.328,.388,r*HORIZONTAL)
	c.box(n,sheet,Vector3(.262,.006,.355),"paper_fold",.001,r)
	c.box(n,sheet+Vector3(.002,.003,.001),Vector3(.26,.002,.354),"newspaper",0.,r*Basis(Vector3.UP,.04))
	c.card(n,sheet+Vector3(0,.005,0),Vector2(.254,.349),"scores",r*HORIZONTAL)
	var pencil:=Vector3(.374,TOP+.005,.284)
	var axis:=Basis(Vector3.UP,-.26).z
	c.rod(n,pencil-axis*.083,pencil+axis*.075,.0047,"mustard",6)
	c.rod(n,pencil+axis*.075,pencil+axis*.088,.0047,"birch",7,.00072)
	c.rod(n,pencil+axis*.086,pencil+axis*.09,.0013,"ink",7,.0002)
	c.rod(n,pencil-axis*.079,pencil-axis*.09,.0047,"nickel",9)
	c.rod(n,pencil-axis*.089,pencil-axis*.097,.0046,"salmon",8)

func _radio():
	# Kitchen radio under a scratched wooden shelf.
	var p:=Vector3(-.27,1.089,.117)
	for s in [-1,1]:
		var a:=p+Vector3(.167*s,-.073,-.055)
		c.box(n,a,Vector3(.019,.144,.024),"patina",.003)
		c.rod(n,a+Vector3(0,-.055,0),a+Vector3(0,.05,.093),.009,"patina",8)
	c.box(n,p,Vector3(.458,.022,.186),"cherry",.006)
	var case_at:=p+Vector3(0,.101,-.008)
	c.box(n,case_at,Vector3(.337,.17,.098),"oak",.011)
	c.box(n,case_at+Vector3(0,.0,.051),Vector3(.322,.15,.007),"dials",.003)
	c.box(n,case_at+Vector3(-.045,0,.055),Vector3(.213,.13,.006),"oat",.002)
	for i in 19:
		c.box(n,case_at+Vector3(-.044,-.059+.0065*i,.059),Vector3(.2,.0027,.002),"dials")
	c.card(n,case_at+Vector3(-.043,.038,.061),Vector2(.201,.036),"air_waves")
	for y in [-.03,.032]:
		c.rod(n,case_at+Vector3(.115,y,.054),case_at+Vector3(.115,y,.075),.024,"butter",16)
		c.rod(n,case_at+Vector3(.115,y,.075),case_at+Vector3(.115,y,.078),.019,"brass",16)
		c.box(n,case_at+Vector3(.115,y+.012,.079),Vector3(.003,.012,.001),"join")
	var tip:=case_at+Vector3(.178,.461,-.035)
	c.rod(n,case_at+Vector3(-.122,.087,-.034),tip,.0027,"nickel",7,.001)
	c.egg(n,tip,Vector3.ONE*.006,"iron",8,5)

func _clock():
	var p:=Vector3(.242,1.866,.035)
	c.rod(n,p-Vector3(0,0,.034),p+Vector3(0,0,.021),.157,"wine",40)
	c.rod(n,p+Vector3(0,0,.019),p+Vector3(0,0,.027),.15,"brass",40)
	c.rod(n,p+Vector3(0,0,.024),p+Vector3(0,0,.031),.14,"clock",40)
	var material:StandardMaterial3D=c.materials["old_clock"]
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold=.4
	c.card(n,p+Vector3(0,0,.032),Vector2(.281,.281),"old_clock")
	for hand in [[4.45*TAU/12.,.076,.011,"dials"],[27.*TAU/60.,.111,.007,"dials"],[14.*TAU/60.,.115,.003,"clockred"]]:
		var rot:=Basis(Vector3.BACK,-hand[0])
		var length:float=hand[1]
		c.box(n,p+rot*Vector3(0,length*.5-.007,.036),Vector3(hand[2],length,.002),hand[3],0.,rot)
	c.rod(n,p+Vector3(0,0,.037),p+Vector3(0,0,.042),.009,"brass",11)

func _almanac():
	var p:=Vector3(-.231,1.892,.015)
	c.box(n,p,Vector3(.262,.341,.015),"paper_fold",.003)
	c.card(n,p+Vector3(0,0,.009),Vector2(.257,.338),"date")
	c.box(n,p+Vector3(0,.169,.01),Vector3(.266,.012,.008),"ink",.002)
	c.rod(n,p+Vector3(-.067,.169,.009),p+Vector3(0,.211,0),.0014,"ink",5)
	c.rod(n,p+Vector3(.067,.169,.009),p+Vector3(0,.211,0),.0014,"ink",5)
	c.rod(n,p+Vector3(0,.211,-.014),p+Vector3(0,.211,.006),.004,"patina",8)

func _finished_table():
	Weather.wear(c,n,Vector3(.346,.731,.5357),.199,.017)
	Weather.wear(c,n,Vector3(.102,.739,.5329),.121,.012)
	Weather.soft(c,n,Vector3(0,.657,.4975),.084,.055)
	Weather.edge(c,n,Vector3(0,.675,.4976),.519,.041)
	for x in [-.421,.421]:
		for z in [.08,.478]:
			W.shade(c,n,Vector3(x,.00015,z),.136,.129)
		Weather.wear(c,n,Vector3(x,.114,.5046),.114,.042,Basis(Vector3.BACK,PI*.5))
	for j in 17:
		var at:=Vector3(-.206+.134*cos(j*1.17),TOP+.00272,.31+.108*sin(j*.91))
		var r:=.0011+.0017*absf(sin(.823*j))
		c.egg(n,at,Vector3(r*1.41,r*.69,r),"porous" if j%3!=0 else "toast",5,3,Basis(Vector3.UP,j*.64))
	# Disturbed tea ring on the exposed edge of the laminate.
	c.lathe(n,Vector3(.398,TOP+.00025,.439),[Vector2(.034,0),Vector2(.031,0)],"oat",22,Basis(Vector3.UP,.27),3.7)
	c.lathe(n,Vector3(.4,TOP+.00026,.44),[Vector2(.035,0),Vector2(.034,0)],"wither",8,Basis(Vector3.UP,1.48),.82)
	c.lathe(n,Vector3(.398,TOP+.00027,.439),[Vector2(.035,0),Vector2(.0338,0)],"oat",11,Basis(Vector3.UP,2.77),1.)
	W.shade(c,n,Vector3(-.27,1.1,.111),.414,.17)
	Weather.edge(c,n,Vector3(-.268,1.125,.1676),.321,.025,Basis(Vector3.BACK,PI))
	for y in [1.157,1.223]:
		Weather.soft(c,n,Vector3(-.155,y,.1642),.072,.068)
	Weather.wear(c,n,Vector3(-.167,1.09,.2106),.154,.013)
