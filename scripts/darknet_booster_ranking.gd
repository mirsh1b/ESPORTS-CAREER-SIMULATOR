extends RefCounted

# A separate in-game award. Never rebuilt from retained order history.
const Dates = preload("res://scripts/career_dates.gd")
const Handles = preload("res://scripts/darknet_handles.gd")
const Ledger = preload("res://scripts/darknet_order_ledger.gd")
const Terms = preload("res://scripts/darknet_service_terms.gd")
const Wallet = preload("res://scripts/faceit_registration.gd")
const KEY := "booster_ranking_v1"
const PRIZES := [90,60,30]
const PREVIOUS_PRIZES := [18,12,6]

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func revision(s: Dictionary) -> Array:
	var board := _dict(s.get(KEY))
	return [int(board.get("start",0)),int(board.get("sequence",0)),_dict(board.get("archive")).size()]

# For old active saves, a month already past when the higher scale starts
# settles at the previous amounts. Stored archive rows always take precedence.
static func _prizes(board: Dictionary,start: int,day: int) -> Array:
	var cutoff := int(board.get("prize_scale_from",Dates.month_bounds(day).x))
	return PREVIOUS_PRIZES if start<cutoff else PRIZES

static func _ranked(c: Dictionary,board: Dictionary,prizes: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var scores := _dict(board.get("scores"))
	for worker in scores:
		var row := _dict(scores[worker])
		var clients := _dict(row.get("clients"))
		if clients.is_empty(): continue
		var id := str(worker)
		rows.append({"id":id,"alias":Handles.player(c) if id=="you" else Handles.npc(id),
			"clients":clients.size(),"elo":int(row.get("elo",0)),"sequence":int(row.get("sequence",0)),
			"me":id=="you"})
	rows.sort_custom(func(a,b):
		if a.clients!=b.clients: return int(a.clients)>int(b.clients)
		if a.elo!=b.elo: return int(a.elo)>int(b.elo)
		if a.sequence!=b.sequence: return int(a.sequence)<int(b.sequence)
		return str(a.id)<str(b.id))
	for i in rows.size():
		rows[i]["place"]=i+1
		rows[i]["prize"]=int(prizes[i]) if i<prizes.size() else 0
		rows[i].erase("sequence")
	return rows

# Running under the same ordered career checkpoint as the daily economy or
# under the staged contract transaction. Wallet and receipt persist together.
static func advance(c: Dictionary,s: Dictionary,day: int) -> void:
	if day<1: return
	if not s.has(KEY):
		# Do not replay older days when a pre-update career is first opened.
		var first := maxi(day,int(c.get("day",day)))
		var month := Dates.month_bounds(first).x
		s[KEY]={"since":first,"start":month,"scores":{},
			"seen":{},"sequence":0,"archive":{},"prize_scale_from":month}
		return
	var board := _dict(s.get(KEY))
	var start := int(board.get("start",0))
	var since := int(board.get("since",0))
	if start<1 or since<1 or day<since or start!=Dates.month_bounds(start).x: return
	var next := Dates.month_bounds(day).x
	if not board.get("archive") is Dictionary or not board.get("scores") is Dictionary or not board.get("seen") is Dictionary: return
	if not board.has("prize_scale_from"):
		board["prize_scale_from"]=Dates.month_bounds(maxi(day,int(c.get("day",day)))).x
	if next<=start: return
	var history := _dict(board.get("archive"))
	if not history.has(str(start)):
		var prizes := _prizes(board,start,day)
		var rows := _ranked(c,board,prizes)
		for row in rows:
			var wallet := Wallet.wallet(c,str(row["id"]))
			var paid := 0
			if int(row["prize"])>0 and not wallet.is_empty() and Ledger._whole(wallet.get("balance")):
				paid=int(row["prize"])
				wallet["balance"]=int(wallet["balance"])+paid
				wallet["darknet_ranking_earned"]=int(wallet.get("darknet_ranking_earned",0))+paid
			row["paid"]=paid
			row.erase("id")
		history[str(start)]={"start":start,"since":maxi(since,start),"end":Dates.month_bounds(start).y,
			"rows":rows,"closed":true,"paid_day":day,"prizes":prizes.duplicate()}
	board["start"]=next
	board["scores"]={}
	board["seen"]={}
	board["sequence"]=0

# Only a currently confirmed contract can qualify. Roles paid as assistants
# retain their ordinary share, but one contract never ranks two executors.
static func record(c: Dictionary,s: Dictionary,row: Dictionary,executor: String) -> bool:
	var client := str(row.get("client",""))
	var day := int(row.get("closed",0))
	var maps := int(row.get("maps",0))
	if executor.is_empty() or client.is_empty() or executor==client or day<1 or maps<1: return false
	if str(row.get("kind",""))!="BOOST" or str(row.get("status",""))!="COMPLETED" or not row.has("net_match_delta"): return false
	var paid := int(row.get("executor_paid",row.get("paid",0)))
	var gap := int(row.get("target",0))-int(row.get("start",0))
	if paid<=0 or gap<Terms.MIN_ORDER_ELO or not Terms.valid_new_order(int(row["start"]),int(row["target"])): return false
	if Terms.achieved(row,int(row.get("final_elo",0)),maps)<gap: return false
	var receipt := Ledger.settlement_key(row,executor)
	if receipt.is_empty() or not bool(_dict(s.get("settlement_receipts")).get(receipt,false)): return false
	advance(c,s,day)
	var board := _dict(s.get(KEY))
	var start := Dates.month_bounds(day).x
	if int(board.get("start",0))!=start or day<int(board.get("since",0)): return false
	if not board.get("seen") is Dictionary or not board.get("scores") is Dictionary: return false
	var seen: Dictionary = board["seen"]
	if seen.has(receipt): return false
	seen[receipt]=true
	var scores: Dictionary = board["scores"]
	var worker := _dict(scores.get(executor))
	var clients := _dict(worker.get("clients"))
	var old := int(clients.get(client,0))
	if gap<=old: return false
	clients[client]=gap
	board["sequence"]=int(board.get("sequence",0))+1
	worker["clients"]=clients
	worker["elo"]=int(worker.get("elo",0))+gap-old
	worker["sequence"]=int(board["sequence"])
	scores[executor]=worker
	return true

static func periods(s: Dictionary,day: int) -> Array[int]:
	var current := Dates.month_bounds(day).x
	var result: Array[int] = [current]
	for key in _dict(_dict(s.get(KEY)).get("archive")):
		if str(key).is_valid_int() and int(key)>0 and int(key)<current:
			result.append(int(key))
	result.sort()
	result.reverse()
	return result

static func snapshot(c: Dictionary,s: Dictionary,day: int,start: int) -> Dictionary:
	var board := _dict(s.get(KEY))
	var archive := _dict(_dict(board.get("archive")).get(str(start)))
	if not archive.is_empty() and archive.get("rows") is Array:
		return archive.duplicate(true)
	var current := Dates.month_bounds(day).x
	# If the clock crosses midnight before the economy tick, never show old
	# participants as the new live month or pay anything from this projection.
	var prizes := _prizes(board,start,day)
	var rows: Array[Dictionary] = []
	if start==current and int(board.get("start",0))==current:
		rows=_ranked(c,board,prizes)
	for row in rows: row.erase("id")
	return {"start":start,"since":maxi(start,int(board.get("since",day))),"end":Dates.month_bounds(start).y,
		"rows":rows,"closed":false,"prizes":prizes.duplicate()}

# Wallet receipts are shown separately from negotiated contract earnings.
static func paid_receipts(s: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for period in _dict(_dict(s.get(KEY)).get("archive")).values():
		var snapshot_ := _dict(period)
		var rows: Variant = snapshot_.get("rows",[])
		if not rows is Array: continue
		for row in rows:
			if row is Dictionary and bool(row.get("me",false)) and int(row.get("paid",0))>0:
				result.append({"day":int(snapshot_.get("paid_day",0)),"start":int(snapshot_.get("start",1)),
					"place":int(row.get("place",0)),"paid":int(row["paid"])})
	return result
