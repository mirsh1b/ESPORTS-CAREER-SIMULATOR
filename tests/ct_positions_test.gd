extends SceneTree
const Position = preload("res://scripts/ct_positions.gd")
const Roles = preload("res://scripts/role_system.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Sim = preload("res://scripts/match_simulator.gd")
const Data = preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var total := 0
	for map_name in Roles.POSITIONS:
		var types := {}
		for position in Roles.positions(map_name):
			assert(InterfaceUI.translate(position,"ru")==position)
			var kind := Position.kind(map_name,position)
			assert(not kind.is_empty() and not types.has(kind))
			types[kind]=true
			assert(not Position.hint(map_name,position,true).is_empty())
			assert(not Position.short_hint(map_name,position,false).is_empty())
			for weapon in ["PISTOL","SMG","RIFLE","AWP"]:
				for step in range(10):
					assert(Position.power(kind,step,weapon,false)==0.0)
					assert(Position.contact(kind,step,false)==1.0)
					assert(absf(Position.power(kind,step,weapon,true))<=6.0)
					assert(Position.contact(kind,step,true)>=0.8 and Position.contact(kind,step,true)<=1.3)
			total+=1
	assert(total==25)
	assert(Position.power("LONG",0,"AWP",true)>Position.power("CLOSE",0,"AWP",true))
	assert(Position.power("CLOSE",0,"SMG",true)>Position.power("LONG",0,"SMG",true))
	assert(Position.power("HOLD",5,"RIFLE",true)>Position.power("HOLD",0,"RIFLE",true))
	assert(Position.contact("CONTEST",0,true)>Position.contact("HOLD",0,true))
	assert(Position.contact("ROTATE",5,true)>Position.contact("ROTATE",0,true))
	assert(Position.power("",0,"AWP",true)==0.0 and Position.contact("",0,true)==1.0)
	var c := Data.fresh_career()
	var lobby := {"ours":[],"theirs":[],"our_avg":1200,"enemy_avg":1200,"map":"MIRAGE"}
	for side in ["ours","theirs"]:
		for i in range(5):
			var id := "you" if side=="ours" and i==0 else "%s_%d"%[side,i]
			lobby[side].append({"id":id,"name":id,"skill":55.0,"elo":1200,"preferred_role":Roles.ROLES[i]})
	# Controller-neutral position allocation does not guarantee a contested
	# request to the human. Make the power probe's requests unique, so it
	# tests actual position power, not who wins the separate role dispute.
	var requested_positions := ["WINDOW","A ANCHOR","CONNECTOR","SHORT","B ANCHOR"]
	for i in range(5): lobby["ours"][i]["requested_ct"]=requested_positions[i]
	Roles.prepare(lobby,"AWP",true,"WINDOW","MIRAGE")
	assert(lobby["role_plan_ours"]["ct"]["you"]=="WINDOW")
	var s := Sim.new()
	s.start_match(c,"MIRAGE",91,lobby)
	assert(s.result["position_model"]==Position.VERSION and s.players[0]["ct_type"]=="LONG")
	s.players[0]["weapon"]="AWP"
	var ct_window := s._power(0,0,true,"BALANCED")
	var t_window := s._power(0,0,false,"BALANCED")
	s.result["scoreboard"][0]["ct_position"]="B ANCHOR"
	s.players[0]["ct_type"]="CLOSE"
	assert(ct_window>s._power(0,0,true,"BALANCED"))
	assert(is_equal_approx(t_window,s._power(0,0,false,"BALANCED")))
	var cache := Sim.new()
	var uncached := Sim.new()
	uncached.power_cache_enabled=false
	for seed in range(1,11):
		assert(cache.simulate_match(c,"MIRAGE",seed,lobby)==uncached.simulate_match(c,"MIRAGE",seed,lobby),"Cached and uncached results must match")
	print("PASS: 25 CT positions, phase and weapon tradeoffs, T neutrality, real duel power and cache parity")
	quit()
