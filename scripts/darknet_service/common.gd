extends RefCounted

# Offline fictional account service. A contract loans a real account and escrows
# existing NPC cash; ordinary ranked matches are the only source of progress.
const Trade = preload("res://scripts/darknet_trade.gd")
const Scheduler = preload("res://scripts/compute_scheduler.gd")
const LinkConsent = preload("res://scripts/link_faceit_connections.gd")
const Terms = preload("res://scripts/darknet_service_terms.gd")
const Policy = preload("res://scripts/darknet_worker_policy.gd")
const Work = preload("res://scripts/darknet_work_history.gd")
const Shift = preload("res://scripts/darknet_shift_plan.gd")
const Business = preload("res://scripts/darknet_business.gd")
const Ledger = preload("res://scripts/darknet_order_ledger.gd")
const Duo = preload("res://scripts/darknet_duo.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const Market = preload("res://scripts/faceit_account_market.gd")
const Wallet = preload("res://scripts/faceit_registration.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Anti = preload("res://scripts/faceit_anticheat.gd")
const Balance = preload("res://scripts/elo_balance.gd")
const Activity = preload("res://scripts/npc_activity.gd")
const Memories = preload("res://scripts/career_memories.gd")
const BoosterRanking = preload("res://scripts/darknet_booster_ranking.gd")
const TERM := 21
const NPC_CAP := 12
const MAX_OFFERS := 20

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("darknet_service", {}) if c.get("darknet_service", {}) is Dictionary else {}
	if not s.get("active") is Dictionary: s["active"] = {}
	if not s.get("history") is Array: s["history"] = []
	for key in ["npc_active", "npc_clients", "reputation", "posted", "posted_clients", "posted_uids", "npc_helpers", "worker_lifecycle"]:
		if not s.get(key) is Dictionary: s[key] = {}
	if not s.get("npc_history") is Array: s["npc_history"] = []
	if not s.get("player_profile") is Dictionary: s["player_profile"] = {}
	for row in s["posted"].values():
		if row is Dictionary and str(row.get("client", "")) != "you" and not row.has("player_priority_until"):
			row["player_priority_until"] = int(row.get("created", c.get("day", 1)))
	for key in ["npc_paid", "npc_fees", "npc_completed", "npc_failed", "npc_accepted"]:
		if not s.has(key): s[key] = 0
	for key in ["earned", "fees", "completed", "cancelled", "work_maps", "work_rounds", "work_minutes"]:
		if not s.has(key): s[key] = 0
	Business.ensure(s,int(c.get("day",1)))
	c["darknet_service"] = s
	return s

# Public booster rating is self-reported; real contract progress still uses
# the borrowed account's live match history and ELO.
static func player_registered(c: Dictionary) -> bool:
	var s: Dictionary = c.get("darknet_service", {}) if c.get("darknet_service", {}) is Dictionary else {}
	var profile: Dictionary = s.get("player_profile", {}) if s.get("player_profile", {}) is Dictionary else {}
	return bool(profile.get("registered", false))

static func player_claimed_elo(c: Dictionary) -> int:
	var s: Dictionary = c.get("darknet_service", {}) if c.get("darknet_service", {}) is Dictionary else {}
	var profile: Dictionary = s.get("player_profile", {}) if s.get("player_profile", {}) is Dictionary else {}
	var actual := int(Accounts.primary(c, "elo", 650))
	return clampi(int(profile.get("claimed_elo", actual)) if bool(profile.get("registered", false)) else actual, 400, 5000)

# The form and the submit handler use the same eligibility checks.
static func registration_block(c: Dictionary) -> String:
	var s:=state(c)
	if not Accounts.has_account(c): return "Создай или купи аккаунт FACEIT."
	if not Accounts.signed_in(c): return "Войди в аккаунт FACEIT."
	if Accounts.session_busy(c): return "Сначала выйди из очереди или заверши матч FACEIT."
	if Moderation.banned(c,"you"): return "Дождись окончания блокировки FACEIT."
	if player_tier(c)=="T1": return "Контракт TIER 1 не позволяет работать бустером."
	if not s["active"].is_empty(): return "Сначала закрой действующий договор."
	if s["npc_helpers"].has("you"): return "Сначала заверши работу напарником."
	if Accounts.free_slots(c)==0: return "Освободи слот для временного аккаунта заказчика."
	return ""

static func player_can_register(c: Dictionary) -> bool:
	return registration_block(c).is_empty()

static func player_work_block(c: Dictionary) -> String:
	if not player_registered(c): return "Сначала создай профиль бустера."
	var reason:=registration_block(c)
	if not reason.is_empty(): return reason
	if not customer_order(c).is_empty(): return "Сначала заверши свой заказ на буст."
	return ""

static func player_can_work(c: Dictionary) -> bool:
	return player_work_block(c).is_empty()

const Handles = preload("res://scripts/darknet_handles.gd")

static func set_player_profile(c: Dictionary, claimed_elo: int, nickname: Variant=null) -> bool:
	if nickname!=null and (not nickname is String or not Handles.error(nickname).is_empty()): return false
	if claimed_elo < 400 or claimed_elo > 5000 or not player_can_register(c): return false
	var s := state(c)
	var profile: Dictionary = s.get("player_profile", {})
	var day := int(c.get("day", 1))
	if not profile.has("registered_day"): profile["registered_day"] = day
	profile["nickname"] = Handles.player(c) if nickname==null else str(nickname).strip_edges()
	profile["registered"] = true
	profile["claimed_elo"] = claimed_elo
	profile["updated_day"] = day
	s["player_profile"] = profile
	return true

static func price(start: int, target: int) -> int:
	return Terms.quote(start,target) if Terms.valid_new_order(start,target) else 0

static func order_tariff_version(job: Dictionary) -> int:
	# A funded pre-update posting has no version field and must keep v1.
	return int(job.get("tariff_version",Terms.LEGACY_TARIFF_VERSION)) if bool(job.get("reserved",false)) else Terms.TARIFF_VERSION

static func order_base(job: Dictionary) -> int:
	return Terms.quote(int(job["start"]),int(job["target"]),order_tariff_version(job))

static func customer_order(c: Dictionary) -> Dictionary:
	var s:=state(c)
	var executor:=str(s["npc_clients"].get("you",""))
	if not executor.is_empty(): return s["npc_active"].get(executor,{})
	return s["posted"].get(str(s["posted_clients"].get("you","")),{})

static func helper_account(c: Dictionary,owner: String,slot: String) -> Dictionary:
	if owner.is_empty() or slot.is_empty() or Accounts.owner_id(slot)!=owner: return {}
	var p:=Trade.person(c,owner)
	if p.is_empty() or bool(p.get("faceit_no_account",false)): return {}
	var a: Dictionary=p if slot==owner else c.get("faceit_accounts",{}).get("npc",{}).get(slot,{})
	if a.is_empty() or bool(a.get("locked",false)) or bool(a.get("darknet_contract",false)) or a.has("retired_day"): return {}
	if slot!=owner and str(a.get("owner",""))!=owner: return {}
	var uid:=str(a.get("faceit_account_uid","faceit_primary_"+owner)) if slot==owner else str(a.get("account_uid",slot))
	if uid.is_empty() or c.get("darknet_market",{}).get("listings",{}).has(uid) or Ledger.posted_uid_claimed(c.get("darknet_service",{}),uid): return {}
	return {"slot":slot,"uid":uid,"elo":int(a.get("elo",650))}

static func _partner_valid(c: Dictionary,active: Dictionary) -> bool:
	var owner:=str(active.get("helper",""))
	if owner.is_empty(): return true
	var slot:=str(active.get("helper_account",owner))
	var a:=helper_account(c,owner,slot)
	return not a.is_empty() and str(a["uid"])==str(active.get("helper_uid",a["uid"]))

# Tiers come from actual current contracts, not Elo or nickname.
static func player_tier(c: Dictionary) -> String:
	return str(c.get("pro_career",{}).get("contract",{}).get("tier",""))

static func worker_tier(c: Dictionary,p: Dictionary) -> String:
	var tag := str(p.get("career_life",{}).get("club",""))
	if tag.is_empty(): return ""
	var value: Variant = c.get("club_market",{}).get("clubs",{}).get(tag,{}).get("tier",-1)
	if value is int or value is float:
		if int(value)>=0 and int(value)<=2: return str(["T3","T2","T1"][int(value)])
	var tier := str(c.get("living_world",{}).get("clubs",{}).get(tag,{}).get("tier",""))
	# Unknown club classification is conservative: no job until resolved.
	return tier if tier in ["T3","T2","T1"] else "T1"

static func repeat_clients(s: Dictionary,id: String) -> int:
	var clients: Dictionary=s.get("reputation",{}).get(id,{}).get("completed_clients",{})
	var count:=0
	for n in clients.values():
		if int(n)>1: count+=1
	return count

static func rating(s: Dictionary,id: String) -> int:
	var r: Dictionary=s["reputation"].get(id,{})
	return roundi(100.0*(2.0+float(r.get("done",0)))/(4.0+float(r.get("done",0))+float(r.get("failed",0))))

# Fictional platform sanction: only actual maps played under a contract count.
# Deterministic per contract/map, so save reload cannot reroll the outcome.
# A UID alone is not proof that this inventory row is still the loan.
# Fail closed on inconsistent legacy contracts rather than transfer or sanction
# a different account. No automatic repair of ambiguous ownership.
static func loan_account(c: Dictionary,contract: Dictionary,executor: String) -> Dictionary:
	var uid: String=str(contract.get("uid",""))
	var slot: String=str(contract.get("slot",""))
	var client: String=str(contract.get("client",""))
	if uid.is_empty() or slot.is_empty() or client.is_empty() or client==executor: return {}
	if executor!="you" and contract.get("executor")!=executor: return {}
	var a := Trade.find(c,executor,uid)
	if a.is_empty() or a.get("slot")!=slot or not bool(a.get("locked",false)): return {}
	return a

# A high-skilled worker may already own a lower-rated alternative account.
# Choose one real, unlocked account at assignment; no account is generated.
static func helper_slot(c: Dictionary,owner: String,elo: int,target: int=-1) -> String:
	var p:=Trade.person(c,owner)
	if p.is_empty() or bool(p.get("faceit_no_account",false)): return ""
	var parties=load("res://scripts/npc_parties.gd")
	var best:=""
	var best_score:=2147483647
	var slots: Array=[owner]
	for alias in Accounts.aliases_for(c,owner): slots.append(str(alias["id"]))
	for slot in slots:
		var a:=helper_account(c,owner,str(slot))
		if a.is_empty() or Moderation.banned(c,str(slot),int(c.get("day",1))): continue
		var rating_elo:=int(a["elo"])
		var score:=Duo.slot_score(elo,target,rating_elo)
		if score>=0 and score<best_score and bool(parties.rating_compatible(elo,rating_elo)):
			best=str(slot)
			best_score=score
	return best

static func npc_progress(c: Dictionary,active: Dictionary,day: int) -> String:
	var executor := str(active["executor"])
	var a := loan_account(c,active,executor)
	if a.is_empty(): return "MISSING"
	if not Policy.is_boost(active): return "SERVICE_REMOVED"
	var helper:=str(active.get("helper",""))
	if Moderation.banned(c,executor,day) or Moderation.banned(c,str(active["client"]),day) or (not helper.is_empty() and (Moderation.banned(c,helper,day) or Moderation.banned(c,str(active.get("helper_account",helper)),day))): return "BANNED"
	if int(active.get("ready_day",0))>0: return "READY"
	if not _partner_valid(c,active) or (not helper.is_empty() and (worker_tier(c,Trade.person(c,helper))=="T1" or bool(Trade.person(c,helper).get("faceit_no_account",false)))): return "INELIGIBLE"
	if worker_tier(c,Trade.person(c,executor))=="T1": return "INELIGIBLE"
	if day>int(active["deadline"]): return "EXPIRED"
	var elo := int(a["data"]["elo"])
	var maps := mini(maxi(0,int(a["data"]["matches"])-int(active["start_matches"])),int(active.get("completed_maps",0)))
	return "READY" if Terms.distance(active)>0 and Terms.achieved(active,elo,maps)>=Terms.distance(active) else "ACTIVE"
