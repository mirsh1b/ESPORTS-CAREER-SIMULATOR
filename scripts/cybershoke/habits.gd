extends "res://scripts/cybershoke/common.gd"

static func power(p: Dictionary, weapon: String, style: String) -> float:
	return _effective_power(p,weapon,mechanical_strength(p,weapon,style))

static func _personal_choice(p: Dictionary,salt: String,count: int) -> int:
	# Activity.personal_roll multiplies by a multiple of 3; modulo 3 was
	# always zero. Use a seeded RNG for independent three-way choices.
	var rng := _main_choice_rng if OS.get_thread_caller_id()==OS.get_main_thread_id() else RandomNumberGenerator.new()
	rng.seed = (str(p.get("id",""))+"/"+salt).hash()
	return rng.randi_range(0,maxi(0,count-1))

static func _stable_choice(p: Dictionary,kind: int) -> int:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return _personal_choice(p,_STABLE_CHOICE_STEMS[kind],_STABLE_CHOICE_COUNTS[kind])
	var bucket: Dictionary=_stable_choice_memos[kind]
	var id:=str(p.get("id",""))
	var cached:=int(bucket.get(id,-1))
	if cached>=0: return cached
	if bucket.size()>=_DAILY_CHOICE_LIMIT: bucket.clear()
	_main_choice_rng.seed=(id+"/"+str(_STABLE_CHOICE_STEMS[kind])).hash()
	var draw:=_main_choice_rng.randi_range(0,int(_STABLE_CHOICE_COUNTS[kind])-1)
	bucket[id]=draw
	return draw

static func _daily_choice(p: Dictionary,day: int,kind: int) -> int:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return _personal_choice(p,"%s/%d"%[_DAILY_CHOICE_STEMS[kind],day],_DAILY_CHOICE_COUNTS[kind])
	if _daily_choice_day!=day:
		_daily_choice_day=day
		for memo in _daily_choice_memos: memo.clear()
	var bucket: Dictionary=_daily_choice_memos[kind]
	var id:=str(p.get("id",""))
	var cached:=int(bucket.get(id,-1))
	if cached>=0: return cached
	if bucket.size()>=_DAILY_CHOICE_LIMIT: bucket.clear()
	_main_choice_rng.seed=(id+("/%s/%d"%[_DAILY_CHOICE_STEMS[kind],day])).hash()
	var draw:=_main_choice_rng.randi_range(0,int(_DAILY_CHOICE_COUNTS[kind])-1)
	bucket[id]=draw
	return draw

static func tempo(p: Dictionary,weapon: String) -> float:
	var data: Dictionary = p.get("development",{})
	var style := MatchPerf.playing_style(data,str(p.get("preferred_role","RIFLER")))
	return _tempo_from_style(style,weapon)

static func _tempo_from_style(style: String,weapon: String) -> float:
	var minimum := 0.48 if weapon=="AWP" else 0.70
	return clampf(float(CAREER_TEMPO.get(style,1.0))*float(WEAPON_TEMPO.get(weapon,1.0)),minimum,1.40)

static func _window_variation(id: String,stability: float,end: int,samples: Variant=null) -> float:
	# Memos are scoped to this exact seed window (live or idle).
	if samples!=null:
		var cached: Variant = samples.get(id)
		if cached!=null and float(cached[0])==stability: return float(cached[1])
	# Maintain a hot/cold spell for the full 15-minute window. Independent
	# noise every three minutes averaged away almost all consistency effects.
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/dm-form/%d"%[id,floori(float(maxi(0,end-1))/WINDOW)]).hash()
	var shock := variation(rng,stability)
	if samples!=null: samples[id] = [stability,shock]
	return shock

static func _weighted_index(prefix: Array[float],value: float) -> int:
	return clampi(prefix.bsearch(value,false),0,prefix.size()-1)

static func hit_chance(p: float, other: float, population: int = CAPACITY) -> float:
	# Clear encounters reward mechanics; messy encounters are less predictable
	# (spawn timing, existing damage, awkward angles, third-party fights).
	# Even 1v1 DM has uneven spawns. More opponents increase uncertainty.
	return CombatKernel.hit_chance(p,other,population)

