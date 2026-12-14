extends RefCounted

# Public FACEIT advertisements only. This is a read of the active accounts'
# short result logs, never the owner's other accounts, private skill or an
# archive traversal. Only a submitted application (or explicit preview) pays.
const MatchFormat = preload("res://scripts/match_score_rules.gd")
const MatchArchive = preload("res://scripts/profile_match_archive.gd")
const RatingV2 = preload("res://scripts/match_rating_v2.gd")
const MAX_MAPS := 10
const DAYS := 28

static func _confirmed(row: Dictionary,today: int,maps: Dictionary) -> bool:
	if row.has("prehistory_id") or bool(row.get("generated_history",false)): return false
	var key: Variant=row.get("profile_match_id")
	if not key is String or not key.is_valid_int() or int(key)<=0 or str(int(key))!=key: return false
	if not RatingV2.valid_count(row.get("day"),today) or int(row["day"])<maxi(1,today-DAYS+1): return false
	if not row.get("won") is bool or not RatingV2.valid_count(row.get("rounds")): return false
	var rounds:=int(row["rounds"])
	if rounds<=0 or not RatingV2.valid_count(row.get("kills"),5*rounds) or not RatingV2.valid_count(row.get("deaths"),rounds): return false
	if row.has("team") and not RatingV2.valid_count(row["team"],1): return false
	if row.has("assists") and not RatingV2.valid_count(row["assists"],5*rounds): return false
	if RatingV2.recorded_version(row)==0 or not RatingV2.valid_number(row.get("rating")): return false
	# Active recent histories pin their indexed scoreboards. Match the
	# recorded participant (accounts can move), never a name or current owner.
	# Skip missing legacy evidence rather than unpacking cold archive pages.
	var card: Variant=maps.get(key)
	if not card is Dictionary or card.get("day")!=row["day"]: return false
	var participant:=str(row.get("id",""))
	if participant.is_empty() or not MatchArchive._matches(card,participant,row): return false
	var parts:=str(row.get("score","")).split(":")
	if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int(): return false
	var ours:=int(parts[0])
	var theirs:=int(parts[1])
	if mini(ours,theirs)<0 or maxi(ours,theirs)>rounds or ours+theirs!=rounds or ours==theirs or (ours>theirs)!=bool(row["won"]): return false
	var version:=MatchFormat.version_of(row)
	# Both MR12 and MR15, including their overtime. The final round must
	# actually end the game rather than extend a score that was already final.
	return MatchFormat.finished(ours,theirs,version) and not MatchFormat.finished(maxi(ours,theirs)-1,mini(ours,theirs),version)

static func _recent(history: Variant,today: int,wanted: String,maps: Dictionary) -> Dictionary:
	var rows: Array=history if history is Array else []
	var count:=0
	var wins:=0
	var weight:=0.0
	var total:=0.0
	var experience:=0.0
	var seen: Dictionary={}
	for i in range(rows.size()-1,maxi(-1,rows.size()-21),-1):
		var raw: Variant=rows[i]
		if not raw is Dictionary: continue
		var row: Dictionary=raw
		if not _confirmed(row,today,maps) or seen.has(row["profile_match_id"]): continue
		seen[row["profile_match_id"]]=true
		var rounds:=float(row["rounds"])
		var age:=today-int(row["day"])
		var w:=pow(0.5,float(age)/14.0)*(1.0-0.05*count)*minf(1.0,rounds/22.0)
		var role:=str(row.get("role",""))
		var contribution:=clampf(float(row["rating"])-1.0,-0.5,0.5)
		var differential:=clampf((float(row["kills"])-float(row["deaths"]))/rounds,-0.5,0.5)
		var pressure:=0.0
		if RatingV2.valid_number(row.get("damage")) and float(row["damage"])<=500.0*rounds:
			pressure=clampf(float(row["damage"])/(68.0*rounds)-1.0,-0.5,0.5)
		var form:=0.65*contribution+0.15*differential+0.10*pressure+(0.05 if row["won"] else -0.05)
		# As in the post-match party review, allow for lower frag output
		# on team roles. This can only soften a negative, not award a bonus.
		if form<0.0 and role in ["IGL","SUPPORT"]: form=minf(0.0,form+0.08)
		if not wanted.is_empty() and role==wanted: experience+=w
		total+=w*form
		weight+=w
		count+=1
		wins+=int(row["won"])
		if count>=MAX_MAPS: break
	# Shrink scarce evidence toward neutral; one lucky or poor map is not
	# a full sample. A profile with no verifiable recent matches scores zero.
	return {"count":count,"wins":wins,"form":total/(weight+3.0),"confidence":weight/(weight+3.0),"experience":experience/(weight+3.0)}

