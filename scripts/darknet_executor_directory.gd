extends VBoxContainer

const Service = preload("res://scripts/darknet_service.gd")
const Data = preload("res://scripts/darknet_preview.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")
const Moderation = preload("res://scripts/faceit_moderation.gd")
const Accounts = preload("res://scripts/faceit_accounts.gd")
const Shared = preload("res://scripts/interface_ui.gd")
const PAGE_SIZE := 4
const INK := Color("#eef0f5")
const DIM := Color("#b5b2ca")
const GREEN := Color("#63e4bf")
const AMBER := Color("#eab875")
const RED := Color("#ff7d98")
const CARD := Color("#1b1929")
const Room = preload("res://scripts/darknet_contract_room.gd")
const CYAN := Color("#ff8cb6")
const HISTORY_PAGE := 8
var site: Control
var rows: Array[Dictionary] = []
var grid: GridContainer
var summary: Label
var prev: Button
var next: Button
var search := ""
var sort_mode := 0
var status_mode := 0
var page := 0

# Public directory: anonymous claims, not verified FACEIT profile statistics.
static func roster(c: Dictionary) -> Array[Dictionary]:
	var s: Dictionary = c.get("darknet_service", {})
	var rep: Dictionary = s.get("reputation", {})
	var active: Dictionary = s.get("npc_active", {})
	var ids := {}
	for id in rep: ids[str(id)] = true
	for id in active: ids[str(id)] = true
	for id in s.get("worker_lifecycle",{}): ids[str(id)] = true
	ids.erase("you")
	var player_profile: Dictionary = s.get("player_profile", {}) if s.get("player_profile", {}) is Dictionary else {}
	if bool(player_profile.get("registered", false)): ids["you"] = true
	var people := {}
	for p in c.get("faceit_players", []):
		if p is Dictionary and ids.has(str(p.get("id", ""))): people[str(p["id"])] = p
	var aliases := {}
	var alias_counts := {}
	var records: Dictionary = c.get("faceit_accounts", {}).get("npc", {})
	for a in records.values():
		if not a is Dictionary: continue
		var owner := str(a.get("owner",""))
		if not ids.has(owner): continue
		alias_counts[owner]=int(alias_counts.get(owner,0))+1
		if bool(a.get("locked",false)) or bool(a.get("darknet_contract",false)): continue
		if not aliases.has(owner) or str(a.get("id",""))<str(aliases[owner].get("id","")): aliases[owner]=a
	var result: Array[Dictionary] = []
	var day := int(c.get("day", 1))
	var month:=Service.Business.month_key(day)
	for id in ids:
		var r: Dictionary = rep.get(id, {})
		var a: Dictionary = active.get(id, {})
		if id == "you":
			var own_account: Dictionary = {}
			for account in Data.own_accounts(c):
				if bool(account.get("active", false)):
					own_account = account
					break
			var contract: Dictionary = s.get("active", {})
			var loan: Dictionary = Service.loan_account(c, contract, "you") if not contract.is_empty() else {}
			var status := "idle"
			if Moderation.banned(c, "you"): status = "banned"
			elif not contract.is_empty() or not Service.customer_order(c).is_empty() or s.get("npc_helpers", {}).has("you"): status = "busy"
			elif own_account.is_empty() or bool(own_account.get("locked", false)) or not Accounts.signed_in(c): status = "no_account"
			elif Service.player_tier(c) == "T1" or Accounts.free_slots(c)==0: status = "ineligible"
			elif Service.Work.paused(s, "you", day): status = "paused"
			elif Service.Trade.busy(c,"you"): status = "not_accepting"
			result.append({"alias":Data.alias("you",c), "worker_id":"you", "elo":Service.player_claimed_elo(c), "tariff":Service.player_tariff(c), "matches":-1, "peak":-1, "rating":Service.rating(s, "you"), "done":int(s.get("completed", 0)), "failed":int(s.get("cancelled", 0)), "earned":int(s.get("earned", 0)), "status":status, "order":contract, "loan_elo":int(loan.get("data", {}).get("elo", -1)) if not loan.is_empty() else -1, "repeat_clients":Service.repeat_clients(s, "you"), "days_left":maxi(0, int(contract.get("deadline", day))-day), "reviews":Service.Work.profile(s, "you").get("reviews", []), "month_finance":Service.Business.totals(s, "you", month), "year_finance":Service.Business.totals(s, "you", month.substr(0, 4))})
			continue
		var p: Dictionary = people.get(id, {})
		var own: Dictionary = p if not p.is_empty() and not p.has("retired_day") and not bool(p.get("retired",false)) and not bool(p.get("faceit_no_account", false)) else aliases.get(id, {}) if not p.is_empty() and not p.has("retired_day") and not bool(p.get("retired",false)) else {}
		var loan: Dictionary = records.get(str(a.get("slot", "")), {})
		var life:=Service.profession(s,str(id))
		var phase:=str(life.get("phase","ACTIVE"))
		var status := "idle"
		if p.is_empty() or p.has("retired_day") or bool(p.get("retired",false)) or phase=="ARCHIVED": status = "archived"
		elif Moderation.banned(c, str(id), day): status = "banned"
		elif Service.worker_tier(c, p) == "T1": status = "ineligible"
		elif not a.is_empty() or s.get("npc_helpers",{}).has(id) or str(s.get("active",{}).get("helper",""))==str(id): status = "busy"
		elif phase=="LEFT": status = "left"
		elif own.is_empty(): status = "no_account"
		elif phase=="CAREER_BREAK": status = "career_break"
		elif phase=="BURNOUT" or Service.Work.paused(s, str(id), day): status = "paused"
		elif not Service.worker_allowed(c,p,day) or not Service.worker_market_open(c,p,int(alias_counts.get(id,0))): status = "not_accepting"
		var advertised := Service.public_worker(c, p, int(own.get("elo", -1)))
		result.append({"alias":Data.alias(str(id)), "worker_id":str(id), "profession":phase, "professional":bool(life.get("professional",false)), "newcomer":not life.is_empty() and int(r.get("done",0))+int(r.get("failed",0))==0, "elo":advertised["claimed"], "tariff":advertised["tariff"], "matches":-1, "peak":-1, "rating":Service.rating({"reputation":rep}, str(id)), "done":int(r.get("done", 0)), "failed":int(r.get("failed", 0)), "earned":int(r.get("earned", 0)), "status":status, "order":a, "loan_elo":int(loan.get("elo", -1)), "repeat_clients":Service.repeat_clients(s, str(id)), "days_left":maxi(0, int(a.get("deadline", day))-day), "reviews":Service.Work.profile(s, str(id)).get("reviews", []), "month_finance":Service.Business.totals(s, str(id), month), "year_finance":Service.Business.totals(s, str(id), month.substr(0, 4))})
	return result

