extends RefCounted

# Adaptation is separate from OVR and official appearance counters.
# Keep the existing XP scale, including legacy and reference experience.
const Nicknames = preload("res://scripts/npc_nicknames.gd")
const KEY := "pro_game_xp"
# A player with no completed professional maps starts at exactly zero.
const BASE := 0.0
const LEGACY_BASE := 10.0
const CAP := 99.0
const TARGETS := {"T3":55.0,"T2":70.0,"T1":85.0}
# Calibrated against equal-OVR and exceptional rookie lobbies.
const PRESSURE := {"T3":0.23,"T2":0.28,"T1":0.32}
const ROOKIE_LEVEL := 30.0
const PRACTICE_CAP := 40.0
const PRACTICE_WEIGHT := {"TRIAL":0.65,"SCRIM":0.40}
const EXPERIENCE := {"T3":0.85,"T2":1.0,"T1":1.15}

static func _number(value: Variant) -> float:
	if not (value is int or value is float) or not is_finite(float(value)): return 0.0
	return maxf(0.0,float(value))

const Background = preload("res://scripts/pro_game_background.gd")
const DISTRIBUTION_VERSION := 3

static func _xp_for_level(value: float) -> float:
	return -95.0*log(maxf(0.00001,1.0-(clampf(value,BASE,98.9)-BASE)/(CAP-BASE)))

static func _old_reference_xp(id: String) -> float:
	var reference: Dictionary=Nicknames.REAL_PROFILES.get(id,{})
	match str(reference.get("category","")):
		"PRO": return 85.0+maxf(0.0,float(reference.get("base",55))-55.0)*3.0
		"COMPETITIVE": return 35.0
		"VETERAN": return 125.0
	return 0.0

static func ensure(profile: Dictionary, data: Dictionary, identity: String = "") -> void:
	var existing = data.get(KEY)
	var valid := (existing is int or existing is float) and is_finite(float(existing)) and float(existing)>=0.0
	if valid and int(data.get("pro_distribution_version",0))==DISTRIBUTION_VERSION:
		data[KEY]=minf(1200.0,float(existing))
		return
	# Alias views share their owner's development, not an independent skill.
	if bool(profile.get("is_alias",false)): return
	var id := identity if not identity.is_empty() else str(profile.get("id","you"))
	# Version 2 stored XP against a 10-point starting floor. Human XP is already
	# earned map exposure, so keep it and let the new zero-based scale display it.
	# NPC reference levels are authored history; convert their XP so their
	# established starting level does not suddenly drop after this migration.
	if valid and int(data.get("pro_distribution_version",0))==2:
		var migrated_xp:=_number(existing)
		if id!="you" and not bool(data.get("is_player",false)):
			var legacy_level:=LEGACY_BASE+(CAP-LEGACY_BASE)*(1.0-exp(-migrated_xp/95.0))
			migrated_xp=_xp_for_level(legacy_level)
		data[KEY]=clampf(migrated_xp,0.0,1200.0)
		data["pro_distribution_version"]=DISTRIBUTION_VERSION
		return
	var xp := 0.0
	if id=="you" or bool(data.get("is_player",false)):
		if valid:
			xp=float(existing)
		else:
			var pro: Dictionary=profile.get("pro_career",{}) if profile.get("pro_career",{}) is Dictionary else {}
			var appearances: Dictionary=pro.get("appearances",{}) if pro.get("appearances",{}) is Dictionary else {}
			var counted := 0.0
			for tier in EXPERIENCE:
				var maps := _number(appearances.get(tier,0))
				counted+=maps
				xp+=maps*float(EXPERIENCE[tier])
			xp+=maxf(0.0,_number(pro.get("matches",0))-counted)
	else:
		var life: Dictionary=profile.get("career_life",{}) if profile.get("career_life",{}) is Dictionary else {}
		var original := not profile.has("debut_day")
		var old_base := _old_reference_xp(id) if original else 0.0
		# Preserve the earned delta exactly, instead of resetting the whole
		# skill or adding a second copy of the previous starting experience.
		var earned := maxf(0.0,float(existing)-old_base) if valid else _number(life.get("pro_maps",0))
		var initial := float(Background.LEVELS.get(id,BASE)) if original else BASE
		xp=_xp_for_level(initial)+earned
	data[KEY]=clampf(xp,0.0,1200.0)
	data["pro_distribution_version"]=DISTRIBUTION_VERSION

static func level(data: Dictionary) -> float:
	return snappedf(clampf(BASE+(CAP-BASE)*(1.0-exp(-_number(data.get(KEY,0))/95.0)),BASE,CAP),0.1)

static func multiplier(value: float, tier: String, trial: bool = false) -> float:
	if not TARGETS.has(tier): return 1.0
	var target := float(TARGETS[tier])
	# The old 10-point floor was a combat baseline, not earned experience.
	# Convert the new zero-based display level back to the exact v2 combat
	# curve so this data migration does not make rookies unexpectedly weaker.
	var combat_level:=LEGACY_BASE+(CAP-LEGACY_BASE)*clampf(value,BASE,CAP)/CAP
	var gap := clampf((target-clampf(combat_level,LEGACY_BASE,CAP))/target,0.0,1.0)
	return 1.0-float(PRESSURE[tier])*gap*(0.55 if trial else 1.0)

static func record(data: Dictionary, tier: String, rounds: int, source: String="OFFICIAL") -> void:
	if not EXPERIENCE.has(tier) or rounds<=0: return
	var xp:=_number(data.get(KEY,0))
	var current:=level(data)
	# Defeats still teach. The existing exposure bound limits overtime gains.
	var exposure:=clampf(float(rounds)/24.0,0.55,1.25)
	var bonus:=0.5*maxf(0.0,1.0-current/ROOKIE_LEVEL)
	var gain:=float(EXPERIENCE[tier])*exposure*(1.0+bonus)
	var limit:=1200.0
	if source!="OFFICIAL":
		if not PRACTICE_WEIGHT.has(source) or current>=PRACTICE_CAP: return
		# Only the player under evaluation receives trial credit. A trial
		# embedded in a scrim is one map and must never pay twice.
		gain*=float(PRACTICE_WEIGHT[source])*lerpf(1.0,0.25,current/PRACTICE_CAP)
		limit=_xp_for_level(PRACTICE_CAP)
	data[KEY]=minf(limit,xp+gain)

static func label(value: float, ru: bool) -> String:
	if value<=0.05: return "Без официальных про-карт" if ru else "No official pro maps"
	if value<30.0: return "Новичок на сцене" if ru else "Scene rookie"
	if value<55.0: return "Адаптируется" if ru else "Adapting"
	if value<75.0: return "Освоился" if ru else "Established"
	if value<90.0: return "Опытный профессионал" if ru else "Experienced pro"
	return "Ветеран сцены" if ru else "Scene veteran"
