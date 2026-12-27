extends RefCounted

const Accounts = preload("res://scripts/faceit_accounts.gd")
const Schema = preload("res://scripts/save_schema.gd")
const Mail = preload("res://scripts/player_mail.gd")
const CommunityParties = preload("res://scripts/npc_parties.gd")
const AntiCheat = preload("res://scripts/faceit_anticheat.gd")
const RefundLedger = preload("res://scripts/faceit_refund_ledger.gd")
const REASONS := ["SMURFING", "ACCOUNT BUYING", "TOXICITY", "CHEATING", "GRIEFING"]
const BAN_CHANCE := 0.005
const MIN_REPORTERS := 3
const REPORT_COOLDOWN := 7
const MAX_CASES := 256
const MAX_LOG := 120

static func state(c: Dictionary) -> Dictionary:
	var s: Dictionary = c.get("faceit_moderation", {}) if c.get("faceit_moderation", {}) is Dictionary else {}
	var defaults := {"cases": {}, "bans": {}, "ban_details": {}, "log": [], "serial": 0, "last_day": 0, "total_reports": 0, "total_bans": 0, "loss_ledger": {}, "total_refunded_elo": 0, "personal_log": []}
	for key in defaults:
		if not s.has(key) or not Schema.compatible(s[key], defaults[key]):
			s[key] = defaults[key]
	c["faceit_moderation"] = s
	return s

static func account_key(c: Dictionary, id: String) -> String:
	return "you:" + Accounts.active_id(c) if id == "you" else id

static func identity(id: String) -> String:
	return "you" if id.begins_with("you:") else Accounts.owner_id(id)

static func ban_until(c: Dictionary, id: String, day: int = -1) -> int:
	var now := int(c.get("day", 1)) if day < 0 else day
	var s: Dictionary = c.get("faceit_moderation", {})
	var bans: Dictionary = s.get("bans", {}) if s.get("bans", {}) is Dictionary else {}
	var expiry := int(bans.get(identity(id), 0))
	return expiry if expiry > now else 0

static func banned(c: Dictionary, id: String, day: int = -1) -> bool:
	return ban_until(c, id, day) > 0

# Recover only the public category from the exact convicted account and episode.
# Never infer a historic verdict from a currently active cheat mode or an alias.
static func _verdict_cheat_type(c: Dictionary, item: Dictionary) -> String:
	if item.get("status","")!="BANNED" or item.get("reason","")!="CHEATING": return ""
	var saved := str(item.get("cheat_type",""))
	if saved in AntiCheat.MODES: return saved
	var closed := int(item.get("closed",0))
	if closed<=0: return ""
	var episode: Dictionary = c.get("anticheat_evidence",{}).get(str(item.get("target","")),{})
	if not bool(episode.get("processed",false)) or int(episode.get("processed_day",0))!=closed: return ""
	var kind := str(episode.get("mode",""))
	return kind if kind in AntiCheat.MODES else ""

# Public sanction metadata, never expose hidden cheat evidence or alias links.
static func ban_details(c: Dictionary, id: String) -> Dictionary:
	var expiry := ban_until(c,id)
	if expiry<=0: return {}
	var s: Dictionary = c.get("faceit_moderation",{})
	var key := identity(id)
	var stored: Dictionary = s.get("ban_details",{}).get(key,{})
	var details: Dictionary = stored.duplicate() if int(stored.get("until",0))==expiry else {}
	if not details.is_empty():
		# JSON decodes numbers as floats. Keep public calendar days identical
		# before and after reload without mutating the saved sanction.
		details["until"] = expiry
		details["started"] = int(details.get("started",0))
		if details.get("reason","")!="CHEATING" or str(details.get("cheat_type","")) in AntiCheat.MODES: return details
	# Recover older saves from the bounded case history when available.
	var items: Array = s.get("log",[]) + s.get("personal_log",[]) + s.get("cases",{}).values()
	for item in items:
		if item.get("status","")!="BANNED" or identity(str(item.get("target","")))!=key or int(item.get("closed",0))+int(item.get("ban_days",0))!=expiry: continue
		var started := int(item.get("closed",0))
		var reason := str(item.get("reason",""))
		if details.is_empty():
			details={"until":expiry,"reason":reason,"started":started}
		elif str(details.get("reason",""))!=reason or int(details.get("started",0))!=started:
			continue
		var kind := _verdict_cheat_type(c,item)
		if not kind.is_empty():
			details["cheat_type"]=kind
			return details
		if reason!="CHEATING": return details
	return details if not details.is_empty() else {"until":expiry,"reason":"","started":0}

