extends SceneTree

# Full checkout verifies the production hooks. Overlay mode runs the exact
# identity helper against published game methods without claiming those hooks.
var Session: Script
var Data: Script
var Schema: Script
var Accounts: Script
var Trade: Script
var Service: Script
var World: Script
var Batch: Script
var Simulator: Script
var Archive: Script
var News: Script
var overlay := false
var checks := 0
var failures := 0
const KEY := "_identity_at_start"

func check(ok: bool, label: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",label)
	return ok

func persist(_c: Dictionary) -> bool: return true

func _initialize() -> void:
	call_deferred("_run")

func fixture() -> Dictionary:
	var c: Dictionary=Data.call("fresh_career")
	c["player_name"]="IdentityMatchQA"
	c["day"]=21
	c["pro_career"]={"balance":30000}
	c["skin_market"]={"npc":{}}
	c["faceit_players"]=[]
	for i in range(1200,1300):
		var id := "npc_%04d"%i
		c["faceit_players"].append({"id":id,"name":"qa_%d"%i,"elo":650+i%100,"matches":0,"history":[],"skill":35.0,"career_life":{"club":""}})
		c["skin_market"]["npc"][id]={"balance":1000,"reserve":0}
	c=Schema.call("normalize",c)
	Accounts.call("state",c)
	return c

func _sale() -> void:
	var c := fixture()
	var seller := "npc_1200"
	var uid: String=Trade.call("slot_uid",c,seller,seller)
	var person: Dictionary=Trade.call("person",c,seller)
	# The fixture starts at 650 Elo. Check the listing floor, then use a
	# rating at which the original 100-unit ask is also within the price cap.
	if not check(not Trade.call("publish",c,seller,uid,100,21),"reject low-Elo sale"): return
	person["elo"]=1500
	var old: Dictionary=Session.call("capture",c,person)
	if not check(Trade.call("publish",c,seller,uid,100,21),"publish actual sale"): return
	var lot: String=Trade.call("public_lot",c["darknet_market"]["listings"][uid])
	if not check(Trade.call("action",c,"buy",lot,100,persist),"actual sale"): return
	var bought: Dictionary=Trade.call("find",c,"you",uid)
	if not check(Accounts.call("sign_in",c,bought["slot"]),"sign into bought account"): return
	var profile: Dictionary=World.call("player_profile",c)
	var now: Dictionary=Session.call("capture",c,profile)
	check(old["account_uid"]==now["account_uid"] and now["operator_id"]=="you" and now["owner_id"]=="you" and old["operator_id"]==seller,"UID survives real sale, person changes")
	var lobby := {"ours":[profile],"theirs":[]}
	Session.call("freeze",c,lobby,[profile],[])
	check(Accounts.call("matches_session",c,lobby),"current account passes existing session guard")
	c["faceit_accounts"]["own"][bought["slot"]]["account_uid"]="replacement_uid"
	check(not Session.call("matches_human",c,lobby),"new guard rejects stale account in reused slot")
	if not overlay:
		check(not Accounts.call("matches_session",c,lobby),"production guard rejects stale UID")
	else:
		check(Accounts.call("matches_session",c,lobby),"reproduce old slot-only acceptance")
	check(lobby[KEY]["you"]["account_uid"]==uid,"historical snapshot unchanged")

func _loans() -> void:
	var c := fixture()
	var jobs: Array=Service.call("offers",c)
	jobs=jobs.filter(func(j): return j.get("kind")=="BOOST")
	if not check(not jobs.is_empty(),"real boost offers"): return
	var job: Dictionary=jobs[0]
	var client: String=job["client"]
	var uid: String=job["uid"]
	if not check(Service.call("action",c,"accept",job["id"],persist),"real human boost acceptance"): return
	var row: Dictionary=Session.call("capture",c,World.call("player_profile",c))
	check(row.get("owner_id")==client and row.get("operator_id")=="you" and row.get("account_uid")==uid,"human boost attribution")
	c["day"]=int(Service.call("state",c)["active"]["deadline"])+1
	if not check(Service.call("action",c,"cancel","",persist),"real human loan return"): return
	check(row["owner_id"]==client and row["operator_id"]=="you","past human loan immutable")
	c=fixture()
	jobs=Service.call("offers",c).filter(func(j): return j.get("kind")=="BOOST")
	if not check(not jobs.is_empty(),"real NPC boost offers"): return
	job=jobs[0]
	client=job["client"]
	uid=job["uid"]
	var executor := ""
	for p in c["faceit_players"]:
		if p["id"]==client: continue
		p["elo"]=3500
		p["skill"]=75.0
		if Service.call("worker_allowed",c,p,21) and Service.call("accept_npc",c,job,p["id"],21):
			executor=p["id"]
			break
	if not check(not executor.is_empty(),"real NPC boost acceptance"): return
	var record: Dictionary=Service.call("state",c)["npc_active"][executor]
	var profile: Dictionary=Accounts.call("npc_profile",c,record["slot"])
	row=Session.call("capture",c,profile)
	check(row.get("owner_id")==client and row.get("operator_id")==executor and row.get("account_uid")==uid,"NPC boost attribution same rule")
	if not check(Service.call("close_npc",c,executor,21,true),"real NPC loan return"): return
	check(row["owner_id"]==client and row["operator_id"]==executor,"past NPC loan immutable")

func _match() -> void:
	var c := fixture()
	var ours: Array=c["faceit_players"].slice(0,5)
	var theirs: Array=c["faceit_players"].slice(5,10)
	var job: Dictionary
	if overlay:
		job=Batch.call("job",ours,theirs,"MIRAGE",12345)
		Session.call("freeze",c,job["lobby"],ours,theirs)
	else:
		job=Batch.call("job",ours,theirs,"MIRAGE",12345,c)
	if not check(job["lobby"].get(KEY,{}).size()==10,"ten actual NPC profiles captured"): return
	var plain: Dictionary=job["lobby"].duplicate(true)
	plain.erase(KEY)
	var first: Dictionary=Simulator.new().simulate_match({},"MIRAGE",12345,plain)
	var second: Dictionary=Simulator.new().simulate_match({},"MIRAGE",12345,job["lobby"])
	check(first["scoreboard"]==second["scoreboard"] and first["rounds"]==second["rounds"] and first["elo_delta"]==second["elo_delta"],"identity evidence does not change match simulation")
	check(second["lobby"][KEY]==job["lobby"][KEY],"actual simulator preserves frozen identity")
	var card: Dictionary=News.call("match_card",second)
	check(not card.is_empty() and not card.has(KEY) and not card["scoreboard"][0].has("operator_id") and not card["scoreboard"][0].has("account_uid"),"public match card excludes private evidence")
	var evidence: Dictionary=Session.call("for_archive",second,card["scoreboard"])
	check(evidence.size()==10,"all ten match rows retain evidence")
	if not overlay:
		check(World.call("matches_npc_sessions",c,job["lobby"]),"all stamped NPC accounts valid before settlement")
		var changed: Dictionary=c.duplicate(true)
		changed["faceit_players"][0]["faceit_account_uid"]="replacement_uid"
		var unchanged: Dictionary=changed.duplicate(true)
		check(not World.call("settle_live",changed,second,21,0),"reject live match with replaced account")
		check(changed==unchanged,"rejected live settlement leaves career unchanged")
		var batch=Batch.new()
		batch.worker_limit=1
		var results: Array=batch.run([job])
		if not check(results.size()==1 and results[0]["lobby"].get(KEY,{})==job["lobby"][KEY],"compact background result retains evidence"): return
		var id: String=Archive.call("record",c,results[0],21)
		var private_rows: Dictionary=c.get("profile_match_archive",{}).get("identity_by_match",{}).get(id,{})
		check(private_rows==evidence,"archive stores private attribution once per match")
		check(not c["profile_match_archive"]["maps"][id].has(KEY),"public archive card remains separate")
		var saved: Dictionary=Schema.call("normalize",JSON.parse_string(JSON.stringify(c)))
		check(saved["profile_match_archive"]["identity_by_match"][id]==evidence,"archive evidence survives save normalization")
		Archive.call("prune",c)
		check(not c["profile_match_archive"]["identity_by_match"].has(id),"private evidence pruned with unreferenced match")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--identity-overlay="):
			overlay=true
			if not check(ProjectSettings.load_resource_pack(arg.trim_prefix("--identity-overlay=")),"load identity overlay"): quit(1); return
	Session=load("res://scripts/identity_match_session.gd")
	Data=load("res://scripts/game_data.gd")
	Schema=load("res://scripts/save_schema.gd")
	Accounts=load("res://scripts/faceit_accounts.gd")
	Trade=load("res://scripts/darknet_trade.gd")
	Service=load("res://scripts/darknet_service.gd")
	World=load("res://scripts/faceit_world.gd")
	Batch=load("res://scripts/npc_match_batch.gd")
	Simulator=load("res://scripts/match_simulator.gd")
	Archive=load("res://scripts/profile_match_archive.gd")
	News=load("res://scripts/news_event_snapshot.gd")
	_sale()
	_loans()
	_match()
	print("IDENTITY MATCH GAME: ",checks," checks; ",failures," failures")
	quit(0 if failures==0 else 1)
