extends "res://scripts/darknet_service/common.gd"

const Bids = preload("res://scripts/darknet_service/bids.gd")
const Contracts = preload("res://scripts/darknet_service/contracts.gd")
const Helpers = preload("res://scripts/darknet_service/helpers.gd")
const Orders = preload("res://scripts/darknet_service/orders.gd")
const Workers = preload("res://scripts/darknet_service/workers.gd")

# Never transfer a disputed loan or distribute escrow before proving live
# ownership. Historical evidence is not removed and no recovery is inferred.
static func _return_safe(c: Dictionary,s: Dictionary,contract: Dictionary,executor: String) -> bool:
	if Ledger.settlement_key(contract,executor).is_empty(): return false
	if not Ledger.unique_loan(s,contract,executor) or Ledger.already_settled(s,contract,executor): return false
	if not bool(contract.get("account_profile_v2",false)): return false
	var a := loan_account(c,contract,executor)
	if a.is_empty(): return false
	if not Ledger.unique_live_uid(c,str(a["uid"]),executor,str(a["slot"])): return false
	var client := str(contract.get("client",""))
	if client!="you":
		var recipient := Trade.person(c,client)
		if recipient.is_empty() or recipient.has("retired_day") or bool(recipient.get("retired",false)): return false
	# Existing original slots can be occupied by another legitimate UID.
	# The normal return path allocates a different slot, never overwrites it.
	return Trade.inventory(c,client).size()<Accounts.LIMIT

