extends RefCounted

# A desk opens a position against the actual roster, not the applicant.
# The same book is read by the weekly market, the human review and LINK.
# Never touch payroll, profiles or the inbox in this module.
const Staff = preload("res://scripts/club_scout_staff.gd")
const LIMIT:=7
const MAX_AGE:=28
const TRIAL_RANGE:=8.0
const DIVISIONS:=["T3","T2","T1"]
const ROLES:={"ENTRY":"энтри","AWP":"снайпер","SUPPORT":"саппорт","IGL":"капитан","RIFLER":"рифлер"}
const TITLES:={"GAP":"Открытая позиция","RELIEF":"Усиление основы","SUCCESSION":"Смена по контракту",
	"DEPTH":"Ротация","UPGRADE":"Конкуренция за место","RENEW":"Пересмотр договора"}
const ORDER:=["GAP","RELIEF","SUCCESSION","DEPTH","UPGRADE","RENEW"]
const SEARCH:="club_scout_positions_v1"
const REASONS:={"GAP":"Нет постоянного исполнителя на позиции.",
	"RELIEF":"На этой позиции команде нужна помощь по результатам последних игр.",
	"SUCCESSION":"У исполнителя подходит к концу договор. Клуб также может его продлить.",
	"DEPTH":"Клубу не хватает сменщика. Ищут варианты для ротации.",
	"UPGRADE":"Место для усиления одно. Нужен заметный шаг вперёд по сравнению с основой.",
	"RENEW":"На эту роль отдельного места нет. Скоро клуб решит вопрос с действующим договором."}

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _whole(value: Variant) -> int:
	if not (value is int or value is float) or not is_finite(float(value)): return -1
	if float(value)<0.0 or float(value)>1000000.0 or floorf(float(value))!=float(value): return -1
	return int(value)

static func club(c: Dictionary,tag: String) -> Dictionary:
	return _dict(_dict(_dict(c.get("club_market")).get("clubs")).get(tag))

static func _active(deal: Dictionary,tag: String,day: int) -> bool:
	var start:=_whole(deal.get("start",1))
	return deal.get("tag")==tag and start>0 and start<=day and day<_whole(deal.get("end"))

# A loaned player still owns a contract at the parent club. Protect the
# return slot there, but do not count him as playing in both line-ups.
static func seats(c: Dictionary,b: Dictionary,day: int) -> Dictionary:
	var tag:=str(b.get("tag",""))
	var tier:=_whole(b.get("tier"))
	if day<1 or not Staff.STAFF.has(tag) or tier<0 or tier>=DIVISIONS.size() or not b.get("roster") is Array: return {}
	var coverage: Dictionary={}
	var used: Dictionary={}
	for d in b["roster"]:
		if not d is Dictionary or not d.get("id") is String or str(d["id"]).is_empty() or used.has(d["id"]): return {}
		used[d["id"]]=true
		var role:=str(d.get("role",""))
		if not ROLES.has(role): return {}
		if not coverage.has(role): coverage[role]=[]
		coverage[role].append(d)
	var pro:=_dict(c.get("pro_career"))
	var deal:=_dict(pro.get("contract"))
	var parent:=_dict(_dict(pro.get("loan")).get("parent"))
	var occupied:=used.size()
	if not used.has("you"):
		if _active(deal,tag,day):
			occupied+=1
			var human_role:=str(deal.get("role",c.get("preferred_role","")))
			if ROLES.has(human_role):
				if not coverage.has(human_role): coverage[human_role]=[]
				coverage[human_role].append(deal)
		elif _active(parent,tag,day):
			occupied+=1
	return {"tag":tag,"tier":tier,"occupied":occupied,"coverage":coverage,"seats":maxi(0,LIMIT-occupied)}