func _t(ru: String, en: String) -> String:
	return site.trn(ru, en)

func setup(parent_site: Control) -> void:
	site = parent_site
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	rows = roster(site.c)
	var s := Service.state(site.c)
	var memory: Dictionary = site.host.get_meta("darknet_executors", {})
	search = str(memory.get("search", ""))
	sort_mode = clampi(int(memory.get("sort", 0)), 0, 4)
	status_mode = clampi(int(memory.get("status", 0)), 0, 4)
	page = maxi(0, int(memory.get("page", 0)))
	var route: Dictionary=site.host.get_meta("darknet_executor_route",{})
	var chosen:=str(route.get("alias",""))
	if not chosen.is_empty():
		for r in rows:
			if str(r["alias"])==chosen:
				_history(r,route)
				return
		site.host.remove_meta("darknet_executor_route")
	site._label(self, _t("Исполнители AnyELO", "AnyELO executors"), 26)
	site._label(self, _t("Анонимные профили · ELO со слов исполнителя · реальные результаты заказов", "Anonymous profiles · self-reported Elo · actual order results"), 13, DIM)
	var stats:=site._flow(self) as HFlowContainer
	var idle:=0
	var busy_count:=0
	var archive_count:=0
	for r in rows:
		idle+=int(r["status"]=="idle")
		busy_count+=int(r["status"]=="busy")
		archive_count+=int(_is_archive(r))
	_tile(stats,"В каталоге",str(rows.size()-archive_count),INK)
	_tile(stats,"Принимают заказы",str(idle),GREEN)
	_tile(stats,"В работе",str(busy_count),AMBER)
	_tile(stats,"В архиве",str(archive_count),DIM)
	var own:=site._box(self,Color("#211d32")) as VBoxContainer
	var own_row:=site._flow(own) as HFlowContainer
	_metric(own_row,_t("Моя репутация","My reputation"),"%d/100"%Service.rating(s,"you"),GREEN)
	_metric(own_row,_t("Мой заработок","My earnings"),"$%d"%int(s["earned"]),GREEN)
	_metric(own_row,_t("Повторные клиенты","Repeat clients"),str(Service.repeat_clients(s,"you")),INK)
	_metric(own_row,_t("Мои заказы","My orders"),"%d / %d"%[s["completed"],s["cancelled"]],INK,_t("Выполнено / сорвано","Completed / failed"))
	site._button(own_row,_t("Мои сделки ↗","My deals ↗"),Callable(site,"_view").bind("deals"))
	if not Service.player_registered(site.c):
		site._button(own_row, _t("Стать исполнителем", "Register as booster"), Callable(site, "_open_boost_mode").bind("work"), true)
	else:
		site._button(own_row,"Биржа заказов →",Callable(site,"_open_boost_mode").bind("work"),true)
	var filters := site._box(self) as VBoxContainer
	var controls := site._flow(filters) as HFlowContainer
	var field := LineEdit.new()
	field.name = "DarknetExecutorSearch"
	field.placeholder_text = "Поиск по нику бустера"
	field.text = search
	field.custom_minimum_size.x = 220
	field.clear_button_enabled = true
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(field)
	var order := OptionButton.new()
	order.name = "DarknetExecutorSort"
	for name_text in [_t("По репутации", "Reputation"), _t("По ELO", "Elo"), _t("По заказам", "Completed orders"), _t("По заработку", "Earnings"), _t("По цене", "Lowest tariff")]: order.add_item(name_text)
	order.select(sort_mode)
	controls.add_child(order)
	var filter := OptionButton.new()
	filter.name = "DarknetExecutorStatus"
	for name_text in ["Действующие профили", "Принимают заказы", "В работе", "Временно недоступные", "Архив и ушедшие"]: filter.add_item(name_text)
	filter.select(status_mode)
	controls.add_child(filter)
	var nav := controls
	summary = site._label(nav, "", 13, DIM)
	summary.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	prev = site._button(nav, _t("Назад", "Previous"), _move.bind(-1))
	next = site._button(nav, _t("Далее", "Next"), _move.bind(1))
	grid = GridContainer.new()
	grid.name = "DarknetExecutorCards"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)
	field.text_changed.connect(func(value): search = value; page = 0; _refresh())
	order.item_selected.connect(func(value): sort_mode = value; page = 0; _refresh())
	filter.item_selected.connect(func(value): status_mode = value; page = 0; _refresh())
	resized.connect(_columns)
	_refresh()
	_columns()

