extends "res://scripts/darknet_service/common.gd"

const Bids = preload("res://scripts/darknet_service/bids.gd")
const Contracts = preload("res://scripts/darknet_service/contracts.gd")
const Orders = preload("res://scripts/darknet_service/orders.gd")
const Workers = preload("res://scripts/darknet_service/workers.gd")

# Paid cooperation is not a friendship request. Both paths use the same
# consent and real account checks; no new friendship or account is created.
static func _helper_base_allowed(c: Dictionary,offer: Dictionary,owner: String,day: int) -> bool:
	if owner.is_empty() or owner in ["you",str(offer.get("client",""))]: return false
	var s:=state(c)
	var person:=Trade.person(c,owner)
	if person.is_empty() or not Trade.eligible(c,owner,day) or worker_tier(c,person)!="" or not Workers.profession_open(s,owner) or Work.paused(s,owner,day) or s["posted_clients"].has(owner) or Wallet.wallet(c,owner).is_empty() or Contracts.actual_busy(c,owner): return false
	# Do not recruit someone who has already promised a public LFG party.
	for group in c.get("underground_lfg",{}).get("groups",{}).values():
		if group is Dictionary and str(group.get("phase","")) in ["OPEN","QUEUED","BREAK"] and owner in group.get("members",[]): return false
	return not bool(person.get("faceit_no_account",false)) and float(person.get("condition",{}).get("fatigue",0.0))<55.0 and Balance.skill_elo(float(person.get("skill",34.0)))>=int(offer.get("target",5001))

# Track ELO paid for by a Darknet contract. Its resale value is discounted
# until the account completes 50 additional ranked matches.
static func _record_market_boost(a: Dictionary,contract: Dictionary,earned_elo: int,gross: int) -> void:
	if not Policy.is_boost(contract) or gross<=0 or earned_elo<=0: return
	if not a.get("data",{}) is Dictionary: return
	var data: Dictionary=a["data"]
	var matches:=maxi(0,int(data.get("matches",0)))
	var previous:=maxi(0,int(data.get("darknet_boosted_elo",0)))
	var previous_start:=int(data.get("darknet_boost_match_start",matches))
	var base:=int(data.get("darknet_boost_base_elo",0))
	if previous<=0 or matches-previous_start>=Market.BOOST_VALIDATION_MATCHES:
		previous=0
		base=int(contract.get("start",data.get("elo",650)))
	elif base<=0:
		base=maxi(400,int(data.get("elo",650))-previous)
	data["darknet_boosted_elo"]=previous+earned_elo
	data["darknet_boost_base_elo"]=maxi(400,base)
	data["darknet_boost_match_start"]=matches

static func helper_share(offer: Dictionary,price: int=-1) -> int:
	var gross:=int(offer.get("escrow",offer.get("price",0))) if price<0 else price
	var version:=int(offer.get("tariff_version",Terms.LEGACY_TARIFF_VERSION)) if offer.has("accepted") else order_tariff_version(offer)
	return Ledger.share(gross-Terms.fee(gross,version),true)

# A preview never changes the contract or credits a wallet. Keep the same
# rounding, fee and refund calculations as the real settlement.
static func duo_payment(contract: Dictionary,achieved: int,completed: bool,banned: bool=false,paired: bool=true) -> Dictionary:
	var settlement:=Terms.settlement(contract,achieved,completed,banned)
	var net:=int(settlement["paid"])
	var share:=Ledger.share(net,paired)
	return {"lead":net-share,"helper":share,"fee":int(settlement["fee"]),"refund":int(settlement["refund"]),"escrow":maxi(0,int(contract.get("escrow",0)))}

static func helper_has_started(c: Dictionary,active: Dictionary) -> bool:
	if int(active.get("completed_maps",0))>0 or int(active.get("ready_day",0))>0: return true
	var loan:=loan_account(c,active,"you")
	return loan.is_empty() or int(loan["data"].get("matches",0))!=int(active.get("start_matches",0))

static func _can_offer_helper(c: Dictionary,id: String) -> bool:
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or not Policy.is_boost(active) or Accounts.session_busy(c) or Accounts.active_id(c)!=str(active["slot"]) or int(active.get("completed_maps",0))>0 or not str(active.get("helper","")).is_empty(): return false
	if helper_has_started(c,active) or Contracts.progress(c).get("status")!="ACTIVE" or helper_share(active)<=0 or not Accounts.signed_in(c): return false
	var owner:=Accounts.owner_id(id)
	var day:=int(c.get("day",1))
	if Duo.decision(active,owner,day)!="" or not _helper_base_allowed(c,active,owner,day): return false
	if Work.partner_signal(Work.profile(state(c),"you").get("partners",{}),owner,day)["kind"]=="COOLDOWN": return false
	return _helper_available_now(c,id,owner,day)

