extends "res://apartment_preview/room/kit.gd"

## Read only the player's own ledgers. A club's historic titles, bench spells,
## and the current roster say nothing about who won a previous tournament.
const Art=preload("res://scripts/visual_assets.gd")
const Crests=preload("res://scripts/hltv_teams/kit.gd")
const Clubs=preload("res://scripts/game_data.gd")
const Kits=preload("res://scripts/team_backdrops.gd")
const BOLD=preload("res://assets/career_home/inter/Inter_700Bold.ttf")
const INK:=Color("17171b")
const SLOTS:=4
var record:Dictionary

static func snapshot(c:Dictionary) -> Dictionary:
	var pro:Dictionary=c.get("pro_career",{})
	var tag:=str(pro.get("contract",{}).get("tag","")).strip_edges()
	if tag=="FREE":tag=""
	var accounts:Dictionary=c.get("faceit_accounts",{})
	var account:Dictionary=accounts.get("own",{}).get(accounts.get("active",""),{})
	var nick:=str(account.get("name",c.get("player_name",""))).strip_edges()
	var tournaments:Dictionary=c.get("tournaments",{})
	var honors:Dictionary=c.get("annual_awards",{}).get("honors",{}).get("you",{})
	# The annual ledger counts the same professional events, never add it twice.
	var titles:=maxi(int(tournaments.get("player_titles",0)),int(honors.get("titles",0)))
	var amateur:=maxi(0,int(pro.get("amateur",{}).get("titles",0)))
	var wins:Array[Dictionary]=[]
	var named:=0
	for event in tournaments.get("archive",[]):
		if named>=titles:break
		var winner:=str(event.get("champion",""))
		if winner.is_empty() or not event.get("finished",false):continue
		for series in event.get("matches",[]):
			if series.get("player_tag","")==winner:
				wins.append({"name":str(event.get("name","")),"day":int(event.get("start",0)),"pro":true})
				named+=1
				break
	var opens:=0
	for cup in pro.get("amateur_circuit",{}).get("archive",[]):
		if opens>=amateur:break
		if int(cup.get("player_prize",0))>0 and int(cup.get("champion",-1))>=0:
			wins.append({"name":str(cup.get("name","")),"day":int(cup.get("start",0)),"pro":false})
			opens+=1
	wins.sort_custom(func(a,b):return a.day>b.day)
	# Archives roll over. Retain earned cups without making up a name/date.
	if wins.size()>SLOTS:wins.resize(SLOTS)
	for i in mini(SLOTS-wins.size(),titles-named):
		wins.append({"name":"","pro":true})
	for i in mini(SLOTS-wins.size(),amateur-opens):
		wins.append({"name":"","pro":false})
	return {"tag":tag,"nick":nick if not tag.is_empty() else "","wins":wins,"total":titles+amateur}

# Mount each signature locally so it follows the swivel, desk or glass hinge.
static func _signature(apartment:Node,id:String,value:String,width:float,height:float) -> void:
	var anchor:=apartment.find_child(id,true,false) as Marker3D
	if not anchor:return
	var label:=anchor.get_node_or_null("Signature") as Label3D
	if value.is_empty():
		if label:label.free()
		return
	if label and label.text==value:return
	if not label:
		label=Label3D.new()
		label.name="Signature"
		label.font_size=96
		label.outline_size=0
		label.double_sided=false
		label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.modulate=Color("dfdce5")
		label.autowrap_mode=TextServer.AUTOWRAP_OFF
		anchor.add_child(label)
	var typeface:=FontVariation.new()
	typeface.base_font=BOLD
	typeface.set_spacing(TextServer.SPACING_GLYPH,9 if value.length()<12 else 2)
	label.font=typeface
	label.text=value
	var bounds:=typeface.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,96)
	label.pixel_size=minf(width/maxf(1.,bounds.x+12.),height/maxf(1.,bounds.y))

