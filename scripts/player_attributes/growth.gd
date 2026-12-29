extends "res://scripts/player_attributes/common.gd"

const Age = preload("res://scripts/player_attributes/age.gd")
const SimBatch = preload("res://scripts/simulation_batches.gd")

static func practice_limit(player: bool) -> float:
	return DAILY_PRACTICE_LIMIT if player else NPC_DAILY_PRACTICE_LIMIT

static func _full_quality(player: bool) -> float:
	return FULL_QUALITY_BUDGET if player else NPC_FULL_QUALITY_BUDGET

# Shared physical-player learning ledger. Alternate accounts use their owner's ledger.
static func progress_state(data: Dictionary, activity_day: int = -2147483648) -> Dictionary:
	var day := int(data["age_day"]) if activity_day == -2147483648 else activity_day
	var ledger: Dictionary = data.get("practice_v2", {}) if data.get("practice_v2", {}) is Dictionary else {}
	if not _finite_number(ledger.get("day")):
		ledger["day"] = day
	if not _finite_number(ledger.get("used")):
		ledger["used"] = 0.0
	if not _finite_number(ledger.get("match_overflow")):
		ledger["match_overflow"] = 0.0
	for key in ["sources", "counts", "last"]:
		if not ledger.get(key) is Dictionary:
			ledger[key] = {}
	if int(ledger["day"]) != day:
		ledger["day"] = day
		ledger["used"] = 0.0
		ledger["match_overflow"] = 0.0
	ledger["used"] = clampf(float(ledger["used"]), 0.0, practice_limit(data["is_player"]))
	ledger["match_overflow"] = clampf(float(ledger["match_overflow"]),0.0,MATCH_OVERFLOW_LIMIT)
	for key in ["sources","counts"]:
		var bucket: Dictionary = ledger[key]
		for source in bucket.keys():
			if not SOURCE_UNITS.has(source) or not _finite_number(bucket[source]):
				bucket.erase(source)
			else:
				bucket[source] = maxf(0.0,float(bucket[source]))
	var last: Dictionary = ledger["last"]
	if not last.is_empty() and (not SOURCE_UNITS.has(last.get("source","")) or not _finite_number(last.get("gain")) or not _finite_number(last.get("units")) or not _finite_number(last.get("quality")) or not last.get("attributes") is Dictionary):
		ledger["last"] = {}
	data["practice_v2"] = ledger
	return ledger

# Reading the clock must not reset the player's ledger during a day transition.
static func practice_used_on(profile: Dictionary, day: int) -> float:
	var data: Variant = profile.get("development")
	var ledger: Variant = data.get("practice_v2") if data is Dictionary else null
	if ledger is Dictionary and ledger.get("day")==day and _finite_number(ledger.get("used")):
		return clampf(float(ledger["used"]),0.0,practice_limit(data.get("is_player",true)))
	return 0.0

static func remaining_practice(profile: Dictionary) -> float:
	var data := Age.ensure(profile)
	return maxf(0.0, practice_limit(data["is_player"]) - float(progress_state(data)["used"]))

static func practice_quality(profile: Dictionary) -> float:
	var condition: Dictionary = profile.get("condition", {}) if profile.get("condition", {}) is Dictionary else {}
	var value = condition.get("fatigue",0.0)
	return (_fatigue_quality(float(value)) if _finite_number(value) else 1.0) * Injuries.practice_factor(condition)

static func _fatigue_quality(fatigue: float) -> float:
	return clampf(1.0 - 0.006 * fatigue, 0.60, 1.0)

# Instantaneous rate for the meter. Physical fatigue and injuries are separate.
static func practice_rate(used: float, player: bool = true) -> float:
	var full := _full_quality(player)
	var t := clampf((used-full)/(practice_limit(player)-full),0.0,1.0)
	return 1.0 - (1.0-LATE_SESSION_FACTOR)*t*t*(3.0-2.0*t)

