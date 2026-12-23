extends "res://scripts/darknet_service/common.gd"

const Bids = preload("res://scripts/darknet_service/bids.gd")
const Clients = preload("res://scripts/darknet_service/clients.gd")
const Contracts = preload("res://scripts/darknet_service/contracts.gd")
const Helpers = preload("res://scripts/darknet_service/helpers.gd")
const Orders = preload("res://scripts/darknet_service/orders.gd")
const Workers = preload("res://scripts/darknet_service/workers.gd")

static func customer_action(c: Dictionary,kind: String,uid: String,target: int,persist: Callable,budget_percent: int=100,manual: bool=false,expected: Dictionary={}) -> bool:
	if not persist.is_valid() or Accounts.session_busy(c): return false
	# Never share a writable branch with an order, even a failed one. Only
	# the actual read-only career validator can reuse certified archives.
	var saver:=persist.get_object() as Node
	var staged: Dictionary=saver.call("transaction_snapshot",c) if _can_preview(c,persist) and saver.has_method("transaction_snapshot") else c.duplicate(true)
	var day:=int(c.get("day",1))
	var ok:=false
	if kind=="post":
		ok=Orders.post_customer(staged,uid,target,day,budget_percent,manual)
	elif kind=="choose":
		var job:=customer_order(staged)
		if not job.is_empty() and bool(job.get("manual_choice",false)) and str(job.get("executor","")).is_empty():
			var pool:=Bids._market_pool(staged,day,{})
			for candidate in Bids.customer_bids(staged,pool):
				if str(candidate["id"])!=uid or bool(candidate["flexible"])!=(target==1): continue
				if not expected.is_empty() and (int(expected.get("quote",-1))!=int(candidate["quote"]) or int(expected.get("due",-1))!=int(candidate["due"])): continue
				ok=assign_npc(staged,job,uid,day,Clients.choose_helper(staged,job,uid,day,pool["helpers"],int(candidate["quote"])),bool(candidate["flexible"]))
				break
	elif kind in ["auto","manual"]:
		var job:=customer_order(staged)
		if not job.is_empty() and str(job.get("executor","")).is_empty() and Orders._valid_post(staged,job,day):
			job["manual_choice"]=kind=="manual"
			ok=true
	elif kind in ["extend","decline_extension"]:
		var contract:=customer_order(staged)
		var executor:=str(contract.get("executor",""))
		if not executor.is_empty(): ok=Contracts.extend_order(staged,contract,executor,day,kind=="extend")
	elif kind=="cancel":
		var s:=state(staged)
		var executor:=str(s["npc_clients"].get("you",""))
		ok=Clients.close_npc(staged,executor,day,true) if not executor.is_empty() else Orders.refund_post(staged,str(s["posted_clients"].get("you","")),day)
	if not ok or not bool(persist.call(staged)): return false
	c.clear()
	c.merge(staged)
	return true

static func compete(c: Dictionary,token: String,flexible: bool=false,feedback: Dictionary={}) -> bool:
	var terms:=_winning_bid(c,token,flexible,feedback)
	if terms.is_empty(): return false
	return Helpers.accept(c,token,int(terms["quote"]),int(terms["due"]),flexible,feedback)

# Selection must not touch the loan, the customer's wallet or the active account.
static func _winning_bid(c: Dictionary,token: String,flexible: bool,feedback: Dictionary={}) -> Dictionary:
	var blocked:=player_work_block(c)
	if not blocked.is_empty(): return Helpers._no_bid(feedback,blocked)
	for job in Orders.offers(c):
		if str(job["id"])!=token: continue
		if not bool(job.get("reserved",false)):
			if flexible: return Helpers._no_bid(feedback,"Для этого заказа нет встречных предложений.")
			if not feedback.get("expected",{}).is_empty(): return Helpers._no_bid(feedback,"Условия заказа изменились. Проверь их заново.")
			return {"quote":-1,"due":-1}
		blocked=Helpers.bid_block(c,job)
		if not blocked.is_empty(): return Helpers._no_bid(feedback,blocked)
		var day:=int(c.get("day",1))
		var elo:=player_claimed_elo(c)
		var s:=state(c)
		var tariff:=Helpers.player_tariff(c)
		var terms:=Policy.contract_terms(order_base(job),tariff,job,day,flexible)
		if terms.is_empty(): return Helpers._no_bid(feedback,"Встречные условия больше недоступны." if flexible else "Для заказа нет действующих условий.")
		if int(terms["quote"])>int(job["price"]): return Helpers._no_bid(feedback,"Твоя цена $%d выше бюджета заказчика $%d."%[terms["quote"],job["price"]])
		var expected: Dictionary=feedback.get("expected",{})
		if not expected.is_empty() and expected!=Helpers.bid_confirmation(job,terms):
			return Helpers._no_bid(feedback,"Условия изменились. Проверь новую цену, цель и срок.")
		var me: Dictionary={"id":"you","claimed":elo,"tariff":tariff,"rating":rating(s,"you"),"tier":player_tier(c),"fatigue":float(c.get("condition",{}).get("fatigue",0.0)),"customers":Work.profile(s,"you").get("customers",{}),"chosen_mode":flexible,"capacity_curve":Orders.player_capacity(c,day),"evidence":Business.evidence(s,"you")}
		# Do not forecast the whole market for an ineligible offer.
		if Bids.ranked_bids([me],job,day,s).is_empty(): return Helpers._no_bid(feedback,"Твой отклик не прошёл проверку условий заказа.")
		var workers: Array=Bids._market_pool(c,day,{},job)["workers"]
		workers.append(me)
		var bids:=Bids.ranked_bids(workers,job,day,s)
		if bids.is_empty(): return Helpers._no_bid(feedback,"Нет подходящих откликов по этому заказу.")
		if str(bids[0]["id"])!="you": return Helpers._no_bid(feedback,"Другой отклик занял первое место. Заказ тебе не назначен.")
		return {"quote":bids[0]["quote"],"due":bids[0]["due"]}
	return Helpers._no_bid(feedback,Helpers._unlisted_reason(c,token))

