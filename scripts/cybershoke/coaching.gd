extends "res://scripts/cybershoke/common.gd"

const HabitsModule = preload("res://scripts/cybershoke/habits.gd")
const Lobby = preload("res://scripts/cybershoke/lobby.gd")
const Records = preload("res://scripts/cybershoke/records.gd")
const Roster = preload("res://scripts/cybershoke/roster.gd")

# Retain valid NPC rows and their scores. A reload ends the user's live
# connection exactly once; it never simulates offline time or credits XP again.
static func recover(c: Dictionary) -> void:
	var s := Records.state(c)
	for i in range(MAPS.size()):
		if not s["servers"][i] is Dictionary or not s["servers"][i].get("rows") is Array:
			s["servers"][i] = empty_server()
	if not s["session"].is_empty():
		var active: Dictionary = s["session"]
		var index := int(active.get("server",-1))
		if index>=0 and index<MAPS.size() and (int(active.get("minutes",0))>0 or int(active.get("elapsed_ticks",0))>0):
			# Recover only completed training steps, never simulate offline time.
			for key in ["gain","encounters","weapon_stats"]:
				if not active.get(key) is Dictionary:
					active[key] = {}
			finish(c)
		else:
			DMRoute.stop(active)
			s["session"] = {}
	var now := stamp(c)
	CareerDM.sync_awards(c,s,floori(float(now)/1440.0)+1)
	var valid_bucket := floori(float(now)/WINDOW)
	var known := {}
	for p in c.get("faceit_players",[]):
		if p is Dictionary:
			known[str(p.get("id",""))] = p
	var used := {}
	for i in range(MAPS.size()):
		var server = s["servers"][i]
		if not server is Dictionary or not server.get("rows") is Array:
			s["servers"][i] = empty_server()
			continue
		var rows := []
		for old in server["rows"]:
			if not old is Dictionary:
				continue
			var id := str(old.get("id",""))
			if id=="you" or used.has(id) or not known.has(id) or rows.size()>=CAPACITY:
				continue
			var p: Dictionary = known[id]
			if p.get("retired",false) or p.has("retired_day") or c.get("npc_generations",{}).get("retired",{}).has(id):
				continue
			var weapon := str(old.get("weapon","AK-47"))
			if weapon not in WEAPONS:
				weapon = "AK-47"
			var style := str(old.get("style","BALANCED"))
			if style not in _styles_read(weapon):
				style = "BALANCED"
			var clean := HabitsModule.row(p,weapon,style)
			if old.has("departure_bucket"):
				clean["departure_bucket"] = clampi(int(old["departure_bucket"]),valid_bucket,valid_bucket+6)
			if old.get("rhythm") is Dictionary:
				clean["rhythm"] = old["rhythm"].duplicate(true)
			if str(old.get("camp",""))==str(clean.get("club","")):
				clean["camp"]=str(old.get("camp",""))
			if str(old.get("training_focus","")) in ["OPENING","MECHANICS"]:
				clean["training_focus"]=str(old["training_focus"])
			if str(old.get("habit","")) in Habits.KINDS+["PRO_WARMUP"]:
				clean["habit"]=str(old["habit"])
			for key in ["death_streak","worst_streak"]:
				clean[key]=clampi(int(old.get(key,0)),0,10000)
			clean["record_extension"]=bool(old.get("record_extension",false))
			clean["record_pressure_until"]=clampi(int(old.get("record_pressure_until",0)),0,now+WINDOW)
			if old.has("joined_at"):
				clean["joined_at"] = clampi(int(old["joined_at"]),maxi(0,now-NPC_DM_LIMIT),now)
			for key in ["k","d","hs","sample_k","sample_d","sample_hs","sample_minutes"]:
				clean[key] = maxi(0,int(old.get(key,0)))
			clean["hs"] = mini(clean["hs"],clean["k"])
			clean["sample_hs"] = mini(clean["sample_hs"],clean["sample_k"])
			clean["sample_density"] = clampi(int(old.get("sample_density",0)),0,int(clean["sample_minutes"])*CAPACITY)
			clean["sample_opposition"] = clampf(float(old.get("sample_opposition",0.0)),0.0,float(clean["sample_minutes"])*100.0)
			# Reload ends a live arena. Never finish its partial sample in
			# background combat, even if the session itself was incomplete.
			if bool(old.get("sample_arena",false)):
				clean.erase("record_pressure_until")
				_reset_sample(clean)
			elif int(clean["sample_minutes"])>=WINDOW or int(s["bucket"])!=valid_bucket:
				_reset_sample(clean)
			rows.append(clean)
			used[id] = true
		server["rows"] = rows
		# No offline accrual, including legacy saves with a stale last timestamp.
		server["last"] = clampi(int(server.get("last",now)),maxi(0,now-WINDOW),now) if int(s["bucket"])==valid_bucket else now
	if int(s["bucket"])!=valid_bucket:
		s["bucket"] = -1
		s["roster_until"] = -1
	# UI wait loops are transient; cancellation cannot keep a phantom reservation.
	s["queue_server"] = -1
	Roster._reindex(s)
	Records._prune_records(s,int(c.get("day",1)))
	if s.get("arena_records") is Dictionary:
		Records._prune_records(Records.record_book(s,true),int(c.get("day",1)))

