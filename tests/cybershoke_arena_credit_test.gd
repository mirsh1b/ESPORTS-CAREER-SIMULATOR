extends SceneTree

const DM = preload("res://scripts/cybershoke.gd")
const Live = preload("res://scripts/dm_live.gd")
const Ledger = preload("res://scripts/dm_view/ledger.gd")
const Cadence = preload("res://scripts/dm_background_cadence.gd")
const Data = preload("res://scripts/game_data.gd")
const Attr = preload("res://scripts/player_attributes.gd")
const Form = preload("res://scripts/player_form.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Daily = preload("res://scripts/mode_daily_stats.gd")

func _initialize() -> void:
	call_deferred("_run")

func _score(row: Dictionary) -> Array:
	return [int(row.k),int(row.d),int(row.hs)]

func _counts(values: Array) -> Array:
	# JSON loads whole numbers as floats. Compare exact numeric values.
	assert(values.size()==4)
	for v in values: assert(float(v)==float(int(v)))
	return [int(values[1]),int(values[2]),int(values[3])]

func _visit() -> Dictionary:
	seed(31337)
	var c := Data.fresh_career()
	c.day = 2
	Calendar.state(c).minute = 1200
	var s := DM.state(c)
	var server: Dictionary = s.servers[0]
	server.last = DM.stamp(c)
	c.faceit_players = []
	for i in 17:
		var p := {"id":"dm_test_%d"%i,"name":"Probe %d"%i,"population_slot":i,"elo":1500,"skill":65.0}
		Attr.ensure(p)
		Form.ensure(p)
		c.faceit_players.append(p)
		var row := DM.row(p,"AK-47")
		row.joined_at = server.last
		server.rows.append(row)
	# Earlier NPC scores must survive this visit unchanged.
	server.rows[0].k = 7
	server.rows[0].hs = 3
	assert(DM.join(c,0,"AK-47","BALANCED") and Live.open_live(c))
	return c

func _verify(c: Dictionary,partial: bool) -> bool:
	var s: Dictionary = c.cybershoke
	var visit: Dictionary = s.last_session
	var own: Dictionary = s.career_profiles.you
	assert(_score(visit)==_counts(own.total))
	assert(_score(visit)==_score(s.personal) and _score(visit)==_score(s.history[0]))
	assert(visit.arena_score[0]>=visit.k and visit.arena_score[1]>=visit.d)
	assert(visit.hs<=visit.k)
	var wins := 0
	var losses := 0
	for pair in visit.encounters.values():
		wins += int(pair.wins)
		losses += int(pair.losses)
	assert(wins==visit.k and losses==visit.d)
	for weapon in visit.weapon_stats:
		var split: Dictionary = visit.weapon_stats[weapon]
		assert(not split.has("arena_extra"))
		assert(_score(split)==_counts(own.weapons[weapon]))
		assert(_score(split)==_counts(Daily.bucket(s,"you",2).weapons[weapon]))
	var deaths := int(visit.d)
	var kills := int(visit.k)
	for row in s.servers[0].rows:
		assert(not row.has("arena_extra"))
		var total: Dictionary = s.npc_totals[row.id]
		kills += int(total.k)
		deaths += int(total.d)
		assert(_score(total)==_counts(s.career_profiles[row.id].total))
		assert(int(row.k)==int(total.k)+(7 if row.id=="dm_test_0" else 0))
		assert(int(row.hs)==int(total.hs)+(3 if row.id=="dm_test_0" else 0))
		assert(int(row.d)==int(total.d))
	assert(kills==deaths)
	if not partial:
		for id in s.career_profiles:
			var r: Dictionary = s.career_seasons["1"][id]
			assert(r.total==s.career_profiles[id].total)
			assert(r.expected<=r.total[1]+r.total[2] and r.exposure<=r.total[1]+r.total[2])
	print("DM_CREDIT partial=",partial," arena=",visit.arena_score," career=",_score(visit)," pairs=",kills)
	return true

func _run() -> void:
	var c := _visit()
	var s: Dictionary = c.cybershoke
	var server: Dictionary = s.servers[0]
	var observer := Ledger.new()
	observer.open(s.session)
	var budget := 0
	for minute in 3:
		for pulse in 300:
			assert(Live.live_pulse(c,2))
			if pulse==0:
				budget += Cadence.rate_per_minute(server.rows.size(),DM._live.inputs.total_weight)
			if pulse%6==5:
				var batch := observer.read()
				assert(not batch.gap and batch.slices.size()==1)
		assert(Live.live_minute(c))
		Calendar.state(c).minute+=1
		var counted := 0
		for r in s.career_seasons["1"].values(): counted+=int(r.total[1])
		assert(counted==floori(float(budget)/Cadence.SCALE))
		assert(server[Cadence.FRACTION]==budget%Cadence.SCALE)
		print("DM_MINUTE ",minute+1," visible=",observer.confirmed_through()," credited=",counted)
	assert(observer.confirmed_through()>2*floori(float(budget)/Cadence.SCALE))
	observer.close()
	DM.finish(c)
	assert(_verify(c,false))
	# Mid-packet weapon change and an exit between whole minutes.
	c = _visit()
	for i in 300: assert(Live.live_pulse(c,2))
	assert(Live.live_minute(c))
	Calendar.state(c).minute+=1
	assert(Live.live_pulse(c,1))
	assert(DM.change_loadout(c,"AWP","BALANCED"))
	for i in 140: assert(Live.live_pulse(c,1))
	assert(Live.live_flush(c))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(c))
	DM.finish(c)
	assert(_verify(c,true))
	DM.recover(restored)
	assert(_verify(restored,true))
	var before := _score(restored.cybershoke.personal)
	DM.recover(restored)
	assert(before==_score(restored.cybershoke.personal) and restored.cybershoke.history.size()==1)
	assert(before==_score(c.cybershoke.personal))
	print("PASS: live DM scoring, background cadence, history and recovery")
	quit()