# Customer and worker dashboards use the same real settlement inputs.
static func customer_progress(c: Dictionary,row: Dictionary) -> Dictionary:
	var executor:=str(row.get("executor",""))
	if executor.is_empty(): return {"status":"MISSING"}
	var a:=loan_account(c,row,executor)
	if a.is_empty(): return {"status":"MISSING"}
	var elo:=int(a["data"].get("elo",row["start"]))
	var maps:=mini(maxi(0,int(a["data"].get("matches",0))-int(row.get("start_matches",0))),int(row.get("completed_maps",0)))
	var done:=Terms.achieved(row,elo,maps)
	var status:=npc_progress(c,row,int(c.get("day",1)))
	var settlement:=Terms.settlement(row,done,status=="READY",status in ["BANNED","SERVICE_REMOVED"])
	return {"status":status,"elo":elo,"maps":maps,"achieved":done,"refund":settlement["refund"],"payable":settlement["paid"]}

# Called only by normal ranked settlement, after the account's match delta
# and statistics are committed. Account switching never calls this hook.
static func record_match(c: Dictionary,result: Dictionary) -> void:
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or not Policy.is_boost(active) or not Accounts.has_account(c): return
	var slot:=Accounts.active_id(c)
	if slot!=str(active.get("slot","")) or loan_account(c,active,"you").is_empty(): return
	if not Ledger.unique_loan(state(c),active,"you") or Ledger.already_settled(state(c),active,"you") or not Ledger.match_belongs_to_loan(result,active,"you"): return
	if Moderation.banned(c,"you"): return
	var helper:=str(active.get("helper_account",""))
	if not helper.is_empty() and (not _partner_valid(c,active) or Moderation.banned(c,helper) or not Ledger.duo_match(result,helper)): return
	# Preserve existing loans, their original escrow and already played maps.
	if not active.has("completed_maps"):
		active["completed_maps"]=maxi(0,int(c.get("matches",0))-int(active.get("start_matches",0))-1)
		active["net_match_delta"]=int(c.get("elo",650))-int(active["start"])-int(result.get("elo_delta",0))
	if Terms.record(active,str(result.get("profile_match_id","")),int(result.get("elo_delta",0)),int(c.get("elo",650)),int(c.get("day",1))):
		var totals:=state(c)
		totals["work_maps"]=int(totals["work_maps"])+1
		var rounds: Array=result.get("rounds",[])
		totals["work_rounds"]=int(totals["work_rounds"])+rounds.size()