static func refresh(apartment:Node,career:Dictionary) -> void:
	var name:=str(career.get("player_name","")).strip_edges()
	if name.is_empty():
		var accounts:Dictionary=career.get("faceit_accounts",{})
		name=str(accounts.get("own",{}).get(accounts.get("active",""),{}).get("name","")).strip_edges()
	name=name.replace("\n"," ").replace("\r"," ").replace("\t"," ")
	_signature(apartment,"EclipseChairName",name,.099,.026)
	_signature(apartment,"EclipseDeskName",name,.158,.021)
	_signature(apartment,"EclipseCaseName",name,.113,.023)
	var mount:=apartment.find_child("VoltHonors",true,false) as Node3D
	if not mount:return
	var data:=snapshot(career)
	if mount.get_meta("record",{})==data:return
	mount.set_meta("record",data)
	# Real career memorabilia take the place of the matching shelf display.
	mount.get_node("../Blades").visible=data.wins.is_empty()
	mount.get_node("../Headsets").visible=data.tag.is_empty()
	for child in mount.get_children():child.free()
	var art:=new()
	art.record=data
	art.assemble(mount,Surfaces.new(),"CareerDisplay",471)

func populate() -> void:
	if not record.tag.is_empty():_jersey(record.tag,record.nick)
	var n:int=record.wins.size()
	if not n:return
	_spot(Vector3(-.442,1.896,.39))
	var width:=maxf(.38,.203*n+.04)
	var origin:=Vector3(-.804+width*.5,1.568,.129)
	box(origin,Vector3(width,.027,.194),"metal",INK,.005)
	box(origin+FRONT*.097,Vector3(width-.012,.003,.001),"enamel",Color("c0afff"))
	for i in n:
		_cup(origin+RIGHT*((i-(n-1)*.5)*.203)+UP*.014,record.wins[i])
	if record.total>SLOTS:
		_print(origin+Vector3(0,-.038,.004),"ТИТУЛОВ   %d"%record.total,.35,.026)

func _spot(pos:Vector3) -> void:
	var lamp:=OmniLight3D.new()
	lamp.light_color=Color("fff3dc")
	lamp.position=pos
	lamp.light_energy=.42
	lamp.omni_range=.72
	lamp.omni_attenuation=.9
	lamp.light_specular=.44
	root.add_child(lamp)

func _cup(p:Vector3,win:Dictionary) -> void:
	var gold:=Color("ffb64f") if win.pro else Color("dce5fc")
	box(p+UP*.019,Vector3(.128,.038,.102),"case_powder",INK,.005)
	box(p+UP*.037,Vector3(.13,.004,.106),"volt_metal",gold,.001)
	box(p+UP*.003,Vector3(.135,.006,.11),"metal",Color("3e3a34"),.001)
	box(p+Vector3(0,.02,.051),Vector3(.114,.026,.002),"volt_metal",gold,.001)
	box(p+Vector3(0,.02,.0522),Vector3(.107,.022,.001),"rubber",INK)
	var category:="Профи" if win.pro else "Любители"
	_print(p+Vector3(0,.02,.053),category if win.name.is_empty() else win.name,.097,.014)
	var cut:=posmod(str(win.name).hash(),2)
	if win.pro and cut==0:
		_prism(p,gold)
		return
	var height:=.244 if win.pro else .197
	var lip:=.068 if win.pro else .056
	var stem:=height*.45
	lathe(p,[Vector2(.046,.039),Vector2(.046,.043),Vector2(.036,.049),
		Vector2(.018,.055),Vector2(.012,stem-.022),Vector2(.016,stem-.011),
		Vector2(.034,stem),Vector2(lip*.8,stem+.026),Vector2(lip*.91,height-.038),
		Vector2(lip,height-.006),Vector2(lip+.002,height),Vector2(lip-.005,height),
		Vector2(lip*.79,stem+.045),Vector2(.03,stem+.01),Vector2(0,stem+.01)],
		"volt_metal",gold,48)
	ring(p+UP*height,UP,lip,.003,"volt_metal",gold,48,8)
	ring(p+UP*(height-.017),UP,lip*.98,.0016,"volt_metal",gold,48,6)
	ring(p+UP*(stem-.012),UP,.018,.003,"volt_metal",gold,32,8)
	for s:float in [-1.,1.]:
		tube([p+Vector3(s*lip*.92,height-.028,0),p+Vector3(s*.087,height-.018,0),
			p+Vector3(s*.081,height-.055,0),p+Vector3(s*.033,stem,0)],.005,"volt_metal",gold,11,6)
	for i in 12:
		var axis:=Basis(UP,TAU*i/12.)*FRONT
		tube([p+UP*stem+axis*.033,p+UP*(stem+.027)+axis*lip*.81,
			p+UP*(height-.02)+axis*lip*.97],.0014,"volt_metal",gold,6,3)