# Integral of the smoothstep penalty. Splitting a session into shorter
# intervals must award the same credit, even when crossing the yellow line.
static func _load_penalty(used: float, full: float, span: float) -> float:
	var t := clampf((used-full)/span,0.0,1.0)
	return (1.0-LATE_SESSION_FACTOR)*span*t*t*t*(1.0-0.5*t)

static func practice_credit(used: float, accepted: float, player: bool = true) -> float:
	var full := _full_quality(player)
	if used+accepted<=full: return accepted
	var span := practice_limit(player)-full
	return accepted-(_load_penalty(used+accepted,full,span)-_load_penalty(used,full,span))

# Only uninterrupted 5 x 3 minute windows. At the
# daily thresholds, or after decline starts (a changing total age budget),
# the caller retains the individual ledger/peak checks. No writes on failure.
static func try_dm_window(profile: Dictionary,data: Dictionary,keys: Array,intensity: float,ledger: Dictionary,form: Dictionary,loads: PackedFloat64Array,start: int) -> bool:
	if not native_growth_enabled or not SimBatch.enabled or not SimBatch.world or not SimBatch.clock_batches: return false
	if float(data.age_exact)>AgeModel.decline_start(data) or not data.get("attribute_caps") is Dictionary: return false
	var raw: float=SOURCE_UNITS.DEATHMATCH
	var used:=float(ledger.used)
	var player: bool=data["is_player"]
	var full:=_full_quality(player)
	var limit:=full if used<full else practice_limit(player)
	if limit-used<5.0*raw: return false
	var ordered:=MECHANICS+MENTAL
	var mask:=0
	for key in keys:
		var i:=ordered.find(key)
		if i>=0: mask|=1<<i
	var cap:=Age.age_ceiling(data)
	var learning:=prospect_growth(profile,int(ledger.day))
	var params:=PackedFloat64Array([MAX_OVR,learning,PLAYER_GROWTH_MULTIPLIER,cap,mask])
	var injury:=Injuries.practice_factor(form)
	for step in 5:
		if limit-used<raw: return false
		params.append(practice_credit(used,raw,player))
		params.append(_fatigue_quality(loads[start+4+2*step])*injury*clampf(intensity,0.65,1.15))
		used+=raw
	var pairs:=SimBatch.run([data.attributes,data.attribute_caps,params],[SimBatch.DM_GROWTH])
	if pairs.size()!=20: return false
	# All ten attributes are monotone in this path. The peak and its first
	# age are identical after the last step, since age and capacity are fixed.
	for i in ordered.size():
		if pairs[2*i]>=0.0: data.attributes[ordered[i]]=pairs[2*i]
	form.fatigue=loads[start+12]
	form.strain=loads[start+13]
	ledger.used=used
	var units:=float(ledger.sources.get("DEATHMATCH",0.0))
	var count:=int(ledger.counts.get("DEATHMATCH",0))
	for step in 5:
		var credit:=params[5+2*step]
		units+=credit
		count=int(float(count))+1
		data.training_units=float(data.training_units)+credit
	ledger.sources.DEATHMATCH=units
	ledger.counts.DEATHMATCH=count
	var job:={"data":data,"source":"DEATHMATCH","keys":keys,"broad":0.0,"cap":cap,
		"learning":learning,"credit":params[-2],"quality":params[-1],"ledger":ledger,"age_budget":INF}
	_finish_growth(profile,job,pairs,true,0)
	return true

static func _native_growth_values(data: Dictionary, keys: Array, broad: float, cap: float, learning: float, credit: float, quality: float) -> PackedFloat64Array:
	if not native_growth_enabled: return PackedFloat64Array()
	var ordered := MECHANICS + MENTAL
	var mask := 0
	for key in keys:
		var index := ordered.find(key)
		if index>=0: mask |= 1<<index
	var caps: Dictionary = data.get("attribute_caps",{}) if data.get("attribute_caps",{}) is Dictionary else {}
	var values = ClassDB.class_call_static(&"NRNativeCoreV1",&"grow_attributes",data["attributes"],caps,PackedFloat64Array([MAX_OVR,learning,credit,quality,PLAYER_GROWTH_MULTIPLIER,cap,broad,mask]))
	if not values is PackedFloat64Array or values.size()!=20: return PackedFloat64Array()
	return values

