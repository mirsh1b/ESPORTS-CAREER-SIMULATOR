extends RefCounted

# Private career notebook. One last decision per club, no entire accounts,
# NPCs or archives. The table for one hiring round is shared by all scouts.
const Staff = preload("res://scripts/club_scout_staff.gd")
const Dates = preload("res://scripts/career_dates.gd")
const Method = preload("res://scripts/club_scout_method.gd")
const Vacancy = preload("res://scripts/club_scout_vacancy.gd")
const Board = preload("res://scripts/club_scout_board.gd")
const MAX_AGE:=Vacancy.MAX_AGE
const MAX_PACKS:=8
const NOTES:="club_scout_notes_v1"
const PACKS:="club_scout_samples_v1"
const PAUSES:="club_scout_pauses_v1"
const ROLE_NAMES:=Vacancy.ROLES
const SOURCES:={"CLUB_SCOUT":"Клубный отбор","T3_SCOUT":"Отбор T3","NETWORK":"Рекомендация одноклубника","TRIAL":"Три карты просмотра"}
const FAILED_TRIAL_DAYS:=30
const CLOSED:=["DECLINED","EXPIRED","FAILED","OTHER"]
const TITLES:={"FOLLOW":"Ждут новые карты","RENEW":"Проверка состава","CLOSED":"Отбор закрыт",
	"WATCH":"Наблюдение","SHORT":"Короткий список","CHECK":"Рассмотрен","BUDGET":"Не согласован бюджет",
	"DECLINED":"Ты отказался","EXPIRED":"Срок истёк","FAILED":"Просмотр не пройден","OTHER":"Выбран другой клуб",
	"OFFER":"Предложение контракта","INVITE":"Приглашение на просмотр","TRIAL":"Идёт просмотр","SIGNED":"Контракт действует","LOAN":"В аренде","PARENT":"Основной контракт"}

static func _dict(x: Variant) -> Dictionary:
	return x if x is Dictionary else {}

static func _list(x: Variant) -> Array:
	return x if x is Array else []

static func _number(x: Variant) -> bool:
	return (x is int or x is float) and is_finite(float(x)) and absf(float(x))<=9007199254740991.0

static func _day(x: Variant) -> int:
	if not _number(x) or float(x)!=floorf(float(x)) or float(x)<1.0 or float(x)>1000000.0: return 0
	return int(x)

static func date(day: int) -> String:
	if day<1 or day>1000000: return "дата неизвестна"
	var parts:=Dates.date(day)
	return "%02d.%02d.%04d"%[int(parts["day"]),int(parts["month"]),int(parts["year"])]

static func role_name(value: String) -> String:
	return str(ROLE_NAMES.get(value,"роль не указана"))

static func account(c: Dictionary) -> Dictionary:
	return _dict(_dict(_dict(c.get("faceit_accounts")).get("own")).get("main"))

# A public binding may change or be withdrawn. A report produced when the
# account was private is not retroactively made available to a LINK contact.
# Store only the matching marker inside the private career notebook, never
# in an inbox message, invitation, UI field, employment contract or roster.
static func _public_mark(main: Dictionary) -> String:
	var uid:=str(main.get("account_uid",""))
	if uid.is_empty() or main.get("owner")!="you" or bool(main.get("locked",false)) or bool(main.get("darknet_contract",false)): return ""
	if main.get("link_private_uid")!=uid or main.get("link_public_uid")!=uid: return ""
	return ("club-scout-v1/"+uid).sha256_text()

# Evidence for the player's private view. No FACEIT IDs, nicks or profiles;
# the other side of a ranked match is represented by its pre-match mean.
static func sample(day: int,map_name: String,role: String,rating: float,a: int,b: int,opposition: float) -> Dictionary:
	return {"day":day,"map":map_name.left(40),"role":role if ROLE_NAMES.has(role) else "",
		"rating":snappedf(rating,0.01),"score":"%d:%d"%[a,b],"won":a>b,"opposition":roundi(opposition)}

# Keep a few game facts, never entire scoreboards, names or account rows.
static func _stats(k: Variant,d: Variant,a: Variant,damage: Variant,rounds: int) -> String:
	for value in [k,d,a,damage]:
		if not _number(value) or float(value)<0.0 or float(value)!=floorf(float(value)): return ""
	if rounds<1: return ""
	return "K/D/A %d/%d/%d · ADR %.1f"%[int(k),int(d),int(a),float(damage)/float(rounds)]

static func personal_stats(card: Dictionary,member: Dictionary,rounds: int,started: Variant=null) -> void:
	var facts:=_stats(member.get("kills"),member.get("deaths"),member.get("assists"),member.get("damage"),rounds)
	if not facts.is_empty(): card["facts"]=facts
	if _number(started) and float(started)==floorf(float(started)) and int(started)>=0 and int(started)<1000000000:
		var day:=floori(float(started)/1440.0)+1
		if day==int(card["day"]):
			var minute:=posmod(int(started),1440)
			card["clock"]="%02d:%02d"%[floori(float(minute)/60.0),minute%60]