func _columns() -> void:
	if is_instance_valid(grid): grid.columns = 2 if size.x >= 780 else 1

func _metric(parent: Control, heading: String, value: String, color: Color = INK, hint: String = "") -> void:
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 3)
	parent.add_child(cell)
	site._label(cell, heading, 12, DIM)
	var v: Label = site._label(cell, value, 19, color)
	v.tooltip_text = hint

func _move(delta: int) -> void:
	page += delta
	_refresh()

static func _is_archive(r: Dictionary) -> bool:
	return str(r.get("profession","")) in ["LEFT","ARCHIVED"] or str(r.get("status","")) in ["left","archived"]

func _refresh() -> void:
	var visible_rows := rows.filter(func(r): return (search.strip_edges().is_empty() or str(r["alias"]).to_lower().contains(search.strip_edges().to_lower())) and ((status_mode == 0 and not _is_archive(r)) or (status_mode == 1 and r["status"] == "idle") or (status_mode == 2 and r["status"] == "busy") or (status_mode == 3 and not _is_archive(r) and not r["status"] in ["busy","idle"]) or (status_mode == 4 and _is_archive(r))))
	var key := str(["rating", "elo", "done", "earned", "tariff"][sort_mode])
	visible_rows.sort_custom(func(a,b): return (int(a[key]) < int(b[key]) if key=="tariff" else int(a[key]) > int(b[key])) if a[key] != b[key] else int(a["elo"] >= 0) > int(b["elo"] >= 0) if (a["elo"] >= 0) != (b["elo"] >= 0) else str(a["alias"]) < str(b["alias"]))
	var pages := maxi(1, ceili(float(visible_rows.size()) / PAGE_SIZE))
	page = clampi(page, 0, pages-1)
	summary.text = _t("Найдено: %d / %d · Страница %d из %d", "Found: %d / %d · Page %d of %d") % [visible_rows.size(), rows.size(), page+1, pages]
	prev.disabled = page == 0
	next.disabled = page+1 >= pages
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for r in visible_rows.slice(page*PAGE_SIZE, (page+1)*PAGE_SIZE): _card(r)
	if visible_rows.is_empty(): site._label(grid, _t("Нет исполнителей по выбранным условиям.", "No executors match the filters."), 15, DIM)
	site.host.set_meta("darknet_executors", {"search":search,"sort":sort_mode,"status":status_mode,"page":page})
	Shared.stabilize_layout(grid)