static func npc_habit(p: Dictionary,day: int) -> String:
	return _habit_for(p,day,Activity.category(p) in Activity.PRO_KINDS)

static func _habit_for(p: Dictionary,day: int,is_pro: bool) -> String:
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		return Habits.habit(p,day,is_pro)
	if _habit_day!=day:
		_habit_day=day
		for memo in _habit_memos: memo.clear()
	var bucket: Dictionary=_habit_memos[int(is_pro)]
	var id:=str(p.get("id",""))
	var cached: Variant=bucket.get(id)
	if cached is String: return cached
	if bucket.size()>=_DAILY_CHOICE_LIMIT: bucket.clear()
	var chosen:=Habits.habit(p,day,is_pro)
	bucket[id]=chosen
	return chosen

static func npc_weapon(p: Dictionary,day: int = -1,visit_start: int = -1) -> String:
	var training := TrainingPlan.current(p,day)
	if training.get("focus","")=="OPENING": return "AK-47"
	# Only actual, modern admissions rotate. Legacy callers keep their old pick.
	if day>=1 and visit_start>=0:
		return _npc_visit_weapon(p,day,visit_start,str(training.get("focus","")))
	if day>=1 and npc_habit(p,day)=="SNIPER" and Habits.roll(str(p["id"]),"sniper/%d"%day,100)<88: return "AWP"
	var data := Attributes.ensure(p)
	var a: Dictionary = data["attributes"]
	var seed_value := _personal_choice(p,"dm-weapon-v2",100)
	# Most players warm up with a rifle; mechanically strong flickers are
	# more likely to choose AWP, while pistol practice remains occasional.
	var awp_chance := clampi(roundi(18.0+(float(a["reaction"])-float(a["spray"]))*0.6),6,42)
	if seed_value<awp_chance:
		return "AWP"
	if seed_value<awp_chance+16:
		return str(WEAPONS[4+_personal_choice(p,"dm-pistol",3)])
	return str(WEAPONS[_personal_choice(p,"dm-rifle",3)])

# Read-only visit selection: a separate salted roll never advances combat or
# roster RNG. The admitted row stores the weapon; do not call this on refresh.
static func _npc_visit_weapon(p: Dictionary,day: int,visit_start: int,training_focus: String) -> String:
	var id := str(p["id"])
	var role := str(p.get("preferred_role","RIFLER"))
	var life: Variant = p.get("career_life")
	# Match LivingWorld's active contract-role rule: a stale duty on a free agent
	# cannot change their training preference.
	if life is Dictionary and not str(life.get("club","")).is_empty():
		var contracted := str(life.get("club_role",""))
		if contracted in Attributes.ROLES: role = contracted
	var awp_chance := 68
	if role!="AWP":
		var development: Variant = p.get("development")
		var stats: Variant = development.get("attributes") if development is Dictionary else null
		var bias := 0.0
		if stats is Dictionary:
			var reaction: Variant = stats.get("reaction")
			var spray: Variant = stats.get("spray")
			if (reaction is int or reaction is float) and (spray is int or spray is float) and is_finite(float(reaction)) and is_finite(float(spray)):
				bias = clampf(float(reaction),0.0,100.0)-clampf(float(spray),0.0,100.0)
		var habit_bonus := 6 if npc_habit(p,day)=="SNIPER" else 0
		awp_chance = clampi(roundi(14.0+0.45*bias)+habit_bonus,6,39)
	var pistol_chance := (10 if role=="AWP" else 16)+(5 if training_focus=="MECHANICS" else 0)
	var visit := "dm-weapon-visit-v3/%d"%visit_start
	var family := Habits.roll(id,visit+"/family",100)
	if family<awp_chance: return "AWP"
	var first := 4 if family<awp_chance+pistol_chance else 0
	# Each NPC has one soft favourite in each group (2:1:1), not a locked weapon.
	var favourite := Habits.roll(id,"dm-weapon-favourite-v3/%d"%first,3)
	var choice := Habits.roll(id,visit+"/choice",4)
	return str(WEAPONS[first+posmod(favourite+(0 if choice<2 else choice-1),3)])