static func official(entry: Array) -> Dictionary:
	var event: Dictionary=entry[5]
	var left:=int(entry[6])==0
	var a:=int(event["score_a"] if left else event["score_b"])
	var b:=int(event["score_b"] if left else event["score_a"])
	var result:=sample(int(entry[0]),str(event["map"]),str(entry[2]),float(entry[1]),a,b,float(entry[3]))
	var opponent:=str(event["b"] if left else event["a"])
	result["opponent"]=opponent if Staff.STAFF.has(opponent) else ""
	result["division"]=str(event["tier"]) if event["tier"] in ["T1","T2","T3"] else ""
	result["official"]=true
	var line: Array=entry[8]
	var facts:=_stats(line[3],line[4],line[5],line[6],a+b)
	if not facts.is_empty(): result["facts"]=facts
	return result

static func document(fit: Dictionary,r: Dictionary,method: int) -> void:
	var role:=str(fit["role"])
	var count:=int(r["by_role"].get(role,0))
	var lens:=Method.reading(r,role,method)
	fit.merge({"first":int(r["signals"]["first"]),"last":int(r["signals"]["last"]),
		"on_role":count,"role_rating":snappedf(float(r["role_sum"].get(role,0.0))/float(maxi(1,count)),0.01),
		"opposition":roundi(float(r["opposition"])),"spread":snappedf(float(r["spread"]),0.01),
		"trend":snappedf(float(r["trend"]),0.01),"confidence":roundi(float(r["confidence"])*100.0),
		"method":method,"method_n":int(lens.x),"method_value":snappedf(lens.y,0.001),
		"method_shift":snappedf(Method.shift(r,role,method),0.01),
		"stage":"SHORT" if bool(fit["approved"]) and int(fit["place"])<=3 else ("WATCH" if bool(fit["approved"]) else "CHECK"),
		"stage_day":int(fit["day"])})

static func note(s: Dictionary,tag: String) -> Dictionary:
	var value:=_dict(_dict(s.get(NOTES)).get(tag))
	if not Staff.STAFF.has(tag) or value.get("scout_id")!=Staff.PREFIX+tag or _day(value.get("day"))==0: return {}
	# Keep old summary-only notes readable; ignore malformed optional
	# expansions rather than constructing extra evidence from zeroes.
	if not _number(value.get("samples")) or int(value["samples"])<0 or int(value["samples"])>36: return {}
	if not _number(value.get("rating")) or not value.get("role") is String: return {}
	for key in ["stage","tier","source","entry_source","reason","pack","closure","trial_note"]:
		if value.has(key) and not value[key] is String: return {}
	for key in ["stage_day","retry","first","last","entry_day","method","method_n","method_value","field","place",
		"coverage","pro","on_role","role_rating","spread","trend","opposition","trial_rating","trial_wins","method_shift","confidence",
		"role_days","role_last","role_evidence","role_official","trial_known","trial_on_role","trial_role_rating","trial_weighted","prior_rating","prior_place"]:
		if value.has(key) and not _number(value[key]): return {}
	if value.has("first") and not value.has("last"): return {}
	if value.has("on_role") and not value.has("role_rating"): return {}
	return value

static func card_valid(card: Variant) -> bool:
	# Public official cards deliberately omit the mean opposition Elo.
	if not card is Dictionary or _day(card.get("day"))==0 or not _number(card.get("rating")): return false
	if not card.get("score") is String or not card.get("map") is String or not card.get("role") is String: return false
	if not card.get("won") is bool or not _number(card.get("opposition",0)): return false
	if card.has("focus") and not _number(card["focus"]): return false
	return true

static func _pack(s: Dictionary,fit: Dictionary) -> Dictionary:
	var key:=str(fit.get("pack",""))
	if key.is_empty(): return {}
	for item in _list(s.get(PACKS)):
		if not item is Dictionary or item.get("key")!=key or item.get("day")!=fit.get("day"): continue
		if not item.get("rows") is Array or item["rows"].size()!=int(fit.get("samples",-1)) or item["rows"].size()>36: return {}
		for card in item["rows"]:
			if not card_valid(card) or int(card["day"])>int(fit["day"]): return {}
		return item
	return {}

static func rows(s: Dictionary,fit: Dictionary) -> Array:
	return _list(_pack(s,fit).get("rows"))

# Public consent/ownership itself is checked at message time by LINK.
static func same_binding(c: Dictionary,fit: Dictionary) -> bool:
	var mark:=_public_mark(account(c))
	return not mark.is_empty() and _pack(_dict(c.get("pro_career")),fit).get("binding")==mark

