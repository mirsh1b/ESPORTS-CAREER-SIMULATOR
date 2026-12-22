extends "res://scripts/cybershoke/common.gd"

static func rhythm_traits(p: Dictionary) -> Dictionary:
	return _traits_for(p,consistency(p))

static func _traits_for(p: Dictionary,stability: float) -> Dictionary:
	var identity := {"id":str(p.get("id",p.get("player_name","you")))}
	var stable := stability/100.0
	var warm := 6.0+float(Activity.life_roll(identity,0,"dm-warmup",11))+3.0*(1.0-stable)
	var sustain := 18.0+float(Activity.life_roll(identity,0,"dm-sustain",17))+20.0*stable
	return {"warm":warm,"peak_end":warm+sustain,"stability":stable}

static func rhythm_preview(p: Dictionary,exposure: float) -> Dictionary:
	var traits := rhythm_traits(p)
	return _rhythm_from_traits(traits,exposure,float(Form.ensure(p)["fatigue"]))

static func _rhythm_from_traits(traits: Dictionary,exposure: float,fatigue: float) -> Dictionary:
	var warm := float(traits["warm"])
	var peak_end := float(traits["peak_end"])
	var stable := float(traits["stability"])
	var heat := clampf(exposure/warm,0.0,1.0)
	var decline := clampf((exposure-peak_end)/(32.0+20.0*stable),0.0,1.0)
	var focus := clampf(76.0+heat*20.0-decline*(35.0-12.0*stable)-fatigue*0.26,30.0,100.0)
	var phase := "COLD" if heat<0.35 else ("WARMING" if heat<1.0 else ("PEAK" if exposure<=peak_end else "FADING"))
	# Bounded additive modifier, no forced streaks or changes to scoreboard.
	# Global fatigue is already in power(); do not charge it twice.
	var modifier := lerpf(-5.0,3.8,smoothstep(0.0,1.0,heat))-decline*(10.0-2.0*stable)
	return {"phase":phase,"focus":focus,"modifier":modifier,"exposure":exposure,"warm":warm,"peak_end":peak_end}

static func _rhythm_step(p: Dictionary,minutes: int,end: int,combat: bool,commit: bool=true,normalized_fatigue: Variant = null,stability: float=-1.0) -> Dictionary:
	var saved: Dictionary = p.get("dm_rhythm",{}) if p.get("dm_rhythm",{}) is Dictionary else {}
	var start := end-minutes
	var last := int(saved.get("at",-1))
	var prior := 0.0
	if last>=0 and last<=start:
		prior = clampf(float(saved.get("exposure",0.0))-float(start-last)*0.55,0.0,RHYTHM_MAX)
	var after := clampf(prior+(float(minutes) if combat else -float(minutes)*0.55),0.0,RHYTHM_MAX)
	var snapshot := _rhythm_from_traits(_traits_for(p,stability) if stability>=0 else rhythm_traits(p),(prior+after)*0.5,float(normalized_fatigue)) if normalized_fatigue is float else rhythm_preview(p,(prior+after)*0.5)
	if commit: p["dm_rhythm"] = {"at":end,"exposure":after}
	if not combat:
		snapshot["phase"] = "IDLE"
		snapshot["modifier"] = 0.0
	return snapshot

# Store measured kills/deaths and the model actually applied during the same
# interval. No retroactive reconstruction of old session statistics.
static func _track_rhythm(active: Dictionary,snapshot: Dictionary,count: Array,minutes: int,opponents: int) -> void:
	var timeline: Array = active.get("timeline",[]) if active.get("timeline",[]) is Array else []
	var elapsed := int(active.get("timeline_minutes",0))
	var index := floori(float(elapsed)/RHYTHM_WINDOW)
	# A normal session cannot exceed 300 min (energy). Keep a hard save bound.
	index = mini(index,59)
	while timeline.size()<=index:
		timeline.append({"start":timeline.size()*RHYTHM_WINDOW,"minutes":0,"k":0,"d":0,"hs":0,"focus_sum":0.0,"modifier_sum":0.0,"opponents_sum":0,"combat_minutes":0})
	var entry: Dictionary = timeline[index]
	entry["minutes"] = int(entry["minutes"])+minutes
	entry["k"] = int(entry["k"])+int(count[0])
	entry["d"] = int(entry["d"])+int(count[1])
	entry["hs"] = int(entry["hs"])+int(count[2])
	entry["focus_sum"] = float(entry["focus_sum"])+float(snapshot["focus"])*minutes
	entry["modifier_sum"] = float(entry["modifier_sum"])+float(snapshot["modifier"])*minutes
	entry["opponents_sum"] = int(entry["opponents_sum"])+opponents*minutes
	entry["combat_minutes"] = int(entry["combat_minutes"])+(minutes if opponents>0 else 0)
	entry["phase"] = snapshot["phase"]
	active["timeline"] = timeline
	active["timeline_minutes"] = elapsed+minutes
	active["rhythm"] = snapshot.duplicate(true)
