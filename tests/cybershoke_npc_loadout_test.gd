extends SceneTree
# Targeted synthetic fixture: no world generation, elapsed combat or save files.
const DAY := 17
const START := (DAY-1)*1440+17*60+15
const WEAPONS := ["AK-47","M4A1-S","M4A4","AWP","Desert Eagle","USP-S","Glock-18"]
const ROLES := ["AWP","RIFLER","ENTRY","SUPPORT","IGL"]
var _dm: Variant
var _calendar: Variant
var _coach: Variant
var _data: Variant

func _initialize() -> void:
	call_deferred("_run")

func _require(ok: bool, detail: String) -> bool:
	if not ok:
		push_error("DM_WEAPON FAIL: "+detail)
		quit(1)
	return ok

func _run() -> void:
	# Autoload names are available before game-domain scripts are compiled.
	await process_frame
	_dm = load("res://scripts/cybershoke.gd")
	_calendar = load("res://scripts/career_calendar.gd")
	_coach = load("res://scripts/dm_career.gd")
	_data = load("res://scripts/game_data.gd")
	for script in [_dm,_calendar,_coach,_data]:
		if not _require(script is GDScript and script.can_instantiate(),"domain script load"): return
	if not _weight_grid() or not _visit_lifecycle(): return
	print("DM_WEAPON PASS")
	quit(0)

func _person(id: String, role: String) -> Dictionary:
	return {
		"id":id,"name":id,"elo":1600,"skill":65.0,"matches":10,
		"preferred_role":role,"npc_category":"GRINDER",
		"development":{"age":23,"attributes":{"reaction":65.0,"spray":65.0}}
	}

func _counts() -> Dictionary:
	var counts := {}
	for weapon in WEAPONS: counts[weapon]=0
	return counts

func _sum(counts: Dictionary, keys: Array) -> int:
	var total := 0
	for key in keys: total+=int(counts.get(key,0))
	return total