# A repeat of the same shortlist is not a new report. A newly public
# account must never inherit the old note through this shortcut.
static func _unchanged(s: Dictionary,old: Dictionary,fit: Dictionary,w: Dictionary) -> bool:
	if old.is_empty() or old.get("stage") not in ["FOLLOW","WATCH","RENEW","CHECK"] or bool(fit.get("approved",false)): return false
	if not fit.has("position") or not w.has("trace") or fit.get("source")=="TRIAL": return false
	for key in ["stage","role","tier","position","source","field","place","reason","method_n","method_value","needs_gain","role_evidence"]:
		if old.get(key)!=fit.get(key): return false
	var packet:=_pack(s,old)
	if packet.is_empty() or packet.get("binding")!=_public_mark(_dict(w.get("main"))): return false
	return packet.get("rows")==w["trace"]

static func save(s: Dictionary,tag: String,fit: Dictionary,w: Dictionary) -> void:
	if fit.is_empty() or not Staff.STAFF.has(tag) or fit.get("scout_id")!=Staff.PREFIX+tag: return
	if not s.get(NOTES) is Dictionary: s[NOTES]={}
	var previous:=note(s,tag)
	if not previous.is_empty() and int(previous["day"])>int(fit["day"]): return
	if _unchanged(s,previous,fit,w): return
	if bool(w.get("personal",false)) and w.has("trace") and w["trace"].size()==int(fit["samples"]):
		if not w.has("pack"):
			var items:=_list(s.get(PACKS))
			var mark:=_public_mark(_dict(w.get("main")))
			var key:=""
			var used: Dictionary={}
			for item in items:
				if not item is Dictionary: continue
				used[str(item.get("key",""))]=true
				if item.get("day")==fit["day"] and item.get("rows")==w["trace"] and item.get("binding")==mark:
					key=str(item.get("key",""))
					break
			if key.is_empty():
				# Do not reuse the number of an evicted packet while a less
				# frequently reviewed club can still point at that number.
				for saved in s[NOTES].values():
					if saved is Dictionary and saved.get("day")==fit["day"]: used[str(saved.get("pack",""))]=true
				var serial:=1
				key="%d:%d"%[int(fit["day"]),serial]
				while used.has(key):
					serial+=1
					key="%d:%d"%[int(fit["day"]),serial]
				items.push_front({"key":key,"day":int(fit["day"]),"rows":w["trace"],"binding":mark})
				s[PACKS]=items.slice(0,MAX_PACKS)
			w["pack"]=key
		fit["pack"]=w["pack"]
	var snapshot:=fit.duplicate(true)
	if not previous.is_empty() and previous.get("tier")==fit.get("tier") and previous.get("role")==fit.get("role"):
		if int(previous["day"])<int(fit["day"]) and int(previous.get("samples",0))>0 and int(fit["samples"])>0:
			# Retain a comparison on the same position, not rival names.
			snapshot["before"]={"day":previous["day"],"samples":previous["samples"],"rating":previous.get("rating",0.0),
				"same":previous.get("last")!=null and previous.get("last")==fit.get("last") and previous.get("samples")==fit.get("samples") and previous.get("rating")==fit.get("rating")}
		elif int(previous["day"])==int(fit["day"]) and previous.has("before"):
			snapshot["before"]=previous["before"]
	s[NOTES][tag]=snapshot

# Only a genuine workflow event may change the recorded outcome. No chat
# action creates a case, a promise, a trial or a competitive advantage.
static func mark(s: Dictionary,tag: String,kind: String,day: int) -> void:
	if not Staff.STAFF.has(tag) or not TITLES.has(kind) or day<1: return
	var fit:=note(s,tag)
	if int(fit.get("stage_day",fit.get("day",0)))>day: return
	# Old careers can have an actionable letter without a scout note.
	# Honour its refusal without manufacturing a retrospective report.
	if kind in CLOSED:
		if not s.get(PAUSES) is Dictionary: s[PAUSES]={}
		var delay:=FAILED_TRIAL_DAYS if kind=="FAILED" else (14 if kind=="DECLINED" else 7)
		s[PAUSES][tag]={"day":day,"retry":day+delay}
	elif s.get(PAUSES) is Dictionary:
		s[PAUSES].erase(tag)
	if fit.is_empty(): return
	if str(fit.get("stage",""))==kind: return
	fit["stage"]=kind
	fit["stage_day"]=day
	if kind in CLOSED: fit["retry"]=s[PAUSES][tag]["retry"]