static func _begin_growth(profile: Dictionary, data: Dictionary, source: String, keys: Array, broad: float, intensity: float = 1.0, activity_day: int = -2147483648, unit_scale: float = 1.0,dm_ledger: Variant=null) -> Dictionary:
	var ledger: Dictionary=dm_ledger if dm_ledger!=null else progress_state(data,activity_day)
	var used := float(ledger["used"])
	var raw := float(SOURCE_UNITS.get(source, 0.0))*maxf(0.0,unit_scale)
	var player: bool=data["is_player"]
	var limit := practice_limit(player)
	var accepted := minf(raw, maxf(0.0, limit - used))
	var credit := practice_credit(used,accepted,player)
	ledger["used"] = minf(limit, used + accepted)
	# Only full matches may learn beyond the normal daily budget. Each 0.8
	# additional load grants less credit; the finite reserve prevents farming.
	if source in MATCH_SOURCES:
		var overflow := float(ledger["match_overflow"])
		var extra := minf(raw-accepted,maxf(0.0,MATCH_OVERFLOW_LIMIT-overflow))
		var end := overflow + extra
		for band in range(MATCH_OVERFLOW_RATES.size()):
			var segment := maxf(0.0,minf(end,float(band+1)*0.8)-maxf(overflow,float(band)*0.8))
			credit += segment * float(MATCH_OVERFLOW_RATES[band])
		ledger["match_overflow"] = end
	# Count every played map, even if a saturated daily reserve grants no further growth.
	if source in MATCH_SOURCES:
		ledger["counts"][source] = int(ledger["counts"].get(source, 0)) + 1
	if credit <= 0.00001:
		ledger["last"] = {"source":source,"units":0.0,"gain":0.0,"quality":0.0,"attributes":{}}
		return {}
	ledger["sources"][source] = float(ledger["sources"].get(source, 0.0)) + credit
	if source not in MATCH_SOURCES:
		ledger["counts"][source] = int(ledger["counts"].get(source, 0)) + 1
	data["training_units"] = float(data["training_units"]) + credit
	if source in ["FOCUS", "ROLE"]:
		data["training_sessions"] = int(data["training_sessions"]) + 1
	var quality := practice_quality(profile) * clampf(intensity, 0.65, 1.15)
	var cap := Age.age_ceiling(data)
	var age_budget := AgeModel.growth_budget(data,MECHANICS+MENTAL)
	var learning := prospect_growth(profile,int(ledger["day"]))
	return {"data":data,"source":source,"keys":keys,"broad":broad,"cap":cap,"learning":learning,"credit":credit,"quality":quality,"ledger":ledger,"age_budget":age_budget}