static func risk(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	if not Policy.is_boost(contract) or not bool(contract.get("account_profile_v2",false)): return false
	var s:=state(c)
	if not Ledger.unique_loan(s,contract,executor) or Ledger.already_settled(s,contract,executor): return false
	var a := loan_account(c,contract,executor)
	if a.is_empty(): return false
	var observed := maxi(0,int(a["data"].get("matches",0))-int(contract["start_matches"]))
	var maps := mini(observed,int(contract.get("completed_maps",observed)))
	var seen := int(contract.get("risk_seen",0))
	if maps>seen and not Ledger.unique_live_uid(c,str(a["uid"]),executor,str(a["slot"])): return false
	contract["risk_seen"]=maxi(seen,maps)
	for n in range(seen+1,maps+1):
		if posmod(hash(str(contract["id"])+"/moderation/"+str(n)),10000) >= 30: continue
		var m := Moderation.state(c)
		var targets: Array=[executor,str(contract["client"])]
		var helper:=str(contract.get("helper",""))
		if not helper.is_empty(): targets.append(helper)
		for id in targets:
			if not Moderation.banned(c,id,day): m["total_bans"]=int(m["total_bans"])+1
			m["bans"][id]=maxi(int(m["bans"].get(id,0)),day+7)
		m["serial"]=int(m["serial"])+1
		var entry := {"number":m["serial"],"target":Moderation.account_key(c,executor),"reason":"DARKNET CONTRACT","status":"BANNED","opened":day,"due":day,"closed":day,"reports":[],"ban_days":7,"account_uid":contract["uid"],"automatic":true}
		m["log"].push_front(entry)
		if executor=="you": m["personal_log"].push_front(entry.duplicate(true))
		while m["log"].size()>Moderation.MAX_LOG: m["log"].pop_back()
		while m["personal_log"].size()>256: m["personal_log"].pop_back()
		return true
	return false

# Rebinding preserves the operator and the agreed split. Never replace
# a disputed account, switch mid-match, create accounts or move escrow.
static func helper_rebind_options(c: Dictionary,active: Dictionary,elo: int) -> Array:
	var result: Array=[]
	var owner:=str(active.get("helper",""))
	if owner.is_empty() or not _partner_valid(c,active): return result
	var day:=int(c.get("day",1))
	if Moderation.banned(c,owner,day) or Contracts.actual_busy(c,owner) or worker_tier(c,Trade.person(c,owner))=="T1": return result
	var current:=str(active.get("helper_account",owner))
	if Moderation.banned(c,current,day): return result
	var slots: Array=[owner]
	for alias in Accounts.aliases_for(c,owner): slots.append(str(alias["id"]))
	for slot in slots:
		if slot==current or Moderation.banned(c,str(slot),day): continue
		var account:=helper_account(c,owner,str(slot))
		if account.is_empty(): continue
		var score:=Duo.slot_score(elo,int(active["target"]),int(account["elo"]))
		if score<0: continue
		account["score"]=score
		result.append(account)
	result.sort_custom(func(a,b):return int(a["score"])<int(b["score"]) if a["score"]!=b["score"] else str(a["slot"])<str(b["slot"]))
	return result

static func _rebind_helper(c: Dictionary,active: Dictionary,executor: String,slot: String) -> bool:
	if not Policy.is_boost(active) or int(active.get("ready_day",0))>0 or int(c.get("day",1))>int(active.get("deadline",0)) or Contracts.actual_busy(c,executor) or Contracts.actual_busy(c,str(active.get("client",""))): return false
	var loan:=loan_account(c,active,executor)
	if loan.is_empty(): return false
	for option in helper_rebind_options(c,active,int(loan["data"]["elo"])):
		if str(option["slot"])!=slot: continue
		active["helper_account"]=slot
		active["helper_uid"]=option["uid"]
		active["helper_account_changed_day"]=int(c.get("day",1))
		active["helper_account_changes"]=int(active.get("helper_account_changes",0))+1
		return true
	return false

static func rebind_player_helper(c: Dictionary,slot: String) -> bool:
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or Contracts.progress(c).get("status")!="ACTIVE" or Accounts.active_id(c)!=str(active["slot"]) or not Accounts.signed_in(c): return false
	var owner:=str(active.get("helper",""))
	var current:=helper_account(c,owner,str(active.get("helper_account",owner)))
	if current.is_empty() or absi(int(current["elo"])-int(c.get("elo",650)))<=Duo.MAX_GAP: return false
	var rules=load("res://scripts/faceit_rules.gd")
	if not bool(rules.can_message(c,slot)): return false
	return _rebind_helper(c,active,"you",slot)

static func _repair_duo_gap(c: Dictionary,active: Dictionary,executor: String) -> void:
	var owner:=str(active.get("helper",""))
	if owner.is_empty() or not _partner_valid(c,active) or Trade.busy(c,owner) or Trade.busy(c,executor): return
	var loan:=loan_account(c,active,executor)
	if loan.is_empty(): return
	var elo:=int(loan["data"]["elo"])
	var current:=helper_account(c,owner,str(active.get("helper_account",owner)))
	if current.is_empty() or absi(int(current["elo"])-elo)<=Duo.MAX_GAP: return
	var options:=helper_rebind_options(c,active,elo)
	if not options.is_empty(): _rebind_helper(c,active,executor,str(options[0]["slot"]))

static func helper_allowed(c: Dictionary,offer: Dictionary,executor: String,helper: String,day: int,agreed_price: int=-1) -> bool:
	if not Policy.is_boost(offer) or helper==executor or not Helpers._helper_base_allowed(c,offer,helper,day): return false
	var s:=state(c)
	var p:=Trade.person(c,helper)
	var lead:=Trade.person(c,executor)
	if lead.is_empty() or Trade.busy(c,helper) or helper_slot(c,helper,int(offer["start"]),int(offer["target"])).is_empty(): return false
	var share:=Helpers.helper_share(offer,agreed_price)
	if share<=0: return false
	var parties=load("res://scripts/npc_parties.gd")
	var bond: Dictionary=parties.bond(lead,p)
	var reverse: Dictionary=parties.bond(p,lead)
	if not parties.compatible(lead,p,bond) or not parties.compatible(p,lead,reverse): return false
	if maxi(int(bond["tension"]),int(reverse["tension"]))>=30 or maxi(int(bond["cooldown"]),int(reverse["cooldown"]))>day: return false
	var lead_signal:=Work.partner_signal(Work.profile(s,executor).get("partners",{}),helper,day)
	var helper_signal:=Work.partner_signal(Work.profile(s,helper).get("partners",{}),executor,day)
	if lead_signal["kind"]=="COOLDOWN" or helper_signal["kind"]=="COOLDOWN": return false
	var affinity:=minf(float(lead_signal["score"]),float(helper_signal["score"]))
	var friends: bool=parties.friends(lead,p,bond) and parties.friends(p,lead,reverse)
	var trust:=mini(int(bond["trust"]),int(reverse["trust"]))
	var familiar: bool =friends or affinity>0.0 or (mini(int(bond["games"]),int(reverse["games"]))>=3 and trust>=55)
	var needed:=Policy.estimated_maps(offer,int(lead.get("elo",650)))
	var chance:=Duo.consent_chance(share,needed,int(Market.funds(c,helper)["available"]),familiar,trust,affinity,Workers.worker_allowed(c,p,day),Work.observed_hourly(s,helper))
	return Duo.accepts(str(offer["id"]),helper,day,chance)

static func choose_helper(c: Dictionary,offer: Dictionary,executor: String,day: int,workers: Array,agreed_price: int=-1) -> String:
	if not Policy.is_boost(offer) or Helpers.helper_share(offer,agreed_price)<=0: return ""
	var person:=Trade.person(c,executor)
	if person.is_empty() or worker_tier(c,person)!="": return ""
	var s:=state(c)
	var life: Dictionary=person.get("career_life",{})
	var known: Dictionary={}
	for id in life.get("relations",{}): known[id]=true
	for id in life.get("social_bonds",{}): known[id]=true
	var partners: Dictionary=Work.profile(s,executor).get("partners",{})
	var established:=false
	for id in partners:
		if Work.partner_signal(partners,str(id),day)["kind"]=="TRUSTED": established=true; break
	# A lead is more likely to share a valuable or demanding contract;
	# do not pair every cheap job or manufacture social relationships.
	var share:=Helpers.helper_share(offer,agreed_price)
	var chance:=clampi(18+mini(35,share*3)+mini(15,Terms.distance(offer)/25)+(30 if established else 0),15,85)
	if posmod(hash(str(offer["id"])+"/duo/"+executor),100)>=chance: return ""
	var shortlist: Array=[]
	for w in workers:
		var id:=str(w.get("id",""))
		if id==executor or id==str(offer.get("client","")) or id.is_empty(): continue
		var candidate:=Trade.person(c,id)
		if candidate.is_empty() or Balance.skill_elo(float(candidate.get("skill",34.0)))<int(offer["target"]): continue
		if not Helpers._helper_base_allowed(c,offer,id,day): continue
		var partner_status:=Work.partner_signal(partners,id,day)
		if partner_status["kind"]=="COOLDOWN": continue
		var familiar: bool=bool(known.has(id)) or partner_status["kind"] in ["KNOWN","TRUSTED"]
		# A first paid introduction does not require the helper to register
		# as a solo worker. Prefer actual acquaintances and proven partners.
		var score:=float(rating(s,id))+float(partner_status["score"])+(50.0 if familiar else 0.0)+(10.0 if bool(w.get("worker",false)) else 0.0)
		score+=float(posmod(hash(str(offer["id"])+"/rank/"+id),21))
		shortlist.append({"id":id,"score":score})
	shortlist.sort_custom(func(a,b):return float(a["score"])>float(b["score"]) if a["score"]!=b["score"] else str(a["id"])<str(b["id"]))
	var checked:=0
	var best:=""
	var best_score:=-INF
	for entry in shortlist:
		var helper:=str(entry["id"])
		if not helper_allowed(c,offer,executor,helper,day,agreed_price): continue
		checked+=1
		var capacity:=Work.duo_capacity(person,Trade.person(c,helper),day,c,Terms.distance(offer))
		if Work.duo_capacity_allowed(capacity,Terms.distance(offer)):
			# More shared sessions and days reduce schedule risk without
			# promising wins or imposing a minimum number of played maps.
			var score:=float(entry["score"])+mini(30,int(capacity["shared"])*3)+int(capacity["days"])*3
			if score>best_score: best=helper; best_score=score
		if checked>=8: break
	return best

static func accept_npc(c: Dictionary,offer: Dictionary,executor: String,day: int,helper: String="",flexible: bool=false) -> bool:
	if not Policy.is_boost(offer): return false
	if not bool(offer.get("reserved",false)) and not Terms.valid_new_order(int(offer["start"]),int(offer["target"])): return false
	var priority:=Business.priority_workers(offer,day)
	if not Business.priority_allows(offer,executor,day): return false
	var s := state(c)
	var client := str(offer["client"])
	var person := Trade.person(c,executor)
	if bool(s.get("posted_initialized",false)) or bool(offer.get("reserved",false)):
		var posted: Dictionary=s["posted"].get(str(offer.get("id","")),{})
		if posted.is_empty() or posted!=offer or not bool(posted.get("reserved",false)) or int(posted.get("escrow",0))!=int(posted.get("price",0)) or not Orders._valid_post(c,posted,day): return false
	if executor==str(s["active"].get("helper","")) or s["posted_clients"].has(executor) or s["npc_helpers"].has(executor): return false
	if not helper.is_empty() and worker_tier(c,person)!="": return false
	if float(person.get("condition",{}).get("fatigue",0.0))>=55.0: return false
	if executor==client or s["npc_active"].size()>=NPC_CAP or s["npc_active"].has(executor) or s["npc_clients"].has(executor) or not Workers.worker_allowed(c,person,day,priority.has(executor)): return false
	if s["npc_clients"].has(client) or s["npc_active"].has(client) or not Trade.eligible(c,client,day) or Trade.busy(c,client) or Trade.busy(c,executor): return false
	if Trade.inventory(c,executor).size()>=Accounts.LIMIT or (client!="you" and not Accounts.aliases_for(c,client).is_empty()): return false
	var uid := str(offer["uid"])
	var a := Trade.find(c,client,uid)
	var debit := Wallet.wallet(c,client)
	var credit := Wallet.wallet(c,executor)
	var cost := int(offer["price"])
	if a.is_empty() or a["locked"] or not Trade.can_transfer(c,client,a) or Trade.state(c)["listings"].has(uid) or debit.is_empty() or credit.is_empty() or cost<=0 or (not bool(offer.get("reserved",false)) and int(Market.funds(c,client)["available"])<cost): return false
	if not Ledger.unique_live_uid(c,uid,client,str(a["slot"])): return false
	var base:=order_base(offer)
	if int(a["data"]["elo"])!=int(offer["start"]) or base<=0 or cost!=Policy.quote(base,int(offer.get("budget_percent",100))): return false
	var advertised:=Workers.public_worker(c,person,int(person.get("elo",650)))
	var terms:=Policy.contract_terms(base,int(advertised["tariff"]),offer,day,flexible)
	if terms.is_empty(): return false
	var negotiated:=int(terms["quote"])
	if negotiated>cost: return false
	var partner_slot:=helper_slot(c,helper,int(offer["start"]),int(offer["target"])) if not helper.is_empty() else ""
	if not helper.is_empty() and (not helper_allowed(c,offer,executor,helper,day,negotiated) or partner_slot.is_empty() or not Work.duo_schedule(person,Trade.person(c,helper),day,c,Terms.distance(offer))): return false
	var refund:=cost-negotiated
	var capacity_curve:=Orders.npc_capacity(c,person,day,28,Terms.distance(offer)) if helper.is_empty() else Work.duo_capacity_curve(person,Trade.person(c,helper),day,c,Terms.distance(offer),28)
	var return_meta: Dictionary={}
	if client=="you":
		Accounts.picker_slots(c,true)
		return_meta=Accounts.state(c)["own"][a["slot"]].duplicate(true)
		return_meta.erase("data")
		LinkConsent.strip_account_consent(return_meta)
		return_meta.erase("darknet_contract")
		return_meta.erase("locked")
	Trade._take(c,client,a,day)
	Trade._give(c,executor,a)
	var loan := Trade.find(c,executor,uid)
	var slot := str(loan["slot"])
	var record := Accounts.alias_record(c,slot)
	record["locked"]=true
	record["darknet_contract"]=true
	if bool(offer.get("reserved",false)):
		Orders._consume(c,offer)
		debit["balance"]=int(debit["balance"])+refund
		debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))-refund
	else:
		debit["balance"]=int(debit["balance"])-negotiated
		debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))+negotiated
	cost=negotiated
	var active := offer.duplicate(true)
	active["tariff_version"]=order_tariff_version(offer)
	active["price"]=cost
	active["advertised_elo"]=advertised["claimed"]
	active["tariff_percent"]=terms["tariff"]
	active["flexible"]=flexible
	active.merge({"executor":executor,"tier":worker_tier(c,person),"slot":slot,"accepted":day,"term":Policy.work_term(offer),"deadline":terms["due"],"start_matches":int(a["data"].get("matches",0)),"escrow":cost,"net_match_delta":0,"completed_maps":0,"ready_day":0,"settled_matches":[],"return_slot":a["slot"] if client=="you" else "","return_meta":return_meta},true)
	active["deadline"]=terms["due"]
	active["estimated_maps"]=Policy.estimated_maps(offer,int(advertised["claimed"]))
	active["scheduled_maps"]=Bids.bid_capacity(capacity_curve,day,int(terms["due"]),Terms.distance(offer),true)
	active["completion_forecast"]=Business.forecast(offer,int(advertised["claimed"]),int(active["scheduled_maps"]),int(active["deadline"])-day+1,Business.evidence(s,executor))
	active["helper"]=helper
	active["helper_account"]=partner_slot
	if not helper.is_empty():
		active["helper_uid"]=helper_account(c,helper,partner_slot).get("uid","")
		active["helper_since"]=day
	Work.plan(active,day,person,Trade.person(c,helper) if not helper.is_empty() else {},int(c.get("calendar",{}).get("minute",0)),c)
	active["account_profile_v2"]=true
	Ledger.begin_contract(s,active)
	s["npc_active"][executor]=active
	s["npc_clients"][client]=executor
	Workers._enroll_profession(s,executor,day)
	if not helper.is_empty():
		s["npc_helpers"][helper]=executor
		Workers._enroll_profession(s,helper,day)
	s["npc_accepted"]=int(s["npc_accepted"])+1
	return true