# Trial snapshots come from the three actual results; they are not added
# to official map counts or to the ranked sample. An old partial trial may
# therefore have fewer retained examples than its authoritative game count.
static func record_trial(s: Dictionary,deal: Dictionary,result: Dictionary,day: int) -> void:
	var tag:=str(deal.get("tag",""))
	if _dict(deal.get("scout_fit")).get("version")!=2 or not Staff.STAFF.has(tag): return
	var member: Dictionary={}
	for player in _list(result.get("scoreboard")):
		if player is Dictionary and player.get("id")=="you":
			member=player
			break
	var card:=sample(day,str(result.get("map","")),str(member.get("role","")),float(result["player_rating"]),int(result["our_score"]),int(result["enemy_score"]),0.0)
	personal_stats(card,member,int(result["our_score"])+int(result["enemy_score"]))
	card["trial"]=true
	card["opponent_name"]=str(result.get("opponent","")).strip_edges().left(48)
	var maps:=_list(deal.get("review_maps"))
	if maps.size()<3: maps.append(card)
	deal["review_maps"]=maps
	var saved:=note(s,tag)
	if not saved.is_empty(): saved["review_maps"]=maps.duplicate(true)

# Distinguish the role requested in the invitation from the role actually
# played. Never copy today's preference onto an older, incomplete card.
static func trial_evidence(deal: Dictionary,role: String,mean: float) -> Dictionary:
	var known:=0
	var same:=0
	var total:=0.0
	for card in _list(deal.get("review_maps")).slice(0,3):
		if not card_valid(card) or not bool(card.get("trial",false)) or not ROLE_NAMES.has(card["role"]): continue
		known+=1
		if card["role"]==role:
			total+=float(card["rating"])
			same+=1
	# All three results still enter the original pass/fail rule. When the
	# role is known on every map, double only its weight in the separate
	# comparison with other candidates. A single off-role map cannot carry it.
	var weighted:=(mean*3.0+total)/float(3+same) if known==3 and same==2 else mean
	var review:={"trial_known":known,"trial_on_role":same,"trial_weighted":snappedf(weighted,0.01)}
	if same>0: review["trial_role_rating"]=snappedf(total/float(same),0.01)
	return {"enough":known-same<2,"mean":weighted,"report":review}

static func trial_line(fit: Dictionary) -> String:
	if not fit.has("trial_known"): return ""
	var known:=int(fit["trial_known"])
	var same:=int(fit.get("trial_on_role",0))
	if known<1:
		if fit.has("closure"): return "Позиции на картах не сохранились."
		return "Позиции на картах не сохранились. Для сравнения использован обычный рейтинг просмотра."
	var role:=role_name(str(fit["role"]))
	var line:="На позиции «%s»: %d из %d карт с известной ролью."%[role,same,known]
	if same>0 and fit.has("trial_role_rating"):
		line+=" Рейтинг на роли: %.2f."%float(fit["trial_role_rating"])
	if known==3 and same==2 and fit.has("trial_weighted"):
		line+=" При сравнении кандидатов две карты на позиции получили двойной вес: %.2f."%float(fit["trial_weighted"])
	if fit.has("prior_rating") and same>0: line+=" До просмотра на этой роли: %.2f."%float(fit["prior_rating"])
	return line

static func finish_trial(s: Dictionary,tag: String,deal: Dictionary,passed: bool,day: int) -> void:
	var fit:=note(s,tag)
	if fit.is_empty(): return
	fit["review_maps"]=_list(deal.get("review_maps")).slice(0,3)
	mark(s,tag,"OFFER" if passed else "FAILED",day)

# Trials already in progress are settled against their three actual results.
# A withdrawn invitation / quote is NOT a player decline and creates no
# rejection cooldown. Older unpositioned offers are never rewritten.
static func close(s: Dictionary,tag: String,reason: String,day: int) -> void:
	var fit:=note(s,tag)
	if fit.is_empty() or not fit.has("position") or int(fit["day"])>day: return
	fit["closure"]=reason
	fit["approved"]=false
	fit["direct"]=false
	mark(s,tag,"CLOSED",day)

static func dismiss_all(s: Dictionary,day: int,chosen: String="") -> void:
	for entry in _list(s.get("invitations"))+_list(s.get("offers"))+[_dict(s.get("trial"))]:
		if not entry is Dictionary: continue
		var tag:=str(entry.get("tag",""))
		if not tag.is_empty() and tag!=chosen: mark(s,tag,"DECLINED" if chosen.is_empty() else "OTHER",day)

# Old notes can still carry the previous seven-day deadline. Keep the
# displayed date and eligibility in sync without rewriting saved history.
static func _retry_day(fit: Dictionary) -> int:
	var retry:=int(fit.get("retry",0))
	if fit.get("stage")!="FAILED": return retry
	return maxi(retry,int(fit.get("stage_day",fit.get("day",0)))+FAILED_TRIAL_DAYS)