static func _finish_growth(profile: Dictionary,job: Dictionary,native: PackedFloat64Array, defer_history: bool = false, batch_offset: int = -1) -> float:
	if job.is_empty(): return 0.0
	var data: Dictionary=job["data"]
	var ledger: Dictionary=job["ledger"]
	var source: String=job["source"]
	var keys: Array=job["keys"]
	var broad:=float(job["broad"])
	var cap:=float(job["cap"])
	var learning:=float(job["learning"])
	var credit:=float(job["credit"])
	var quality:=float(job["quality"])
	var age_budget:=float(job["age_budget"])
	var attrs: Dictionary=data["attributes"]
	var gains: Dictionary={}
	var total:=0.0
	if not native.is_empty():
		var ordered := MECHANICS + MENTAL
		var start:=maxi(0,batch_offset)
		for i in range(ordered.size()):
			var offset:=start+i*2
			if native[offset]<0.0: continue
			var key: String = ordered[i]
			var old := float(attrs[key])
			# Both batch producers validate all pairs against the exact
			# ceilings. Keep the scalar clamp for any changed input.
			var value:=native[offset+1]
			if batch_offset<0 or native[offset]!=old:
				value=clampf(value,old,maxf(old,minf(attribute_limit(data,key),cap)))
			attrs[key]=value
			if value>old:
				gains[key]=value-old
				total+=value-old
	else:
		for key in MECHANICS + MENTAL:
			var weight := 1.0 if key in keys else broad
			if weight <= 0.0:
				continue
			var old := float(attrs[key])
			var ceiling := minf(attribute_limit(data, str(key)), cap)
			var speed := 0.27 * pow(clampf((MAX_OVR - old) / 65.0, 0.0, 1.0), 0.75) + 0.015
			speed *= learning
			var value := _bounded_growth(old,old+speed*credit*weight*quality*PLAYER_GROWTH_MULTIPLIER,ceiling)
			attrs[key] = value
			if value > old:
				gains[key] = value - old
				total += value - old
	# Limit actual total skill gain, not only individual training ceilings.
	# Shared postprocessing covers both native and GDScript growth.
	if total>age_budget:
		var ratio := age_budget/total
		total=0.0
		for key in gains.keys():
			var gain := float(gains[key])
			var allowed := floorf(gain*ratio*1000.0)/1000.0
			var previous := float(attrs[key])-gain
			attrs[key]=maxf(previous,previous+allowed)
			if allowed>0.0: gains[key]=allowed
			else: gains.erase(key)
			total+=allowed
	ledger["last"] = {"source":source,"units":credit,"gain":total / 10.0,"quality":quality,"attributes":gains}
	profile["skill"] = Age._record_peak(data)
	# Match practice writes this same day after applying map knowledge.
	# Atomic background DM windows also publish once after the last step.
	if not defer_history and source not in MATCH_SOURCES:
		Age.record_history(profile)
	return credit

static func _player_growth(profile: Dictionary, data: Dictionary, source: String, keys: Array, broad: float, intensity: float = 1.0, activity_day: int = -2147483648, unit_scale: float = 1.0, defer_history: bool = false,dm_ledger: Variant=null) -> float:
	var job:=_begin_growth(profile,data,source,keys,broad,intensity,activity_day,unit_scale,dm_ledger)
	if job.is_empty(): return 0.0
	return _finish_growth(profile,job,_native_growth_values(data,keys,broad,float(job["cap"]),float(job["learning"]),float(job["credit"]),float(job["quality"])),defer_history)

# Only detached, mutually independent NPC profiles may enter this routine.
# Preparation and publication still use the original ledger/age cap methods.
static func train_npc_batch(profiles: Array,roles: Array,intensities: Array,day: int) -> PackedFloat64Array:
	var credits:=PackedFloat64Array()
	credits.resize(profiles.size())
	if profiles.size()!=roles.size() or profiles.size()!=intensities.size(): return PackedFloat64Array()
	var jobs: Array=[]
	var datas: Array=[]
	var slots: Array[int]=[]
	for i in range(profiles.size()):
		var data:=Age.ensure(profiles[i])
		datas.append(data)
		var job:=_begin_growth(profiles[i],data,"ROLE",ROLE_KEYS.get(roles[i],MENTAL),0.0,float(intensities[i]),day,30.0/90.0)
		if not job.is_empty():
			jobs.append(job)
			slots.append(i)
	var n:=jobs.size()
	var values:=_growth_packet(jobs) if OS.get_environment("NR_ENABLE_NATIVE_BATCH_TRAINING")=="1" else PackedFloat64Array()
	for i in range(n):
		var slot:=slots[i]
		var profile: Dictionary=profiles[slot]
		var job: Dictionary=jobs[i]
		var data: Dictionary=job["data"]
		var native:=values.slice(i*20,i*20+20) if not values.is_empty() else _native_growth_values(data,job["keys"],float(job["broad"]),float(job["cap"]),float(job["learning"]),float(job["credit"]),float(job["quality"]))
		credits[slot]=_finish_growth(profile,job,native)
		if credits[slot]>0.0 and data.has("prospect_rust"): _recover_prospect_rust(profile,data,practice_quality(profile))
	for i in range(profiles.size()): profiles[i]["skill"]=overall(datas[i])
	return credits