static func close(c: Dictionary, claim: bool) -> bool:
	var s := state(c)
	var active: Dictionary = s["active"]
	if active.is_empty() or Accounts.session_busy(c): return false
	if not Clients._return_safe(c,s,active,"you"): return false
	var removed:=not Policy.is_boost(active)
	if removed or Clients.risk(c,active,"you",int(c.get("day",1))) or Moderation.banned(c,"you") or Moderation.banned(c,str(active["client"])): claim=false
	var p := Contracts.progress(c)
	if p.get("status")=="MISSING" or (claim and p.get("status")!="READY"): return false
	var client := str(active["client"])
	if Contracts.actual_busy(c,client) or (not str(active.get("helper","")).is_empty() and Contracts.actual_busy(c,str(active["helper"]))): return false
	var a := loan_account(c,active,"you")
	var customer := Trade.person(c,client)
	var refund := Wallet.wallet(c,client)
	var player := Wallet.wallet(c,"you")
	if a.is_empty() or customer.is_empty() or refund.is_empty() or player.is_empty(): return false
	if not Trade.can_transfer(c,"you",a): return false
	var helper:=str(active.get("helper",""))
	var helper_wallet:=Wallet.wallet(c,helper) if not helper.is_empty() else {}
	if not helper.is_empty() and helper_wallet.is_empty(): return false
	var completed: bool=p["status"]=="READY"
	var settlement:=Terms.settlement(active,int(p.get("achieved",0)),completed,p["status"] in ["BANNED","SERVICE_REMOVED"])
	Helpers._record_market_boost(a,active,int(p.get("achieved",0)),int(settlement["gross"]))
	var was_active := Accounts.active_id(c)==str(a["slot"])
	Trade._take(c,"you",a,int(c.get("day",1)))
	Trade._give(c,client,a)
	if was_active and Accounts.state(c)["own"].has(str(active["previous"])):
		Accounts._activate(c,str(active["previous"]))
		Accounts.state(c)["signed_in"]=bool(active["previous_signed"])
	var before_income := Memories.income(c)
	var fee:=int(settlement["fee"])
	var earned:=int(settlement["paid"])
	var returned:=int(settlement["refund"])
	var share:=Ledger.share(earned,not helper.is_empty())
	if not helper.is_empty():
		helper_wallet["balance"]=int(helper_wallet["balance"])+share
		helper_wallet["darknet_service_earned"]=int(helper_wallet.get("darknet_service_earned",0))+share
		if not removed: Workers._reputation(s,helper,completed,share,client)
	earned-=share
	player["balance"]=int(player["balance"])+earned
	player["darknet_service_earned"]=int(player.get("darknet_service_earned",0))+earned
	refund["balance"]=int(refund["balance"])+returned
	refund["darknet_service_spent"]=int(refund.get("darknet_service_spent",0))-returned
	s["earned"]=int(s["earned"])+earned
	Memories.income_changed(c,before_income)
	s["fees"]=int(s["fees"])+fee
	var counter:="completed" if completed else "cancelled"
	s[counter]=int(s[counter])+1
	var record := active.duplicate(true)
	record.merge({"closed":int(c.get("day",1)),"final_elo":p["elo"],"maps":p["maps"],"paid":earned,"helper_paid":share,"fee":fee,"refund":returned,"status":"COMPLETED" if completed else (str(p.get("status")) if p.get("status") in ["BANNED","EXPIRED","INELIGIBLE","SERVICE_REMOVED"] else "CANCELLED")})
	Orders.track_outcome(s,record,"you")
	s["history"].push_front(record)
	if s["history"].size()>100: s["history"].pop_back()
	if not removed:
		Workers._reputation(s,"you",completed,earned,client)
		Work.record(s,"you",client,helper,int(record["closed"]),completed,earned,int(record["maps"]),str(record["status"]),record,"LEAD")
		Work.note_customer(s,client,"you",int(record["closed"]),str(record["status"]))
		if not helper.is_empty(): Work.record(s,helper,client,"you",int(record["closed"]),completed,share,int(record["maps"]),str(record["status"]),record,"DUO")
	Ledger.mark_settled(s,active,"you")
	BoosterRanking.record(c,s,record,"you")
	s["active"]={}
	return true

# Only the game's read-only validator can use a narrow snapshot. Keep full
# isolation for external callbacks and for legacy account migrations.
static func _can_preview(c: Dictionary, persist: Callable) -> bool:
	if persist.get_method() != &"stage_career": return false
	var saver:=persist.get_object() as Node
	if not is_instance_valid(saver) or not saver.is_inside_tree() or saver.get_node_or_null("/root/SaveManager")!=saver: return false
	var ac: Variant=c.get("faceit_accounts")
	return ac is Dictionary and bool(ac.get("account_schema_v5",false)) and bool(ac.get("account_schema_v4",false)) and ac.get("npc") is Dictionary and ac.get("own") is Dictionary and ac["own"].has(str(ac.get("active","")))

static func _preview(c: Dictionary, bid: bool) -> Dictionary:
	var view:=c.duplicate()
	# These accessors may fill defaults even during a read. No loan, account
	# transfer or money mutation is allowed until after selection succeeds.
	var domains:=["darknet_service"]
	if bid: domains.append_array(["darknet_market","career_planner"])
	for key in domains:
		if view.get(key) is Dictionary: view[key]=view[key].duplicate(true)
	return view

