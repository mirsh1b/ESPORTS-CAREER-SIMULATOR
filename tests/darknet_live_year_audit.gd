extends SceneTree
const Report = preload("res://tests/daily_test_report.gd")
# Real calendar, player planner, DM and shared LIVE queue; no test-only lobbies.
const Data=preload("res://scripts/game_data.gd")
const World=preload("res://scripts/faceit_world.gd")
const Clock=preload("res://scripts/career_calendar.gd")
const Planner=preload("res://scripts/career_planner.gd")
const Accounts=preload("res://scripts/faceit_accounts.gd")
const Rules=preload("res://scripts/faceit_rules.gd")
const Service=preload("res://scripts/darknet_service.gd")
const Trade=preload("res://scripts/darknet_trade.gd")
const DM=preload("res://scripts/cybershoke.gd")
const Live=preload("res://scripts/live_faceit.gd")
const Save=preload("res://scripts/save_manager.gd")
var c: Dictionary={}
var live=Live.new()
var saver: Node
var file: FileAccess
var bids:=0
var accepted:=0
var purchased:=0

func _initialize()->void:
	call_deferred("_run")

func advance(minutes: int,occupied: bool,excluded: Array)->void:
	await Clock.advance(c,minutes,occupied,excluded,self,Callable(self,"_live_segment"))

func _live_segment(start: int,minutes: int,excluded: Array)->void:
	var reserved:=excluded.duplicate()
	reserved.append_array(DM.advance(c,start,minutes,excluded))
	await live.advance(c,start,minutes,reserved,self)

func _trade_day(day: int)->void:
	var s:=Service.state(c)
	if not s["active"].is_empty():
		var p:=Service.progress(c)
		if p.get("status")=="READY": Service.close(c,true)
		elif Service.extension_available(c,s["active"],"you",day) and not s["active"].has("extension_request"):
			Service.action(c,"extend","",Callable(saver,"stage_career"))
		return
	var order:=Service.customer_order(c)
	if not order.is_empty():
		if order.get("extension_request",{}).get("status","")=="PENDING":
			Service.customer_action(c,"extend","",0,Callable(saver,"stage_career"))
		return
	# Buy occasionally only with actual earned money. No injected funds/accounts.
	if day%30==0 and Accounts.signed_in(c):
		var uid:=Trade.slot_uid(c,"you",Accounts.active_id(c))
		var elo:=int(c.get("elo",650))
		var target:=mini(5000,elo+75)
		if target>elo and Service.post_customer(c,uid,target,day,100,true):
			var offers:=Service.customer_bids(c)
			for bid in offers:
				if Service.customer_action(c,"choose",str(bid["id"]),int(bool(bid["flexible"])),Callable(saver,"stage_career")):
					purchased+=1
					return
			Service.customer_action(c,"cancel","",0,Callable(saver,"stage_career"))
	var jobs:=Service.offers(c)
	# One real bid decision per day; no repeated expensive rescans or rerolls.
	var elo:=int(Accounts.primary(c,"elo",650))
	jobs=jobs.filter(func(j):return str(j["kind"])=="BOOST" and elo>=int(j["target"])+100)
	if jobs.is_empty(): return
	jobs.sort_custom(func(a,b):return Service.Policy.estimated_maps(a,elo)<Service.Policy.estimated_maps(b,elo))
	bids+=1
	var job: Dictionary=jobs[0]
	if Service.compete(c,str(job["id"])):
		accepted+=1