static func _case_key(target: String, reason: String) -> String:
	return target + "|" + reason

static func can_report(c: Dictionary, target: String, reason: String) -> bool:
	if target == "you" or not reason in REASONS or banned(c, "you"):
		return false
	var recent: Dictionary = c.get("faceit_social", {}).get("moderation_encounters", {})
	if int(c.get("day", 1)) - int(recent.get(target, -100)) > 7:
		return false
	return _can_submit(c, account_key(c, "you"), target, reason, int(c.get("day", 1)))

static func _can_submit(c: Dictionary, reporter: String, target: String, reason: String, day: int) -> bool:
	if identity(reporter) == identity(target) or not reason in REASONS or banned(c, target, day):
		return false
	var s := state(c)
	var cases: Dictionary = s["cases"]
	var key := _case_key(target, reason)
	if not cases.has(key):
		if cases.size() >= MAX_CASES:
			return false
		return true
	var item: Dictionary = cases[key]
	if str(item["status"]) != "PENDING" and day < int(item["closed"]) + REPORT_COOLDOWN:
		return false
	for report in item["reports"]:
		if identity(str(report["reporter"])) == identity(reporter) and day - int(report["day"]) < REPORT_COOLDOWN:
			return false
	return true

# Record the real, floor-adjusted loss once per account/match. Never infer
# lost Elo from performance or from the nominal matchmaking delta.
static func record_player_loss(c: Dictionary, lobby: Dictionary, result: Dictionary) -> void:
	var gained := int(result.get("elo_delta",0))
	if bool(result.get("won",false)) and gained>0:
		var cheaters := []
		for mate in lobby.get("ours",[]):
			var id := str(mate.get("id",""))
			if id!="you" and int(result.get("anticheat_evidence",{}).get(id,{}).get("assisted",0))>0: cheaters.append(id)
		var slot := Accounts.active_id(c)
		var serial := str(result.get("profile_match_id",""))
		if serial.is_empty(): serial="player:"+str(c.get("matches",0))
		RefundLedger.store_gain(state(c),{"uid":RefundLedger.slot_uid(c,"you:"+slot),"match_id":serial,"participant":"you","day":int(c.get("day",1)),"gained":gained,"cheaters":cheaters})
	var lost := -int(result.get("elo_delta", 0))
	if bool(result.get("won", false)) or lost <= 0 or int(c.get("matches", 0)) <= 0:
		return
	var account := Accounts.active_id(c)
	var match_number := int(c["matches"])
	var opponents: Array = []
	var teammates: Array = []
	for p in lobby.get("theirs", []):
		var id := str(p.get("id", ""))
		if not id.is_empty() and id != "you": opponents.append(id)
	for p in lobby.get("ours", []):
		var id := str(p.get("id", ""))
		if not id.is_empty() and id != "you": teammates.append(id)
	RefundLedger.store(state(c),{"account":account,"uid":RefundLedger.slot_uid(c,"you:"+account),"human":true,"participant":"you","match":match_number,"match_id":str(result.get("profile_match_id","")),"day":int(c.get("day",1)),"lost":lost,"opponents":opponents,"teammates":teammates,"cheating_opponents":opponents.filter(func(id):return result.get("anticheat_evidence",{}).has(id)),"refunded":false})

# Both background and interactive settlements record the floor-adjusted delta
# against the actual account UID. This is not a second result settlement.
# Constructed only after a validated, all-NPC main-account scoreboard
# has been archived. These lists follow scoreboard order. Give every
# ledger row its own arrays, even when two participants faced the same side.
class LiveLossBatch:
	var teams: Array=[[],[]]
	var evidence: Array=[[],[]]
	var assisted: Array=[[],[]]
	var ledger: Variant=null

	func _init(result: Dictionary) -> void:
		var flags: Dictionary=result.get("anticheat_evidence",{})
		for row in result["scoreboard"]:
			var id: String=row["id"]
			var side:=int(row["team"])
			teams[side].append(id)
			if not flags.has(id): continue
			evidence[side].append(id)
			if int(flags[id].get("assisted",0))>0: assisted[side].append(id)