static func can_review(s: Dictionary,tag: String,day: int,latest: int) -> bool:
	if tag==_dict(s.get("contract")).get("tag") or tag==_dict(s.get("trial")).get("tag"): return false
	if tag==_dict(_dict(s.get("loan")).get("parent")).get("tag"): return false
	for entry in _list(s.get("offers"))+_list(s.get("invitations")):
		if entry is Dictionary and entry.get("tag")==tag and _day(entry.get("expires"))>day: return false
	var pause:=_dict(_dict(s.get(PAUSES)).get(tag))
	var closed:=_day(pause.get("day"))
	if closed>0 and closed<=day and (day<_day(pause.get("retry")) or latest<=closed): return false
	var old:=note(s,tag)
	if old.is_empty() or int(old["day"])>day: return true
	if old.get("stage") in CLOSED:
		# Qualification fast tracks and a friendly referral cannot undo a
		# refusal. The next comparison needs games played AFTER that event.
		return day>=_retry_day(old) and latest>int(old.get("stage_day",old["day"]))
	return true

static func stale(c: Dictionary,tag: String,fit: Dictionary) -> String:
	var today:=int(c.get("day",1))
	var at:=int(fit.get("day",0))
	if at<1 or at>today: return "Не удалось подтвердить дату оценки."
	var current:=Staff.division(c,tag)
	if not current.is_empty() and fit.has("tier") and fit["tier"]!=current: return "После оценки клуб перешёл из %s в %s."%[fit["tier"],current]
	if c.has("preferred_role") and fit.get("role")!=c["preferred_role"]: return "После оценки твоя основная роль изменилась."
	if today-at>MAX_AGE: return "С оценки прошло больше %d дней."%MAX_AGE
	if fit.get("source")=="TRIAL" and fit.has("trial_rating"): return ""
	var played:=_day(fit.get("role_last"))
	if played>0 and today-played>MAX_AGE: return "С последней игры на нужной позиции прошло больше %d дней."%MAX_AGE
	if fit.has("last") and int(fit["last"])>0 and today-int(fit["last"])>MAX_AGE: return "Последняя учтённая карта старше %d дней."%MAX_AGE
	return ""

static func next_meeting(c: Dictionary) -> int:
	var day:=int(c.get("day",1))
	var last:=_day(_dict(c.get("club_market")).get("last_market"))
	if last<1 or last>day or day-last>=Board.DAYS_BETWEEN: return 0
	return last+Board.DAYS_BETWEEN

static func role_names(openings: Array,except_role: String="") -> String:
	var titles:=PackedStringArray()
	for row in openings:
		if row["kind"]!="RENEW" and row["role"]!=except_role: titles.append(role_name(str(row["role"])))
	return ", ".join(titles)

static func public_round(c: Dictionary,b: Dictionary,opening: Dictionary) -> String:
	var data:=Board.public_round(b,opening,int(c.get("day",1)))
	if data.is_empty(): return ""
	var title:=date(int(data["day"]))+" · "
	if data["state"]=="EMPTY": return title+"В короткий список по этой роли никто не прошёл."
	var line:="В списке свободных игроков: %d."%int(data["count"])
	if int(data["repeat"])>0: line+=" Повторно проверили: %d."%int(data["repeat"])
	if data["state"]=="FOLLOW": line+=" Наблюдают за новыми играми."
	elif data["state"]=="BUDGET": line+=" Сделка не прошла по бюджету."
	return title+line

static func position_line(fit: Dictionary) -> String:
	var row:=Vacancy.snapshot(fit)
	if row.is_empty(): return ""
	var result:="%s. %s"%[Vacancy.TITLES[row["kind"]],Vacancy.question(row)]
	if int(row["due"])>int(fit["day"]): result+=" Срок договора: до %s включительно."%date(int(row["due"])-1)
	return result

static func role_line(fit: Dictionary) -> String:
	if not fit.has("role_days"): return ""
	var last:=int(fit.get("role_last",0))
	if last<=0: return "Пока нет подтверждённых игр на позиции «%s»."%role_name(str(fit["role"]))
	return "На позиции «%s»: %d карт за %d дн., из них официальных — %d. Последняя — %s."%[
		role_name(str(fit["role"])),int(fit.get("on_role",0)),int(fit["role_days"]),int(fit.get("role_official",0)),date(last)]

static func comparison(fit: Dictionary) -> String:
	if fit.get("stage") in ["FOLLOW","RENEW"] or int(fit.get("place",0))<1: return ""
	if fit.get("stage")=="CLOSED" and fit.get("source")!="TRIAL" and fit.has("trial_rating"): return "После просмотра сравнение не проводили: заявка закрылась."
	var field:=int(fit.get("field",0))
	if field<1: return "В этот раз других свободных кандидатов не сравнивали."
	var rank:=int(fit.get("place",0))
	var line:="Сравнили с лучшими свободными кандидатами на эту роль: %d. Выше тебя: %d."%[field,maxi(0,rank-1)]
	if fit.get("source")=="TRIAL" and int(fit.get("prior_place",0))>0:
		line+=" Место до просмотра: %d, после: %d. Состав кандидатов мог измениться."%[int(fit["prior_place"]),rank]
	return line