static func action(c: Dictionary, kind: String, token: String, persist: Callable, nickname: Variant=null, feedback: Dictionary={}) -> bool:
	feedback.erase("reason")
	if not persist.is_valid(): return Helpers._reject(feedback,"Сервис сохранения недоступен. Изменения не применены.")
	var bid:=kind in ["bid","bid_flexible"]
	# Never replace an owned career while a cooperative writer still holds
	# its live branches. Autonomous assignment does not use this UI entry point.
	if bid or kind=="accept":
		if c.has(Checkpoint.CALENDAR_KEY): return Helpers._reject(feedback,"Дождись конца текущего шага игрового времени и повтори отклик.")
		if c.has(Checkpoint.KEY): return Helpers._reject(feedback,"Дождись завершения текущей операции и повтори отклик.")
	if Accounts.session_busy(c): return Helpers._reject(feedback,"Сначала выйди из очереди или заверши матч FACEIT.")
	# The fast retry guard is read-only. Availability and social migration
	# must run on the staged career, never on a failed live transaction.
	if kind in ["duo","invite_duo"] and Duo.decision(c.get("darknet_service",{}).get("active",{}),Accounts.owner_id(token),int(c.get("day",1)))!="": return false
	var profile:=kind in ["register","update_claim"]
	var narrow:=(profile or bid) and _can_preview(c,persist)
	var staged:=_preview(c,bid) if narrow else c.duplicate(true)
	var ok := false
	if profile:
		var registered := player_registered(staged)
		var action_allowed := (kind == "register" and not registered) or (kind == "update_claim" and registered)
		ok = action_allowed and token.is_valid_int() and set_player_profile(staged, token.to_int(), nickname)
	elif bid and narrow:
		var flexible:=kind=="bid_flexible"
		var terms:=_winning_bid(staged,token,flexible,feedback)
		if terms.is_empty(): return false
		# Detach every write target before the first transfer. These two large
		# archives are never used or modified by a loan. Do not edit live c.
		staged.erase("world_prehistory")
		staged.erase("profile_match_archive")
		staged=staged.duplicate(true)
		for key in ["world_prehistory","profile_match_archive"]:
			if c.has(key): staged[key]=c[key]
		ok=Helpers.accept(staged,token,int(terms["quote"]),int(terms["due"]),flexible,feedback)
	elif bid:
		ok=compete(staged,token,kind=="bid_flexible",feedback)
	elif kind=="accept":
		ok=Helpers.accept(staged,token,-1,-1,false,feedback)
	else:
		ok = Helpers.add_helper(staged,token) if kind=="duo" else Helpers.invite_helper(staged,token) if kind=="invite_duo" else Helpers.release_helper(staged) if kind=="release_duo" else Clients.rebind_player_helper(staged,token) if kind=="rebind_duo" else Contracts.request_extension(staged,state(staged)["active"],"you",int(staged.get("day",1))) if kind=="extend" else close(staged,kind=="claim") if kind in ["claim","cancel"] else false
	if ok and kind=="extend":
		var row: Dictionary=state(staged)["active"]
		var day:=int(staged.get("day",1))
		Contracts.extend_order(staged,row,"you",day,Contracts.npc_extension_decision(staged,row,"you",day))
	# Persist a real refusal, but do not commit a failed validation.
	var declined:=not ok and kind in ["duo","invite_duo"] and Duo.decision(state(staged)["active"],Accounts.owner_id(token),int(staged.get("day",1)))=="DECLINED"
	if not ok and not declined: return false
	if not bool(persist.call(staged)): return Helpers._reject(feedback,"Проверка карьеры не пройдена. Изменения не применены.")
	if profile and narrow:
		c["darknet_service"]=staged["darknet_service"]
		return true
	c.clear()
	c.merge(staged)
	return ok

# An optional duo cannot invalidate an otherwise legal solo contract.
# accept_npc performs all validation before transferring money or accounts.
static func assign_npc(c: Dictionary,offer: Dictionary,executor: String,day: int,helper: String="",flexible: bool=false) -> bool:
	if not helper.is_empty() and Clients.accept_npc(c,offer,executor,day,helper,flexible): return true
	return Clients.accept_npc(c,offer,executor,day,"",flexible)

# Daily market clearing, bounded independently of frame speed and UI visits.
# Matches are not generated here: the existing NPC ranked queue uses the loan.
# Refund retired services without rewriting accounts or match history.
# Old loans used owner/slot follower keys. Migrate only when the old
# account slot is demonstrably vacant; never steal another account's data.
static func has_legacy_loan_profiles(c: Dictionary) -> bool:
	var s: Dictionary=c.get("darknet_service",{})
	var human: Dictionary=s.get("active",{})
	if not human.is_empty() and not bool(human.get("account_profile_v2",false)): return true
	for row in s.get("npc_active",{}).values():
		if not bool(row.get("account_profile_v2",false)): return true
	return false