func _prism(p:Vector3,gold:Color) -> void:
	# Twisted metal blades rise from an octagonal plinth around a suspended core.
	lathe(p,[Vector2(.054,.039),Vector2(.054,.049),Vector2(.039,.062),
		Vector2(.028,.12),Vector2(.019,.15),Vector2(0,.15)],"volt_metal",gold,8)
	ellipsoid(p+UP*.174,Vector3(.041,.041,.041),"volt_metal",gold,20,12)
	for i in 8:
		push(p,Basis(UP,TAU*i/8.))
		var top:=.243 if i%2==0 else .207
		var point:=Vector3(.024,top,.078)
		var a:=Vector3(-.033,.052,.021)
		var b:=Vector3(-.012,.118,.049)
		tube([a,b,point],.007,"volt_metal",gold,6,3)
		drape([point,point+RIGHT*.006,b,b+RIGHT*.032,a,a+RIGHT*.019],2,"volt_metal",gold)
		pop()

func _print(p:Vector3,value:String,width:float,height:float) -> void:
	var label:=Label3D.new()
	label.text=value.replace("\n"," ")
	label.font=BOLD
	label.font_size=84
	label.pixel_size=minf(height/84.,width/maxf(1.,BOLD.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,84).x))
	label.position=p
	label.outline_size=0
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(label)

func _jersey(tag:String,nick:String) -> void:
	var origin:=Vector3(.593,1.759,.054)
	var accent:=Kits.accent(tag)
	var cloth:=Color("202229")
	box(origin,Vector3(.446,.511,.041),"metal",Color("35363a"),.008)
	box(origin+FRONT*.021,Vector3(.431,.496,.006),"rubber",Color("35363a"),.002)
	for side:float in [-1.,1.]:
		box(origin+Vector3(.215*side,0,.026),Vector3(.004,.50,.006),"metal",accent,.001)
		box(origin+Vector3(0,.248*side,.026),Vector3(.432,.004,.006),"metal",accent,.001)
	_spot(origin+Vector3(-.053,.21,.398))
	push(origin+FRONT*.031)
	for s:float in [-1.,1.]:
		push(Vector3(s*.135,.103,-.002),Basis(FRONT,s*.54))
		box(Vector3.ZERO,Vector3(.098,.141,.011),"seat_nappa",cloth,.004)
		box(UP*.058,Vector3(.096,.018,.014),"seat_nappa",accent,.002)
		box(UP*.036,Vector3(.096,.004,.014),"seat_nappa",accent,.001)
		box(-UP*.056,Vector3(.096,.008,.013),"enamel",accent,.001)
		pop()
	var fabric:=PackedVector3Array()
	for j in 35:
		var y:=j/34.
		for i in 41:
			var x:=i/20.-1.
			var fold:=.0034*sin(21.*x+y*3.)*smoothstep(.3,.84,absf(x))
			fold+=.0014*sin(33.*x-4.*y)*smoothstep(.2,.9,y)
			var hem:=.182-y*.37-.02*pow(absf(x),2.)*(1.-y)
			hem-=.027*sqrt(maxf(0.,1.-pow(x/.43,2.)))*pow(1.-y,4.)
			fabric.append(Vector3(x*(.122-.01*sin(y*PI)),hem,.008+fold))
	drape(fabric,41,"volt_fabric",accent)
	var collar:=PackedVector3Array()
	for i in 25:
		var a:=PI*i/24.
		collar.append(Vector3(.052*cos(a),.18-.027*sin(a),.01))
	tube(collar,.005,"seat_nappa",accent,10)
	for side:float in [-1.,1.]:
		box(Vector3(side*.214,0,.001),Vector3(.011,.493,.019),"metal",INK,.002)
		box(Vector3(0,side*.244,.001),Vector3(.425,.011,.019),"metal",INK,.002)
	pop()
	panel(origin+FRONT*.052,RIGHT*.415,-UP*.474,"volt_glass")
	_print(origin+Vector3(0,.105,.046),nick,.204,.037)
	_print(origin+Vector3(0,-.128,.044),Clubs.club_display_name(tag),.197,.021)
	var crest:=Sprite3D.new()
	crest.texture=Crests.crest(tag,Art.logo(tag))
	crest.pixel_size=.116/maxi(crest.texture.get_width(),crest.texture.get_height())
	crest.position=origin+Vector3(0,-.016,.046)
	crest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(crest)