static func _helper_available_now(c: Dictionary,id: String,owner: String,day: int) -> bool:
	var account:=helper_account(c,owner,id)
	if account.is_empty() or Moderation.banned(c,id,day) or absi(int(account["elo"])-int(c.get("elo",650)))>Duo.MAX_GAP: return false
	var rules=load("res://scripts/faceit_rules.gd")
	var minute:=int(c.get("calendar",{}).get("minute",1140))
	return bool(rules.party_rating_compatible(c,account)) and bool(rules.can_message(c,id)) and bool(rules.available(c,id,day,minute))

# Public cards expose only actual account rating, claimed rating and prior
# contract results, not private skill, wallet, hidden consent roll or identity.
static func helper_candidates(c: Dictionary,limit: int=8) -> Array:
	var result: Array=[]
	var active: Dictionary=state(c)["active"]
	if active.is_empty() or not Policy.is_boost(active) or int(active.get("completed_maps",0))>0 or not str(active.get("helper","")).is_empty() or Accounts.active_id(c)!=str(active["slot"]) or helper_share(active)<=0 or not Accounts.signed_in(c) or Accounts.session_busy(c) or helper_has_started(c,active) or Contracts.progress(c).get("status")!="ACTIVE": return result
	var day:=int(c.get("day",1))
	var elo:=int(c.get("elo",650))
	var s:=state(c)
	var links: Dictionary=Work.profile(s,"you").get("partners",{})
	var shortlist: Array=[]
	var wanted:=clampi(limit,0,16)
	if wanted==0: return result
	for p in c.get("faceit_players",[]):
		var owner:=str(p.get("id",""))
		if Duo.decision(active,owner,day)!="" or Balance.skill_elo(float(p.get("skill",34.0)))<int(active["target"]) or not _helper_base_allowed(c,active,owner,day): continue
		var partner_status:=Work.partner_signal(links,owner,day)
		if partner_status["kind"]=="COOLDOWN": continue
		var score:=float(rating(s,owner))+float(partner_status["score"])+float(posmod(hash(str(active["id"])+"/"+str(day)+"/"+owner),21))
		shortlist.append({"id":owner,"score":score})
	shortlist.sort_custom(func(a,b):return float(a["score"])>float(b["score"]) if a["score"]!=b["score"] else str(a["id"])<str(b["id"]))
	for entry in shortlist:
		var owner:=str(entry["id"])
		var id:=helper_slot(c,owner,elo,int(active["target"]))
		if id.is_empty() or not _helper_available_now(c,id,owner,day): continue
		result.append(id)
		if result.size()>=wanted: break
	return result

static func invite_helper(c: Dictionary,id: String) -> bool:
	return add_helper(c,id)

static func add_helper(c: Dictionary,id: String) -> bool:
	if not _can_offer_helper(c,id): return false
	var s:=state(c)
	var active: Dictionary=s["active"]
	var owner:=Accounts.owner_id(id)
	var day:=int(c.get("day",1))
	var p:=Trade.person(c,owner)
	var rules=load("res://scripts/faceit_rules.gd")
	var dialogue=load("res://scripts/social_dialogue.gd")
	var bond: Dictionary=dialogue.bond(rules.social(c),id)
	var partner_status:=Work.partner_signal(Work.profile(s,"you").get("partners",{}),owner,day)
	var affinity:=float(partner_status["score"])
	var familiar: bool =bool(rules.is_friend(c,id)) or partner_status["kind"] in ["TRUSTED","KNOWN"]
	if int(bond.get("tension",0))>=30 or int(bond.get("trust",40))<=20 or partner_status["kind"]=="COOLDOWN":
		Duo.remember_decision(active,owner,day,"DECLINED")
		return false
	var needed:=Policy.estimated_maps(active,player_claimed_elo(c))
	var chance:=Duo.consent_chance(helper_share(active),needed,int(Market.funds(c,owner)["available"]),familiar,int(bond.get("trust",40)),affinity,Workers.worker_allowed(c,p,day),Work.observed_hourly(s,owner))
	if not Duo.accepts(str(active["id"]),owner,day,chance):
		Duo.remember_decision(active,owner,day,"DECLINED")
		return false
	var account:=helper_account(c,owner,id)
	if account.is_empty(): return false
	active["helper"]=owner
	active["helper_account"]=id
	active["helper_uid"]=account["uid"]
	active["helper_since"]=day
	Duo.remember_decision(active,owner,day,"ACCEPTED")
	Workers._enroll_profession(s,owner,day)
	return true