# A review of an existing agreement is NOT an available place. A single
# expansion slot can cover one of several roles, never several new hires.
static func plan(c: Dictionary,b: Dictionary,day: int) -> Array:
	var summary:=seats(c,b,day)
	if summary.is_empty(): return []
	var tag:=str(summary["tag"])
	var tier:=int(summary["tier"])
	var available:=int(summary["seats"])
	var rows: Array=[]
	var style:=int(Staff.STAFF[tag][1])
	var horizon:=int([14,21,28][tier])
	for role in ROLES:
		var deals: Array=summary["coverage"].get(role,[])
		var due:=0
		var appointed:=0
		var form:=1.0
		var maps:=0
		for d in deals:
			var end:=_whole(d.get("end"))
			if end>0 and (due==0 or end<due): due=end
			if deals.size()==1:
				appointed=maxi(0,_whole(d.get("signed_day",d.get("start"))))
				var rating: Variant=d.get("form")
				if (rating is float or rating is int) and is_finite(float(rating)) and float(rating)>0.0:
					form=clampf(float(rating),0.0,2.0)
					maps=maxi(0,_whole(d.get("maps")))
		var ending:=due>0 and due<=day+horizon
		var kind:=""
		if available<1 or deals.size()>1:
			if not ending: continue
			kind="RENEW"
		elif deals.is_empty(): kind="GAP"
		elif maps>=4 and form<0.96: kind="RELIEF"
		elif ending: kind="SUCCESSION"
		elif int(summary["occupied"])<6: kind="DEPTH"
		else: kind="UPGRADE"
		# Distinguish the need for depth from the need for an upgrade.
		# A missing date in an older save is not an expiring contract.
		var urgency:=1.0-clampf(float(due-day)/float(horizon*3),0.0,1.0) if due>0 else 0.0
		var pressure:=(1.0-form)*minf(1.0,float(maps)/8.0)
		var weight:=(2.0 if style==0 else 1.0)*pressure+(0.60 if style==1 else 0.35)*urgency
		rows.append({"kind":kind,"role":role,"division":DIVISIONS[tier],"coverage":deals.size(),
			"seats":available,"due":due if ending else 0,"appointed":appointed,"weight":weight,"tie":(tag+"/"+role).hash()})
	rows.sort_custom(func(a,b):
		if a["kind"]!=b["kind"]: return ORDER.find(a["kind"])<ORDER.find(b["kind"])
		if a["weight"]!=b["weight"]: return float(a["weight"])>float(b["weight"])
		return int(a["tie"])<int(b["tie"]))
	var result: Array=[]
	var active:=0
	for row in rows:
		if row["kind"]!="RENEW":
			# Fill actual holes first. For the last flexible slot, check the
			# two highest priorities, not speculative openings on every role.
			if rows[0]["kind"]=="GAP" and row["kind"]!="GAP": continue
			if available==1 and active>=2 and row["kind"]=="UPGRADE": continue
			active+=1
		row.erase("tie")
		row.erase("weight")
		row["v"]=1
		result.append(row)
	return result

static func position(rows: Array,role: String) -> Dictionary:
	for item in rows:
		if item is Dictionary and item.get("role")==role: return item
	return {}

static func snapshot(fit: Dictionary) -> Dictionary:
	var row:=_dict(fit.get("position"))
	if row.get("v")!=1 or not TITLES.has(row.get("kind")) or not ROLES.has(row.get("role")): return {}
	if row.get("role")!=fit.get("role") or row.get("division")!=fit.get("tier"): return {}
	if row.get("division") not in DIVISIONS: return {}
	for key in ["coverage","seats","due"]:
		if _whole(row.get(key))<0: return {}
	if int(row["coverage"])>LIMIT or int(row["seats"])>LIMIT or _whole(row.get("appointed",0))<0: return {}
	return row