# Directory cards prioritize availability, reliability and rate.
# Personal identities and raw account/contract IDs never appear in the UI.
func _tile(parent: Control,heading: String,value: String,tint: Color=INK) -> void:
	var box:=site._box(parent,Color("#100f19"),125) as VBoxContainer
	_metric(box,heading,value,tint)

func _skin(body: VBoxContainer,accent: Color) -> void:
	var frame:=body.get_parent().get_parent() as PanelContainer
	if frame==null: return
	var style:=StyleBoxFlat.new()
	style.bg_color=CARD
	style.border_color=accent.darkened(0.55)
	style.set_border_width_all(1)
	style.border_width_top=3
	style.set_corner_radius_all(8)
	frame.add_theme_stylebox_override("panel",style)

func _status(status: String) -> String:
	var labels: Dictionary={"idle":_t("Без заказа","Available"),"busy":_t("В работе","On contract"),"banned":_t("Блокировка","Suspended"),"archived":_t("Архив","Archived"),"ineligible":_t("Недоступен","Ineligible"),"no_account":_t("Нет аккаунта","No account"),"paused":_t("Перерыв","On hiatus"),"left":"Ушёл из профессии","career_break":"Карьерный перерыв","not_accepting":"Не принимает заказы"}
	return str(labels.get(status,status))

func _status_color(status: String) -> Color:
	return GREEN if status=="idle" else AMBER if status=="busy" else RED if status=="banned" else DIM

func _result(status: String) -> String:
	var labels: Dictionary={"COMPLETED":_t("Выполнен","Completed"),"EXPIRED":_t("Срок истёк","Expired"),"BANNED":_t("Блокировка","Suspended"),"CANCELLED":_t("Отменён","Cancelled"),"INELIGIBLE":_t("Недоступен","Ineligible"),"SERVICE_REMOVED":_t("Услуга отключена","Service removed"),"UNASSIGNED":_t("Не назначен","Unassigned"),"FAILED":_t("Не выполнен","Failed")}
	return str(labels.get(status,_t("Неизвестный результат","Unknown result")))

func _bar(parent: Control,value: float,tint: Color) -> void:
	var meter:=ProgressBar.new()
	meter.max_value=100.0
	meter.step=0.0
	meter.value=clampf(value,0,100)
	meter.show_percentage=false
	meter.custom_minimum_size.y=6
	for state in ["background","fill"]:
		var skin:=StyleBoxFlat.new()
		skin.bg_color=tint if state=="fill" else Color("#303e50")
		skin.set_corner_radius_all(3)
		meter.add_theme_stylebox_override(state,skin)
	parent.add_child(meter)

func _card(r: Dictionary) -> void:
	var body:=site._box(grid,CARD) as VBoxContainer
	body.name="Executor_"+str(r["alias"])
	var status:=str(r["status"])
	_skin(body,_status_color(status))
	var head:=HBoxContainer.new()
	head.add_theme_constant_override("separation",10)
	body.add_child(head)
	var elo:=int(r["elo"])
	_alias_mark(head,str(r["alias"]))
	var identity:=VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(identity)
	site._label(identity,str(r["alias"]),20,INK)
	site._label(identity,_t("%d ELO · заявлено","%d Elo · claimed")%elo if elo>=0 else _t("ELO не заявлено","No claimed Elo"),13,AMBER)
	site._label(identity,"● "+_status(status),12,_status_color(status))
	if not _is_archive(r) and str(r.get("worker_id",""))!="you":
		if bool(r.get("professional",false)): site._label(identity,"Профессиональный бустер",11,CYAN)
		elif bool(r.get("newcomer",false)): site._label(identity,"Новый профиль",11,DIM)
	var rating:=int(r["rating"])
	var tint:=GREEN if rating>=60 else AMBER if rating>=40 else RED
	var rep_line:=site._flow(body) as HFlowContainer
	site._label(rep_line,_t("Репутация","Reputation"),13,DIM).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	site._label(rep_line,"%d / 100"%rating,18,tint)
	_bar(body,float(rating),tint)
	site._label(body,_t("Репутация — не гарантия результата.","Reputation is not a guarantee of success."),11,DIM)
	var metrics:=site._flow(body) as HFlowContainer
	var total:=int(r["done"])+int(r["failed"])
	_metric(metrics,_t("Выполнено","Completed"),str(r["done"]),GREEN)
	_metric(metrics,_t("Сорвано","Failed"),str(r["failed"]),RED)
	_metric(metrics,_t("Успешность","Completion rate"),"%d%%"%roundi(100.0*int(r["done"])/total) if total>0 else "—",INK)
	_metric(metrics,_t("Тариф","Rate"),"%d%%"%int(r["tariff"]),CYAN)
	var a: Dictionary=r["order"]
	if not a.is_empty():
		var job:=site._box(body,Color("#101b2a")) as VBoxContainer
		site._label(job,_t("ТЕКУЩИЙ ЗАКАЗ","CURRENT ORDER"),11,AMBER)
		var current:=int(r["loan_elo"])
		site._label(job,"%s  →  %d ELO"%[str(current) if current>=0 else "—",int(a.get("target",0))],18,INK)
		if a.has("start") and a.has("target") and current>=0:
			var gap:=int(a["target"])-int(a["start"])
			if gap!=0: _bar(job,100.0*float(current-int(a["start"]))/gap,AMBER)
		site._label(job,_t("До срока: %d дн. · Матчей: %d","Due in %d days · Maps: %d")%[int(r["days_left"]),int(a.get("completed_maps",0))],12,DIM)
	else:
		site._label(body,_t("Нет активного заказа","No active order"),12,DIM)
	site._button(body,_t("Профиль и история заказов  ›","Profile & order history  ›"),_open_history.bind(str(r["alias"])),true)

