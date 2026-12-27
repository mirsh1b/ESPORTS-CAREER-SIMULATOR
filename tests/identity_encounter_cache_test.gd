extends SceneTree
# Targeted regression for the settlement-local cache, without a career run.
const E=preload("res://scripts/identity_encounters.gd")
const M=preload("res://scripts/identity_encounter_memory.gd")
var checks:=0
var failures:=0
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: "+label)
func add(c: Dictionary,event: String,day: int) -> void:
	var rows: Array=[]
	var stamps: Dictionary={}
	for i in range(10):
		var id: String="you" if i==0 else "npc_%d"%i
		var name: String="Player%d"%i
		rows.append({"id":id,"name":name,"team":int(i>=5),"role":"ENTRY","kills":10,"headshots":5,"rating":1.0,"rating_model_version":2})
		stamps[id]={"operator_id":id,"account_uid":"uid_%d"%i,"nick":name,"slot":"main" if i==0 else id,"owner_id":"PRIVATE_OWNER"}
	var archive: Dictionary=c["profile_match_archive"]
	archive["maps"][event]={"day":day,"map":"Mirage","scoreboard":rows}
	archive["identity_by_match"][event]=stamps
	archive["dialogue_by_match"][event]=[[0,1,1,"CALM"],[5,6,2,"RUDE"],[0,6,3,"GRIEF"]]

func _prior_teammates() -> void:
	var c: Dictionary={"profile_match_archive":{"maps":{},"identity_by_match":{},"dialogue_by_match":{}}}
	var archive: Dictionary=c.profile_match_archive
	var ids: Array=[]
	for i in range(1,21):
		var id:=str(i)
		ids.append(id)
		add(c,id,i)
		var stamps: Dictionary=archive.identity_by_match[id]
		# Same UID may have been used by a different operator, an opponent
		# or the observer. Only an authenticated teammate counts.
		if i in [1,6,11,14,17,20]:
			var slot: String="npc_1"
			if i==6: slot="npc_6"
			if i==11: slot="you"
			if i==20: slot="npc_4"
			stamps[slot].account_uid="transferred"
			if i==14: stamps.npc_3.nick="wrong"
			if i==17: stamps.you.operator_id="someone_else"
	var target:={"transferred":{"team":0,"role":"ENTRY","rating":1.0,"rating_model_version":2}}
	var local: Dictionary={}
	var decoded: Dictionary={}
	var before:=c.duplicate(true)
	M._compare_encounters(c,"you","23",ids,23,archive,local,{"accounts":target,"own_team":0,"map":"NUKE"},decoded,{},target)
	var memory: Dictionary=local[M.FAMILIAR_BRANCH].transferred
	check(memory.days.keys()==["1","20","23"],"only actual teammates across account transfers")
	check(memory.events.keys()==["archive_1","archive_20","23"],"historical evidence order")
	check(not decoded["1"].accounts.transferred.has("map"),"prior board is unchanged")
	check(decoded["1"].accounts.uid_0=={"team":0} and decoded["14"].is_empty(),"check unrelated identities even when their stats are unused")
	check(not memory.days["1"].has("responses") and c==before,"no dialogue leakage or archive writes")

