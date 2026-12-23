extends "res://scripts/darknet_service/common.gd"

static func extension_available(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	if contract.is_empty(): return false
	var a:=loan_account(c,contract,executor)
	if a.is_empty(): return false
	var status:=str(progress(c).get("status","")) if executor=="you" else npc_progress(c,contract,day)
	return status=="ACTIVE" and Terms.can_extend(contract,int(a["data"]["elo"]),day)

static func request_extension(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	if not extension_available(c,contract,executor,day) or contract.has("extension_request"): return false
	var helper:=str(contract.get("helper",""))
	if actual_busy(c,executor) or actual_busy(c,str(contract["client"])) or (not helper.is_empty() and actual_busy(c,helper)): return false
	contract["extension_request"]={"day":day,"days":Business.extension_days(contract),"old_due":int(contract["deadline"]),"status":"PENDING"}
	return true

static func extend_order(c: Dictionary,contract: Dictionary,executor: String,day: int,approve: bool=true) -> bool:
	var request: Dictionary=contract.get("extension_request",{})
	if request.get("status","")!="PENDING" or int(request.get("old_due",-1))!=int(contract.get("deadline",0)): return false
	if not extension_available(c,contract,executor,day): return false
	var helper:=str(contract.get("helper",""))
	if actual_busy(c,executor) or actual_busy(c,str(contract["client"])) or (not helper.is_empty() and actual_busy(c,helper)): return false
	if not approve:
		request["status"]="DECLINED"
		request["resolved"]=day
		return true
	var a:=loan_account(c,contract,executor)
	if a.is_empty(): return false
	if not Terms.extend(contract,int(a["data"]["elo"]),day): return false
	contract["deadline"]=int(request["old_due"])+int(request["days"])
	request["status"]="ACCEPTED"
	request["resolved"]=day
	return true

static func npc_extension_decision(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	var a:=loan_account(c,contract,executor)
	if a.is_empty(): return false
	var maps:=int(contract.get("completed_maps",0))
	var progress:=Terms.achieved(contract,int(a["data"]["elo"]),maps)
	var remaining:=Terms.distance(contract)-progress
	var elapsed:=maxi(1,day-int(contract.get("accepted",day))+1)
	var extra:=int(contract.get("extension_request",{}).get("days",7))
	var expected:=float(progress)*float(extra)/elapsed
	var loyal:=Business.repeat_priority(Work.customer(state(c),str(contract.get("client",""))),day)>0
	return expected>=float(remaining)*(0.55 if loyal else 0.75) or progress*5>=Terms.distance(contract)*4

static func actual_busy(c: Dictionary,owner: String) -> bool:
	if owner=="you": return Accounts.session_busy(c)
	var q: Dictionary=c.get("shared_faceit_queue",{}).get("human",{})
	for id in q.get("ids",[])+q.get("party",[]):
		if Accounts.owner_id(str(id))==owner: return true
	for game in c.get("live_faceit",{}).get("active",[]):
		var lobby: Dictionary=game.get("lobby",{})
		for p in lobby.get("ours",[])+lobby.get("theirs",[]):
			if Accounts.owner_id(str(p.get("id","")))==owner: return true
	return false

static func _restore_customer(c: Dictionary,a: Dictionary,active: Dictionary,day: int) -> void:
	var ac:=Accounts.state(c)
	var slot:=str(active.get("return_slot",""))
	if slot.is_empty() or ac["own"].has(slot):
		Trade._give(c,"you",a)
		return
	var meta: Dictionary=active.get("return_meta",{}).duplicate(true)
	meta.merge({"name":a["name"],"owner":"you","account_uid":a["uid"],"created":a["created"],"data":a["data"].duplicate(true)},true)
	meta.erase("locked")
	meta.erase("darknet_contract")
	# Return snapshots can predate the selective-disclosure implementation.
	LinkConsent.strip_account_consent(meta)
	meta["avatar_seed"]=str(a.get("avatar_seed",meta.get("avatar_seed",a["uid"])))
	meta["avatar_choice"]=int(a.get("avatar_choice",meta.get("avatar_choice",-1)))
	meta["avatar_portrait"]=int(a.get("avatar_portrait",meta.get("avatar_portrait",-1)))
	Trade.move_account_graph(c,a,"you:"+slot)
	var empty: bool=ac["own"].is_empty()
	ac["own"][slot]=meta
	if empty:
		var fresh:=Accounts._fresh()
		fresh.merge(a["data"],true)
		for key in Accounts.ACCOUNT_KEYS: c[key]=fresh[key]
		ac["own"][slot]["data"]={}
		ac["active"]=slot
		ac["signed_in"]=false

static func progress(c: Dictionary) -> Dictionary:
	var active: Dictionary = state(c)["active"]
	if active.is_empty(): return {}
	var a := loan_account(c,active,"you")
	if a.is_empty(): return {"status":"MISSING"}
	var elo := int(a["data"].get("elo",650))
	var observed_maps := maxi(0,int(a["data"].get("matches",0))-int(active["start_matches"]))
	var maps := mini(observed_maps,int(active.get("completed_maps",observed_maps)))
	var done := Terms.achieved(active,elo,maps)
	var reached := Terms.distance(active)>0 and done>=Terms.distance(active)
	var status := "ACTIVE"
	if not Policy.is_boost(active): status="SERVICE_REMOVED"
	elif Moderation.banned(c,"you") or Moderation.banned(c,str(active["client"])) or (not str(active.get("helper","")).is_empty() and (Moderation.banned(c,str(active["helper"])) or Moderation.banned(c,str(active.get("helper_account",active["helper"]))))): status="BANNED"
	elif int(active.get("ready_day",0))>0: status="READY"
	elif not _partner_valid(c,active) or player_tier(c)=="T1" or (not str(active.get("helper","")).is_empty() and (worker_tier(c,Trade.person(c,str(active["helper"])))=="T1" or bool(Trade.person(c,str(active["helper"])).get("faceit_no_account",false)))): status="INELIGIBLE"
	elif int(c.get("day",1))>int(active["deadline"]): status="EXPIRED"
	elif reached: status="READY"
	var settlement := Terms.settlement(active,done,status=="READY",status in ["BANNED","SERVICE_REMOVED"])
	var payable:=int(settlement["paid"])
	var share:=Ledger.share(payable,not str(active.get("helper","")).is_empty())
	return {"status":status,"elo":elo,"maps":maps,"achieved":done,"payable":payable-share,"helper_payable":share,"fee":settlement["fee"],"refund":settlement["refund"]}