func _route(route: Dictionary,top: bool=true) -> void:
	site.host.set_meta("darknet_executor_route",route)
	if top:
		var node: Node=site
		while node!=null and not node is ScrollContainer: node=node.get_parent()
		if node is ScrollContainer: node.set_deferred("scroll_vertical",0)
	site._render()

func _open_history(alias: String) -> void:
	_route({"alias":alias,"page":0,"filter":0,"order":""})

func _back() -> void:
	_route({})

# Public projection: never copy credentials, customer IDs, loan slots, or
# settlement match IDs. Only allow recorded numeric fields and result codes.
static func _project(raw: Dictionary,payment: int,role: String) -> Dictionary:
	var out: Dictionary={"status":str(raw.get("status","FAILED")),"paid":payment,"role":role}
	for key in ["closed","accepted","deadline","ready_day","start","target","final_elo","maps","escrow","fee","refund","net_match_delta"]:
		var v: Variant=raw.get(key)
		if v is int or v is float: out[key]=int(v)
	out["failure_reason"]=str(raw.get("failure_reason",""))
	var recent: Array=[]
	for item in raw.get("recent_results",[]):
		if not item is Dictionary: continue
		if item.has("day") and item.has("delta") and item.has("elo"):
			recent.append({"day":int(item["day"]),"delta":int(item["delta"]),"elo":int(item["elo"])})
	out["recent"]=recent
	return out

static func _review_key(row: Dictionary) -> String:
	return "%d/%d/%d/%s"%[int(row.get("closed",row.get("day",0))),int(row.get("paid",0)),int(row.get("maps",0)),str(row.get("status",""))]

# Reconcile bounded older reviews against the detailed ledger as a multiset.
# Identical same-day orders must not disappear merely because their payouts match.
static func history_rows(c: Dictionary,r: Dictionary) -> Array[Dictionary]:
	var state: Dictionary=c.get("darknet_service",{})
	var worker:=str(r.get("worker_id",""))
	var result: Array[Dictionary]=[]
	var covered: Dictionary={}
	var seen: Dictionary={}
	var tokens: Dictionary={}
	for source in ["npc_history","history"]:
		for raw in state.get(source,[]):
			if not raw is Dictionary: continue
			var lead:=str(raw.get("executor","you" if source=="history" else ""))
			var helper:=str(raw.get("helper",""))
			if worker.is_empty() or (worker!=lead and worker!=helper): continue
			var id:=str(raw.get("id",""))
			if not id.is_empty() and seen.has(id): continue
			if not id.is_empty():
				seen[id]=true
				tokens[id.sha256_text()]=true
			var support:=worker==helper and worker!=lead
			var payout:=int(raw.get("helper_paid",0)) if support else int(raw.get("executor_paid",raw.get("paid",0)))
			var row:=_project(raw,payout,"DUO" if support else "LEAD")
			row["key"]="ledger:"+source+":"+str(result.size())+":"+str(row.get("closed",0)) if id.is_empty() else "ledger:"+id
			result.append(row)
			var signature:=_review_key(row)
			covered[signature]=int(covered.get(signature,0))+1
	for review in r.get("reviews",[]):
		if not review is Dictionary: continue
		var signature:=_review_key(review)
		var token:=str(review.get("order_token",""))
		if (not token.is_empty() and tokens.has(token)) or (token.is_empty() and int(covered.get(signature,0))>0):
			covered[signature]=maxi(0,int(covered.get(signature,0))-1)
			continue
		var detail: Dictionary=review.get("detail",{}) if review.get("detail",{}) is Dictionary else {}
		var merged: Dictionary=review.duplicate()
		merged.merge(detail,true)
		var row:=_project(merged,int(review.get("paid",0)),str(detail.get("role","")))
		row["closed"]=int(review.get("day",0))
		row["key"]="review:"+signature+":"+str(result.size()) if token.is_empty() else "saved:"+token
		result.append(row)
	result.sort_custom(func(a,b):return int(a.get("closed",0))>int(b.get("closed",0)) if int(a.get("closed",0))!=int(b.get("closed",0)) else str(a["key"])<str(b["key"]))
	return result