static func _status(kind: String,line: String,live: bool=false) -> Dictionary:
	return {"key":kind,"title":TITLES.get(kind,"Архив оценки"),"line":line,"live":live}

# Read existing opportunities, never materialise a contract by calling
# Pro.offers() from a view. An old assessment is not today's invitation.
static func status(c: Dictionary,tag: String,fit: Dictionary) -> Dictionary:
	var s:=_dict(c.get("pro_career"))
	var day:=int(c.get("day",1))
	var deal:=_dict(s.get("contract"))
	var parent:=_dict(_dict(s.get("loan")).get("parent"))
	if parent.get("tag")==tag and day<_day(parent.get("end")):
		return _status("PARENT","Сейчас ты в аренде. Основной договор сохраняется до %s включительно."%date(int(parent["end"])-1),true)
	var started:=_day(deal.get("start",1))
	if deal.get("tag")==tag and started>0 and started<=day and day<_day(deal.get("end")):
		if not parent.is_empty(): return _status("LOAN","Играешь здесь в аренде до %s включительно."%date(int(deal["end"])-1),true)
		return _status("SIGNED","Действующий договор до %s включительно."%date(int(deal["end"])-1),true)
	for slot in ["offers","trial","invitations"]:
		var entries: Array=[_dict(s.get(slot))] if slot=="trial" else _list(s.get(slot))
		for item in entries:
			if not item is Dictionary or item.get("tag")!=tag or _day(item.get("expires"))<=day: continue
			var deadline:=date(int(item["expires"])-1)
			var original:=_dict(item.get("scout_fit"))
			var warning:=Vacancy.role_warning(c,original)
			if not warning.is_empty(): warning=" "+warning
			var gone:=Vacancy.changed(c,tag,original)
			if not gone.is_empty():
				if slot=="trial" and not bool(item.get("offer",false)):
					return _status("TRIAL","Просмотр: %d из 3. %s Состав проверят снова после третьей карты."%[int(item.get("games",0)),gone],true)
				return _status("CLOSED",gone)
			if slot=="offers": return _status("OFFER","Предложение клуба в почте. Ответить можно до %s включительно."%deadline+warning,true)
			if slot=="invitations": return _status("INVITE","Приглашение в почте до %s включительно. Просмотр состоит из трёх карт."%deadline+warning,true)
			if bool(item.get("offer",false)): return _status("OFFER","Просмотр пройден. Срок ответа по просмотру: до %s включительно."%deadline,true)
			return _status("TRIAL","Просмотр в клубе: %d из 3 карт. Срок до %s включительно."%[int(item.get("games",0)),deadline]+warning,true)
	if fit.is_empty(): return _status("","В этом клубе пока нет оценки твоей игры.")
	var phase:=str(fit.get("stage",""))
	var at:=int(fit.get("stage_day",fit.get("day",0)))
	if at<1 or at>day: return _status("","Нет подтверждённого текущего решения.")
	if phase=="CLOSED": return _status(phase,"%s. %s"%[date(at),str(fit.get("closure","Клуб завершил отбор."))])
	if phase in CLOSED:
		var result:="%s: %s."%[date(at),TITLES[phase]]
		var retry:=_retry_day(fit)
		if day<retry: result+=" Новый отбор возможен не раньше %s."%date(retry)
		result+=" Для повторной оценки нужны карты на заявленной роли после %s."%date(at)
		return _status(phase,result)
	if phase in ["SIGNED","TRIAL","OFFER","INVITE"]:
		var former:={"SIGNED":"подписан договор","TRIAL":"начался просмотр","OFFER":"получено предложение","INVITE":"получено приглашение"}
		return _status("","В записи от %s: %s. Действующего договора или приглашения этого клуба сейчас нет."%[date(at),former[phase]])
	var obsolete:=stale(c,tag,fit)
	if not obsolete.is_empty(): return _status("",obsolete+" Это прошлый отбор.")
	if phase=="RENEW":
		var b:=Vacancy.club(c,tag)
		var search:=Vacancy.position(Vacancy.plan(c,b,day),str(fit.get("role","")))
		if search.get("kind")!="RENEW" or search.get("due")!=Vacancy.snapshot(fit).get("due"):
			return _status("","Пересмотр договора завершён или изменился состав. Это прежний отчёт.")
		return _status(phase,"Решение по действующему договору не принято. Свободного места на эту позицию пока нет.")
	var closed_reason:=Vacancy.changed(c,tag,fit)
	if not closed_reason.is_empty(): return _status("CLOSED",closed_reason+" Ниже прошлый разбор.")
	if phase=="FOLLOW": return _status(phase,"Скаут ждёт новые подтверждённые игры на позиции «%s». До сравнения с другими кандидатами дело ещё не дошло."%role_name(str(fit["role"])))
	if phase=="BUDGET": return _status(phase,"На дату отбора клуб не мог оплатить сделку. Предложения нет.")
	if phase=="SHORT": return _status(phase,"На дату отбора ты был в тройке на эту роль. Предложения пока нет.")
	if phase=="WATCH": return _status(phase,"Клуб сравнил тебя с другими кандидатами. Приглашения пока нет.")
	return _status("CHECK","Клуб провёл оценку. Сейчас приглашения нет.")