func _weight_grid() -> bool:
	const IDENTITIES := 16
	const VISITS := 120
	const PISTOLS := ["Desert Eagle","USP-S","Glock-18"]
	const RIFLES := ["AK-47","M4A1-S","M4A4"]
	var totals := {}
	seed(819200)
	var expected_rng := randi()
	seed(819200)
	for role in ROLES:
		var counts := _counts()
		for n in range(IDENTITIES):
			var p := _person("qa_weight_%02d"%n,role)
			var original: Dictionary = p.duplicate(true)
			var seen := {}
			for v in range(VISITS):
				var at := START+120*v
				var day := floori(float(at)/1440.0)+1
				var weapon: String = _dm.npc_weapon(p,day,at)
				if not _require(weapon in WEAPONS,"invalid weapon "+weapon): return false
				if not _require(weapon==_dm.npc_weapon(original,day,at),"repeat/clone same visit "+str(at)): return false
				counts[weapon]+=1
				seen[weapon]=true
			if not _require(seen.size()>=4 and p==original,"individual variation and selection immutability"): return false
		var share := float(counts["AWP"])/float(IDENTITIES*VISITS)
		if role=="AWP":
			if not _require(share>0.61 and share<0.75,"AWP preferred, not exclusive"): return false
		else:
			if not _require(share<0.40 and _sum(counts,RIFLES)>IDENTITIES*VISITS/2,"rifles lead for "+role): return false
		if not _require(_sum(counts,PISTOLS)>0 and counts.values().min()>0,"all seven seen in "+role): return false
		totals[role]=counts
	if not _require(randi()==expected_rng,"selection changed global RNG"): return false

	var training := _person("qa_focus","RIFLER")
	var mechanics: Dictionary = training.duplicate(true)
	mechanics["adaptive_training"]={"plan":{"focus":"MECHANICS","start":DAY,"until":DAY+40}}
	var opening: Dictionary = training.duplicate(true)
	opening["adaptive_training"]={"plan":{"focus":"OPENING","start":DAY,"until":DAY+40}}
	var club: Dictionary = training.duplicate(true)
	club["career_life"]={"club":"QA_TEST","club_role":"AWP"}
	var free_agent: Dictionary = training.duplicate(true)
	free_agent["career_life"]={"club":"","club_role":"AWP"}
	var reverse: Dictionary = club.duplicate(true)
	reverse["preferred_role"]="AWP"
	reverse["career_life"]["club_role"]="RIFLER"
	var normal_pistols := 0
	var mechanics_pistols := 0
	var club_awp := 0
	var reverse_awp := 0
	for v in range(240):
		var at := START+120*v
		var day := floori(float(at)/1440.0)+1
		var regular: String = _dm.npc_weapon(training,day,at)
		var vacant: String = _dm.npc_weapon(free_agent,day,at)
		if not _require(regular==vacant,"unassigned stale role changed loadout"): return false
		if not _require(_dm.npc_weapon(opening,day,at)=="AK-47","explicit OPENING changed"): return false
		normal_pistols+=int(regular in PISTOLS)
		mechanics_pistols+=int(_dm.npc_weapon(mechanics,day,at) in PISTOLS)
		club_awp+=int(_dm.npc_weapon(club,day,at)=="AWP")
		reverse_awp+=int(_dm.npc_weapon(reverse,day,at)=="AWP")
	if not _require(mechanics_pistols>normal_pistols,"MECHANICS not selecting more pistol practice"): return false
	if not _require(club_awp>=135 and reverse_awp<=95,"active contract role must override preferred role both ways"): return false
	if not _require(_dm.npc_weapon(training,-1,START)==_dm.npc_weapon(training,-1),"pre-career path rotated"): return false

	# The catalogue's Shroud attributes, on synthetic visit timestamps, not a save.
	var catalogue: Variant = load("res://scripts/roster_expansion.gd")
	if not _require(catalogue is GDScript and catalogue.can_instantiate(),"catalogue load"): return false
	var reference: Dictionary = catalogue.lookup("npc_900139")
	if not _require(str(reference.get("name","")).to_lower()=="shroud","catalogue Shroud identity"): return false
	var shroud := _person("npc_900139",str(reference["role"]))
	shroud["npc_category"]=str(reference["category"])
	shroud["development"]["age"]=int(reference["age"])
	var attributes: Array = reference["legend_stats"]["start"]
	shroud["development"]["attributes"]={"reaction":attributes[1],"spray":attributes[2]}
	var shroud_counts := _counts()
	for v in range(VISITS):
		var at := START+120*v
		var day := floori(float(at)/1440.0)+1
		var gun: String = _dm.npc_weapon(shroud,day,at)
		if not _require(gun in WEAPONS,"Shroud unsupported weapon"): return false
		shroud_counts[gun]+=1
	if not _require(shroud_counts["USP-S"]<VISITS/3 and shroud_counts.values().count(0)<=1,"Shroud stayed on one gun"): return false
	print("DM_WEAPON GRID ",JSON.stringify({"identities_per_role":IDENTITIES,"visits_per_identity":VISITS,"roles":totals,"mechanics_pistols":[normal_pistols,mechanics_pistols],"contract_awp":[club_awp,reverse_awp],"shroud_catalogue":shroud_counts}))
	return true

func _arrivals() -> Dictionary:
	var c: Dictionary = _data.fresh_career()
	c["day"]=DAY
	c["calendar"]={"minute":posmod(START,1440)}
	# Exact real DispatchIndex admission gates; no test substitute for prepare().
	c["_calendar_checkpoint_inflight"]=true
	c["population_schema_v4"]=true
	c["catalog_media_removed_v1"]=true
	c["npc_generations"]={"newcomers":0,"retired":{}}
	c["skin_market"]={"npc":{}}
	_dm.state(c)
	c["cybershoke"]["profile_days"]={}
	for n in range(144):
		var id := "qa_dm_arrival_%03d"%n
		var p := _person(id,str(ROLES[n%ROLES.size()]))
		if n%3==0:
			p["adaptive_training"]={"plan":{"focus":"OPENING","start":DAY,"until":DAY+1}}
		elif n%3==1:
			c["skin_market"]["npc"][id]={"dm_coach_tier":1,"dm_coach_until":START+1440}
			c["cybershoke"]["profile_days"][id]={"days":{str(DAY):{"weapons":{"Glock-18":[60,15,85,5]}}}}
		c["faceit_players"].append(p)
	return c

func _rows(c: Dictionary) -> Dictionary:
	var rows := {}
	for server in c["cybershoke"]["servers"]:
		for row in server["rows"]: rows[row["id"]]=row
	return rows

func _expected(c: Dictionary,at: int) -> Dictionary:
	var expected := {}
	for p in c["faceit_players"]:
		var id := str(p["id"])
		var default_weapon: String = _dm.npc_weapon(p,DAY,at)
		var drill: Dictionary = _coach.npc_drill(c,p,at)
		expected[id]=[str(drill.get("weapon",default_weapon)),str(drill.get("style","")),not drill.is_empty() and str(drill["weapon"])!=default_weapon]
	return expected