static func repair_legacy_loan_profiles(c: Dictionary) -> void:
	var s:=state(c)
	var ac:=Accounts.state(c)
	var followers=load("res://scripts/faceit_followers.gd")
	var human: Dictionary=s["active"]
	if not human.is_empty() and not bool(human.get("account_profile_v2",false)):
		var slot:=str(human.get("slot",""))
		var client:=str(human.get("client",""))
		var original:=Trade.person(c,client)
		var account: Dictionary=ac["own"].get(slot,{})
		if Ledger.unique_loan(s,human,"you") and Ledger.unique_live_uid(c,str(human.get("uid","")),"you",slot) and bool(account.get("locked",false)) and not original.is_empty() and bool(original.get("faceit_no_account",false)):
			followers.move_account(c,client,"you:"+slot)
			if not account.has("avatar_seed"):
				account["avatar_seed"]=str(original.get("faceit_avatar_seed",client))
				account["avatar_choice"]=int(original.get("faceit_avatar_choice",-1))
			var data: Dictionary=c if slot==str(ac["active"]) else account["data"]
			var social: Dictionary=data.get("faceit_social",{})
			if social.is_empty() or (social.size()==1 and social.get("friends",[]).is_empty()):
				var payload: Dictionary={"slot":client,"data":{"faceit_social":social}}
				if original.get("faceit_social") is Dictionary:
					payload["data"]["faceit_social"]=original["faceit_social"].duplicate(true)
				else: Trade._ensure_social(c,client,payload)
				data["faceit_social"]=payload["data"]["faceit_social"]
			human["account_profile_v2"]=true
	for executor in s["npc_active"]:
		var row: Dictionary=s["npc_active"][executor]
		if bool(row.get("account_profile_v2",false)): continue
		var slot:=str(row.get("slot",""))
		var client:=str(row.get("client",""))
		var account: Dictionary=ac["npc"].get(slot,{})
		if Ledger.unique_loan(s,row,str(executor)) and Ledger.unique_live_uid(c,str(row.get("uid","")),str(executor),slot) and bool(account.get("locked",false)):
			if client=="you":
				var previous:=str(row.get("return_slot",""))
				if not previous.is_empty() and not ac["own"].has(previous):
					followers.move_account(c,"you:"+previous,slot)
					var meta: Dictionary=row.get("return_meta",{})
					if not account.has("avatar_seed"):
						account["avatar_seed"]=str(meta.get("avatar_seed","you:"+str(c.get("player_name","ROOKIE"))+":"+previous))
						account["avatar_choice"]=int(meta.get("avatar_choice",-1))
						var portraits=load("res://scripts/player_portraits.gd")
						account["avatar_portrait"]=int(meta.get("avatar_portrait",portraits.choice(c) if int(account["avatar_choice"])<0 else -1))
					row["account_profile_v2"]=true
			else:
				var original:=Trade.person(c,client)
				if not original.is_empty() and bool(original.get("faceit_no_account",false)):
					followers.move_account(c,client,slot)
					if not account.has("avatar_seed"):
						account["avatar_seed"]=str(original.get("faceit_avatar_seed",client))
						account["avatar_choice"]=int(original.get("faceit_avatar_choice",-1))
					row["account_profile_v2"]=true

static func has_removed_services(c: Dictionary) -> bool:
	var s: Dictionary=c.get("darknet_service",{})
	var human: Dictionary=s.get("active",{})
	if not human.is_empty() and not Policy.is_boost(human): return true
	for key in ["posted","npc_active"]:
		for row in s.get(key,{}).values():
			if not Policy.is_boost(row): return true
	return false

static func retire_removed_services(c: Dictionary,day: int,excluded: Array=[]) -> bool:
	var s:=state(c)
	var blocked: Dictionary={}
	for id in excluded: blocked[Accounts.owner_id(str(id))]=true
	for id in s["posted"].keys():
		if not Policy.is_boost(s["posted"][id]): Orders.refund_post(c,str(id),day,"SERVICE_REMOVED")
	var human: Dictionary=s["active"]
	if not human.is_empty() and not Policy.is_boost(human) and not blocked.has("you") and not blocked.has(str(human.get("client",""))) and not blocked.has(str(human.get("helper",""))):
		close(c,false)
	for id in s["npc_active"].keys():
		var row: Dictionary=s["npc_active"][id]
		if not Policy.is_boost(row) and not blocked.has(id) and not blocked.has(str(row.get("client",""))) and not blocked.has(str(row.get("helper",""))):
			Clients.close_npc(c,str(id),day,true)
	return not has_removed_services(c)

