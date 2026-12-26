extends RefCounted

# Pure expansion of the existing 20-word round phases. Called only with the
# frozen roster of an autonomous CPU LIVE room. Nothing is persisted.
const Perf = preload("res://scripts/match_performance.gd")
const Positions = preload("res://scripts/ct_positions.gd")
const Meta = preload("res://scripts/cs_meta.gd")
const AC = preload("res://scripts/faceit_anticheat.gd")
const Ranked = preload("res://scripts/ranked_match_model.gd")
const RoundV4 = preload("res://scripts/faceit_round_model.gd")
const Form = preload("res://scripts/player_form.gd")
const WEAPONS := ["PISTOL","SMG","RIFLE","AWP"]
const ROLES := ["ENTRY","AWP","SUPPORT","RIFLER","IGL"]
const ATTRS := ["aim","reaction","crosshair","movement","spray","game_sense","positioning","utility","communication"]
const STYLES := ["AGGRESSIVE","PRECISION_AWP","COMPLETE","RIFLE_PRECISION","POSITIONAL","TEAM_SUPPORT","TACTICIAN"]
const CLEAN_AC := [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1]
const WORDS := 10*4*2*63
const INPUT_WORDS := 29+10*58

# Linux has the exact native parity gate. Keep other platforms opt-in until
# the same gate has been executed with their shipped engine/compiler payload.
# An explicit 0 restores the previous lazy script preparation on every host.
static func requested(platform: String, setting: String) -> bool:
	return platform=="Linux" if setting.is_empty() else setting=="1"

static func build(sim) -> PackedFloat64Array:
	# The native coefficients mirror these versions; fail closed if a future
	# game changes the model without updating the bank and its parity fixtures.
	if not sim.owned_live_context or sim.round_balance_model not in [6,7] or sim.players.size()!=10 or Positions.VERSION!=1 or Ranked.VERSION!=3 or RoundV4.VERSION!=4 or Perf.LOW_VARIANCE_VERSION!=6 or Form.COMBAT_BALANCE_VERSION!=7:
		return PackedFloat64Array()
	var scores: Variant=sim.result.get("scoreboard")
	if not scores is Array or scores.size()!=10 or sim._leader_bonuses.size()!=2 or sim._ct_familiarity.size()!=10:
		return PackedFloat64Array()
	if not ClassDB.class_exists(&"NRNativeCoreV1") or not ClassDB.class_has_method(&"NRNativeCoreV1",&"compute"):
		return PackedFloat64Array()
	var map_name:=str(sim.result["map"]).to_upper()
	var data:=PackedFloat64Array()
	for weapon in WEAPONS:
		data.append(float(sim.WEAPON_POWER[weapon])+Meta.offset(sim.meta_snapshot,"weapon",weapon))
	data.append_array(PackedFloat64Array([float(sim.MAP_BONUS.get(map_name,0.0)),Meta.offset(sim.meta_snapshot,"map_ct",map_name),
		Meta.offset(sim.meta_snapshot,"tactic","BALANCED"),Meta.offset(sim.meta_snapshot,"tactic","FAST"),Meta.offset(sim.meta_snapshot,"tactic","DEFAULT")]))
	for weapon in WEAPONS:
		# Mechanical() sums these same five entries in dictionary insertion order.
		var weights: Dictionary=Perf.WEIGHTS[weapon]
		if weights.keys()!=["aim","reaction","crosshair","movement","spray"]: return PackedFloat64Array()
		for value in weights.values(): data.append(float(value))
	var clean:=PackedFloat64Array(CLEAN_AC)
	for i in range(10):
		var p: Dictionary=sim.players[i]
		var board: Dictionary=scores[i]
		var development: Dictionary=p["development"]
		var a: Dictionary=development["attributes"]
		for attr in ATTRS: data.append(float(a.get(attr,34.0)))
		var role:=ROLES.find(board["role"])
		var style:=STYLES.find(p["playing_style"])
		if role<0 or style<0: return PackedFloat64Array()
		var has_ct:=not str(board.get("ct_position","")).is_empty()
		var kind:=str(p["ct_type"])
		data.append_array(PackedFloat64Array([float(p["skill"]),float(p["role_skill"]),float(development["maps"].get(map_name,34.0)),role,style,
			float(p["match_variation"]),sim._leader_bonuses[int(i>=5)],sim._ct_familiarity[i] if has_ct else 0.0,float(p.get("pro_game_factor",1.0))]))
		var position_power: Array=Positions.POWER.get(kind,[0.0,0.0,0.0]) if has_ct else [0.0,0.0,0.0]
		var position_weapons: Dictionary=Positions.WEAPON.get(kind,{}) if has_ct else {}
		data.append_array(PackedFloat64Array(position_power))
		for weapon in WEAPONS: data.append(float(position_weapons.get(weapon,0.0)))
		data.append_array(PackedFloat64Array(Positions.CONTACT.get(kind,[1.0,1.0,1.0])))
		var ac:=str(p.get("ac_mode",""))
		var version:=int(p.get("ac_effects_version",1))
		if ac.is_empty():
			data.append_array(clean)
		else:
			# Keep special participant effects with their authoritative rules.
			for weapon in WEAPONS:
				for ct in [false,true]:
					for step in [0,3,4]: data.append(AC.combat_bonus(ac,step,ct,weapon,version))
			for ct in [false,true]:
				for step in [0,3,4]: data.append(AC.contact_multiplier(ac,step,ct,version))
	if data.size()!=INPUT_WORDS: return PackedFloat64Array()
	var out: Variant=ClassDB.class_call_static(&"NRNativeCoreV1",&"compute",60,data)
	return out if out is PackedFloat64Array and out.size()==WORDS else PackedFloat64Array()