# Called after actual match settlement for human lobbies, background and LIVE.
static func record_npc_match(c: Dictionary,record: Dictionary,match_id: String,delta: int,day: int,result: Dictionary={}) -> void:
	if not bool(record.get("darknet_contract",false)) or not bool(record.get("locked",false)): return
	var executor := str(record.get("owner",""))
	var active: Dictionary=state(c)["npc_active"].get(executor,{})
	if active.is_empty() or not Policy.is_boost(active) or active["slot"]!=record["id"] or active["uid"]!=record.get("account_uid"): return
	if not Ledger.unique_loan(state(c),active,executor) or Ledger.already_settled(state(c),active,executor) or not Ledger.match_belongs_to_loan(result,active,executor): return
	if Moderation.banned(c,executor,day) or worker_tier(c,Trade.person(c,executor))=="T1": return
	var helper:=str(active.get("helper",""))
	if not helper.is_empty() and (not _partner_valid(c,active) or Moderation.banned(c,str(active.get("helper_account",helper)),day) or not Duo.played(result,str(record["id"]),str(active.get("helper_account",helper)))): return
	# Account statistics are recorded once by the common match settlement.
	Terms.record(active,match_id,delta,int(record["elo"]),day)

static func close_npc(c: Dictionary,executor: String,day: int,cancel: bool=false) -> bool:
	var s := state(c)
	var active: Dictionary=s["npc_active"].get(executor,{})
	if active.is_empty(): return false
	if not _return_safe(c,s,active,executor): return false
	var client := str(active["client"])
	var partner:=str(active.get("helper",""))
	if Contracts.actual_busy(c,executor) or Contracts.actual_busy(c,client) or (not partner.is_empty() and Contracts.actual_busy(c,partner)): return false
	risk(c,active,executor,day)
	var status := npc_progress(c,active,day)
	if status=="MISSING" or (status=="ACTIVE" and not cancel): return false
	if status=="ACTIVE": status="CANCELLED"
	var a := loan_account(c,active,executor)
	var debit := Wallet.wallet(c,client)
	var credit := Wallet.wallet(c,executor)
	var helper:=str(active.get("helper",""))
	var helper_wallet:=Wallet.wallet(c,helper) if not helper.is_empty() else {}
	if a.is_empty() or (client!="you" and Trade.person(c,client).is_empty()) or debit.is_empty() or credit.is_empty() or (not helper.is_empty() and helper_wallet.is_empty()): return false
	var queue=load("res://scripts/shared_faceit_queue.gd")
	var at: int=queue.stamp(day,int(c.get("calendar",{}).get("minute",0)))
	queue.leave(c,executor,at)
	if client!="you": queue.leave(c,client,at)
	var success: bool = status=="READY"
	var maps := mini(maxi(0,int(a["data"]["matches"])-int(active["start_matches"])),int(active.get("completed_maps",0)))
	var achieved:=Terms.achieved(active,int(a["data"]["elo"]),maps)
	var settlement := Terms.settlement(active,achieved,success,status in ["BANNED","SERVICE_REMOVED"])
	Helpers._record_market_boost(a,active,achieved,int(settlement["gross"]))
	Trade._take(c,executor,a,day)
	if client=="you": Contracts._restore_customer(c,a,active,day)
	else: Trade._give(c,client,a)
	var fee := int(settlement["fee"])
	var paid := int(settlement["paid"])
	var returned := int(settlement["refund"])
	var share:=Ledger.share(paid,not helper.is_empty())
	credit["balance"]=int(credit["balance"])+paid-share
	credit["darknet_service_earned"]=int(credit.get("darknet_service_earned",0))+paid-share
	if not helper.is_empty():
		helper_wallet["balance"]=int(helper_wallet["balance"])+share
		helper_wallet["darknet_service_earned"]=int(helper_wallet.get("darknet_service_earned",0))+share
		if status!="SERVICE_REMOVED": Workers._reputation(s,helper,success,share,client)
		s["npc_helpers"].erase(helper)
	debit["balance"]=int(debit["balance"])+returned
	debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))-returned
	var counter := "npc_completed" if success else "npc_failed"
	s[counter]=int(s[counter])+1
	s["npc_paid"]=int(s["npc_paid"])+paid
	s["npc_fees"]=int(s["npc_fees"])+fee
	var row := active.duplicate(true)
	row.erase("return_meta")
	row.merge({"closed":day,"status":"COMPLETED" if success else status,"paid":paid,"executor_paid":paid-share,"helper_paid":share,"fee":fee,"refund":returned,"final_elo":a["data"]["elo"],"maps":maps})
	Orders.track_outcome(s,row,executor)
	s["npc_history"].push_front(row)
	if s["npc_history"].size()>200: s["npc_history"].pop_back()
	if status!="SERVICE_REMOVED":
		Workers._reputation(s,executor,success,paid-share,client)
		Work.record(s,executor,client,helper,day,success,paid-share,maps,str(row["status"]),row,"LEAD")
		Work.note_customer(s,client,executor,day,str(row["status"]))
		if not helper.is_empty(): Work.record(s,helper,client,executor,day,success,share,maps,str(row["status"]),row,"DUO")
	Ledger.mark_settled(s,active,executor)
	BoosterRanking.record(c,s,row,executor)
	s["npc_active"].erase(executor)
	s["npc_clients"].erase(client)
	return true
