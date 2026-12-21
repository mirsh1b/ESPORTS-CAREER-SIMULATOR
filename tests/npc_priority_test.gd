extends SceneTree
const Batch=preload("res://scripts/simulation_batches.gd")
const DM=preload("res://scripts/cybershoke.gd")
const Stats=preload("res://scripts/faceit_account_statistics.gd")
const Restore=preload("res://scripts/profile_history_snapshot.gd").Restore
const Rows=preload("res://scripts/career_row_codec.gd")
var errors:=0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		errors+=1
		push_error(label)

func _case(enabled: bool) -> Array:
	Batch.updates=enabled
	var roster: Array=[]
	var board: Array=[]
	var counts: Dictionary={}
	for i in 60:
		var id:="npc_%04d"%i
		roster.append({"id":id,"weapon":"AK","power":50,"k":0,"d":0,"hs":0,"sample_minutes":0,"sample_k":0,"sample_d":0,"sample_hs":0})
		counts[id]=[12,10,7]
		if i<10: board.append({"id":id,"team":i%2,"won":i%2==0,"map":"MIRAGE","rounds":21,"kills":12,"deaths":10,"assists":4,"headshots":7,"damage":1250,"rating":1.28,"multi":1,"kas":13})
	var state:={"servers":[{"rows":roster.slice(0,20)},{"rows":roster.slice(20,40)},{"rows":roster.slice(40)}],"npc_totals":{}}
	var totals:=Stats.LiveTotals.new({"our_score":13,"enemy_score":8,"rounds":range(21)})
	var stats:={"stats_totals":{},"map_stats":{}}
	var t:=Time.get_ticks_usec()
	for i in 600: DM._reindex(state)
	var ids:=Time.get_ticks_usec()-t
	t=Time.get_ticks_usec()
	for i in 60:
		for server in state.servers:
			var args: Array=[Batch.SETTLE,counts,15,15,1000]
			if enabled: args.append(state.npc_totals)
			var receipt:=Batch.run(server.rows,args)
			var stride:=18 if enabled else 10
			check(receipt.size()==stride*20,"unexpected ledger size")
			for j in 20:
				var p: Dictionary=server.rows[j]
				DM._record_npc_combat(state,p,counts[p.id],15,1,receipt,j*stride+10 if enabled else -1)
	var dm:=Time.get_ticks_usec()-t
	t=Time.get_ticks_usec()
	for i in 120:
		for row in board: Stats._add(stats,row,totals)
	var faceit:=Time.get_ticks_usec()-t
	print("UPDATES enabled=",enabled," ids_us=",ids," totals_us=",dm," stats_us=",faceit)
	return [state,stats]

func _history(compact: bool,source: String) -> PackedByteArray:
	var baseline:=OS.get_static_memory_usage()
	var rows: Array=JSON.parse_string(source)
	if compact:
		Restore.seal_loaded({"development":{"history_v1":rows}})
	else:
		var previous: Variant=null
		for i in rows.size():
			var sample: Dictionary[String,Variant]={}
			sample.assign(rows[i])
			for key in ["attributes","maps"]:
				if previous!=null and previous[key]==sample[key]: sample[key]=previous[key]
				else: sample[key].make_read_only()
			sample.make_read_only()
			rows[i]=sample
			previous=sample
	print("DIARY compact=",compact," rows=",rows.size()," bytes=",OS.get_static_memory_usage()-baseline)
	return var_to_bytes(rows)

func _run() -> void:
	if not Batch.updates:
		push_error("Missing native NPC updates")
		quit(1)
		return
	Batch.trace=true
	for i in 5:
		var a:=_case(i%2!=0)
		var b:=_case(i%2==0)
		check(var_to_bytes(a)==var_to_bytes(b),"counter or roster mismatch")
	Batch.updates=true
	check(Batch.receipts[13]>0 and Batch.receipts[Batch.SETTLE]>0 and Batch.roster_calls>0,"unused native path")
	check(Batch.roster_ids([{"rows":[{"id":"you"},{"id":"a"},{"id":"a"}]}])=={"a":true},"duplicate or human")
	check(Batch.roster_ids([{"rows":[{"id":42}]}])==null,"legacy fallback")
	var person:={"id":"npc_1","npc_activity":{"sleep_plan_day":1,"sleep_plan_start":60,"sleep_plan_end":120,"days":{},"weeks":{},"calendar_dec_2026":true,"until":0}}
	for at in [59,60,119,120]:
		for pending in [{},{"npc_1":true}]:
			for intervals in [[],[{"start":45,"end":150,"kind":"TRAINING"}]]:
				person.life_intervals=intervals
				var block: bool=at>=60 and at<120 and pending.is_empty() and intervals.is_empty()
				var q:=Batch.run([person],[Batch.QUEUE,0,1,1,at,{},{},{},{},{},pending])
				var d:=Batch.run([person],[Batch.ADMISSION,[0],0,1,1,0,90,0,{},{},{},{},pending,at])
				check(not q.is_empty() and not d.is_empty() and (q.size()==1)==block and (d.size()==1)==block,"sleep gate")
	var diary: Array=[]
	var flat: Array=[]
	for day in 525:
		diary.append({"day":day,"ovr":56,"potential":70,"consistency":62,"training_sessions":day,"attributes":{"aim":day,"reaction":55,"movement":56,"teamplay":61},"maps":{"MIRAGE":55,"DUST2":54}})
		flat.append({"day":day,"value":day%9} if day%2==0 else {"value":day%9,"day":day})
	var source:=JSON.stringify(diary)
	check(_history(false,source)==_history(true,source),"loaded diary")
	var restored: Array=[]
	check(Rows._decode_rows(Rows._table(flat),restored,true) and flat==restored,"column roundtrip")
	flat[14]={"new":false,"day":14}
	check(Rows._table(flat).is_empty(),"mixed schema")
	if errors==0: print("PASS NPC updates")
	quit(int(errors>0))