func _number(row: Dictionary,key: String,prefix: String="",suffix: String="") -> String:
	return prefix+str(int(row[key]))+suffix if row.has(key) else "—"

func _duration(row: Dictionary) -> String:
	if not row.has("accepted") or not row.has("closed"): return "—"
	var days:=maxi(0,int(row["closed"])-int(row["accepted"]))
	return _t("В тот же день","Same day") if days==0 else _t("%d дн.","%d days")%days

func _history(r: Dictionary,route: Dictionary) -> void:
	var nav:=site._flow(self) as HFlowContainer
	site._button(nav,_t("‹ К исполнителям","‹ Back to directory"),_back)
	site._label(nav,"AnyELO  /  "+str(r["alias"]),13,DIM)
	var orders:=history_rows(site.c,r)
	var order_key:=str(route.get("order",""))
	if not order_key.is_empty():
		for row in orders:
			if str(row["key"])==order_key:
				var back_route:=route.duplicate()
				back_route["order"]=""
				site._button(nav,_t("‹ К истории","‹ Back to history"),_route.bind(back_route))
				_order_detail(r,row)
				return
	var hero:=site._box(self,CARD) as VBoxContainer
	_skin(hero,CYAN)
	var head:=HBoxContainer.new()
	hero.add_child(head)
	_alias_mark(head,str(r["alias"]))
	var title:=VBoxContainer.new()
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(title)
	site._label(title,_t("ПРОФИЛЬ ИСПОЛНИТЕЛЯ","EXECUTOR PROFILE"),11,CYAN)
	site._label(title,str(r["alias"]),27,INK)
	site._label(title,"● "+_status(str(r["status"])),13,_status_color(str(r["status"])))
	site._label(title,_t("Заявленный ELO: ","Claimed Elo: ")+_number(r,"elo") if int(r["elo"])>=0 else _t("ELO не заявлено","No claimed Elo"),12,AMBER)
	var stats:=site._flow(hero) as HFlowContainer
	_metric(stats,_t("Репутация","Reputation"),"%d/100"%int(r["rating"]),CYAN)
	_metric(stats,_t("Выполнено","Completed"),str(r["done"]),GREEN)
	_metric(stats,_t("Сорвано","Failed"),str(r["failed"]),RED)
	_metric(stats,_t("Повторные клиенты","Repeat clients"),str(r["repeat_clients"]),INK)
	_metric(stats,_t("Заработок","Earnings"),"$%d"%int(r["earned"]),GREEN)
	var finance:=site._flow(hero) as HFlowContainer
	_metric(finance,_t("За месяц","This month"),"$%d"%int(r.get("month_finance",{}).get("earned",0)),GREEN)
	_metric(finance,_t("За год","This year"),"$%d"%int(r.get("year_finance",{}).get("earned",0)),GREEN)
	_metric(finance,_t("Тариф","Rate"),"%d%%"%int(r["tariff"]),CYAN)
	var collaboration:=Room.history(site.c,"you",str(r["worker_id"]))
	var personal:=site._box(self,Color("#101820")) as VBoxContainer
	site._label(personal,_t("Наше сотрудничество","Our cooperation"),20,CYAN)
	site._label(personal,_t("Личные записи · не видны в публичном профиле","Personal records · not shown in public profile"),12,DIM)
	var completed_count:=0
	for item in collaboration:
		if item["row"].get("status")=="COMPLETED": completed_count+=1
	var summary:=site._flow(personal) as HFlowContainer
	_metric(summary,_t("Сохранено договоров","Recorded contracts"),str(collaboration.size()))
	_metric(summary,_t("Выполнено","Completed"),str(completed_count),GREEN)
	if collaboration.is_empty(): site._label(personal,_t("Нет сохранённых совместных договоров.","No retained shared contracts."),13,DIM)
	for item in collaboration.slice(0,8):
		var contract: Dictionary=item["row"]
		site._label(personal,_t("День %d · %s · %d → %d ELO","Day %d · %s · %d → %d Elo")%[int(contract.get("closed",0)),_result(str(contract.get("status",""))),int(contract.get("start",0)),int(contract.get("target",0))],13,INK)
	if collaboration.size()>8: site._label(personal,_t("Последние 8 записей. Остальные — в разделе сделок.","Latest 8 records. Other records are in My deals."),12,DIM)
	var active: Dictionary=r["order"]
	if not active.is_empty():
		var job:=site._box(self,Color("#152333")) as VBoxContainer
		site._label(job,_t("Активный заказ","Active order"),18,AMBER)
		var current:=int(r["loan_elo"])
		site._label(job,"%s → %s ELO  ·  "%[_number(active,"start"),_number(active,"target")]+_t("Сейчас: ","Now: ")+(str(current) if current>=0 else "—"),16,INK)
		var progress:=site._flow(job) as HFlowContainer
		_metric(progress,_t("Матчей","Maps"),_number(active,"completed_maps"))
		_metric(progress,_t("До срока","Due in"),str(r["days_left"])+_t(" дн."," days"),AMBER)
		_metric(progress,_t("Принят в день","Accepted day"),_number(active,"accepted"))
		var shift: Dictionary=active.get("work_shift",{})
		if Room.participant(active,str(r["worker_id"]),"you") and int(shift.get("start",-1))>=0:
			var a:=int(shift["start"])
			var b:=int(shift.get("end",a))
			site._label(job,_t("План смены: %02d:%02d–%02d:%02d","Planned shift: %02d:%02d–%02d:%02d")%[floori(a/60.0),a%60,floori(b/60.0),b%60],12,DIM)
	site._label(self,_t("История заказов","Order history"),23)
	site._label(self,_t("Сохранённые заказы · нажми на запись для разбора. Старые записи могут содержать только итог.","Recorded orders · open an entry for details. Older records may contain only the outcome."),12,DIM)
	var toolbar:=site._flow(self) as HFlowContainer
	var filter:=OptionButton.new()
	for title_text in [_t("Все заказы","All orders"),_t("Выполненные","Completed"),_t("Не выполненные","Not completed")]: filter.add_item(title_text)
	var mode:=clampi(int(route.get("filter",0)),0,2)
	filter.select(mode)
	toolbar.add_child(filter)
	filter.item_selected.connect(func(index: int):
		var next_route:=route.duplicate()
		next_route["filter"]=index
		next_route["page"]=0
		_route(next_route,false))
	var filtered:=orders.filter(func(row):return mode==0 or (row["status"]=="COMPLETED")== (mode==1))
	var pages:=maxi(1,ceili(float(filtered.size())/HISTORY_PAGE))
	var current_page:=clampi(int(route.get("page",0)),0,pages-1)
	site._label(toolbar,"%d · %d / %d"%[filtered.size(),current_page+1,pages],13,DIM)
	for offset in [-1,1]:
		var next_route:=route.duplicate()
		next_route["page"]=current_page+offset
		var button: Button=site._button(toolbar,"‹" if offset<0 else "›",_route.bind(next_route,false))
		button.disabled=current_page+offset<0 or current_page+offset>=pages
	if filtered.is_empty(): site._label(self,_t("Нет записей по выбранному фильтру.","No recorded orders match this filter."),14,DIM)
	for row in filtered.slice(current_page*HISTORY_PAGE,(current_page+1)*HISTORY_PAGE):
		var record:=site._box(self,Color("#152232")) as VBoxContainer
		var line:=site._flow(record) as HFlowContainer
		var completed: bool=row["status"]=="COMPLETED"
		site._label(line,_result(str(row["status"])),15,GREEN if completed else RED)
		site._label(line,_t("День ","Day ")+_number(row,"closed"),13,DIM)
		_metric(line,_t("Старт → цель","Start → target"),"%s → %s"%[_number(row,"start"),_number(row,"target")])
		_metric(line,_t("Итог ELO","Final Elo"),_number(row,"final_elo"),CYAN)
		_metric(line,_t("Срок / матчи","Duration / maps"),_duration(row)+" · "+_number(row,"maps"))
		_metric(line,_t("Заработок","Payout"),_number(row,"paid","$"),GREEN)
		var detail_route:=route.duplicate()
		detail_route["page"]=current_page
		detail_route["order"]=row["key"]
		site._button(line,_t("Разбор ›","Details ›"),_route.bind(detail_route),true)