static func daily(c: Dictionary,day: int,excluded: Array=[],tree: SceneTree=null) -> void:
	var s := state(c)
	if has_removed_services(c): retire_removed_services(c,day,excluded)
	if day<=int(s.get("last_day",0)): return
	s["last_day"]=day
	BoosterRanking.advance(c,s,day)
	var market_stats := Orders._market_activity(s,day)
	var occupied := {}
	for id in excluded: occupied[Accounts.owner_id(str(id))]=true
	for executor in s["npc_active"].keys():
		var a: Dictionary=s["npc_active"][executor]
		if not Policy.is_boost(a): continue
		if occupied.has(executor) or occupied.has(a["client"]) or occupied.has(str(a.get("helper",""))):
			var partner:=str(a.get("helper",""))
			Work.plan(a,day,Trade.person(c,str(executor)),Trade.person(c,partner) if not partner.is_empty() else {},int(c.get("calendar",{}).get("minute",0)) if day==int(c.get("day",0)) else 0,c)
			continue
		if not a.has("extension_request"): Contracts.request_extension(c,a,str(executor),day)
		if str(a["client"])!="you" and a.get("extension_request",{}).get("status","")=="PENDING":
			Contracts.extend_order(c,a,str(executor),day,Contracts.npc_extension_decision(c,a,str(executor),day))
		if not Clients.close_npc(c,str(executor),day):
			if npc_progress(c,a,day)=="ACTIVE": Clients._repair_duo_gap(c,a,str(executor))
			var helper:=str(a.get("helper",""))
			Work.plan(a,day,Trade.person(c,str(executor)),Trade.person(c,helper) if not helper.is_empty() else {},int(c.get("calendar",{}).get("minute",0)) if day==int(c.get("day",0)) else 0,c)
	var human: Dictionary=s["active"]
	if not human.is_empty():
		Clients.risk(c,human,"you",day)
		if human.get("extension_request",{}).get("status","")=="PENDING":
			Contracts.extend_order(c,human,"you",day,Contracts.npc_extension_decision(c,human,"you",day))
		# Human settlement is performed through the saved UI transaction, except
		# terminal expiry/ban handled by the planner. No automatic payout.
	# Release stale or expired orders even if the worker market is saturated.
	for id in s["posted"].keys():
		var reason:=Orders._invalid_post_reason(c,s["posted"][id],day)
		if reason=="ACCOUNT_CHANGED" and Orders.reprice_post(c,str(id),day): continue
		if not reason.is_empty(): Orders.refund_post(c,str(id),day,reason)
	Workers.refresh_professions(c,day)
	s["posted_initialized"]=true
	var pending_npc: int=int(s["posted"].size())-int(s["posted_clients"].has("you"))
	var post_budget := Policy.auto_post_budget(day,int(s.get("last_auto_post",-1000)),s["npc_active"].size(),pending_npc,NPC_CAP)
	var pressure := 150 if pending_npc<2 else 115
	var new_proposals:=Orders.proposals(c,MAX_OFFERS,day,pressure) if post_budget>0 else []
	for proposal in new_proposals:
		if post_budget<=0: break
		if occupied.has(proposal["client"]): continue
		var client_id:=str(proposal["client"])
		var available:=int(Market.funds(c,client_id)["available"])
		var choice:=posmod(hash(str(proposal["id"])+"/budget"),100)
		var percent:=80 if choice<20 else 130 if choice>=65 and available>=int(proposal["price"])*3 else 100
		proposal["budget_percent"]=percent if Policy.quote(int(proposal["price"]),percent)<=floori(float(available)*0.65) else 100
		if Orders.post(c,proposal,day):
			s["last_auto_post"]=day
			post_budget-=1
	_personal_request(c,day,occupied)
	if s["npc_active"].size()>=NPC_CAP: return
	var jobs: Array = []
	for job in Orders.offers(c,MAX_OFFERS,day):
		var preferred_workers := Business.priority_workers(job,day)
		var player_first := int(job.get("player_priority_until",0))>=day and (preferred_workers.is_empty() or preferred_workers.has("you"))
		if player_first or occupied.has(job["client"]) or (job["client"]=="you" and bool(job.get("manual_choice",false))): continue
		jobs.append(job)
	if jobs.is_empty(): return
	var pool:=Bids._market_pool(c,day,occupied,{},jobs)
	var workers: Array=pool["workers"]
	var helpers: Array=pool["helpers"]
	# At most two assignments per day. Player priority and the hard cap
	# are applied before any forecast; counts describe actual evaluated bids.
	var competitors := {}
	var assigned := 0
	for job in jobs:
		if assigned>=2 or workers.is_empty() or s["npc_active"].size()>=NPC_CAP: break
		var bids: Array=[]
		if tree!=null and c.has("_identity_checkpoint_inflight"):
			bids=await Bids.ranked_bids_cooperative(workers,job,day,s,tree)
		else: bids=Bids.ranked_bids(workers,job,day,s)
		for quote in bids: competitors[str(quote["id"])]=true
		for worker in bids:
			var person:=Trade.person(c,str(worker["id"]))
			var client:=str(job["client"])
			if client!="you":
				var parties=load("res://scripts/npc_parties.gd")
				var bond: Dictionary=parties.bond(person,Trade.person(c,client))
				if int(bond.get("tension",0))>=45: continue
			var helper:=Clients.choose_helper(c,job,str(worker["id"]),day,helpers,int(worker["quote"]))
			if assign_npc(c,job,str(worker["id"]),day,helper,bool(worker["flexible"])):
				helper=str(s["npc_active"][str(worker["id"])].get("helper",""))
				workers=workers.filter(func(w):return str(w["id"])!=str(worker["id"]))
				helpers=helpers.filter(func(w):return str(w["id"])!=str(worker["id"]) and str(w["id"])!=helper)
				if not helper.is_empty(): workers=workers.filter(func(w):return str(w["id"])!=helper)
				assigned+=1
				break
	if int(market_stats["day"])==day:
		market_stats["competing_today"]=competitors.size()
		market_stats["assigned_today"]=assigned

static func proposals(c: Dictionary, limit: int = MAX_OFFERS, at_day: int = -1, demand_scale: int = 100) -> Array:
	return Orders.proposals(c, limit, at_day, demand_scale)