func _visit_lifecycle() -> bool:
	var normal := _arrivals()
	var indexed: Dictionary = normal.duplicate(true)
	var online: Dictionary = normal.duplicate(true)
	var dispatch: Variant = _calendar.DispatchIndex.new()
	if not _require(dispatch.prepare(indexed),"real dispatch unavailable"): return false
	if not _require(_dm.join(online,0,"Desert Eagle","TAP"),"manual player join"): return false
	var last := {}
	var admitted := 0
	var retained := 0
	var explicit := 0
	var coached := 0
	var online_overlap := 0
	var cutoff := START+45
	for at in range(START,cutoff,15):
		for c in [normal,indexed,online]: c["calendar"]["minute"]=posmod(at,1440)
		var expected := _expected(normal,at)
		_dm.sync(normal,at,[],true)
		_dm.sync(indexed,at,[],true,dispatch)
		_dm.sync(online,at,[],true)
		if not _require(dispatch.dm_routes.size()==3,"indexed branch not exercised"): return false
		if not _require(normal==indexed,"standard/indexed state at "+str(at)): return false
		var roster := _rows(indexed)
		var connected := _rows(online)
		if not _require(connected.has("you"),"player missing from live roster"): return false
		if not _require(connected["you"]["weapon"]=="Desert Eagle" and connected["you"]["style"]=="TAP","manual player loadout changed"): return false
		for id in roster:
			var entry: Dictionary = roster[id]
			var key := int(entry["joined_at"])
			var snapshot := [key,entry["weapon"],entry["style"]]
			if key==at:
				admitted+=1
				var result: Array = expected[id]
				if not _require(entry["weapon"]==result[0],"admission did not use visit/drill for "+id): return false
				if bool(result[2]):
					coached+=1
					if not _require(entry["style"]==result[1],"paid explicit drill style changed"): return false
				if entry["training_focus"]=="OPENING":
					explicit+=1
					if not _require(entry["weapon"]=="AK-47" and entry["style"]=="TAP","admitted opening drill changed"): return false
			elif last.has(id) and last[id][0]==key:
				retained+=1
				if not _require(last[id]==snapshot,"retained visit rerolled"): return false
			if connected.has(id) and int(connected[id]["joined_at"])==key:
				online_overlap+=1
				if not _require(connected[id]["weapon"]==entry["weapon"],"connected vs abstract weapon changed"): return false
			last[id]=snapshot
	if not _require(admitted>=6,"no actual arrivals"): return false
	if not _require(retained>0,"no retained visit"): return false
	if not _require(explicit>0,"no actual OPENING admission"): return false
	if not _require(coached>0,"no non-default coach-selected admission"): return false
	if not _require(online_overlap>=3,"no actual online/NPC overlap"): return false

	var restored: Dictionary = indexed.duplicate(true)
	restored.erase("_calendar_checkpoint_inflight")
	var old_rows := _rows(restored)
	if not _require(old_rows.size()>=2,"no restore rows"): return false
	var old_id: String = old_rows.keys()[0]
	var legacy: Dictionary = old_rows[old_id]
	legacy["weapon"]="Glock-18"
	legacy["style"]="TAP"
	legacy["k"]=12
	legacy["d"]=7
	legacy["hs"]=4
	legacy.erase("joined_at")
	var before := {}
	for id in old_rows: before[id]=[old_rows[id]["weapon"],old_rows[id]["style"],old_rows[id].get("joined_at",-1)]
	_dm.recover(restored)
	_dm.sync(restored,cutoff-15,[],true)
	var after := _rows(restored)
	if not _require(before.size()==after.size(),"restore changed cohort"): return false
	for id in before:
		if not _require(after.has(id),"restore removed valid row "+str(id)): return false
		var row: Dictionary = after[id]
		if not _require(before[id]==[row["weapon"],row["style"],row.get("joined_at",-1)],"restore rerolled visit "+str(id)): return false
	var retained_legacy: Dictionary = after[old_id]
	if not _require([retained_legacy["k"],retained_legacy["d"],retained_legacy["hs"]]==[12,7,4],"legacy history rewritten"): return false
	print("DM_WEAPON LIFECYCLE ",JSON.stringify({"scan_windows":3,"admitted":admitted,"retained":retained,"opening":explicit,"coach_overrides":coached,"online_overlap":online_overlap,"restored":after.size()}))
	return true