static func train_step(c: Dictionary) -> bool:
	var s := Records.state(c)
	var active: Dictionary = s["session"]
	if active.is_empty() or active.has("live_ticks") or not Lobby.reason(c).is_empty():
		return false
	var server: Dictionary = s["servers"][int(active["server"])]
	var opponents: int = server["rows"].size()-1
	Calendar.add_energy(c,-1)
	active["energy"] = int(active["energy"])+1
	active["minutes"] = int(active["minutes"])+STEP
	if opponents>=2:
		active["combat_minutes"] = int(active.get("combat_minutes",0))+STEP
		if active["weapon"]=="AK-47" and active["style"]=="TAP":
			active["opening_drill_minutes"] = int(active.get("opening_drill_minutes",0))+STEP
	var by_weapon: Dictionary = active.get("weapon_stats",{})
	var weapon := str(active["weapon"])
	var weapon_stat: Dictionary = by_weapon.get(weapon,{"k":0,"d":0,"hs":0,"minutes":0})
	weapon_stat["minutes"] = int(weapon_stat["minutes"])+STEP
	by_weapon[weapon] = weapon_stat
	active["weapon_stats"] = by_weapon
	var form := Form.ensure(c)
	HabitsModule._dm_condition_load(form,STEP)
	if opponents>=2:
		var gains := Attributes.practice_dm(c,_focus_read(str(active["weapon"]),str(active["style"])),clampf(float(opponents)/10.0,0.65,1.0))
		for key in gains:
			active["gain"][key] = float(active["gain"].get(key,0.0))+float(gains[key])
	for p in server["rows"]:
		if p["id"]=="you":
			p["power"] = HabitsModule.power(c,str(active["weapon"]),str(active["style"]))
	return true

# Live K/D is deliberately faster than the career clock. Subtract only
# counters tagged during this visit, never pre-existing NPC or legacy scores.
static func _settle_arena_score(row: Dictionary,session: Dictionary = {}) -> void:
	var extra: Variant = row.get("arena_extra")
	if not extra is Array or extra.size()!=3: return
	row.erase("arena_extra")
	var fields := ["k","d","hs"]
	for i in 3:
		var key: String = fields[i]
		var amount := CareerDM._whole(extra[i])
		if amount<0 or amount>int(row.get(key,0)): return
	if not session.is_empty() and not session.has("arena_score"):
		session["arena_score"] = [session.k,session.d,session.hs]
	for i in 3:
		var key: String = fields[i]
		row[key] = int(row[key])-int(extra[i])
		if not session.is_empty(): session[key] = int(session[key])-int(extra[i])