# Shared CPU packet. Validate the entire reply before any attribute is applied.
static func _growth_packet(jobs: Array) -> PackedFloat64Array:
	var values:=PackedFloat64Array()
	var n:=jobs.size()
	if n>0 and native_growth_enabled:
		var ordered:=MECHANICS+MENTAL
		var packet:=PackedFloat64Array()
		packet.resize(n*28)
		for i in range(n):
			var job: Dictionary=jobs[i]
			var data: Dictionary=job["data"]
			var mask:=0
			for key in job["keys"]:
				var index:=ordered.find(key)
				if index>=0: mask|=1<<index
			var params: Array=[MAX_OVR,job["learning"],job["credit"],job["quality"],PLAYER_GROWTH_MULTIPLIER,job["cap"],job["broad"],mask]
			for k in range(8): packet[k*n+i]=float(params[k])
			for k in range(10):
				packet[(8+k)*n+i]=float(data["attributes"][ordered[k]])
				packet[(18+k)*n+i]=attribute_limit(data,ordered[k])
		var raw: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",7,packet)
		if raw is PackedFloat64Array and raw.size()==n*20:
			var valid:=true
			for i in range(n):
				var mask:=int(packet[7*n+i])
				for k in range(10):
					var old:=float(packet[(8+k)*n+i])
					var ceiling:=minf(float(packet[(18+k)*n+i]),float(packet[5*n+i]))
					var weight:=1.0 if (mask&(1<<k))!=0 else float(packet[6*n+i])
					var from_value: float=raw[i*20+k*2]
					var to_value: float=raw[i*20+k*2+1]
					if not is_finite(from_value) or not is_finite(to_value):
						valid=false
					elif weight<=0.0:
						if from_value!=-1.0 or to_value!=0.0: valid=false
					elif from_value!=old or to_value<old or to_value>maxf(old,ceiling):
						valid=false
			if valid: values=raw
	return values

static func train(profile: Dictionary, focus: String, intensity: float = 1.0) -> bool:
	if not FOCUS.has(focus):
		return false
	var data := Age.ensure(profile)
	_player_growth(profile, data, "FOCUS", FOCUS[focus], 0.0, intensity)
	profile["skill"] = overall(data)
	return true

static func preview_training(profile: Dictionary, focus: String, intensity: float = 1.0) -> Dictionary:
	var data := Age.ensure(profile)
	var condition: Dictionary = profile.get("condition",{}) if profile.get("condition",{}) is Dictionary else {}
	# Growth uses current attributes and the practice ledger, not the archive.
	# Avoid recursively cloning years of immutable daily snapshots for each UI
	# forecast. The detached calculation can still record its own scratch day.
	var preview_data:=data.duplicate()
	preview_data.erase("history_v1")
	preview_data.erase(NpcPages.FIELD)
	preview_data.erase("history_version")
	var snapshot := {"day":int(profile.get("day",1)),"skill":overall(data),"development":preview_data.duplicate(true),"condition":condition.duplicate(true)}
	train(snapshot, focus, intensity)
	return progress_state(snapshot["development"])["last"]

# The NPC flag is retained for compatibility with callers; it does not select a learning model.
static func practice(profile: Dictionary, map_name: String, role: String, rating: float, _npc: bool = false, source: String = "FACEIT", rounds: int = 24, activity_day: int = -2147483648) -> void:
	var data := Age.ensure(profile)
	var gain := clampf(rating, 0.5, 1.5)
	var kind := source if source in MATCH_SOURCES else "FACEIT"
	var quality := clampf(0.94 + (gain - 1.0) * 0.20 + (float(rounds) - 24.0) * 0.003, 0.78, 1.12)
	var broad := 0.45 if kind == "FACEIT" else 0.70
	var credit := _player_growth(profile, data, kind, ROLE_KEYS.get(role, MENTAL), broad, quality, activity_day) / float(SOURCE_UNITS[kind])
	_finish_map_practice(profile,data,map_name,gain,credit)

