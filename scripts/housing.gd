extends RefCounted

const Dates = preload("res://scripts/career_dates.gd")
const Mail = preload("res://scripts/player_mail.gd")
const Checkpoint = preload("res://scripts/identity_checkpoint.gd")
const Contract = preload("res://scripts/career_contract_data.gd")
const HOMES := {
	"starter": {"title":"Хрущёвка", "floor":3, "rent":0, "buy":0},
	"middle": {"title":"Сканди", "floor":9, "rent":240, "buy":12000},
	"high": {"title":"Панорама", "floor":15, "rent":950, "buy":54000}
}

# Missing housing data in a legacy career means a free home and no liabilities.
static func owns(c: Dictionary, id: String) -> bool:
	return id=="starter" or (HOMES.has(id) and id in c.get("housing",{}).get("owned",[]))

static func current(c: Dictionary) -> String:
	var data: Dictionary=c.get("housing",{})
	var id:=str(data.get("home","starter"))
	return id if HOMES.has(id) and (owns(c,id) or int(data.get("due",0))>0) else "starter"

static func balance(c: Dictionary) -> int:
	return int(c.get("pro_career",{}).get("balance",0))

static func next_month(day: int, anniversary: int) -> int:
	var first:=Dates.month_bounds(day).y+1
	var parts:=Dates.date(first)
	return first+mini(anniversary,Dates.days_in_month(parts.year,parts.month))-1

static func price(c: Dictionary, id: String, action: String) -> int:
	if not HOMES.has(id): return -1
	if owns(c,id): return 0 if action=="move" and current(c)!=id else -1
	if action=="buy" or (action=="rent" and current(c)!=id):
		return HOMES[id][action]
	return -1

# Replace the agreement as a unit, including termination of any prior lease.
static func move_in(c: Dictionary, id: String, action: String, stage: Callable) -> bool:
	if Checkpoint.blocked(c) or c.get("_world_generation_active",false): return false
	var cost:=price(c,id,action)
	if cost<0 or cost>balance(c): return false
	var previous=c.get("housing")
	var owned:Array=c.get("housing",{}).get("owned",[]).duplicate()
	if action=="buy": owned.append(id)
	var home:={"home":id, "owned":owned}
	if action=="rent":
		var day:=int(c.day)
		home.anniversary=int(Dates.date(day).day)
		home.due=next_month(day,home.anniversary)
	var wallet:=Contract.state(c)
	var before:=int(wallet.balance)
	wallet.balance=before-cost
	c.housing=home
	if stage.call(c): return true
	wallet.balance=before
	if previous==null: c.erase("housing")
	else: c.housing=previous
	return false

# Called after payday at midnight. Keep the original day of month after February.
static func renew(c: Dictionary) -> void:
	if not c.has("housing"): return
	var home:Dictionary=c.housing
	var due:=int(home.get("due",0))
	if due<=0 or int(c.day)<due: return
	var id:=current(c)
	if owns(c,id): return
	var cost:=int(HOMES[id].rent)
	var key:="housing:%s:%d"%[id,due]
	if balance(c)<cost:
		c.housing={"home":"starter","owned":home.owned}
		Mail.send(c,key,"INFO","Переезд","Аренда завершена",
			"На счёте не хватило $%d. Ты вернулся в хрущёвку без долгов."%cost)
		return
	c.pro_career.balance=balance(c)-cost
	home.due=next_month(due,int(home.anniversary))
	Mail.send(c,key,"INFO","Переезд","Аренда продлена",
		"%s · Списано $%d. Следующий платёж %s."%[HOMES[id].title,cost,Dates.date_text(home.due)])