static func assess(c: Dictionary,roster: Array,wanted: String,slots: int,ambition: float) -> Dictionary:
	var day:=int(c.get("day",1))
	var role:=str(c.get("preferred_role",""))
	var elo:=int(c.get("elo",650))
	var archive: Variant=c.get("profile_match_archive")
	var maps: Dictionary=archive["maps"] if archive is Dictionary and archive.get("maps") is Dictionary else {}
	var candidate:=_recent(c.get("faceit_history"),day,wanted,maps)
	var elo_total:=0
	var peer_form:=0.0
	var occupied:=false
	for peer in roster:
		elo_total+=int(peer["elo"])
		occupied=occupied or str(peer.get("preferred_role",""))==role
		peer_form+=float(_recent(peer.get("history"),day,"",maps)["form"])
	var captain_delta:=elo-int(roster[0]["elo"])
	var delta:=elo-roundi(float(elo_total)/float(roster.size()))
	# Admission already checked the genuine max-min spread. Within it,
	# being above the captain or the roster helps, never hurts.
	var competitive:=0.85+clampf(ambition/100.0,0.0,1.0)*0.30
	var elo_fit:=competitive*(0.08*clampf(captain_delta/900.0,-1.0,1.0)+0.13*clampf(delta/900.0,-1.0,1.0))
	var role_fit:=0.0
	if not wanted.is_empty() and not role.is_empty():
		# A trio with two vacancies can still fill the requested role later.
		role_fit=0.13 if role==wanted else (-0.09 if slots==1 else -0.035)
		if role!=wanted and occupied: role_fit-=0.04
		role_fit+=0.06*float(candidate["experience"])
	# Compare to the group as well as neutral form. No comparison against a
	# strong group when the applicant has no recorded sample of their own.
	var relative:=float(candidate["form"])-0.5*float(candidate["confidence"])*peer_form/float(roster.size())
	var form_fit:=clampf(0.46*competitive*relative,-0.16,0.16)
	var issue:=""
	var lowest:=-0.03
	if role_fit<lowest:
		issue="ROLE"
		lowest=role_fit
	if elo_fit<lowest:
		issue="ELO"
		lowest=elo_fit
	if form_fit<lowest and int(candidate["count"])>=3 and float(candidate["confidence"])>=0.4: issue="FORM"
	return {"fit":elo_fit+role_fit+form_fit,"issue":issue,"wanted":wanted,"role":role,
		"delta":delta,"captain_delta":captain_delta,"count":candidate["count"],"wins":candidate["wins"]}

# This is a factual status line, not a quotation or disclosure of someone's
# private response. Don't infer a negative from a missing match history.
static func declined(factors: Dictionary) -> String:
	var delta:=int(factors.get("delta",0))
	match str(factors.get("issue","")):
		"ROLE": return "Заявка отклонена. Ищут %s, твоя роль — %s."%[factors["wanted"],factors["role"]]
		"ELO":
			if delta<0: return "Заявка отклонена. У тебя на %d ELO меньше, чем в среднем у пати."%(-delta)
			return "Заявка отклонена. У капитана на %d ELO больше."%(-int(factors["captain_delta"]))
		"FORM": return "Заявка отклонена. Недавняя форма сыграла против тебя. Побед: %d из %d."%[factors["wins"],factors["count"]]
	if delta>0: return "Капитан продолжил поиск, хотя у тебя на %d ELO больше среднего по пати."%delta
	if not str(factors.get("role","")).is_empty() and factors.get("role")==factors.get("wanted"):
		return "Роль подошла, но капитан решил продолжить набор."
	return "Капитан отклонил заявку и продолжил набор."