static func finish(c: Dictionary) -> Dictionary:
	var s := Records.state(c)
	var active: Dictionary = s["session"]
	if active.is_empty():
		return {}
	if _live and _live.matches(active):
		_live.flush_pending.call(c)
		_live = null
	DMRoute.stop(active)
	if active.has("live_ticks"):
		for split in active.get("weapon_stats",{}).values():
			if split is Dictionary: _settle_arena_score(split,active)
		active["elapsed_seconds"] = float(active.get("elapsed_ticks",0))/float(Trail.HZ)
		for key in ["live_ticks","spent","queued_setup"]: active.erase(key)
	var index := int(active.get("server",-1))
	if index>=0 and index<MAPS.size():
		var rows: Array = s["servers"][index]["rows"]
		for i in range(rows.size()-1,-1,-1):
			if not rows[i] is Dictionary or str(rows[i].get("id",""))=="you":
				rows.remove_at(i)
			else:
				_settle_arena_score(rows[i])
				Records._set_record_pace(rows[i],false)
	if int(active.get("minutes",0))>0 or int(active.get("elapsed_ticks",0))>0:
		active["map"] = Maps.history_label(active)
		Progress.record_session(s,active,int(c.get("day",1)))
		_update_personal(s,active)
		DuelStats.finish(s,active)
		# Aggregate analytics are persisted once, not copied into every history row.
		for key in ["rival_pairs","rival_names","opponent_types","classified_duels","analytics_since","opponent_analysis_months","analytics_monthly_since"]: active.erase(key)
		if int(active.get("minutes",0))>0:
			Form.record_dm_warmup(c,int(active.get("minutes",0)),int(active.get("combat_minutes",0)))
			_credit_program(c,active)
		if int(active.get("minutes",0))>=15:
			Rules.record_dm_encounters(c,active.get("encounters",{}))
		if active.has("dm_report"):
			SessionReport.seal(active,c,Form.RoundV4.warmup_bonus(c.get("condition",{}),Form.dm_clock(c)),Attributes.DAILY_PRACTICE_LIMIT)
		s["last_session"] = active.duplicate(true)
		s["history"].push_front(active.duplicate(true))
		while s["history"].size()>20:
			s["history"].pop_back()
		var length := "%d мин"%int(active.get("minutes",0))
		if active.has("elapsed_seconds"):
			length = "%d:%02d"%[int(active.minutes),int(active.elapsed_seconds)%60]
			var tenth := int(active.get("elapsed_ticks",0))%Trail.HZ
			if tenth>0: length += ","+str(tenth)
		Calendar.record(c,"DEATHMATCH",str(active.get("start","")),"%s · %d/%d"%[length,int(active.get("k",0)),int(active.get("d",0))])
	s["session"] = {}
	Roster._reindex(s)
	return active

# Lifetime totals are exact for new sessions. Older saves can recover only
# the most recent sessions they actually retained, never invent missing history.
static func opponent_analysis(c: Dictionary,period_key: String = "ALL") -> Dictionary:
	return DuelStats.period(Records.state(c),period_key)

static func opponent_analysis_months(c: Dictionary) -> Array:
	return DuelStats.month_keys(Records.state(c))

static func rivalries(c: Dictionary) -> Dictionary:
	return Records.state(c).get("rivalries",{})

static func personal(c: Dictionary) -> Dictionary:
	var s := Records.state(c)
	if not s.get("personal") is Dictionary:
		s["personal"] = {"sessions":0,"minutes":0,"k":0,"d":0,"hs":0,"energy":0,"gain":{}}
		for session in Schema.dictionary_rows(s["history"]):
			_update_personal(s,session)
	return s["personal"]

static func _update_personal(s: Dictionary,session: Dictionary) -> void:
	if not s.get("personal") is Dictionary:
		s["personal"] = {"sessions":0,"minutes":0,"k":0,"d":0,"hs":0,"energy":0,"gain":{}}
		for old in Schema.dictionary_rows(s["history"]):
			_update_personal(s,old)
	var total: Dictionary = s["personal"]
	total["sessions"] = int(total.get("sessions",0))+1
	SessionClock.account(total,session)
	if session.has("elapsed_ticks"):
		total["live_elapsed_ticks"] = int(total.get("live_elapsed_ticks",0))+int(session.elapsed_ticks)
	for key in ["minutes","k","d","hs","energy"]:
		total[key] = int(total.get(key,0))+int(session.get(key,0))
	for key in session.get("gain",{}):
		total["gain"][key] = float(total["gain"].get(key,0.0))+float(session["gain"][key])