# No earnings exist before the first credited map. Releasing a partner at
# that point is safe; after work starts keep the original escrow split.
static func release_helper(c: Dictionary) -> bool:
	var active: Dictionary=state(c)["active"]
	var owner:=str(active.get("helper",""))
	if owner.is_empty() or int(active.get("completed_maps",0))!=0 or int(active.get("ready_day",0))>0 or Accounts.session_busy(c) or Contracts.actual_busy(c,owner): return false
	var loan:=loan_account(c,active,"you")
	if loan.is_empty() or int(loan["data"].get("matches",0))!=int(active.get("start_matches",0)): return false
	Duo.remember_decision(active,owner,int(c.get("day",1)),"RELEASED")
	for field in ["helper","helper_account","helper_uid","helper_since"]: active.erase(field)
	return true

# Feedback belongs to one UI call only, never to the career or the order.
static func _reject(feedback: Dictionary, reason: String) -> bool:
	feedback["reason"]=reason
	return false

static func _no_bid(feedback: Dictionary, reason: String) -> Dictionary:
	_reject(feedback,reason)
	return {}

static func _unlisted_reason(c: Dictionary,token: String) -> String:
	var s:=state(c)
	var job: Variant=s["posted"].get(token)
	if not job is Dictionary:
		for active in s["npc_active"].values():
			if active is Dictionary and active.get("id")==token: return "По этому заказу уже заключён договор."
		return "Заказ больше не опубликован. Выбери другой на бирже."
	if job.get("client")=="you": return "Нельзя откликнуться на собственный заказ."
	if not Ledger.posted_valid(s,token): return "Резерв заказа не прошёл проверку."
	match Orders._invalid_post_reason(c,job,int(c.get("day",1))):
		"ESCROW_DISPUTED": return "Резерв заказа не прошёл проверку."
		"SERVICE_REMOVED": return "Этот тип заказа больше недоступен."
		"SEARCH_EXPIRED": return "Срок поиска исполнителя истёк."
		"CUSTOMER_UNAVAILABLE": return "Заказчик сейчас не может передать аккаунт."
		"ACCOUNT_UNAVAILABLE": return "Аккаунт из заказа больше недоступен для передачи."
		"ACCOUNT_CHANGED": return "ELO аккаунта заказчика изменился. Дождись пересчёта заказа."
	if Trade.busy(c,str(job["client"])): return "Заказчик сейчас занят в FACEIT. Попробуй позже."
	return "Заказ больше не в списке доступных. Обнови биржу."

# Only for the synchronous SaveManager preview. The service, market and
# planner have already been isolated by _preview. Detach transfer writes
# without walking unrelated match archives, observer history or live rooms.
static func detach_loan(view: Dictionary, client: String, returning: bool) -> void:
	var ac: Dictionary=view["faceit_accounts"].duplicate()
	view["faceit_accounts"]=ac
	# NPC slots are inserted/removed, never edited. Picker positions and
	# Schema.fill on activation can write to any of the player's slots.
	for key in ["npc","own","next_npc_serial"]:
		if ac.get(key) is Dictionary: ac[key]=ac[key].duplicate()
	for slot in ac["own"]:
		var row: Dictionary=ac["own"][slot].duplicate()
		if row.get("data") is Dictionary: row["data"]=row["data"].duplicate()
		ac["own"][slot]=row
	var players: Array=view.get("faceit_players",[]).duplicate()
	view["faceit_players"]=players
	for i in players.size():
		if players[i].get("id")==client:
			# _take and _install_primary replace fields on this person only.
			players[i]=players[i].duplicate()
			break
	if view.get("skin_market") is Dictionary:
		var market: Dictionary=view["skin_market"].duplicate()
		view["skin_market"]=market
		if market.get("npc") is Dictionary:
			var wallets: Dictionary=market["npc"].duplicate()
			market["npc"]=wallets
			# Closing can also pay a helper and settle monthly ranking prizes.
			for id in wallets.keys() if returning else [client]:
				if wallets.get(id) is Dictionary: wallets[id]=wallets[id].duplicate()
	if view.get("pro_career") is Dictionary: view["pro_career"]=view["pro_career"].duplicate()
	if view.get("faceit_followers") is Dictionary: view["faceit_followers"]=view["faceit_followers"].duplicate(true)
	if returning:
		for key in ["faceit_moderation","career_museum"]:
			if view.get(key) is Dictionary: view[key]=view[key].duplicate(true)
	elif view.get("link_private_inbox") is Dictionary:
		# LINK cancellation invalidates requests in the original owner's feed.
		var inbox: Dictionary=view["link_private_inbox"].duplicate()
		view["link_private_inbox"]=inbox
		if inbox.get("people") is Dictionary:
			var people: Dictionary=inbox["people"].duplicate()
			inbox["people"]=people
			var owner:=LinkConsent.Identity.uid_for(client)
			if people.get(owner) is Dictionary: people[owner]=people[owner].duplicate(true)

