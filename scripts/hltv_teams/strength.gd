extends RefCounted
## Read-only preview for the displayed five. Tournament tie-breaks keep their own rating.
const Attr=preload("res://scripts/player_attributes.gd")
const Form=preload("res://scripts/player_form.gd")
const Controller=preload("res://scripts/match_controller_rules.gd")
const RoundModel=preload("res://scripts/faceit_round_model.gd")
const ProGame=preload("res://scripts/pro_game_skill.gd")

const OVR_HELP:="Средний OVR пяти игроков основного состава. Учитываются только навыки, без формы и бонуса за ELO."
const POWER_HELP:="Оценка на официальную карту в текущем тире клуба.\nУчитывает состояние, мотивацию, разминку и адаптацию каждого игрока.\nВ матче на дуэли также влияют карта, оружие и ход раунда."

static func calculate(c:Dictionary, ids:Array, profiles:Dictionary, tier:String)->Dictionary:
	if ids.size()!=5 or not ProGame.TARGETS.has(tier): return {}
	var seen:={}
	var stamp:=Form.dm_clock(c)
	var base:=0.0
	var ready:=0.0
	var power:=0.0
	for id in ids:
		if id in seen: return {}
		seen[id]=true
		var p:Dictionary=c if id=="you" else profiles.get(id,{})
		if not p.get("development") is Dictionary or not p.get("condition") is Dictionary: return {}
		var dev:Dictionary=p.development
		if not dev.get("attributes") is Dictionary or not dev.attributes.has_all(Attr.MECHANICS) or not dev.attributes.has_all(Attr.MENTAL): return {}
		var state:Dictionary=p.condition
		if not state.has_all(["form","confidence","fatigue"]): return {}
		var ovr:=Attr.overall(dev)
		var bonus:=Controller.motivation_modifier(p)+RoundModel.warmup_bonus(state,stamp)
		var adjusted:=clampf(ovr+Form.combat_modifier(state,Form.COMBAT_BALANCE_VERSION)+bonus,1.0,100.0)
		base+=ovr
		ready+=adjusted
		# A preview in OVR units. Combat applies this factor to the actual duel power.
		power+=adjusted*ProGame.multiplier(ProGame.level(dev),tier)
	return {"ovr":snappedf(base/5.0,0.1),"adjusted_ovr":snappedf(ready/5.0,0.1),"power":snappedf(power/5.0,0.1)}

static func value(club:Dictionary,key:String)->String:
	return ("%.1f"%float(club[key])).replace(".",",") if club.get(key)!=null else "—"

static func hint(club:Dictionary)->String:
	if club.get("power")==null: return "Для оценки нужны данные всех пяти игроков."
	return "OVR состава  %s\nС учётом состояния, мотивации и разминки  %s\nБоевая сила с учётом адаптации к %s  %s"%[value(club,"ovr"),value(club,"adjusted_ovr"),club.tier,value(club,"power")]