static func previous(fit: Dictionary) -> String:
	var before:=_dict(fit.get("before"))
	if _day(before.get("day"))<1 or not _number(before.get("samples")) or not _number(before.get("rating")) or int(fit.get("samples",0))<1: return ""
	if bool(before.get("same",false)): return "С разбора %s число карт, дата последней игры и средний рейтинг не изменились."%date(int(before["day"]))
	return "Прошлый разбор %s: %.2f по %d картам. Сейчас %.2f по %d. Выборки могут пересекаться."%[
		date(int(before["day"])),float(before.get("rating",0.0)),int(before.get("samples",0)),float(fit["rating"]),int(fit["samples"])]

static func evidence(fit: Dictionary) -> String:
	if int(fit.get("samples",0))==0: return "Свежих подтверждённых карт нет."
	var on_role:=int(fit.get("on_role",0))
	var period:="С %s по %s. "%[date(int(fit["first"])),date(int(fit["last"]))] if int(fit.get("first",0))>0 else ""
	var line:="Карт: %d, из них официальных: %d."%[int(fit["samples"]),int(fit.get("pro",0))]
	if fit.has("on_role"):
		line+=" На позиции «%s»: %d."%[role_name(str(fit.get("role",""))),on_role]
	return period+line

static func method(fit: Dictionary) -> String:
	var line:=Method.describe(int(fit.get("method",-1)),int(fit.get("method_n",0)),float(fit.get("method_value",0.0)))
	if int(fit.get("method_n",0))<1 or not fit.has("method_shift"): return line
	var shift:=float(fit["method_shift"])
	if absf(shift)<0.05: return line+" На общей оценке это почти не сказалось."
	return line+(" Эта проверка добавила аргумент в твою пользу." if shift>0.0 else " Эта часть серии немного снизила оценку.")

# Historical, public signings only. Never return the private shortlist or
# decode a private FACEIT row for this view, even for an established friend.
static func signing(c: Dictionary,tag: String) -> Dictionary:
	var market:=_dict(_dict(c.get("club_market")).get("clubs"))
	var result:=_dict(_dict(market.get(tag)).get("scout_last_signing_v1"))
	if not Staff.STAFF.has(tag) or not result.get("role") is String: return {}
	var at:=_day(result.get("day"))
	if at<1 or at>int(c.get("day",1)) or not result.get("player") is String or not ROLE_NAMES.has(result.get("role")): return {}
	return result

static func signing_line(result: Dictionary) -> String:
	var route:={"REPLACE":"Замена по окончании контракта","SIGN":"Подписание свободного игрока","TRANSFER":"Трансфер из другого клуба","COVER":"Срочное пополнение состава"}
	return "%s: %s на позицию «%s». %s."%[date(int(result["day"])),str(result["player"]),
		role_name(str(result["role"])),str(route.get(result.get("route",""),"Игрок подписан"))]

static func strength(fit: Dictionary) -> String:
	var n:=int(fit.get("samples",0))
	if n==0: return "В этой выборке не на что опереться."
	if n<3: return "Пока есть только отдельные карты, не устойчивая серия."
	var style:=int(Staff.person(str(fit.get("scout_id",""))).get("style",-1))
	if style==0 and n>=8 and fit.has("spread") and float(fit["spread"])<0.20:
		return "Результат держится близко к среднему %.2f на %d картах."%[float(fit["rating"]),n]
	if style==2 and float(fit.get("trend",0.0))>0.06: return "Последние игры за десять дней сильнее среднего по всей серии."
	if style==3 and int(fit.get("pro",0))>=4: return "Есть турнирный опыт: в разборе официальных карт — %d."%int(fit["pro"])
	if int(fit.get("on_role",0))>=3 and float(fit.get("role_rating",0.0))>=1.0:
		return "На позиции «%s» держишь %.2f по %d картам."%[role_name(str(fit["role"])),float(fit["role_rating"]),int(fit["on_role"])]
	if float(fit.get("rating",0.0))>=1.05: return "Взвешенный рейтинг %.2f по %d картам."%[float(fit["rating"]),n]
	if int(fit.get("pro",0))>0: return "Можно сравнить твою игру с тем, как ты справляешься на официальной сцене."
	return "Есть %d подтверждённых карт. Выраженного преимущества пока не вижу."%n

