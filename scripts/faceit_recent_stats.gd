extends RefCounted
const RatingV2 = preload("res://scripts/match_rating_v2.gd")

static func _valid_counter(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0 and floorf(float(value))==float(value)

static func stats(profile: Dictionary,period: String = "all",include_split: bool = false) -> Dictionary:
	var history: Array = profile.get("history", []) if profile.get("history", []) is Array else []
	var sample_size := mini(20, history.size())
	var count := 0
	var wins := 0
	var kills := 0
	var deaths := 0
	var hs := 0
	var damage := 0.0
	var detailed_rounds := 0
	var kr_kills := 0
	var kr_rounds := 0
	var rating_sum := 0.0
	var rated := 0
	var version_sums: Array[float]=[0.0,0.0]
	var version_counts: Array[int]=[0,0]
	# Split statistics use the same validated last-20 window. No cache or mutation.
	var live_count := 0
	var live_kills := 0
	var live_deaths := 0
	var pre_count := 0
	var pre_kills := 0
	var pre_deaths := 0
	var split := include_split and period=="all"
	for i in range(history.size()-sample_size,history.size()):
		var raw: Variant=history[i]
		if not raw is Dictionary: continue
		var entry: Dictionary=raw
		var prehistory := false
		if period!="all" or split:
			prehistory = bool(entry.get("generated_history",false)) or entry.has("prehistory_id") or (entry.has("day") and float(entry["day"])<=0.0)
			if period=="live" and prehistory: continue
			if period=="prehistory" and not prehistory: continue
		if not _valid_counter(entry.get("kills")) or not _valid_counter(entry.get("deaths")): continue
		var k := int(entry["kills"])
		var d := int(entry["deaths"])
		var rounds := int(entry["rounds"]) if _valid_counter(entry.get("rounds")) else 0
		if rounds>0 and (d>rounds or k>rounds*5): continue
		if split:
			if prehistory:
				pre_count+=1
				pre_kills+=k
				pre_deaths+=d
			else:
				live_count+=1
				live_kills+=k
				live_deaths+=d
		count+=1
		wins += int(bool(entry.get("won", false)))
		kills += k
		deaths += d
		if rounds>0:
			kr_kills+=k
			kr_rounds+=rounds
		if _valid_counter(entry.get("headshots")): hs+=mini(k,int(entry["headshots"]))
		var raw_damage: Variant=entry.get("damage")
		if rounds>0 and (raw_damage is int or raw_damage is float) and is_finite(float(raw_damage)) and float(raw_damage)>=0.0:
			damage += float(raw_damage)
			detailed_rounds += rounds
		var raw_rating: Variant=entry.get("rating")
		if (raw_rating is int or raw_rating is float) and is_finite(float(raw_rating)) and float(raw_rating)>=0.0:
			rating_sum += float(raw_rating)
			rated += 1
			var version:=RatingV2.recorded_version(entry)
			if version>0:
				version_sums[version-1]+=float(raw_rating)
				version_counts[version-1]+=1
	var result := {"count":count,"sample_size":sample_size,"kills":kills,"deaths":deaths,"kd_available":count>0 and deaths>0,"kr_available":kr_rounds>0,"kr":float(kr_kills)/maxf(1.0,kr_rounds),"winrate":100.0*wins/maxf(1.0,count),"avg_kills":float(kills)/maxf(1.0,count),"kd":float(kills)/maxf(1.0,deaths),"hs":100.0*hs/maxf(1.0,kills),"adr":damage/float(detailed_rounds) if detailed_rounds>0 else -1.0,"rating":rating_sum/float(rated) if rated>0 else -1.0,"rating_v1":version_sums[0]/float(version_counts[0]) if version_counts[0]>0 else -1.0,"rating_v2":version_sums[1]/float(version_counts[1]) if version_counts[1]>0 else -1.0,"rating_v1_count":version_counts[0],"rating_v2_count":version_counts[1]}
	if split:
		result["live_count"]=live_count
		result["live_kd"]=float(live_kills)/maxf(1.0,live_deaths)
		result["live_kd_available"]=live_count>0 and live_deaths>0
		result["pre_count"]=pre_count
		result["pre_kd"]=float(pre_kills)/maxf(1.0,pre_deaths)
		result["pre_kd_available"]=pre_count>0 and pre_deaths>0
	return result


# Read-only projection for ordering invisible rows. Match stats("all")'s
# unfiltered last-20 window, invalid-row rejection and unrounded numerators.
# A missing value sorts last in BOTH directions, including K/D with zero deaths.
static func ladder_key(profile: Dictionary, metric: String) -> float:
	var history: Array = profile.get("history", []) if profile.get("history", []) is Array else []
	var sample_size := mini(20, history.size())
	var count := 0
	var wins := 0
	var kills := 0
	var deaths := 0
	var hs := 0
	var total := 0.0
	var weight := 0
	var by_win := metric=="winrate"
	var by_hs := metric=="hs"
	var by_adr := metric=="adr"
	var by_rating := metric=="rating"
	for i in range(history.size()-sample_size,history.size()):
		var raw: Variant=history[i]
		if not raw is Dictionary: continue
		var entry: Dictionary=raw
		if not _valid_counter(entry.get("kills")) or not _valid_counter(entry.get("deaths")): continue
		var k := int(entry["kills"])
		var d := int(entry["deaths"])
		var rounds := int(entry["rounds"]) if _valid_counter(entry.get("rounds")) else 0
		if rounds>0 and (d>rounds or k>rounds*5): continue
		count+=1
		kills+=k
		deaths+=d
		if by_win:
			wins+=int(bool(entry.get("won",false)))
		elif by_hs:
			if _valid_counter(entry.get("headshots")): hs+=mini(k,int(entry["headshots"]))
		elif by_adr or by_rating:
			if by_adr and rounds<=0: continue
			var value: Variant=entry.get("damage" if by_adr else "rating")
			if (value is int or value is float) and is_finite(float(value)) and float(value)>=0.0:
				total+=float(value)
				weight+=(rounds if by_adr else 1)
	if count==0: return -1.0
	if by_win: return 100.0*wins/maxf(1.0,count)
	if by_hs: return 100.0*hs/maxf(1.0,kills)
	if by_adr or by_rating: return total/float(weight) if weight>0 else -1.0
	if metric=="kd": return float(kills)/maxf(1.0,deaths) if deaths>0 else -1.0
	return float(kills)/maxf(1.0,count) # avg_kills

# Account-local observed maximum, not the person's lifetime career record.
# The historical archive is bounded, so old saves may only supply a lower bound.
static func season_peak(profile: Dictionary,period: int,start_day: int,end_day: int,baseline: int=0) -> int:
	var peak := maxi(baseline,int(profile.get("elo",0)))
	var payload: Dictionary=profile.get("faceit_account_payload",{})
	var recorded: Dictionary=payload.get("link_season_peak",{}) if not payload.is_empty() else profile.get("link_season_peak",{})
	if int(recorded.get("period",0))==period:
		peak=maxi(peak,int(recorded.get("elo",0)))
	var histories: Array=[profile.get("history",[]),profile.get("match_archive",[]),payload.get("match_archive",[])]
	for history in histories:
		if not history is Array: continue
		for row in history:
			if not row is Dictionary or bool(row.get("generated_history",false)) or row.has("prehistory_id"): continue
			var day := int(row.get("day",0))
			if day<start_day or day>end_day: continue
			for key in ["elo_before","elo_after","elo"]:
				var value: Variant=row.get(key)
				if _valid_counter(value): peak=maxi(peak,int(value))
	return peak

# Called before the settled match enters the bounded history.
# Scan prior rows only once per season for existing accounts.
static func record_season_peak(record: Dictionary,entry: Dictionary,period: int,start_day: int) -> void:
	var day := int(entry.get("day",0))
	if day<start_day or bool(entry.get("generated_history",false)) or entry.has("prehistory_id"): return
	var target: Dictionary=record.get("faceit_account_payload",record)
	var previous: Dictionary=target.get("link_season_peak",{})
	var peak := maxi(int(entry.get("elo_before",0)),int(entry.get("elo_after",record.get("elo",0))))
	if int(previous.get("period",0))==period:
		peak=maxi(peak,int(previous.get("elo",0)))
	else:
		peak=maxi(peak,season_peak(record,period,start_day,day))
	target["link_season_peak"]={"period":period,"elo":peak}

static func last_match_delta(entry: Dictionary) -> Variant:
	var actual: Variant=entry.get("elo_delta_actual")
	if (actual is int or actual is float) and is_finite(float(actual)) and floorf(float(actual))==float(actual): return int(actual)
	if _valid_counter(entry.get("elo_before")) and _valid_counter(entry.get("elo_after")):
		return int(entry["elo_after"])-int(entry["elo_before"])
	return null