# Recheck a real application against current data. Once a club has invited
# somebody, a small priority reshuffle alone is not grounds to withdraw it.
# A filled position, a different division or a full roster is. Old offers
# without a position brief keep their original, pre-brief rules.
static func changed(c: Dictionary,tag: String,fit: Dictionary) -> String:
	if not fit.has("position"): return ""
	var vacancy:=snapshot(fit)
	if vacancy.is_empty(): return "Не удалось подтвердить исходную позицию."
	var today:=int(c.get("day",1))
	var roster:=seats(c,club(c,tag),today)
	if roster.is_empty(): return "Не удалось подтвердить состав клуба."
	var division:=Staff.division(c,tag)
	if division!=DIVISIONS[int(roster["tier"])]: return "Состав и тир клуба изменились. Нужно сверить данные заново."
	if vacancy["division"]!=division: return "С момента отбора клуб перешёл из %s в %s. Нужен новый отбор."%[vacancy["division"],division]
	if int(roster["seats"])<=0: return "Свободных мест в составе не осталось."
	var current: Array=roster["coverage"].get(vacancy["role"],[])
	if current.size()>int(vacancy["coverage"]): return "Место на позиции «%s» уже занято."%ROLES[vacancy["role"]]
	if vacancy["kind"]=="RENEW": return "Это пересмотр договора, а не свободное место."
	if current.size()==1:
		# A replacement can leave the number of people unchanged. The
		# appointment date identifies a changed brief without saving who.
		var appointed:=_whole(current[0].get("signed_day",current[0].get("start")))
		var original:=_whole(vacancy.get("appointed"))
		if appointed>0 and original>0 and appointed!=original:
			return "На эту позицию клуб уже подписал другого игрока."
		var deadline:=_whole(current[0].get("end"))
		if vacancy["kind"]=="SUCCESSION" and int(vacancy["due"])>0 and deadline>int(vacancy["due"]):
			return "Срок договора на позиции изменился. Клуб больше не ищет замену по старой заявке."
	return ""

# A letter is historical. Keep its text tied to the original brief, not
# to a live roster (also used by the inbox search index).
static func letter(terms: Variant,trial: bool) -> String:
	var row:=snapshot(_dict(_dict(terms).get("scout_fit")))
	if row.is_empty(): return ""
	var title:=str(ROLES[row["role"]])
	if trial: return " Приглашение на позицию «%s». Ждём хотя бы две карты на этой роли. Просмотр не бронирует место."%title
	return " Позиция: «%s». Перед подписанием клуб ещё раз сверит состав и бюджет."%title

static func role_warning(c: Dictionary,fit: Dictionary) -> String:
	var row:=snapshot(fit)
	if row.is_empty() or row["role"]==c.get("preferred_role","ENTRY"): return ""
	return "Для этой позиции выбери роль «%s». Срок ответа не изменился."%ROLES[row["role"]]

static func reply_block(c: Dictionary,entry: Dictionary) -> String:
	var fit:=_dict(entry.get("scout_fit"))
	if not fit.has("position"): return ""
	var closed:=changed(c,str(entry.get("tag","")),fit)
	if not closed.is_empty(): return closed
	return role_warning(c,fit)

static func question(row: Dictionary) -> String:
	return str(REASONS.get(row.get("kind",""),""))

static func ambition(row: Dictionary) -> float:
	# Both a free candidate and a transfer for a seventh place must be
	# better than the incumbent, not only better than his backup.
	if row.get("kind")=="UPGRADE": return 5.0
	if row.get("kind")=="RELIEF": return 1.0
	return 0.0

static func floor_grade(row: Dictionary,best: float,anchor_grade: float) -> float:
	var gain:=ambition(row)
	return maxf(anchor_grade,best+gain) if best>0.0 and gain>0.0 else anchor_grade

# Both routes can use a good three-map series to bridge a small gap to
# the requested improvement, never to skip the ordinary squad reference.
static func invite_floor(anchor_grade: float,required: float) -> float:
	return maxf(anchor_grade,required-TRIAL_RANGE)

static func trial_shift(mean: float) -> float:
	return clampf((mean-1.0)*25.0,-TRIAL_RANGE,TRIAL_RANGE) if mean>=0.0 else 0.0

static func priority(row: Dictionary) -> float:
	return float([10,6,4,2,0,0][ORDER.find(row["kind"])]) if TITLES.has(row.get("kind")) else 0.0
