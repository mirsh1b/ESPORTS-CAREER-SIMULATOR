extends SceneTree

const Roles := preload("res://scripts/role_system.gd")
const Alloc := preload("res://scripts/role_allocation.gd")

var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<8: printerr("LIVE ROLE SEARCH FAIL ",label)

func _run() -> void:
	var canonical: Array=[]
	Roles._permutations(Roles.ROLES,[],canonical)
	_check(canonical.size()==120,"canonical five-role sequence")
	# Every ordered assignment of five role requests; normal, exact ties,
	# and scores just below/above the existing comparator's epsilon.
	for fixture in range(3125):
		var declared: Dictionary={}
		var claims: Array[int]=[]
		var n:=fixture
		for i in range(5):
			claims.append(n%5)
			declared[n%5]=true
			n=floori(float(n)/5.0)
		var scores: Array[Dictionary]=[]
		for i in range(5):
			var row: Dictionary={}
			for role_index in range(5):
				var strength:=70.0
				if fixture%3==0: strength+=float(posmod(fixture+7*i+11*role_index,37))*0.25
				if fixture%3==1: strength+=float(posmod(fixture+7*i+11*role_index,37))*0.000000003
				row[Roles.ROLES[role_index]]=strength if (claims[i]==role_index or not declared.has(role_index)) else -INF
			scores.append(row)
		var seed_value:=21547+fixture*89
		_check(var_to_bytes(Alloc._pick(scores,canonical,seed_value))==var_to_bytes(Alloc._pick_live_roles(scores,canonical,seed_value)),"canonical ordered tie search on claim matrix %d"%fixture)
	# Real profile normalization, reference roles, negotiation, CT choices,
	# generated automatic requests and seed-derived tie choices are retained.
	for fixture in range(40):
		var people: Array=[]
		for i in range(10):
			people.append({"id":"npc_%04d"%((fixture*3+i)%1450),"name":"Role %d"%i,"elo":815+i*117,"skill":35.0+i*5.25,
				"preferred_role":Roles.ROLES[(int(i*i+fixture*3+i*fixture))%5],"requested_role":Roles.ROLES[(i+int(i/3.0)+fixture*7)%5],
				"requested_ct":Roles.positions("MIRAGE")[i%2] if fixture%2==0 else "", "matches":23+i*22, "respect":5.5*i,
				"role_skills":{"AWP":41.5+i*6.2},"role_matches":{"AWP":17+i*41}})
			if fixture%7==0 and i in [3,5]:
				people[i]["preferred_role"]="LURK"
				people[i]["role_skills"]["LURK"]=47.0
				people[i]["role_matches"]["LURK"]=12.0
		var map_name: String=Roles.POSITIONS.keys()[fixture%Roles.POSITIONS.size()]
		var lobby: Dictionary={"ours":people.slice(0,5),"theirs":people.slice(5,10),"round_balance_model":6+fixture%2,"auto_role_seed":41712+fixture*13}
		var compact:=lobby.duplicate(true)
		Roles.prepare(lobby,"",false,"",map_name)
		Roles.prepare(compact,"",false,"",map_name,{},true)
		_check(var_to_bytes(lobby)==var_to_bytes(compact),"same full lobby and public role+position negotiation %d"%fixture)
	print("LIVE ROLE SEARCH ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)