static func concern(fit: Dictionary) -> String:
	if int(fit.get("samples",0))<8: return "Короткой серии пока мало, чтобы судить о стабильности."
	if fit.has("on_role") and int(fit["on_role"])<3: return "Слишком мало игр именно на рассматриваемой позиции."
	if float(fit.get("trend",0.0))< -0.07: return "Свежая серия слабее общего среднего по выборке."
	if float(fit.get("spread",0.0))>0.30: return "Большой разброс рейтинга от карты к карте."
	if fit.get("tier") in ["T1","T2"] and int(fit.get("pro",0))<4: return "Не хватает официальных встреч против команд этого уровня."
	if int(fit.get("coverage",0))>=2: return "В клубе уже есть несколько исполнителей на этой позиции."
	if int(fit.get("method_n",0))<2: return "Для моей дополнительной проверки пока мало подходящих игр."
	return "Даже подходящему кандидату нужна свободная роль или возможность усилить состав."

static func advice(fit: Dictionary,p: Dictionary) -> String:
	if int(fit.get("samples",0))<8: return "Собери серию завершённых матчей на основном аккаунте. Нужна повторяемость, а не один рекорд."
	if fit.has("on_role") and int(fit["on_role"])<3: return "Покажи именно позицию «%s» на нескольких картах подряд. По другим ролям сложно судить о ней."%role_name(str(fit.get("role","")))
	if float(fit.get("spread",0.0))>0.30: return "Сравни две худшие карты с лучшей на той же роли. Ищи повторяющиеся потери, не только разницу в счёте."
	if fit.get("tier") in ["T1","T2"] and int(fit.get("pro",0))<4: return "Набери официальные карты в текущей команде. Одного рейтинга FACEIT мало для такого сравнения."
	return str(p.get("method_tip",p.get("tip","")))

static func _when(row: Dictionary) -> String:
	var stamp:=date(int(row["day"]))
	if row.get("clock") is String: stamp+=" "+str(row["clock"])
	return stamp

# One repeatable exercise from the logged matches. Compare like with like:
# same map, same position and same mode. No invented cause or extra lookup.
static func contrast(cards: Array,fit: Dictionary) -> String:
	var groups: Dictionary={}
	for row in cards:
		if not card_valid(row) or row.get("role")!=fit.get("role") or str(row["map"]).is_empty(): continue
		var key:=("P/" if bool(row.get("official",false)) else "F/")+str(row["map"])
		if not groups.has(key):
			groups[key]=[row,row]
			continue
		var pair: Array=groups[key]
		if float(row["rating"])<float(pair[0]["rating"]): pair[0]=row
		if float(row["rating"])>float(pair[1]["rating"]): pair[1]=row
	var best: Array=[]
	var spread:=0.0
	for pair in groups.values():
		var delta:=float(pair[1]["rating"])-float(pair[0]["rating"])
		if delta>spread:
			best=pair
			spread=delta
	if spread<0.08: return ""
	var low: Dictionary=best[0]
	var high: Dictionary=best[1]
	var mode:="официальные" if bool(low.get("official",false)) else "FACEIT"
	return "%s, %s, %s. Сравни %s (%s, %.2f) и %s (%s, %.2f). Роль та же. Что удавалось повторять на второй карте, а на первой нет?"%[
		low["map"],mode,role_name(str(low["role"])),_when(low),low["score"],float(low["rating"]),_when(high),high["score"],float(high["rating"])]

static func card_text(row: Dictionary) -> String:
	var competition:="FACEIT"
	if bool(row.get("official",false)):
		var tag:=str(row.get("opponent",""))
		var tier:=str(row.get("division",""))
		competition=(tier if not tier.is_empty() else "Официальная карта")+(" против "+Staff.Data.club_display_name(tag) if Staff.STAFF.has(tag) else "")
	elif bool(row.get("trial",false)):
		var name:=str(row.get("opponent_name",""))
		competition="Просмотр"+(" против "+name if not name.is_empty() else "")
	if int(row.get("opposition",0))>0: competition+=" · соперники в среднем %d ELO"%int(row["opposition"])
	var text:="%s · %s · %s · %s · %s · %.2f"%[_when(row),str(row.get("map","—")),competition,
		role_name(str(row.get("role",""))),str(row.get("score","—")),float(row.get("rating",0.0))]
	if row.get("facts") is String: text+=" · "+str(row["facts"])
	return text
