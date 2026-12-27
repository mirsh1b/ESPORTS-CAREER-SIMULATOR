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

static func refresh(apartment:Node,career:Dictionary) -> void:
	var mount:=apartment.find_child("VoltHonors",true,false) as Node3D
	if not mount:return
	var data:=snapshot(career)
	if mount.get_meta("record",{})==data:return
	mount.set_meta("record",data)
	for child in mount.get_children():child.free()
	var art:=new()
	art.record=data
	art.assemble(mount,Surfaces.new(),"CareerDisplay",471)

func populate() -> void:
	if not record.tag.is_empty():_jersey(record.tag,record.nick)
	var n:int=record.wins.size()
	if not n:return
	_spot(Vector3(-.442,1.92,.449))
	var width:=maxf(.38,.203*n+.04)
	var origin:=Vector3(-.804+width*.5,1.552,.129)
	box(origin,Vector3(width,.027,.194),"metal",INK,.005)
	box(origin+FRONT*.097,Vector3(width-.012,.003,.001),"enamel",Color("d4ff16"))
	for i in n:
		_cup(origin+RIGHT*((i-(n-1)*.5)*.203)+UP*.014,record.wins[i])
	if record.total>SLOTS:
		_print(origin+Vector3(0,-.038,.004),"ТИТУЛОВ   %d"%record.total,.35,.026)

func _spot(pos:Vector3) -> void:
	var lamp:=OmniLight3D.new()
	lamp.light_color=Color("fff3dc")
	lamp.position=pos
	lamp.light_energy=.78
	lamp.omni_range=.72
	lamp.omni_attenuation=.9
	lamp.light_specular=.62
	root.add_child(lamp)

func _cup(p:Vector3,win:Dictionary) -> void:
	var gold:=Color("ffbf51") if win.pro else Color("c5d5e0")
	box(p+UP*.019,Vector3(.128,.038,.102),"case_powder",INK,.005)
	box(p+UP*.037,Vector3(.13,.004,.106),"enamel",gold,.001)
	lathe(p,[Vector2(.046,.039),Vector2(.044,.045),Vector2(.021,.052),Vector2(.011,.071),
		Vector2(.012,.099),Vector2(.037,.117),Vector2(.054,.148),Vector2(.064,.196),
		Vector2(.067,.211),Vector2(.061,.211),Vector2(.051,.155),Vector2(.026,.126),
		Vector2(0,.122)],"metal",gold,40)
	ring(p+UP*.21,UP,.065,.003,"enamel",gold,44,8)
	for s:float in [-1.,1.]:
		tube([p+Vector3(s*.056,.19,0),p+Vector3(s*.087,.192,0),
			p+Vector3(s*.079,.151,0),p+Vector3(s*.039,.124,0)],.005,"metal",gold,9,6)
	if not win.name.is_empty():_print(p+Vector3(0,.019,.052),win.name,.117,.013)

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
	var origin:=Vector3(.593,1.591,.054)
	var accent:=Kits.accent(tag)
	var cloth:=Color("34353a")
	box(origin,Vector3(.446,.511,.041),"metal",Color("35363a"),.008)
	box(origin+FRONT*.021,Vector3(.431,.496,.006),"rubber",Color("5d5952"),.002)
	for side:float in [-1.,1.]:
		box(origin+Vector3(.215*side,0,.026),Vector3(.004,.50,.006),"metal",accent,.001)
		box(origin+Vector3(0,.248*side,.026),Vector3(.432,.004,.006),"metal",accent,.001)
	_spot(origin+Vector3(0,.204,.31))
	push(origin+FRONT*.031)
	for s:float in [-1.,1.]:
		push(Vector3(s*.137,.104,0),Basis(FRONT,s*.47))
		box(Vector3.ZERO,Vector3(.097,.138,.011),"seat_nappa",cloth,.004)
		box(UP*.062,Vector3(.095,.012,.013),"enamel",accent,.002)
		box(-UP*.056,Vector3(.096,.008,.013),"enamel",accent,.001)
		pop()
	var fabric:=PackedVector3Array()
	for j in 35:
		var y:=j/34.
		for i in 41:
			var x:=i/20.-1.
			var fold:=.0026*sin(19.*x+y*2.)*smoothstep(.2,.82,absf(x))
			var hem:=.182-y*.363-.017*pow(absf(x),2.)*(1.-y)
			fabric.append(Vector3(x*(.122-.01*sin(y*PI)),hem,.008+fold))
	drape(fabric,41,"seat_nappa",cloth)
	box(Vector3(0,-.17,.009),Vector3(.235,.004,.002),"enamel",accent)
	for s:float in [-1.,1.]:
		box(Vector3(s*.109,-.046,.011),Vector3(.008,.257,.002),"enamel",accent,.001)
		box(Vector3(s*.084,.168,.011),Vector3(.071,.011,.002),"enamel",accent,.001)
	ellipsoid(UP*.181+FRONT*.009,Vector3(.053,.025,.002),"rubber",INK,36,12)
	ellipsoid(UP*.181+FRONT*.011,Vector3(.047,.018,.002),"enamel",accent,36,12)
	pop()
	_print(origin+Vector3(0,.105,.046),nick,.219,.044)
	_print(origin+Vector3(0,-.128,.044),Clubs.club_display_name(tag),.197,.021)
	var crest:=Sprite3D.new()
	crest.texture=Crests.crest(tag,Art.logo(tag))
	crest.pixel_size=.123/maxi(crest.texture.get_width(),crest.texture.get_height())
	crest.position=origin+Vector3(0,-.016,.046)
	crest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(crest)
