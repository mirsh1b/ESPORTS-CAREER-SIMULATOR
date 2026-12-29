extends RefCounted

# Shared aging: normal maturation, four prime years, then a progressively
# steeper decline. Even a 99-potential player has a 75 ceiling at age 40.
const VERSION := 3
const MATURITY_START := 18
const PRIME_YEARS := 4.0
const AGE_40_RETENTION := 75.0/99.0
const MAX_PEAK_LOSS := 24.0

static func decline_start(data: Dictionary) -> float:
	return float(data["peak_age"])+PRIME_YEARS

static func decline_loss(data: Dictionary, age: float) -> float:
	var start := decline_start(data)
	var progress := clampf((age-start)/maxf(1.0,40.0-start),0.0,1.0)
	var scale := clampf(float(data["potential"]),0.0,99.0)/99.0
	return scale*(MAX_PEAK_LOSS*pow(progress,1.15)+maxf(0.0,age-40.0)*2.4)

# The hero reaches full potential at 22 regardless of the rolled peak.
# Fractional years follow the actual interval between birthdays.
static func _player_ceiling(age: float) -> float:
	if age<20.0: return lerpf(85.0,93.0,clampf((age-MATURITY_START)/2.0,0.0,1.0))
	if age<21.0: return lerpf(93.0,96.5,age-20.0)
	if age<22.0: return lerpf(96.5,99.0,age-21.0)
	return 99.0

static func ceiling(data: Dictionary) -> float:
	var potential := minf(99.0,float(data["potential"]))
	var age := float(data["age_exact"])
	if bool(data.get("is_player",false)):
		return maxf(15.0,minf(potential,_player_ceiling(age))-decline_loss(data,age))
	var peak := float(data["peak_age"])
	var maturity := clampf((age-MATURITY_START)/maxf(1.0,peak-MATURITY_START),0.0,1.0)
	var cap := potential*lerpf(0.70,1.0,maturity)
	if bool(data.get("signature_initialized_v3",false)):
		cap=maxf(cap,potential-0.8)
	return maxf(15.0,cap-decline_loss(data,age))

# Keep the actual average at or below the age ceiling, including older saves
# that accumulated skills under the previous gentler curve. Never raise skills.
static func enforce_ceiling(data: Dictionary, keys: Array) -> void:
	if float(data["age_exact"])<=decline_start(data) or keys.is_empty(): return
	var attrs: Dictionary=data["attributes"]
	var total := 0.0
	for key in keys: total+=float(attrs[key])
	var limit := ceiling(data)*keys.size()
	if total<=limit: return
	var factor := clampf((limit-keys.size())/maxf(0.001,total-keys.size()),0.0,1.0)
	for key in keys:
		var old := float(attrs[key])
		attrs[key]=minf(old,floorf((1.0+maxf(0.0,old-1.0)*factor)*10000.0)/10000.0)

static func growth_budget(data: Dictionary, keys: Array) -> float:
	if float(data["age_exact"])<=decline_start(data): return INF
	var total := 0.0
	for key in keys: total+=float(data["attributes"][key])
	return maxf(0.0,ceiling(data)*keys.size()-total)

static func decay(data: Dictionary, previous_age: float, age: float, mechanics: Array, mental: Array) -> void:
	if age<=previous_age or age<=decline_start(data): return
	var elapsed := maxf(0.0,decline_loss(data,age)-decline_loss(data,previous_age))
	var attrs: Dictionary=data["attributes"]
	for key in mechanics+mental:
		var loss := (1.5 if key in mechanics else 0.5)*elapsed
		attrs[key]=snappedf(maxf(1.0,float(attrs[key])-loss),0.0001)
	enforce_ceiling(data,mechanics+mental)

static func weekly_role_loss(age: int) -> float:
	return 0.02*float(maxi(0,age-29))
