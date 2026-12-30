extends SceneTree

const Honors=preload("res://apartment_preview/room/volt_honors.gd")
const Store=preload("res://scripts/pc_store.gd")
const Station=preload("res://apartment_preview/tiers/high/pc/station.gd")
const CareerRoom=preload("res://apartment_preview/career_room.gd")

func _initialize() -> void:
	call_deferred("_test")

const BADGES:={"chair":["EclipseChairName",.099,.026],"desk":["EclipseDeskName",.158,.021],"case":["EclipseCaseName",.113,.023]}

func _check_names(host:Node) -> void:
	for value:String in ["i","Игрок_Тест", "W".repeat(48), "ДлинноеИмяИгрока_123456789"]:
		Honors.refresh(host,{"player_name":value})
		for spec:Array in BADGES.values():
			var anchor:=host.find_child(spec[0],true,false)
			assert(anchor and anchor.get_child_count()==1)
			var label:=anchor.get_node("Signature") as Label3D
			assert(label.text==value)
			var rect:=label.font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)*label.pixel_size
			assert(rect.x<=spec[1]+.00001 and rect.y<=spec[2]+.00001)
	Honors.refresh(host,{"faceit_accounts":{"active":"main","own":{"main":{"name":"Игрок"}}}})
	for spec:Array in BADGES.values():
		assert(host.find_child(spec[0],true,false).get_node("Signature").text=="Игрок")
	Honors.refresh(host,{})
	for spec:Array in BADGES.values():
		assert(host.find_child(spec[0],true,false).get_child_count()==0)

func _check_separate_upgrades() -> void:
	for item:String in BADGES:
		var host:=Node3D.new()
		root.add_child(host)
		var gear:={"desk":1,"chair":1,"case":1,"monitor":1}
		gear[item]=4
		host.set_meta("pc_setup",gear)
		var station:=Station.new()
		host.add_child(station)
		Honors.refresh(host,{"player_name":"Player"})
		for key:String in BADGES:
			var anchor:=host.find_child(BADGES[key][0],true,false)
			assert(is_instance_valid(anchor)==(key==item))
			if anchor:assert(anchor.get_node("Signature").text=="Player")
		assert(is_instance_valid(station._pc.remote)==(item=="desk"))
		host.free()

func _test() -> void:
	create_timer(45.).timeout.connect(func():quit(1))
	var c:={"player_name":"Player","pro_career":{"contract":{"tag":"NVP"}},
		"tournaments":{"player_titles":0,"archive":[
			{"champion":"NVP","finished":true,"name":"Bench","matches":[{"player_tag":""}]},
			{"champion":"LBC","finished":true,"name":"Loss","matches":[{"player_tag":"NVP"}]}]}}
	var before:=c.duplicate(true)
	assert(Honors.snapshot(c).wins.is_empty())
	assert(before==c)
	c.tournaments.archive.push_front({"champion":"LBC","name":"Pro","finished":true,"start":15,
		"matches":[{"player_tag":"LBC"},{"player_tag":"LBC"}]})
	c.tournaments.player_titles=1
	c.annual_awards={"honors":{"you":{"titles":1}}}
	c.pro_career.amateur={"titles":1}
	c.pro_career.amateur_circuit={"archive":[{"start":10,"player_prize":150,"champion":0,"name":"Open"}]}
	var record:=Honors.snapshot(c)
	assert(record.total==2 and record.wins.size()==2)
	assert(record.wins[0].name=="Pro" and record.wins[1].name=="Open")
	assert(record.nick=="Player" and record.tag=="NVP")
	var host:=Node3D.new()
	root.add_child(host)
	var gear:={}
	for id in Store.PRO_ITEMS:gear[id]=4
	host.set_meta("pc_setup",gear)
	var station:=Station.new()
	host.add_child(station)
	_check_names(host)
	Honors.refresh(host,c)
	var mount:=host.find_child("VoltHonors",true,false)
	assert(mount.get_meta("record")==record)
	assert(not mount.get_node("../Blades").visible)
	assert(not mount.get_node("../Headsets").visible)
	var initial:=mount.get_child(0)
	Honors.refresh(host,c)
	assert(initial==mount.get_child(0))
	c.pro_career.contract.tag="VRS005"
	c.faceit_accounts={"active":"main","own":{"main":{"name":"Игрок"}}}
	Honors.refresh(host,c)
	assert(not is_instance_valid(initial))
	for spec:Array in BADGES.values():
		assert(host.find_child(spec[0],true,false).get_node("Signature").text=="Player")
	assert(mount.get_meta("record").tag=="VRS005" and mount.get_meta("record").nick=="Игрок")
	assert(mount.find_children("*","Sprite3D",true,false).size()==1)
	c.pro_career.contract={}
	c.tournaments.player_titles=34
	Honors.refresh(host,c)
	assert(mount.get_meta("record").total==35 and mount.get_meta("record").wins.size()==4)
	assert(mount.find_children("*","Sprite3D",true,false).is_empty())
	Honors.refresh(host,{})
	assert(mount.get_child(0).get_child_count()==0)
	assert(mount.get_node("../Blades").visible and mount.get_node("../Headsets").visible)
	var parts:=station._desk.moving_parts
	assert(not parts.Wallpaper.visible and not parts.Portrait.visible)
	station.set_pc_power(true)
	station.advance_pc(3.)
	assert(parts.Wallpaper.visible and parts.Portrait.visible and parts.CaseLight.visible)
	assert(not parts.Desktop.visible)
	for key in ["eclipse_main","eclipse_side","eclipse_prints"]:
		var art:Texture2D=station._mats.get_surface(key).albedo_texture
		assert(art and art.get_width()>0)
	assert(parts.Underlight.visible and parts.BiasLight.visible)
	for key in ["volt_wall","volt_carbon","setup_rgb"]:
		assert(is_equal_approx(station._mats.circuits[key].get_shader_parameter("circuit"),1.))
	station.set_seated_weight(1.)
	assert(parts.Desktop.visible and not parts.Wallpaper.visible)
	station.set_key_weights(Vector4.ONE)
	station.set_mouse_down(1.)
	station.set_case_open(true)
	station.advance_case(2.)
	station.set_seated_weight(0.)
	assert(parts.Wallpaper.visible)
	station.set_pc_power(false)
	assert(not parts.Wallpaper.visible and not parts.Portrait.visible and not parts.CaseLight.visible)
	assert(not parts.Underlight.visible and not parts.BiasLight.visible)
	for key in ["volt_wall","volt_carbon","setup_rgb"]:
		assert(is_zero_approx(station._mats.circuits[key].get_shader_parameter("circuit")))
	host.free()
	_check_separate_upgrades()
	print("PASS: size, fallback and separate T4 engravings")
	print("PASS: VOLT honors, club changes, device power, seating and inputs")
	quit()