func checkpoint(elapsed: int)->void:
	var s:=Service.state(c)
	assert(int(s["npc_accepted"])==int(s["npc_completed"])+int(s["npc_failed"])+s["npc_active"].size())
	assert(s["npc_active"].size()==s["npc_clients"].size())
	for job in s["posted"].values():
		assert(int(job["escrow"])==int(job["price"]))
	for row in s["history"]+s["npc_history"]:
		assert(int(row["paid"])+int(row.get("helper_paid",0) if not row.has("executor") else 0)+int(row["fee"])+int(row["refund"])==int(row["escrow"]))
	var business:=Service.Business.market_report(s)
	assert(int(business["earned"])+int(business["fees"])==int(business["spent"]))
	var active_bands: Dictionary={}
	for job in s["npc_active"].values():
		var band:=Service.Policy.distance_band(int(job["target"])-int(job["start"]))
		active_bands[band]=int(active_bands.get(band,0))+1
	var row: Dictionary={"days":elapsed,"active_distance_bands":active_bands,"player_bids":bids,"player_accepted":accepted,"player_purchased":purchased,"player_completed":s["completed"],"player_failed":s["cancelled"],"player_work_maps":s["work_maps"],"npc_accepted":s["npc_accepted"],"npc_completed":s["npc_completed"],"npc_failed":s["npc_failed"],"npc_active":s["npc_active"].size(),"posted":s["posted"].size(),"diagnostics":s.get("outcome_diagnostics",{}),"business":business,"player_finance":Service.Business.totals(s,"you",""),"runtime_ms":Time.get_ticks_msec()}
	var line:=JSON.stringify(row)
	print("DARKNET LIVE CHECKPOINT ",line)
	file.store_line(line)
	file.flush()

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	var days:=int(args[0]) if not args.is_empty() else 360
	c=Data.fresh_career()
	c["player_name"]="DarknetLiveQA"
	World.ensure_world(c)
	Clock.state(c)
	Rules.sync_season(c)
	Accounts.sign_in(c,"main")
	# Fixture only: these audits measure active play, not purchases. Cover the
	# requested horizon without editing balances, RNG or the production gate.
	Planner.Contract.state(c)["dm_coach_until"]=Planner.DM.stamp(c)+days*1440
	# Actual planner settings, no skill or fatigue overrides.
	for day in range(1,8):
		Planner.set_plan(c,day,{"training":[],"matches":2 if day<6 else 3,"map":"AUTO"},true)
	saver=Save.new()
	saver.set("save_path","user://darknet_live_"+str(Time.get_ticks_usec())+".json")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test-output"))
	file=FileAccess.open("res://test-output/darknet-live-"+str(days)+".jsonl",FileAccess.WRITE)
	assert(file!=null)
	var first:=int(c["day"])
	var last:=first-1
	var steps:=0
	while int(c["day"])<first+days:
		var day:=int(c["day"])
		if day!=last:
			last=day
			_trade_day(day)
		var before: int=(day-1)*1440+int(Clock.state(c)["minute"])
		await Planner.step(c,Callable(self,"advance"))
		var after: int=(int(c["day"])-1)*1440+int(Clock.state(c)["minute"])
		assert(after>before)
		steps+=1
		assert(steps<=days*120)
		var elapsed:=int(c["day"])-first
		if int(c["day"])!=day:
			var daily: Dictionary=Service.state(c)
			Report.day(elapsed,days,{"player_accepted":accepted,"player_purchased":purchased,"player_completed":daily["completed"],"npc_accepted":daily["npc_accepted"],"npc_completed":daily["npc_completed"],"npc_failed":daily["npc_failed"],"npc_active":daily["npc_active"].size()})
		if int(c["day"])!=day and (elapsed%30==0 or elapsed==days):
			checkpoint(elapsed)
			var state_before:=JSON.stringify(Service.state(c))
			assert(saver.call("save_career",c))
			var restored: Dictionary=saver.call("load_career")
			assert(not restored.is_empty() and JSON.stringify(Service.state(restored))==state_before)
			c=restored
			World.ensure_world(c)
			live=Live.new()
			live.reconcile_restored_rooms(c)
		if steps%10==0: await process_frame
	print("PASS: DARKNET LIVE COMPLETE days=",days," player accepted=",accepted," purchased=",purchased)
	file.close()
	saver.free()
	quit()
