extends SceneTree

const Voice=preload("res://scripts/role_swap_voice.gd")
const Roles=preload("res://scripts/role_system.gd")
var checks:=0
var failures:=0

func _check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=10: printerr("FAIL ",label)

func _initialize() -> void:
	var catalog: Dictionary={}
	for i in Voice.Personality.Names.NAMES.size():
		var id:="npc_%04d"%i
		catalog[Voice.Personality.original_name(id)]=id
	for i in 400:
		var id:="npc_%d"%(900000+i)
		catalog[Voice.Personality.original_name(id)]=id
	var lines: Dictionary={}
	for nick in Voice.SPECIALISTS:
		var authored: Array=Voice.SPECIALISTS[nick]
		_check(catalog.has(nick),"catalog identity "+nick)
		var p:={"id":catalog.get(nick,"unknown"),"name":"Renamed"}
		var role: String=authored[0]
		var alt:="RIFLER" if role!="RIFLER" else "AWP"
		var reasons: Dictionary={}
		var yes: Dictionary={}
		var no: Dictionary={}
		for seed_value in 24:
			var q:=Voice.request(p,role,alt,{},seed_value,0,3)
			_check(q==Voice.request(p,role,alt,{},seed_value,0,3),"stable preview "+nick)
			reasons[q.reason]=true
			yes[Voice.reply(p,role,true,seed_value,0)]=true
			no[Voice.reply(p,role,false,seed_value,0)]=true
		_check(reasons.has(authored[1]) and reasons.has(authored[2]),"two personal plans "+nick)
		_check(yes.has(authored[3]) and no.has(authored[4]) and yes.size()>1 and no.size()>1,"both reactions "+nick)
		_check(Voice._specialist(p,alt).is_empty(),"changed role "+nick)
		for i in range(1,5):
			_check(not lines.has(authored[i]),"individual line "+nick)
			lines[authored[i]]=true
	print("ROLE PROGRESS: ",Voice.SPECIALISTS.size()," specialists, ",lines.size()," personal lines")
	for p in [{"id":"qa","name":"s1mple"},{"id":"npc_alt_0043_1"},{"id":"npc_0043","generation_v2":{}},{"id":"npc_0043","development":{"role_aptitude_v1":{}}}]:
		_check(Voice._specialist(p,"AWP").is_empty(),"nickname or private identity")
	var styles: Dictionary={}
	for i in 160:
		var p:={"id":"qa_%d"%i}
		var style: String=Voice.Personality.traits(p.id).style
		if styles.has(style): continue
		styles[style]=true
		for role in Roles.ROLES:
			var alt:="RIFLER" if role!="RIFLER" else "AWP"
			var seen: Dictionary={}
			for n in 32:
				var q:=Voice.request(p,role,alt,{},n,0,3)
				seen[q.title+" "+q.reason]=true
				_check(q.title in Voice.QUESTIONS[role] and not q.reason.is_empty(),"role-specific request")
				_check(Voice.request(p,role,alt,{},n,8,3)!=Voice.request(p,role,alt,{},n,-8,3),"relationship")
			_check(seen.size()>=4,"variety "+style+" "+role)
	_check(styles.size()==8,"all temperaments")
	print("ROLE VOICE: ",styles.size()," styles, ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