func _order_detail(r: Dictionary,row: Dictionary) -> void:
	var hero:=site._box(self,CARD) as VBoxContainer
	var ok: bool=row["status"]=="COMPLETED"
	_skin(hero,GREEN if ok else RED)
	site._label(hero,_t("Разбор заказа","Order breakdown"),26)
	site._label(hero,str(r["alias"])+"  ·  "+_result(str(row["status"])),18,GREEN if ok else RED)
	site._label(hero,_t("Роль: напарник","Role: duo partner") if row["role"]=="DUO" else _t("Роль: основной исполнитель","Role: lead executor") if row["role"]=="LEAD" else _t("Старая запись · роль не сохранена","Legacy record · role not recorded"),12,DIM)
	var points:=site._flow(hero) as HFlowContainer
	_tile(points,_t("Стартовый ELO","Starting Elo"),_number(row,"start"))
	_tile(points,_t("Цель","Target"),_number(row,"target"),AMBER)
	_tile(points,_t("Финальный ELO","Final Elo"),_number(row,"final_elo"),CYAN)
	var gain: String="—"
	if row.has("start") and row.has("final_elo"): gain="%+d"%(int(row["final_elo"])-int(row["start"]))
	_tile(points,_t("Изменение ELO","Elo change"),gain,INK)
	var timing:=site._box(self,Color("#152232")) as VBoxContainer
	site._label(timing,_t("Ход выполнения","Timeline"),19)
	var dates:=site._flow(timing) as HFlowContainer
	_metric(dates,_t("Принят · день","Accepted · day"),_number(row,"accepted"))
	_metric(dates,_t("Дедлайн · день","Deadline · day"),_number(row,"deadline"))
	_metric(dates,_t("Закрыт · день","Closed · day"),_number(row,"closed"))
	_metric(dates,_t("Заняло","Duration"),_duration(row),CYAN)
	_metric(dates,_t("Матчей","Maps played"),_number(row,"maps"))
	if int(row.get("ready_day",0))>0: site._label(timing,_t("Цель достигнута в день ","Target reached on day ")+str(row["ready_day"]),13,GREEN)
	var reason:=str(site._failure_text(row))
	if not ok:
		site._label(timing,_t("Причина: ","Reason: ")+(reason if not reason.is_empty() else _result(str(row["status"]))),14,RED)
	var money:=site._box(self,Color("#132538")) as VBoxContainer
	site._label(money,_t("Расчёт по заказу","Settlement"),19)
	var amounts:=site._flow(money) as HFlowContainer
	_metric(amounts,_t("Резерв заказа","Order escrow"),_number(row,"escrow","$"))
	_metric(amounts,_t("Комиссия заказа","Order fee"),_number(row,"fee","$"),AMBER)
	_metric(amounts,_t("Возврат клиенту","Customer refund"),_number(row,"refund","$"))
	_metric(amounts,_t("Выплата исполнителю","Executor payout"),_number(row,"paid","$"),GREEN)
	site._label(money,_t("Выплата относится только к этому исполнителю. Резерв, комиссия и возврат — ко всему заказу.","Payout is this worker's share. Escrow, fee and refund describe the entire order."),12,DIM)
	var recent: Array=row.get("recent",[])
	var activity:=site._box(self) as VBoxContainer
	site._label(activity,_t("Последние записанные матчи","Last recorded matches"),19)
	if row.has("net_match_delta"): site._label(activity,_t("Чистое изменение ELO за матчи: %+d","Net match Elo change: %+d")%int(row["net_match_delta"]),14,CYAN)
	if recent.is_empty(): site._label(activity,_t("Подробности матчей не сохранены.","Match details were not recorded."),13,DIM)
	else:
		site._label(activity,_t("Последние %d записей, не вся история заказа.","Last %d entries, not the entire order history.")%recent.size(),12,DIM)
		for item in recent:
			var line:=site._flow(activity) as HFlowContainer
			site._label(line,_t("День ","Day ")+str(item["day"]),13,DIM)
			site._label(line,"%+d ELO"%int(item["delta"]),16,GREEN if int(item["delta"])>0 else RED if int(item["delta"])<0 else DIM)
			site._label(line,_t("После матча: ","After match: ")+str(item["elo"]),14,INK)
	site._label(self,_t("— означает, что показатель не был записан. Имена клиентов и данные аккаунтов скрыты.","— indicates unavailable historical data. Customer identities and account details are hidden."),12,DIM)


# Deterministic abstract badge derived only from the public alias.
func _alias_mark(parent: Control,alias: String) -> void:
	var frame:=PanelContainer.new()
	frame.custom_minimum_size=Vector2(54,54)
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#101722")
	skin.border_color=CYAN.darkened(0.35)
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(7)
	frame.add_theme_stylebox_override("panel",skin)
	parent.add_child(frame)
	var letters:=site._label(frame,alias.left(2).to_upper(),15,CYAN) as Label
	letters.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	letters.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