# Exact loadout splits are only available for newly recorded sessions.
# Legacy sessions retain their aggregate scoreboard; don't invent a split.
static func weapon_history(c: Dictionary) -> Dictionary:
	var totals := {}
	for session in Schema.dictionary_rows(Records.state(c)["history"]):
		if not session.get("weapon_stats") is Dictionary:
			continue
		for weapon in session["weapon_stats"]:
			if not session["weapon_stats"][weapon] is Dictionary:
				continue
			var stat: Dictionary = totals.get(weapon,{"k":0,"d":0,"hs":0,"minutes":0})
			var row_stat: Dictionary = session["weapon_stats"][weapon]
			for key in ["k","d","hs","minutes"]:
				stat[key] = int(stat[key])+int(row_stat.get(key,0))
			SessionClock.account_split(stat,session,row_stat)
			totals[weapon] = stat
	return totals

static func _window_totals(rows: Array) -> Dictionary:
	return Comparison.totals(rows,WINDOW)

static func comparison(c: Dictionary,id: String,arena: bool = false) -> Dictionary:
	var samples: Dictionary = Records.record_book(Records.state(c),arena)["comparison_samples"]
	return Comparison.compare(samples,id,int(c.get("day",1)),WEAPONS,WINDOW)

# Coaching is opt-in and based only on analyzed FACEIT round ledgers.
# One program: three short first-shot drills, then reviewed real matches.
static func start_program(c: Dictionary,report: Dictionary) -> bool:
	var s := Records.state(c)
	var previous: Dictionary = s["program"]
	if not previous.is_empty() and str(previous.get("status","")) in ["TRAINING","REVIEW"]:
		return true
	var match_number := int(c.get("matches",0))
	if not previous.is_empty() and int(previous.get("match",-1))>=match_number:
		return false
	var suggested := false
	for rec in report.get("recommendations",[]):
		if rec is Dictionary and rec.get("reason","")=="opening_loss":
			suggested = true
	if not suggested or int(report.get("valid",0))<12:
		return false
	var metrics: Dictionary = report.get("metrics",{})
	var wins := int(metrics.get("opening_win",0))
	var losses := int(metrics.get("opening_loss",0))
	if wins+losses<4:
		return false
	s["program"] = {"status":"TRAINING","match":match_number,"start_day":int(c.get("day",1)),"sessions":0,"last_session_day":-1,"baseline_w":wins,"baseline_l":losses,"review_matches":0,"review_w":0,"review_l":0}
	return true

static func _credit_program(c: Dictionary,active: Dictionary) -> void:
	var p: Dictionary = Records.state(c)["program"]
	if p.get("status","")!="TRAINING":
		return
	var day := int(c.get("day",1))
	# One decision per settled visit. Old history and completed programs are not re-scored.
	var result := "CREDITED"
	if day==int(p.get("last_session_day",-1)):
		result = "ALREADY"
	elif int(active.get("minutes",0))>OPENING_MAX:
		result = "LONG"
	elif int(active.get("opening_drill_minutes",0))<OPENING_REQUIRED:
		result = "SHORT"
	else:
		p["sessions"] = mini(OPENING_DAYS,int(p.get("sessions",0))+1)
		p["last_session_day"] = day
		if int(p["sessions"])>=OPENING_DAYS:
			p["status"] = "REVIEW"
	active["opening_result"] = {
		"state":result,"day":day,"days":int(p.get("sessions",0)),
		"goal":OPENING_DAYS,"required":OPENING_REQUIRED,"limit":OPENING_MAX
	}

static func review_program(c: Dictionary,report: Dictionary) -> void:
	var p: Dictionary = Records.state(c)["program"]
	var number := int(c.get("matches",0))
	if p.get("status","")!="REVIEW" or int(report.get("valid",0))<12 or int(p.get("last_review_match",-1))>=number:
		return
	if int(report.get("valid",0))*5<int(report.get("total",0))*4:
		return
	var m: Dictionary = report.get("metrics",{})
	p["last_review_match"] = number
	p["review_matches"] = int(p.get("review_matches",0))+1
	p["review_w"] = int(p.get("review_w",0))+int(m.get("opening_win",0))
	p["review_l"] = int(p.get("review_l",0))+int(m.get("opening_loss",0))
	if int(p["review_matches"])>=3 and int(p["review_w"])+int(p["review_l"])>=12:
		p["status"] = "COMPLETE"