# A second customer search with its own daily interest roll. Leave room for
# the public board and never divert a trusted customer's repeat request.
static func _personal_request(c: Dictionary,day: int,occupied: Dictionary) -> void:
	if not player_registered(c): return
	var s:=state(c)
	var pending:=int(s["posted"].size())-int(s["posted_clients"].has("you"))
	if pending>=Policy.NPC_PENDING_LIMIT or pending+s["npc_active"].size()>=NPC_CAP+Policy.ACTIVE_PLUS_PENDING: return
	if not player_can_work(c) or occupied.has("you"): return
	var claim:=player_claimed_elo(c)
	var tariff:=Helpers.player_tariff(c)
	var suitable:=0
	for job in s["posted"].values():
		if Business.reserved_for(job,day)=="you": return
		if Business.priority_allows(job,"you",day) and int(job["target"])+100<=claim and Policy.quote(order_base(job),tariff)<=int(job["price"]):
			suitable+=1
	if suitable>=2: return
	for proposal in Orders.proposals(c,MAX_OFFERS,day,150 if suitable==0 else 100,tariff):
		if occupied.has(proposal["client"]): continue
		proposal["budget_percent"]=maxi(100,tariff)
		if Orders.post(c,proposal,day,true): return

static func post(c: Dictionary,offer: Dictionary,day: int) -> bool:
	return Orders.post(c, offer, day)

static func _market_activity(s: Dictionary,day: int) -> Dictionary:
	return Orders._market_activity(s, day)

static func _invalid_post_reason(c: Dictionary,row: Dictionary,day: int) -> String:
	return Orders._invalid_post_reason(c, row, day)

static func reprice_post(c: Dictionary,id: String,day: int) -> bool:
	return Orders.reprice_post(c, id, day)

static func _valid_post(c: Dictionary,row: Dictionary,day: int) -> bool:
	return Orders._valid_post(c, row, day)

static func track_outcome(s: Dictionary,row: Dictionary,worker: String) -> void:
	Orders.track_outcome(s, row, worker)

static func refund_post(c: Dictionary,id: String,day: int,reason: String="CUSTOMER_CANCELLED") -> bool:
	return Orders.refund_post(c, id, day, reason)

static func offers(c: Dictionary,limit: int=MAX_OFFERS,at_day: int=-1) -> Array:
	return Orders.offers(c, limit, at_day)

static func post_customer(c: Dictionary,uid: String,target: int,day: int,budget_percent: int=100,manual: bool=false) -> bool:
	return Orders.post_customer(c, uid, target, day, budget_percent, manual)

static func npc_capacity_curves(c: Dictionary,person: Dictionary,day: int,days: int=28) -> Dictionary:
	return Orders.npc_capacity_curves(c, person, day, days)

static func npc_capacity(c: Dictionary,person: Dictionary,day: int,days: int=28,distance: int=1000) -> Array:
	return Orders.npc_capacity(c, person, day, days, distance)

static func player_capacity(c: Dictionary,day: int,days: int=28) -> Array:
	return Orders.player_capacity(c, day, days)

static func bid_capacity(curve: Array,day: int,due: int,distance: int=1000,npc: bool=false) -> int:
	return Bids.bid_capacity(curve, day, due, distance, npc)

static func worker_market_open(c: Dictionary,p: Dictionary,alias_count: int) -> bool:
	return Bids.worker_market_open(c, p, alias_count)

static func _market_pool(c: Dictionary,day: int,occupied: Dictionary,only_job: Dictionary={},market_jobs: Array=[]) -> Dictionary:
	return Bids._market_pool(c, day, occupied, only_job, market_jobs)

static func ranked_bids(workers: Array,job: Dictionary,day: int=-1,market: Dictionary={}) -> Array:
	return Bids.ranked_bids(workers, job, day, market)

static func ranked_bids_cooperative(workers: Array,job: Dictionary,day: int,market: Dictionary,tree: SceneTree) -> Array:
	return await Bids.ranked_bids_cooperative(workers, job, day, market, tree)

static func customer_bids(c: Dictionary,pool: Dictionary={}) -> Array:
	return Bids.customer_bids(c, pool)

static func _bid(worker: Dictionary,job: Dictionary,personal: Dictionary={}) -> float:
	return Bids._bid(worker, job, personal)

