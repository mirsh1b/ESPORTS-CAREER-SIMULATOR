extends SceneTree

const Followers := preload("res://scripts/faceit_followers.gd")
const Rating := preload("res://scripts/match_rating_v2.gd")

var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<8: printerr("LIVE FOLLOW PREFLIGHT FAIL ",label)

func _career(legacy_duplicates: bool) -> Dictionary:
	var people: Array=[]
	for i in range(1495):
		var person: Dictionary={"id":"npc_%04d"%i,"elo":645+(i*126)%1600}
		if i in [3,20,127]: person["faceit_no_account"]=true
		if i in [21,128]: person["retired_day"]=2
		people.append(person)
	var aliases: Dictionary={"npc_alt_0004_1":{"id":"npc_alt_0004_1","owner":"npc_0004","elo":2600},
		"npc_alt_0005_1":{"id":"npc_alt_0005_1","owner":"npc_0005","elo":2440},
		"npc_alt_0020_1":{"id":"npc_alt_0020_1","owner":"npc_0020","elo":2450},
		"npc_alt_0021_1":{"id":"npc_alt_0021_1","owner":"npc_0021","elo":2700}}
	if legacy_duplicates:
		people.append({"id":"npc_0009","elo":2500})
		aliases["duplicate legacy slot"]={"id":"npc_alt_0004_1","owner":"npc_0004","elo":2560}
	return {"faceit_players":people,"elo":2452,"faceit_accounts":{"active":"lab","npc":aliases},
		"faceit_social":{"blocked":["npc_0008"],"muted":["npc_0007"]},
		"npc_generations":{"retired":{"npc_0021":{"id":"npc_0021"}}},
		"faceit_followers":{"you:lab":{"npc_0009":2},"npc_alt_0004_1":{"npc_0009":3}}}

func _match(fixture: int) -> Dictionary:
	var board: Array=[]
	var ids: Array=["you","npc_alt_0004_1","npc_alt_0005_1","npc_0006","npc_0007","npc_0008","npc_0009","npc_alt_0020_1","npc_alt_0021_1","npc_0127"]
	if fixture%3==0: ids[0]="npc_0250"
	if fixture%6==0: ids[4]="npc_0004" # tests distinct account/physical owner checks
	for i in range(10):
		var rating:=1.00+float(posmod(fixture*31+i*51,107))*0.012
		if fixture%7==0: rating=1.30
		if fixture%9==0 and i in [0,1,6]: rating=1.42
		board.append({"id":ids[i],"rating":rating,"team":int(i>=5),"rating_model_version":1+(i+fixture)%2})
	return {"scoreboard":board,"round_count":11 if fixture%11==0 else 21+fixture%14,"won":fixture%2==0,"seed":32597+fixture*57351}

func _check_positions() -> void:
	if not ClassDB.class_exists(&"NRNativeCoreV1"): return
	var c:=_career(false)
	var wanted:={"you":true,"npc_0003":true,"npc_0021":true,"npc_alt_0004_1":true,
		"npc_alt_0021_1":true,"npc_0009":true,"npc_1494":true,"missing":true}
	for i in [0,1,299,300,301,1495]:
		for j in 1495:
			c.faceit_players[j].elo=2200.0 if j<i else 2000.0
		c.elo=2000
		var fast: Variant=Followers._live_ranks(c,wanted)
		_check(fast is Dictionary and var_to_bytes(fast)==var_to_bytes(Followers._match_ranks_for(c,wanted)),"rank ties and cutoff %d"%i)
	c.faceit_players[8].elo=2200.5
	_check(Followers._live_ranks(c,wanted)==null,"fractional legacy rating falls back")
	_check(Followers._live_ranks(_career(true),wanted)==null,"duplicate wanted ID falls back")
	_check(Followers._live_ranks({"faceit_players":[]},{"absent":true})=={},"missing player")

func _run() -> void:
	_check_positions()
	var previous:=Followers.live_preflight_enabled
	Followers.live_preflight_enabled=true
	var new_edges:=0
	var player_notices:=0
	for mode in [false,true]:
		var ref:=_career(mode)
		var candidate:=ref.duplicate(true)
		for i in range(60):
			var result:=_match(i)
			var day:=2+i%20
			if i%3==0:
				# Ratings, retirement, and account inventory may change
				# between maps. No rank or graph view survives settlement.
				for c in [ref,candidate]:
					c["faceit_players"][9]["elo"]=1920+13*i
					c["faceit_accounts"]["npc"]["npc_alt_0004_1"]["elo"]=2200+i*13
			var before:=var_to_bytes(ref["faceit_followers"])
			var expected:=Followers.observe(ref,result,Followers.match_ranks(ref,result,true),day)
			var actual:=Followers.observe_live(candidate,result,day)
			_check(var_to_bytes(expected)==var_to_bytes(actual),"same ordered human notices, map %d"%i)
			_check(var_to_bytes(ref["faceit_followers"])==var_to_bytes(candidate["faceit_followers"]),"same exact edge insertion/identity and day, map %d"%i)
			new_edges+=int(var_to_bytes(ref["faceit_followers"])!=before)
			player_notices+=actual.size()
		_check(var_to_bytes(ref)==var_to_bytes(candidate),"other career state unchanged")
	_check(new_edges>0 and player_notices>0,"actual earned edges and notices exercised")
	for version in [Rating.LEGACY,Rating.CURRENT]:
		for i in range(31):
			var rating:=1.25+float(i)*0.051
			for flags in range(4):
				var ceiling:=Followers.chance(1,rating,bool(flags&1),bool(flags&2),25,version)
				for rank in range(1,Followers.TOP_LIMIT+1):
					_check(Followers.chance(rank,rating,bool(flags&1),bool(flags&2),25,version)<=ceiling,"rank 1 is a safe upper bound")
	Followers.live_preflight_enabled=previous
	print("LIVE FOLLOW PREFLIGHT ",checks," checks; ",failures," failures; ",new_edges," edge-producing settlements; ",player_notices," notices")
	quit(0 if failures==0 else 1)