static func _finish_map_practice(profile: Dictionary,data: Dictionary,map_name: String,gain: float,credit: float) -> void:
	if map_name in MAPS:
		var old_map := float(data["maps"][map_name])
		var cap := map_limit(data)
		var growth := gain * 0.65 * credit * clampf((cap-old_map)/40.0,0.0,1.0)
		data["maps"][map_name] = snappedf(minf(maxf(old_map,cap),old_map+growth),0.001)
	profile["skill"] = overall(data)
	Age.record_history(profile)

static func _live_growth_packet(jobs: Array) -> PackedFloat64Array:
	var n:=jobs.size()
	# The native bootstrap can run after this script was preloaded.
	if not direct_live_growth or not native_growth_enabled or n<1 or n>10: return PackedFloat64Array()
	if not ClassDB.class_has_method(&"NRNativeCoreV1",&"faceit_growth_v1"): return PackedFloat64Array()
	var ordered:=MECHANICS+MENTAL
	var attrs: Array=[]
	var caps: Array=[]
	var packet:=PackedFloat64Array()
	packet.resize(8*n)
	for i in n:
		var job: Dictionary=jobs[i]
		var data: Dictionary=job["data"]
		var mask:=0
		for key in job["keys"]:
			var index:=ordered.find(key)
			if index>=0: mask|=1<<index
		attrs.append(data["attributes"])
		caps.append(data.get("attribute_caps"))
		packet[i]=MAX_OVR
		packet[n+i]=job["learning"]
		packet[2*n+i]=job["credit"]
		packet[3*n+i]=job["quality"]
		packet[4*n+i]=PLAYER_GROWTH_MULTIPLIER
		packet[5*n+i]=job["cap"]
		packet[6*n+i]=job["broad"]
		packet[7*n+i]=mask
	var raw: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"faceit_growth_v1",attrs,caps,packet)
	if raw is PackedFloat64Array and raw.size()==20*n: return raw
	return PackedFloat64Array()

# Only distinct validated physical players of one NPC map. Empty jobs
# still update map knowledge/history exactly like a saturated scalar ledger.
# The return value reports actual use of the direct dictionary packet.
static func practice_live_batch(profiles: Array,board: Array,map_name: String,rounds: int,day: int) -> bool:
	var jobs: Array=[]
	var data_rows: Array=[]
	var gains:=PackedFloat64Array()
	var slots:=PackedInt32Array()
	for i in profiles.size():
		var person: Dictionary=profiles[i]
		var row: Dictionary=board[i]
		var data:=Age.ensure(person,"",true,true)
		var gain:=clampf(float(row["rating"]),0.5,1.5)
		var quality:=clampf(0.94+(gain-1.0)*0.20+(float(rounds)-24.0)*0.003,0.78,1.12)
		var job:=_begin_growth(person,data,"FACEIT",ROLE_KEYS.get(str(row["role"]),MENTAL),0.45,quality,day)
		data_rows.append(data)
		gains.append(gain)
		slots.append(-1 if job.is_empty() else jobs.size())
		if not job.is_empty(): jobs.append(job)
	var values:=_live_growth_packet(jobs)
	var direct:=not values.is_empty()
	if not direct: values=_growth_packet(jobs)
	for i in profiles.size():
		var person: Dictionary=profiles[i]
		var data: Dictionary=data_rows[i]
		var slot:=slots[i]
		var credit:=0.0
		if slot>=0:
			var job: Dictionary=jobs[slot]
			if values.is_empty():
				var native:=_native_growth_values(data,job["keys"],float(job["broad"]),float(job["cap"]),float(job["learning"]),float(job["credit"]),float(job["quality"]))
				credit=_finish_growth(person,job,native)
			else:
				credit=_finish_growth(person,job,values,false,slot*20)
			credit/=float(SOURCE_UNITS["FACEIT"])
		_finish_map_practice(person,data,map_name,gains[i],credit)
	return direct