static func live_loss_batch(result: Dictionary) -> LiveLossBatch:
	var flags: Variant=result.get("anticheat_evidence",{})
	if not flags is Dictionary: return null
	for id in flags:
		if not flags[id] is Dictionary: return null
	return LiveLossBatch.new(result)

static func record_npc_loss(c: Dictionary,record: Dictionary,entry: Dictionary,result: Dictionary,day: int,batch: LiveLossBatch=null) -> void:
	var gained := int(entry.get("elo_delta_actual",0))
	if bool(entry.get("won",false)) and gained>0:
		var participant := str(entry.get("id",""))
		var cheaters := []
		if batch!=null:
			if batch.ledger==null: batch.ledger=state(c)
			cheaters=batch.assisted[int(entry["team"])].duplicate()
			cheaters.erase(participant)
		else:
			for mate in result.get("scoreboard",[]):
				var other := str(mate.get("id",""))
				if other!=participant and int(mate.get("team",-1))==int(entry.get("team",-2)) and int(result.get("anticheat_evidence",{}).get(other,{}).get("assisted",0))>0: cheaters.append(other)
		RefundLedger.store_gain(batch.ledger if batch!=null else state(c),{"uid":RefundLedger.record_uid(record,participant),"match_id":str(entry.get("profile_match_id","")),"participant":participant,"day":day,"gained":gained,"cheaters":cheaters})
	var lost := -int(entry.get("elo_delta_actual",0))
	var serial := str(entry.get("profile_match_id",""))
	var id := str(entry.get("id",""))
	if day<1 or id.is_empty() or id=="you" or lost<=0 or bool(entry.get("won",true)) or not serial.is_valid_int() or int(serial)<=0: return
	var uid := RefundLedger.record_uid(record,id)
	if uid.is_empty(): return
	var opponents := []
	var teammates := []
	var cheating := []
	if batch!=null:
		if batch.ledger==null: batch.ledger=state(c)
		var side:=int(entry["team"])
		teammates=batch.teams[side].duplicate()
		teammates.erase(id)
		opponents=batch.teams[1-side].duplicate()
		cheating=batch.evidence[1-side].duplicate()
	else:
		for row in result.get("scoreboard",[]):
			var other := str(row.get("id",""))
			if other.is_empty() or other==id: continue
			var key := account_key(c,other)
			if int(row.get("team",-1))==int(entry.get("team",-2)): teammates.append(key)
			else:
				opponents.append(key)
				if result.get("anticheat_evidence",{}).has(other): cheating.append(key)
	RefundLedger.store(batch.ledger if batch!=null else state(c),{"account":id,"uid":uid,"human":false,"participant":id,"match":int(record.get("matches",0)),"match_id":serial,"day":day,"lost":lost,"opponents":opponents,"teammates":teammates,"cheating_opponents":cheating,"refunded":false})

static func _eligible_losses(c: Dictionary,reporter: String,target: String,reason: String,day: int) -> Array:
	return RefundLedger.eligible(c,state(c),reporter,target,reason,day,REPORT_COOLDOWN)

static func _refund_confirmed(c: Dictionary,item: Dictionary,day: int) -> void:
	var s := state(c)
	var accounts := Accounts.state(c)
	var refunds: Dictionary=item.get("refunds",{})
	var by_uid: Dictionary=item.get("refund_uids",{})
	var npc_refunds: Dictionary=item.get("npc_refunds",{})
	var mail_counts := {}
	var mail_amounts := {}
	for credit in RefundLedger.settle(c,s,item):
		var slot := str(credit["slot"])
		var uid := str(credit["uid"])
		var points := int(credit["points"])
		s["total_refunded_elo"]=int(s["total_refunded_elo"])+points
		by_uid[uid]=int(by_uid.get(uid,0))+points
		if bool(credit["human"]):
			refunds[slot]=int(refunds.get(slot,0))+points
			mail_counts[slot]=int(mail_counts.get(slot,0))+1
			mail_amounts[slot]=int(mail_amounts.get(slot,0))+points
		else:
			npc_refunds[uid]=int(npc_refunds.get(uid,0))+points
	for slot in mail_counts:
		if item.get("status","") not in ["CONFIRMED","BANNED"] or int(mail_amounts[slot])<=0: continue
		Mail.send(c,"faceit-refund:%d:%s"%[int(item["number"]),slot],"INFO","FACEIT","FACEIT_ELO_REFUND","","",0,day,{"elo":mail_amounts[slot],"matches":mail_counts[slot],"account":str(accounts["own"][slot]["name"]),"account_uid":RefundLedger.slot_uid(c,"you:"+str(slot)),"case":int(item["number"])})
	item["refunds"]=refunds
	item["refund_uids"]=by_uid
	item["npc_refunds"]=npc_refunds