static func extension_available(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	return Contracts.extension_available(c, contract, executor, day)

static func request_extension(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	return Contracts.request_extension(c, contract, executor, day)

static func extend_order(c: Dictionary,contract: Dictionary,executor: String,day: int,approve: bool=true) -> bool:
	return Contracts.extend_order(c, contract, executor, day, approve)

static func npc_extension_decision(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	return Contracts.npc_extension_decision(c, contract, executor, day)

static func actual_busy(c: Dictionary,owner: String) -> bool:
	return Contracts.actual_busy(c, owner)

static func progress(c: Dictionary) -> Dictionary:
	return Contracts.progress(c)

static func _record_market_boost(a: Dictionary,contract: Dictionary,earned_elo: int,gross: int) -> void:
	Helpers._record_market_boost(a, contract, earned_elo, gross)

static func helper_share(offer: Dictionary,price: int=-1) -> int:
	return Helpers.helper_share(offer, price)

static func duo_payment(contract: Dictionary,achieved: int,completed: bool,banned: bool=false,paired: bool=true) -> Dictionary:
	return Helpers.duo_payment(contract, achieved, completed, banned, paired)

static func helper_has_started(c: Dictionary,active: Dictionary) -> bool:
	return Helpers.helper_has_started(c, active)

static func _can_offer_helper(c: Dictionary,id: String) -> bool:
	return Helpers._can_offer_helper(c, id)

static func helper_candidates(c: Dictionary,limit: int=8) -> Array:
	return Helpers.helper_candidates(c, limit)

static func invite_helper(c: Dictionary,id: String) -> bool:
	return Helpers.invite_helper(c, id)

static func add_helper(c: Dictionary,id: String) -> bool:
	return Helpers.add_helper(c, id)

static func release_helper(c: Dictionary) -> bool:
	return Helpers.release_helper(c)

static func _reject(feedback: Dictionary, reason: String) -> bool:
	return Helpers._reject(feedback, reason)

static func _no_bid(feedback: Dictionary, reason: String) -> Dictionary:
	return Helpers._no_bid(feedback, reason)

static func _unlisted_reason(c: Dictionary,token: String) -> String:
	return Helpers._unlisted_reason(c, token)

static func accept(c: Dictionary, token: String, agreed_price: int=-1, agreed_due: int=-1, flexible: bool=false, feedback: Dictionary={}) -> bool:
	return Helpers.accept(c, token, agreed_price, agreed_due, flexible, feedback)

static func player_tariff(c: Dictionary) -> int:
	return Helpers.player_tariff(c)

static func player_offer(c: Dictionary,job: Dictionary,flexible: bool=false,curve: Array=[]) -> Dictionary:
	return Helpers.player_offer(c, job, flexible, curve)

static func bid_confirmation(job: Dictionary,terms: Dictionary) -> Dictionary:
	return Helpers.bid_confirmation(job, terms)

static func bid_block(c: Dictionary,job: Dictionary) -> String:
	return Helpers.bid_block(c, job)

static func profession(s: Dictionary,id: String) -> Dictionary:
	return Workers.profession(s, id)

static func profession_open(s: Dictionary,id: String) -> bool:
	return Workers.profession_open(s, id)

static func worker_allowed(c: Dictionary,p: Dictionary,day: int,referral: bool=false) -> bool:
	return Workers.worker_allowed(c, p, day, referral)

static func refresh_professions(c: Dictionary,day: int) -> void:
	Workers.refresh_professions(c, day)

static func public_worker(c: Dictionary,p: Dictionary,elo: int) -> Dictionary:
	return Workers.public_worker(c, p, elo)

static func _reputation(s: Dictionary,id: String,success: bool,paid: int,client: String="") -> void:
	Workers._reputation(s, id, success, paid, client)

static func _return_safe(c: Dictionary,s: Dictionary,contract: Dictionary,executor: String) -> bool:
	return Clients._return_safe(c, s, contract, executor)

static func risk(c: Dictionary,contract: Dictionary,executor: String,day: int) -> bool:
	return Clients.risk(c, contract, executor, day)

static func helper_rebind_options(c: Dictionary,active: Dictionary,elo: int) -> Array:
	return Clients.helper_rebind_options(c, active, elo)

static func rebind_player_helper(c: Dictionary,slot: String) -> bool:
	return Clients.rebind_player_helper(c, slot)

static func _repair_duo_gap(c: Dictionary,active: Dictionary,executor: String) -> void:
	Clients._repair_duo_gap(c, active, executor)

static func helper_allowed(c: Dictionary,offer: Dictionary,executor: String,helper: String,day: int,agreed_price: int=-1) -> bool:
	return Clients.helper_allowed(c, offer, executor, helper, day, agreed_price)

static func choose_helper(c: Dictionary,offer: Dictionary,executor: String,day: int,workers: Array,agreed_price: int=-1) -> String:
	return Clients.choose_helper(c, offer, executor, day, workers, agreed_price)

static func accept_npc(c: Dictionary,offer: Dictionary,executor: String,day: int,helper: String="",flexible: bool=false) -> bool:
	return Clients.accept_npc(c, offer, executor, day, helper, flexible)

static func record_npc_match(c: Dictionary,record: Dictionary,match_id: String,delta: int,day: int,result: Dictionary={}) -> void:
	Clients.record_npc_match(c, record, match_id, delta, day, result)

static func close_npc(c: Dictionary,executor: String,day: int,cancel: bool=false) -> bool:
	return Clients.close_npc(c, executor, day, cancel)