static func accept(c: Dictionary, token: String, agreed_price: int=-1, agreed_due: int=-1, flexible: bool=false, feedback: Dictionary={}, narrow: bool=false) -> bool:
	var s := state(c)
	var ac := Accounts.state(c)
	if player_tier(c)=="T1": return _reject(feedback,"Контракт TIER 1 не позволяет работать бустером.")
	if not customer_order(c).is_empty(): return _reject(feedback,"Сначала заверши свой заказ на буст.")
	if not s["active"].is_empty(): return _reject(feedback,"Сначала закрой действующий договор.")
	if Accounts.session_busy(c): return _reject(feedback,"Сначала выйди из очереди или заверши матч FACEIT.")
	if Moderation.banned(c,"you"): return _reject(feedback,"Дождись окончания блокировки FACEIT.")
	if ac["own"].is_empty(): return _reject(feedback,"Сначала создай аккаунт FACEIT.")
	if Accounts.free_slots(c)==0: return _reject(feedback,"Освободи слот для временного аккаунта заказчика.")
	var offer := {}
	for row in Orders.offers(c):
		if row["id"]==token: offer=row; break
	if offer.is_empty(): return _reject(feedback,_unlisted_reason(c,token))
	if not Policy.is_boost(offer): return _reject(feedback,"Этот тип заказа больше недоступен.")
	if not Business.priority_allows(offer,"you",int(c.get("day",1))): return _reject(feedback,"Заказ пока только для доверенных исполнителей.")
	var client := str(offer["client"])
	if narrow:
		detach_loan(c,client,false)
		ac=Accounts.state(c)
	var a := Trade.find(c,client,str(offer["uid"]))
	var debit := Wallet.wallet(c,client)
	if a.is_empty(): return _reject(feedback,"У заказчика больше нет указанного аккаунта.")
	if debit.is_empty(): return _reject(feedback,"Не найден кошелёк заказчика.")
	if Wallet.wallet(c,"you").is_empty(): return _reject(feedback,"Не найден твой кошелёк для выплат.")
	if not Ledger.unique_live_uid(c,str(a["uid"]),client,str(a["slot"])): return _reject(feedback,"Не удалось подтвердить единственного владельца аккаунта.")
	var ceiling:=int(offer["price"])
	if agreed_price!=-1:
		if not bool(offer.get("reserved",false)): return _reject(feedback,"Бюджет заказа не зарезервирован.")
		if agreed_price>ceiling: return _reject(feedback,"Твоя цена выше бюджета заказчика.")
		if agreed_price<=0 or (order_tariff_version(offer)>=Terms.PROGRESSIVE_TARIFF_VERSION and agreed_price<Policy.quote(order_base(offer),60)):
			return _reject(feedback,"Цена ниже допустимого минимума.")
	if not bool(offer.get("reserved",false)) and int(Market.funds(c,client)["available"])<ceiling: return _reject(feedback,"У заказчика недостаточно свободных средств.")
	var previous := Accounts.active_id(c)
	var signed := Accounts.signed_in(c)
	var day := int(c.get("day",1))
	var work_days:=Policy.work_term(offer)
	# Capture original profile and schedule before logging into the loan.
	var worker_elo:=player_claimed_elo(c)
	var capacity_curve:=Orders.player_capacity(c,day)
	if agreed_due!=-1:
		var expected_due:=day+work_days+(Policy.counter_days(work_days) if flexible else 0)
		if agreed_due!=expected_due or agreed_due>day+Policy.MAX_WORK_DAYS: return _reject(feedback,"Срок договора изменился. Проверь новые условия.")
	if not Trade.can_transfer(c,client,a): return _reject(feedback,"Передача аккаунта заказчика запрещена.")
	Trade._take(c,client,a,day)
	Trade._give(c,"you",a)
	# Locate the new loan by UID without copying histories for every slot.
	# Never consume escrow or confirm a contract if activation failed.
	var slot:=""
	for key in ac["own"]:
		if ac["own"][key].get("account_uid")==offer["uid"]:
			slot=str(key)
			break
	if slot.is_empty() or slot==previous or int(ac["own"][slot].get("picker_slot",0))<1: return _reject(feedback,"Не удалось выделить временный слот FACEIT.")
	ac["own"][slot]["locked"] = true
	if not Accounts.sign_in(c,slot) or Accounts.active_id(c)!=slot:
		return _reject(feedback,"Не удалось войти во временный аккаунт FACEIT.")
	if bool(offer.get("reserved",false)):
		if Ledger.consume(s,token).is_empty(): return _reject(feedback,"Резерв заказа не прошёл проверку.")
		if agreed_price!=-1:
			var surplus:=ceiling-agreed_price
			debit["balance"]=int(debit["balance"])+surplus
			debit["darknet_service_spent"]=int(debit.get("darknet_service_spent",0))-surplus
	else:
		debit["balance"] = int(debit["balance"])-int(offer["price"])
		debit["darknet_service_spent"] = int(debit.get("darknet_service_spent",0))+int(offer["price"])
	var active := offer.duplicate(true)
	active["tariff_version"]=order_tariff_version(offer)
	if agreed_price!=-1: active["price"]=agreed_price
	active.merge({"slot":slot,"previous":previous,"previous_signed":signed,"accepted":day,"term":work_days,"deadline":day+work_days,"start_matches":int(a["data"].get("matches",0)),"start_known":int(a["data"].get("wins",0))+int(a["data"].get("losses",0)),"escrow":int(active["price"]),"net_match_delta":0,"completed_maps":0,"ready_day":0,"settled_matches":[]},true)
	if agreed_due!=-1: active["deadline"]=agreed_due
	active["flexible"]=flexible
	active["estimated_maps"]=Policy.estimated_maps(offer,worker_elo)
	active["scheduled_maps"]=Bids.bid_capacity(capacity_curve,day,int(active["deadline"]))
	active["completion_forecast"]=Business.forecast(offer,worker_elo,int(active["scheduled_maps"]),int(active["deadline"])-day+1,Business.evidence(s,"you"))
	active["account_profile_v2"]=true
	Ledger.begin_contract(s,active)
	s["active"]=active
	return true