static func _submit(c: Dictionary, reporter: String, target: String, reason: String, day: int, evidence: bool = false) -> bool:
	if not _can_submit(c, reporter, target, reason, day):
		return false
	var s := state(c)
	var key := _case_key(target, reason)
	var item: Dictionary = s["cases"].get(key, {})
	if item.is_empty() or item["status"] != "PENDING":
		s["serial"] = int(s["serial"]) + 1
		item = {"number": s["serial"], "target": target, "reason": reason, "opened": day, "due": day + 3, "reports": [], "status": "PENDING", "closed": 0}
		s["cases"][key] = item
	var reports: Array = item["reports"]
	if reports.size() >= 16:
		return false
	var report := {"reporter": reporter, "day": day, "evidence": evidence}
	report["account_uid"]=RefundLedger.slot_uid(c,reporter)
	report["loss_keys"]=_eligible_losses(c,reporter,target,reason,day)
	reports.append(report)
	s["total_reports"] = int(s["total_reports"]) + 1
	return true

static func submit_player(c: Dictionary, id: String, reason: String, description: String = "", match_number: int = -1) -> bool:
	if not can_report(c, id, reason):
		return false
	# Historical disclosure and behavioral suspicion are not verification of
	# smurfing. Do not copy the legacy hidden-owner flag into a new complaint.
	# Review, independent reporter requirements and sanction policy are unchanged.
	if match_number>=0:
		var found := false
		for row in recent_matches(c):
			if int(row["number"])==match_number and row["players"].has(id): found=true
		if not found: return false
	if not _submit(c,account_key(c,"you"),id,reason,int(c.get("day",1))): return false
	var item: Dictionary = state(c)["cases"][_case_key(id,reason)]
	var report: Dictionary = item["reports"].back()
	report["description"]=description.strip_edges().left(500)
	report["match"]=match_number
	return true

static func recent_matches(c: Dictionary) -> Array:
	var result: Array=[]
	var day := int(c.get("day",1))
	for row in c.get("faceit_social",{}).get("report_matches",[]):
		if row is Dictionary and day-int(row.get("day",0))<=7 and row.get("players",{}) is Dictionary:
			result.append(row)
	return result

static func _verified(c: Dictionary, target: String, reason: String) -> bool:
	if reason == "SMURFING":
		if target.begins_with("you:"):
			var id := target.trim_prefix("you:")
			return id != "main" and int(Accounts.primary(c, "elo", 650)) >= 1500 and int(Accounts.primary(c, "elo", 650)) - int(Accounts.value(c, id, "elo", 650)) >= 400
		return not Accounts.alias_record(c, target).is_empty()
	if reason == "CHEATING":
		return AntiCheat.confirmed(c,target,int(c.get("day",1)))
	if reason == "ACCOUNT BUYING":
		var p := Accounts.owner(c, target)
		return target == identity(target) and bool(p.get("account_buyer", false))
	# Cheating, griefing and toxicity require a verified event model; statistics alone never prove them.
	return false

static func _signal(p: Dictionary, row: Dictionary) -> String:
	var elo := int(p.get("elo", 650))
	var kills := float(row.get("kills", 0))
	var deaths := maxf(1.0, float(row.get("deaths", 0)))
	var rating := float(row.get("rating", 1.0))
	if elo <= 1800 and int(p.get("matches", 0)) <= 100 and kills / deaths >= 1.5 and rating >= 1.25:
		return "SMURFING"
	if elo >= 2600 and kills / deaths <= 0.65 and rating < 0.9:
		return "ACCOUNT BUYING"
	if rating < 0.55:
		return "GRIEFING"
	return ""

