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

func _check_contested_role() -> void:
	var team: Array=[]
	for i in range(5):
		var wanted: String=["AWP","AWP","ENTRY","SUPPORT","IGL"][i]
		team.append({"id":"you" if i==0 else "qa_%d"%i,"name":"QA %d"%i,"preferred_role":wanted,
			"skill":69.0,"role_skills":{"AWP":60.0,"RIFLER":55.0,"ENTRY":55.0,"IGL":55.0,"SUPPORT":55.0}})
	team[0].role_skills.merge({"AWP":90.078,"RIFLER":77.696},true)
	team[1].role_skills.merge({"AWP":84.848,"RIFLER":55.137},true)
	team[1].career_life={"club_tier":"T3","club":"VRS045"}
	team[1].development={"attributes":{"aim":78.183,"reaction":79.0,"positioning":76.749}}
	var context:={"seed":16,"actor_id":"you"}
	var plan:=Roles.assign(team,"AWP",false,"","NUKE",context)
	_check(plan.roles.you=="AWP" and plan.roles.qa_1=="RIFLER","clear lead survives strong fallback")
	var request: Dictionary=plan.swap_dialogue
	_check(request.id=="qa_1" and request.title in Roles.Negotiation.Voice.QUESTIONS.AWP and not request.reason.is_empty(),"AWP request with a reason")
	_check(plan.chat[request.index]=="QA 1: %s %s"%[request.title,request.reason],"chat matches the actual request")
	var swap:=Roles.assign(team,"RIFLER",false,"","NUKE",context)
	_check(swap.roles.you=="RIFLER" and swap.roles.qa_1=="AWP" and swap.disputes.is_empty(),"voluntary swap")
	for lead in [4.99,5.0]:
		team[0].role_skills.AWP=80.0+lead
		team[1].role_skills.AWP=80.0
		for live in [false,true]:
			var result:=Alloc.assign_roles(team,Alloc.requests(team),Roles._cached_permutations,16,true,live)
			_check((result.you=="AWP")==(lead>=5.0),"mastery threshold %s live=%s"%[lead,live])
	team[0].id="qa_other"
	team[1].id="you"
	var reversed:=Roles.assign(team,"AWP",true,"","NUKE",context)
	_check(reversed.roles.qa_other=="AWP","same protection for NPC")
	team[2].preferred_role="AWP"
	team[2].role_skills.AWP=90.0
	var multi:=Roles.assign(team,"AWP",false,"","NUKE",context)
	_check(multi.roles.qa_2=="AWP" and not multi.has("swap_dialogue") and not " ".join(multi.chat).contains("Уступишь"),"three claimants")
	print("ROLE PROGRESS: contested roles and voluntary exchange checked")

func _run() -> void:
	_check_contested_role()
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
