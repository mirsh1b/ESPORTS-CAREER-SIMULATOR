extends SceneTree

const Stats=preload("res://scripts/faceit_account_statistics.gd")
const Moderation=preload("res://scripts/faceit_moderation.gd")
var checks:=0
var failures:=0

func _check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("LIVE SETTLEMENT FAIL ",label)

func _initialize() -> void:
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