# Human worker chooses to compete, just as NPC workers do. No hidden skill
# enters the customer's ranking. Legacy unfunded proposals stay on accept().
static func player_tariff(c: Dictionary) -> int:
	var elo:=player_claimed_elo(c)
	var s:=state(c)
	return Work.tariff(Policy.tariff("you",elo,int(s["completed"]),int(s["cancelled"])),"you",Work.profile(s,"you"))

static func player_offer(c: Dictionary,job: Dictionary,flexible: bool=false,curve: Array=[]) -> Dictionary:
	var day:=int(c.get("day",1))
	var claimed:=player_claimed_elo(c)
	var result:=Policy.contract_terms(order_base(job),player_tariff(c),job,day,flexible)
	if result.is_empty(): return result
	result["estimated_maps"]=Policy.estimated_maps(job,claimed)
	result["scheduled_maps"]=Bids.bid_capacity(Orders.player_capacity(c,day) if curve.is_empty() else curve,day,int(result["due"]))
	result["completion_forecast"]=Business.forecast(job,claimed,int(result["scheduled_maps"]),int(result["due"])-day+1,Business.evidence(state(c),"you"))
	return result

# Only bind contractual fields from the dialog. Forecasts are not promises.
static func bid_confirmation(job: Dictionary,terms: Dictionary) -> Dictionary:
	return {"uid":str(job["uid"]),"client":str(job["client"]),"start":int(job["start"]),"target":int(job["target"]),
		"budget":int(job["price"]),"version":order_tariff_version(job),"quote":int(terms.get("quote",0)),"due":int(terms.get("due",0))}

static func bid_block(c: Dictionary,job: Dictionary) -> String:
	if float(c.get("condition",{}).get("fatigue",0.0))>=55.0: return "Слишком высокая усталость. Отдохни до значения ниже 55."
	if not Business.priority_allows(job,"you",int(c.get("day",1))): return "Заказ пока только для доверенных исполнителей."
	var minimum:=int(job["target"])+100
	if player_claimed_elo(c)<minimum: return "Не хватает заявленного рейтинга. Нужно от %d ELO."%minimum
	return ""