static func npc_style(p: Dictionary, weapon: String,day: int = -1) -> String:
	var training := TrainingPlan.current(p,day)
	if training.get("focus","")=="OPENING" and "TAP" in _styles_read(weapon): return "TAP"
	if training.get("focus","")=="MECHANICS" or (day>=1 and npc_habit(p,day)=="PERFECTIONIST"):
		var weak: Dictionary = Attributes.ensure(p)["attributes"]
		var choice := "BALANCED"
		var least := 999.0
		for candidate in _styles_read(weapon):
			var value := Attributes.average(weak,_focus_read(weapon,str(candidate)))
			if value<least:
				least=value
				choice=str(candidate)
		return choice
	# A stable personal preference, biased toward the player's strongest skill.
	var a: Dictionary = Attributes.ensure(p)["attributes"]
	var options := _styles_read(weapon)
	var best := "BALANCED"
	var best_value := -1.0
	for candidate in options:
		var value := Attributes.average(a,_focus_read(weapon,str(candidate)))+float(posmod((str(p["id"])+"/dm/"+str(candidate)).hash(),15))-7.0
		if value>best_value:
			best_value = value
			best = str(candidate)
	return best

static func npc_minutes(p: Dictionary,day: int) -> int:
	var ledger: Variant=p.get("dm_practice")
	if not ledger is Dictionary: return 0
	return int(ledger.get("minutes",0)) if int(ledger.get("day",-1))==day else 0

# Same fatigue/strain per three-minute DM step for every physical player.
static func _dm_condition_load(form: Dictionary,minutes: int) -> void:
	var units := float(minutes)/float(STEP)
	form["fatigue"] = minf(100.0,float(form["fatigue"])+0.8*units)
	form["strain"] = minf(60.0,Form.strain(form)+0.08*units)

static func _npc_load(p: Dictionary,weapon: String,style: String,day: int,minutes: int,opponents: int,loads: PackedFloat64Array=PackedFloat64Array(),start: int=-1) -> Dictionary:
	if minutes<=0 or opponents<1:
		return {}
	var before := npc_minutes(p,day)
	var credit := mini(minutes,maxi(0,NPC_DM_LIMIT-before))
	if start>=0 and loads[start+2]!=before: start=-1
	p["dm_practice"] = {"day":day,"minutes":int(loads[start+3]) if start>=0 else mini(NPC_DM_LIMIT,before+minutes)}
	var form := Form.ensure(p)
	if start>=0 and (loads[start]!=form.fatigue or loads[start+1]!=form.strain): start=-1
	var data: Dictionary = Attributes.ensure(p,"",true,true) if credit>0 and opponents>=2 else {}
	var keys := _focus_read(weapon,style)
	var quality := clampf(float(opponents)/10.0,0.65,1.0)
	var remaining := minutes
	var practice_remaining := credit
	var ledger: Variant=Attributes.progress_state(data,day) if not data.is_empty() else null
	if start>=0 and minutes==15 and credit==15 and STEP==3 and ledger!=null and Attributes.Growth.try_dm_window(p,data,keys,quality,ledger,form,loads,start):
		remaining=0
	while remaining>0:
		var step := mini(STEP,remaining)
		if start>=0:
			form.fatigue=loads[start+4]
			form.strain=loads[start+5]
			start+=2
		else: _dm_condition_load(form,step)
		if practice_remaining>0 and not data.is_empty():
			var trained := mini(step,practice_remaining)
			Attributes.practice_dm_credit_deferred(p,data,keys,quality,day,float(trained)/float(STEP),ledger)
			practice_remaining-=trained
		remaining-=step
	# Publish the deferred ensure sample even if the daily budget was spent.
	if not data.is_empty(): Attributes.record_history(p)
	if credit>0 and opponents>=2:
		TrainingPlan.practice(p,day,credit,true)
	return form

static func _row_profile(c: Dictionary,r: Dictionary) -> Dictionary:
	if str(r["id"])=="you":
		return c
	var slot := int(r.get("slot",-1))
	var players: Array = c.get("faceit_players",_EMPTY_ROWS)
	if slot>=0 and slot<players.size() and str(players[slot].get("id",""))==str(r["id"]):
		return players[slot]
	return World.profile(c,str(r["id"]))