func _initialize() -> void:
	_prior_teammates()
	var c: Dictionary={"profile_match_archive":{"maps":{},"identity_by_match":{},"dialogue_by_match":{}}}
	add(c,"1",2)
	var before:=c.duplicate(true)
	var prepared:=E._prepare_match(c,"1",2)
	check(not prepared.is_empty(),"valid board prepared")
	var cache: Dictionary={}
	for i in range(10):
		var observer: String="you" if i==0 else "npc_%d"%i
		var view:=E._settlement_view(c,observer,"1",2,cache)
		check(view==E.read_match(c,observer,"1",2),"cached projection equals ordinary reader "+observer)
		var team:=M._team_view(prepared,observer)
		check(team.accounts.size()==4 and not team.accounts.has("uid_%d"%i),"only four teammates")
		for uid in team.accounts:
			check(team.accounts[uid].team==view.own_team and team.accounts[uid]==view.accounts[uid],"same teammate evidence "+uid)
		var targets: Dictionary={}
		for uid in prepared.accounts: targets[uid]={}
		E._sample_teammates(c,observer,"1",2,cache,targets)
		for uid in targets:
			if not team.accounts.has(uid):
				check(targets[uid].is_empty(),"no self or opposing evidence "+uid)
				continue
			var expected: Dictionary=team.accounts[uid].duplicate()
			expected.erase("responses")
			expected["map"]=view.map
			check(targets[uid].get(2)==expected,"same projected teammate facts "+uid)
			targets[uid][2]["role"]="AWP"
			check(cache["1"].accounts[uid].role=="ENTRY","diary cannot mutate cache "+uid)
		check(view["accounts"].size()==9 and not view["accounts"].has("uid_%d"%i),"observer excluded "+observer)
		check(not JSON.stringify(view).contains("PRIVATE_OWNER") and not view.has("operators"),"private fields absent "+observer)
	check(cache.size()==1,"one decoded board for all observers")
	var a:=E._observer_view(prepared,"you")
	var b:=E._observer_view(prepared,"npc_5")
	check(a["accounts"]["uid_1"]["responses"]==["CALM"],"team A sees own dialogue")
	check(not a["accounts"]["uid_6"].has("responses"),"team A cannot see opponent dialogue")
	check(b["accounts"]["uid_6"]["responses"]==["RUDE"],"team B sees own dialogue only")
	check(not b["accounts"]["uid_1"].has("responses"),"team B cannot see opponent dialogue")
	a["accounts"]["uid_1"]["responses"].append("RUDE")
	a["accounts"]["uid_1"]["role"]="AWP"
	check(E._observer_view(prepared,"you")["accounts"]["uid_1"]["responses"]==["CALM"],"nested array is detached")
	check(E._observer_view(prepared,"npc_5")["accounts"]["uid_1"]["role"]=="ENTRY","row mutation cannot leak")
	check(E._observer_view(prepared,"outsider").is_empty(),"outsider cannot project")
	var unseen:={"uid_1":{}}
	E._sample_teammates(c,"outsider","1",2,cache,unseen)
	check(unseen.uid_1.is_empty(),"foreign diary cannot gain samples")
	check(c==before,"source career unchanged")
	check(E._prepare_match(c,"1",1).is_empty(),"future match rejected")
	var damaged:=c.duplicate(true)
	damaged["profile_match_archive"]["identity_by_match"]["1"]["npc_1"]["operator_id"]="you"
	var failed: Dictionary={}
	check(E._settlement_view(damaged,"you","1",2,failed).is_empty(),"duplicate operator fails closed")
	check(failed.has("1") and failed["1"].is_empty(),"failed validation cached locally")
	check(E._settlement_view(damaged,"npc_5","1",2,failed).is_empty(),"failed cache never grants access")
	var history: Array=[]
	for i in range(1,26):
		add(c,str(i),i)
		history.append({"profile_match_id":str(i)})
	var refs:=M.history(c,"you",history,25)
	var views:=M.recent_views(c,"you",history,25)
	check(refs.size()==20 and views.size()==20,"existing twenty-match window preserved")
	var actual: Array=[]
	for view in views: actual.append({"profile_match_id":view["event"]})
	check(actual==refs and refs[0]["profile_match_id"]=="6","identical ordered history")
	check(M.has_encounter(c,"you","uid_1",history,25),"known encounter visible")
	check(not M.has_encounter(c,"npc_outsider","uid_1",history,25),"foreign history remains private")
	if M.SimBatch.enabled:
		var archive: Dictionary=c.profile_match_archive
		var prior:=["2","4","5","7","9","11","12"]
		var request: Array=[M.SimBatch.ENCOUNTER_OVERLAP,archive.maps,archive.identity_by_match,{"uid_1":{}},4,12]
		archive.identity_by_match["5"]["npc_1"].account_uid="other"
		check(M.SimBatch.run(prior,request)==PackedFloat64Array([7,1,3,4,5]),"prior card dates, identities and order")
		request[3]={"unknown":{}}
		check(M.SimBatch.run(prior,request)==PackedFloat64Array([7]),"unseen account has no samples")
		archive.identity_by_match["4"].erase("npc_2")
		check(M.SimBatch.run(prior,request).is_empty(),"damaged board replays in script")
	print("IDENTITY ENCOUNTER CACHE: %d checks; %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