# Suspicion uses only publicly observable match statistics, never _ac_mode
# or the private evidence ledger. A complaint is not a verdict.
static func cheating_report_chance(row: Dictionary) -> float:
	var kills := float(row.get("kills",0))
	var deaths := maxf(1.0,float(row.get("deaths",0)))
	var rating := float(row.get("rating",1.0))
	var hs_share := float(row.get("headshots",0))/maxf(1.0,kills)
	if kills<12 or rating<1.10: return 0.0
	var chance := 0.0
	if kills>=20 and kills/deaths>=1.8 and rating>=1.30: chance+=0.025
	if kills>=16 and hs_share>=0.80: chance+=0.045
	if kills>=30 and kills/deaths>=2.2: chance+=0.045
	return minf(0.115,chance)

static func observe_cheating_report(c: Dictionary,group: Array,rows: Dictionary,day: int,rng: RandomNumberGenerator) -> bool:
	if group.size()!=10: return false
	# Randomize target order; at most one cheating complaint per match.
	var order := range(group.size())
	for i in range(order.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var temp: int = order[i]
		order[i]=order[j]
		order[j]=temp
	for index in order:
		var id := str(group[index]["id"])
		if rng.randf()>=cheating_report_chance(rows.get(id,{})): continue
		var other: Array = []
		for j in range(group.size()):
			var reporter := str(group[j]["id"])
			if (j<5)==(index<5) or reporter=="you" or identity(reporter)==identity(id): continue
			if _can_submit(c,reporter,account_key(c,id),"CHEATING",day): other.append(reporter)
		if other.is_empty(): continue
		if _submit(c,str(other[rng.randi_range(0,other.size()-1)]),account_key(c,id),"CHEATING",day):
			return true
	return false

# At most a few reports from a match; independent reporters must actually be participants.
static func observe(c: Dictionary, group: Array, rows: Dictionary, day: int, rng: RandomNumberGenerator, human_match: bool) -> void:
	if group.size() != 10:
		return
	if human_match:
		var social: Dictionary = c.get("faceit_social", {})
		var encounters: Dictionary = social.get("moderation_encounters", {})
		for id in encounters.keys():
			if day - int(encounters[id]) > 7:
				encounters.erase(id)
		for p in group:
			if p["id"] != "you":
				encounters[p["id"]] = day
		social["moderation_encounters"] = encounters
		c["faceit_social"] = social
	# Separate RNG: new complaints do not change the existing social/report rolls.
	var complaint_rng := RandomNumberGenerator.new()
	complaint_rng.seed=("%d/%d/%s/ac-report" % [rng.state,day,str(group.map(func(p): return p.get("id","")))]).hash()
	observe_cheating_report(c,group,rows,day,complaint_rng)
	var chance := 0.025 # Same autonomous report probability in every ranked match.
	for target in group:
		var id := str(target["id"])
		var reason := _signal(target, rows.get(id, {}))
		if reason.is_empty() or rng.randf() >= chance:
			continue
		var other: Array = group.filter(func(p: Dictionary) -> bool: return p["id"] != "you" and identity(str(p["id"])) != identity(id))
		if not other.is_empty():
			var reporter: Dictionary = other[rng.randi_range(0, other.size() - 1)]
			_submit(c, str(reporter["id"]), account_key(c, id), reason, day)
		# Rare enough to avoid turning the whole platform into a report feed.

static func observe_result(c: Dictionary, result: Dictionary, human_match: bool = true, played_day: int = -1) -> void:
	var lobby: Dictionary = result.get("lobby", {})
	var group: Array = lobby.get("ours", []) + lobby.get("theirs", [])
	var rows := {}
	for row in result.get("scoreboard", []):
		rows[row["id"]] = row
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/%s/%d/%s" % [int(c.get("day", 1)), Accounts.active_id(c), int(c.get("matches", 0)), str(result.get("map", ""))]).hash()
	var day := int(c.get("day", 1)) if played_day<0 else played_day
	var token := "player:%s:%d" % [Accounts.active_id(c),int(c.get("matches",0))] if human_match else "live:%d:%s:%s" % [day,str(result.get("seed",0)),str(group.map(func(p): return p.get("id","")))]
	observe_anticheat(c,result,day,token)
	observe(c, group, rows, day, rng, human_match)
	if human_match:
		var social: Dictionary=c.get("faceit_social",{})
		var recent: Array=recent_matches(c)
		var number:=int(c.get("matches",0))
		var names: Dictionary={}
		for p in group:
			if p["id"]!="you": names[str(p["id"])]=str(p.get("name",p["id"]))
		if not names.is_empty() and not recent.any(func(row): return int(row["number"])==number):
			recent.push_front({"number":number,"day":day,"map":str(result.get("map","")),"players":names})
			social["report_matches"]=recent.slice(0,40)
			c["faceit_social"]=social
	if human_match:
		# Role conflict can provoke reports; it is not proof of actual toxicity.
		var reactions: Dictionary = lobby.get("role_plan_ours", {}).get("reactions", {})
		for p in lobby.get("ours", []):
			var id := str(p["id"])
			var reaction: Dictionary = reactions.get(id, {})
			if id != "you" and bool(reaction.get("role_conflict", false)) and float(reaction.get("stress", 0.0)) > 2.0 and rng.randf() < 0.04:
				_submit(c, id, account_key(c, "you"), "TOXICITY", day)

static func observe_anticheat(c: Dictionary, result: Dictionary, day: int, token: String) -> void:
	var evidence: Dictionary = result.get("anticheat_evidence",{})
	if evidence.is_empty(): return
	AntiCheat.collect(c,evidence,day,token)
	for id in evidence:
		var s := state(c)
		var key := _case_key(str(id),"CHEATING")
		if not AntiCheat.confirmed(c,str(id),day): continue
		if banned(c,str(id),day): continue
		if s["cases"].has(key) and s["cases"][key]["status"]=="PENDING":
			# Reports may already have opened a case. Never delay a confirmed
			# automatic verdict beyond the ordinary two-day review window.
			s["cases"][key]["due"]=mini(int(s["cases"][key]["due"]),day+2)
			continue
		if not s["cases"].has(key) and s["cases"].size()>=MAX_CASES: continue
		s["serial"]=int(s["serial"])+1
		s["cases"][key]={"number":s["serial"],"target":id,"reason":"CHEATING","opened":day,"due":day+2,"reports":[],"status":"PENDING","closed":0,"automatic":true}

static func review(c: Dictionary, day: int) -> void:
	var s := state(c)
	if day <= int(s["last_day"]):
		return
	s["last_day"] = day
	var cases: Dictionary = s["cases"]
	for key in cases.keys():
		var item: Dictionary = cases[key]
		if item["status"] != "PENDING":
			if day - int(item["closed"]) > 14:
				cases.erase(key)
			continue
		if day < int(item["due"]):
			continue
		var reporters := {}
		var days := {}
		for report in item["reports"]:
			reporters[identity(str(report["reporter"]))] = true
			days[str(report["day"])] = true
		var rng := RandomNumberGenerator.new()
		rng.seed = ("%s/%d/%d" % [key, int(item["number"]), day]).hash()
		var target := str(item["target"])
		var reason := str(item["reason"])
		var cheating := reason=="CHEATING"
		var confirmed := AntiCheat.confirmed(c,target,day) if cheating else reporters.size() >= MIN_REPORTERS and days.size() >= 2 and _verified(c, target, reason)
		if cheating and not confirmed and day<int(item["opened"])+7:
			item["due"]=day+1
			continue
		if cheating and AntiCheat.protected_account(c,target): confirmed=false
		var sanction := confirmed and not banned(c, target, day) and (cheating or rng.randf() < BAN_CHANCE)
		item["status"] = "BANNED" if sanction else ("CONFIRMED" if confirmed else "INSUFFICIENT")
		item["closed"] = day
		if confirmed:
			if cheating:
				# Verified private events on aliases of the same convicted
				# identity are eligible for compensation/correction once.
				var cheating_accounts: Array = []
				for account in c.get("anticheat_evidence",{}):
					var episode: Dictionary=c["anticheat_evidence"][account]
					if identity(str(account))==identity(target) and not bool(episode.get("processed",false)):
						cheating_accounts.append(str(account))
				item["cheating_accounts"]=cheating_accounts
			_refund_confirmed(c, item, day)
			if cheating:
				var removed := 0
				var human_totals := {}
				for charge in RefundLedger.settle_gains(c,s,item):
					var points := int(charge["points"])
					removed+=points
					if bool(charge["human"]) and points>0:
						var slot := str(charge["slot"])
						human_totals[slot]=int(human_totals.get(slot,0))+points
				s["total_revoked_elo"]=int(s.get("total_revoked_elo",0))+removed
				item["elo_revoked"]=removed
				for slot in human_totals:
					Mail.send(c,"faceit-revoke:%d:%s"%[int(item["number"]),slot],"INFO","FACEIT","FACEIT: ELO correction","-%d ELO · %s"%[int(human_totals[slot]),slot],"",0,day,{"account_uid":RefundLedger.slot_uid(c,"you:"+str(slot)),"case":int(item["number"])})

		if sanction:
			CommunityParties.sanction(c,Accounts.owner(c,target),day,cheating)
			var duration := rng.randi_range(3,7)
			if cheating:
				var person := Accounts.owner(c,target)
				var kind := str(c.get("anticheat_evidence",{}).get(target,{}).get("mode",""))
				duration=AntiCheat.convict(c,person,target,day)
				if duration>0 and kind in AntiCheat.MODES:
					item["cheat_type"]=kind
				if duration<=0: duration=45
				if duration==365 and not person.is_empty():
					var market: Script=load("res://scripts/club_market.gd")
					market.replace_retiree(c,str(person["id"]),day,"ANTICHEAT BAN")
			s["bans"][identity(target)] = day + duration
			s["ban_details"][identity(target)] = {"until":day+duration,"reason":reason,"started":day}
			if cheating and str(item.get("cheat_type","")) in AntiCheat.MODES:
				s["ban_details"][identity(target)]["cheat_type"]=str(item["cheat_type"])
			item["ban_days"]=duration
			s["total_bans"] = int(s["total_bans"]) + 1
		var involved: bool = not item.get("refunds",{}).is_empty() or str(item["target"]).begins_with("you:") or item["reports"].any(func(report): return str(report.get("reporter","")).begins_with("you:"))
		if involved:
			s["personal_log"].push_front(item.duplicate(true))
			while s["personal_log"].size()>256: s["personal_log"].pop_back()
		var log: Array = s["log"]
		log.push_front(item.duplicate(true))
		while log.size() > MAX_LOG:
			log.pop_back()
	# The report window is seven days, plus three days for review. Keep a
	# generous margin for delayed review; records cannot be reused afterward.
	RefundLedger.prune(s,day)
	for id in s["bans"].keys():
		if int(s["bans"][id]) <= day:
			s["bans"].erase(id)
			s["ban_details"].erase(id)

static func personal_cases(c: Dictionary) -> Array:
	var s := state(c)
	var id := account_key(c, "you")
	var result: Array = []
	var seen := {}
	var items: Array = s["cases"].values() + s["personal_log"] + s["log"]
	for item in items:
		var number := str(item["number"])
		if seen.has(number):
			continue
		seen[number] = true
		var outgoing := false
		var personal: Dictionary={}
		for report in item["reports"]:
			if report["reporter"] == id:
				outgoing = true
				personal=report
		var uid := RefundLedger.slot_uid(c,id)
		var refund := int(item.get("refund_uids",{}).get(uid,0)) if item.has("refund_uids") else int(item.get("refunds",{}).get(Accounts.active_id(c),0))
		if outgoing or item["target"]==id or refund>0:
			result.append({"number":item["number"],"target":item["target"],"reason":item["reason"],"status":item["status"],"due":item["due"],"opened":item.get("opened",0),"closed":item.get("closed",0),"ban_days":item.get("ban_days",0),"outgoing":outgoing,"elo_refund":refund,"automatic":bool(item.get("automatic",false)),"description":str(personal.get("description","")),"match":int(personal.get("match",-1))})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["number"]) > int(b["number"]))
	return result.slice(0, 120)