static func _refresh_power(p: Dictionary,r: Dictionary,normalized_form: Variant = null,normalized_data: Variant=null) -> float:
	# All values belong to the same synchronous combat slice. Normalize once,
	# reuse the live attributes only until this function returns (never cache
	# across combat, practice, recovery or a career-day boundary).
	var weapon := str(r["weapon"])
	var style := str(r["style"])
	var data: Dictionary=normalized_data if normalized_data!=null and is_same(p.get("development"),normalized_data) else Attributes.ensure(p)
	var attrs: Dictionary = data["attributes"]
	var mechanics := _mechanics_from_attributes(attrs,weapon,style)
	var form: Dictionary = normalized_form if normalized_form is Dictionary and not normalized_form.is_empty() and is_same(p.get("condition"),normalized_form) else Form.ensure(p)
	var fatigue:=float(form["fatigue"])
	var playing_style := MatchPerf.playing_style(data,str(p.get("preferred_role","RIFLER")))
	r["power"] = _power_from_form(weapon,mechanics,form)
	r["mechanics"] = mechanics
	r["club"] = TrainingPlan.club(p) if str(r["id"])!="you" else ""
	r["hs_rate"] = _headshot_from_attributes(attrs,weapon,style,fatigue)
	r["consistency"] = clampf(float(data.get("consistency",60.0)),0.0,100.0)
	r["tempo"] = _tempo_from_style(playing_style,weapon)
	r["playing_style"] = playing_style
	r["specialist"] = false # Ignore the legacy marker on every refresh.
	r["elo"] = int(p.get("elo",r["elo"]))
	r["slot"] = int(p.get("population_slot",-1))
	if str(r["id"])!="you":
		r["pro"] = Activity.category(p) in Activity.PRO_KINDS
	return fatigue

static func mechanical_strength(p: Dictionary,weapon: String,style: String) -> float:
	return _mechanics_from_attributes(Attributes.ensure(p)["attributes"],weapon,style)

static func _mechanics_from_attributes(attrs: Dictionary,weapon: String,style: String) -> float:
	var by_style: Dictionary = _mechanics_weights.get(weapon,EMPTY_RECORD)
	var weights: Dictionary = by_style.get(style,EMPTY_RECORD)
	# Unknown legacy loadouts retain the original fallback normalization.
	if weights.is_empty(): weights=skill_weights(weapon,style)
	var total := 0.0
	for key in weights: total += float(attrs[key])*float(weights[key])
	return clampf(total,0.0,100.0)

static func row(p: Dictionary, weapon: String, style: String = "BALANCED", normalized_data: Variant = null) -> Dictionary:
	# Admission may pass the development just normalized by style selection.
	# Keep the original calls and their order for migrations and standalone rows.
	var reuse := normalized_data is Dictionary and is_same(p.get("development"),normalized_data)
	var data: Dictionary=normalized_data if reuse else Attributes.ensure(p)
	var mechanics := _mechanics_from_attributes(data["attributes"],weapon,style)
	var form := Form.ensure(p)
	var strength := _power_from_form(weapon,mechanics,form)
	if not reuse and not Attributes.Age.can_reuse_normalized_npc(p,data):
		data=Attributes.ensure(p)
	var attrs: Dictionary=data["attributes"]
	var hs_rate := _headshot_from_attributes(attrs,weapon,style,float(form["fatigue"]))
	return {"id": str(p["id"]), "slot": int(p.get("population_slot",-1)), "name": str(p.get("name",p["id"])), "elo": int(p.get("elo",650)), "pro": Activity.category(p) in Activity.PRO_KINDS, "weapon": weapon, "style": style, "power": strength, "mechanics":mechanics,"club":TrainingPlan.club(p) if str(p["id"])!="you" else "", "hs_rate": hs_rate,"consistency":clampf(float(data.get("consistency",60.0)),0.0,100.0),"tempo":tempo(p,weapon),"playing_style":MatchPerf.playing_style(data,str(p.get("preferred_role","RIFLER"))),"specialist":false,"k":0,"d":0,"hs":0,"sample_k":0,"sample_d":0,"sample_hs":0,"sample_minutes":0}
