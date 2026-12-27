extends SceneTree

const Stats=preload("res://scripts/faceit_account_statistics.gd")
const Moderation=preload("res://scripts/faceit_moderation.gd")
const Training=preload("res://scripts/npc_training_plan.gd")
var checks:=0
var failures:=0

func _check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE SETTLEMENT FAIL ",label)

func _training_diary() -> void:
	var rows: Array=[null,{},{"id":""},{"id":"0"}]
	var expected: Dictionary={}
	for i in 130:
		var id:="match_"+str(i%129)
		var date:=230 if i==129 else (195 if i==128 else 90+i)
		rows.append({"id":id,"day":date,"won":false,"rating":0.55+i*0.001,"opening_known":false})
		expected[id]=true
	if ClassDB.class_exists(&"NRNativeCoreV1") and ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_training_ids_v1"):
		var rebuilt: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_training_ids_v1",rows)
		_check(var_to_bytes(rebuilt)==var_to_bytes(expected),"native diary index, including repeated IDs")
		_check(ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_training_ids_v1",rows+[{"id":12}])==null,"legacy IDs require string conversion")
		print("FACEIT native training index exercised")
	# A compact save can keep a partial recent window. A replay of an
	# older match must be rejected without rebuilding that window.
	var recent: Array=rows.slice(120,126)
	var compact:={"id":"npc_saved","adaptive_training":{"matches":rows,"recent_matches":recent,"new_matches":4}}
	var entry:={"rounds":18,"rating":0.8,"won":false,"profile_match_id":"match_0"}
	Training.observe(compact,entry,223)
	_check(var_to_bytes(compact.adaptive_training.match_ids)==var_to_bytes(expected),"restore missing lifetime index")
	_check(rows.size()==134 and recent.size()==6 and is_same(recent,compact.adaptive_training.recent_matches) and compact.adaptive_training.new_matches==4,"older duplicate leaves the partial window intact")
	rows.append({"id":12,"day":194})
	expected["12"]=true
	var npc:={"id":"npc_test","adaptive_training":{"matches":rows,"new_matches":4}}
	Training.observe(npc,entry,223)
	var state: Dictionary=npc.adaptive_training
	_check(rows.size()==135 and var_to_bytes(state.match_ids)==var_to_bytes(expected),"replay outside recent window after load")
	_check(not state.has("recent_matches"),"rejected map leaves rolling window absent")
	entry.profile_match_id="latest"
	Training.observe(npc,entry,223)
	var rating:=0.0
	for i in range(121,128): rating+=0.55+i*0.001
	rating+=0.8
	_check(state.plan.sample==8 and state.plan.rating==rating/8.0 and state.plan.streak==8,"last eight qualifying maps in addition order")
	_check(state.recent_matches.size()==27 and state.recent_matches[-2].id==12,"rolling window preserves late rows")
	_check(rows.size()==136 and state.match_ids.has("latest"),"lifetime index retains every ID")

func _initialize() -> void:
	_training_diary()
	var ordinary: Dictionary={}
	var grouped: Dictionary={}
	var players: Array=[]
	for i in 10:
		players.append({"id":"npc_%04d"%i,"elo":1340+i,"matches":i,"history":[]})
	var compared:=players.duplicate(true)
	for version in [1,2,3]:
		for extra in [0,6]:
			for winner in [0,1]:
				var serial:=str(1+extra+version*20+winner*10)
				var half:=Stats.MatchFormat.half(version)
				var high:=half+1 if extra==0 else half+4
				var low:=high-2
				var first:=high if winner==0 else low
				var second:=low if winner==0 else high
				var board: Array=[]
				for i in 10:
					var side:=i%2
					var row: Dictionary={"id":players[i].id,"team":side,"map":"MIRAGE","day":7,
						"won":winner==side,"elo_delta_actual":25 if winner==side else -25,
						"profile_match_id":serial,"rating_model_version":1+i%2,"overtime_rules_version":version,
						"rounds":first+second,"score":"%d:%d"%[first,second] if side==0 else "%d:%d"%[second,first],
						"rating":0.95+0.07*i,"kills":i+10,"assists":4,"deaths":10,"damage":760,"headshots":i,"kas":8,"multi":1}
					if i==9 and version==3: row.kills=-1
					board.append(row)
				var result:={"scoreboard":board,"rounds":range(first+second),"our_score":first,"enemy_score":second,"overtime_rules_version":version,
					"anticheat_evidence":{"npc_0001":{"assisted":2},"npc_0004":{"assisted":0},"npc_0002":{"assisted":1}}}
				var totals:=Stats.LiveTotals.new(result)
				var batch:=Moderation.live_loss_batch(result)
				for i in 10:
					var row: Dictionary=board[i]
					_check(row.score==totals.scores[row.team],"score")
					Stats.record_match(players[i],row,row.elo_delta_actual)
					Stats.record_match(compared[i],row,row.elo_delta_actual,totals)
					Moderation.record_npc_loss(ordinary,players[i],row,result,7)
					Moderation.record_npc_loss(grouped,compared[i],row,result,7,batch)
					_check(var_to_bytes(players[i])==var_to_bytes(compared[i]),"totals, streak, map and rating split")
					_check(var_to_bytes(ordinary)==var_to_bytes(grouped),"gain and loss ordering")
		print("LIVE SETTLEMENT version=",version," checks=",checks)
	var losses: Array=grouped.faceit_moderation.loss_ledger.values()
	_check(not is_same(losses[0].opponents,losses[1].opponents),"independent opponent lists")
	_check(not is_same(losses[0].cheating_opponents,losses[1].cheating_opponents),"independent evidence lists")
	print("LIVE SETTLEMENT checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
