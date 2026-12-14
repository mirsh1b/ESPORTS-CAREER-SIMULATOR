extends RefCounted

# A shuffled cohort of 200 entrants has 1 prodigy, 4 talents, 15 promising
# prospects and 180 ordinary players. This is potential, never an OVR quota.
const COHORT := 200
const MULTIPLIERS := [1,3,7,9,11,13,17,19,21,23,27,29,31,33,37,39,41,43,47,49]
const ROLES := ["RIFLER","ENTRY","SUPPORT","AWP","IGL"]
const ROLE_WEIGHTS := [36,25,18,16,5]
const OFFSETS := [-7.0,-5.0,-3.0,-2.0,-1.0,1.0,2.0,3.0,5.0,7.0]
const ROLE_BIAS := {"RIFLER":[9,3,10,5,8,2,4,0,1,6],"ENTRY":[9,10,6,8,7,3,4,1,0,5],"SUPPORT":[3,1,2,4,5,6,8,10,9,7],"AWP":[8,10,0,4,9,6,7,2,1,5],"IGL":[2,0,1,3,4,10,8,7,9,6]}
const ROOTS := ["aero","koi","mizu","nox","rune","vex","kest","taro","silk","nova","wisp","volt","kairo","juno","sora","onyx","drift","frost","echo","lynx","zero","orbit","zen","revo","sain","tempo","mako","qiro","haku","riven","astra","ember","quill","tide","sable","arc","glyph","sol","ion","flux","vanta","lumen","shiver","ripple","kite","haze","bloom","vale","rally","brink","nimbus","vector","axiom","koda","sleet","reef","flint","sumi","lark","mint"]
const ENDINGS := ["x","z","ix","en","ik","ow","ez","in","er","is","on","ra","ey","io","ar","a","o","1","2","7"]

static func rng_for(seed: String, purpose: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed+"/"+purpose).hash()
	return rng

static func make(seed: String, serial: int) -> Dictionary:
	var block := floori(float(serial)/COHORT)
	var cohort_rng := rng_for(seed,"cohort/%d"%block)
	var slot := posmod(posmod(serial,COHORT)*int(MULTIPLIERS[cohort_rng.randi_range(0,MULTIPLIERS.size()-1)])+cohort_rng.randi_range(0,COHORT-1),COHORT)
	var rng := rng_for(seed,"entrant/%d"%serial)
	var kind := "ORDINARY"
	var peak := 0.0
	var start := rng.randf_range(24.0,42.0)
	if slot==0:
		kind="PRODIGY"
		# One of each five cohorts offers a genuine 99 ceiling. The others
		# have individual specializations and a lower theoretical maximum.
		peak=99.0 if posmod(block+int(rng_for(seed,"maximum-offset").randi_range(0,4)),5)==0 else rng.randf_range(96.4,98.8)
		start=rng.randf_range(55.0,68.0)
	elif slot<5:
		kind="TALENT"
		peak=rng.randf_range(90.5,95.3) if slot<4 else rng.randf_range(86.0,89.5)
		start+=rng.randf_range(6.0,12.0)
	elif slot<20:
		kind="PROMISING"
		peak=rng.randf_range(80.0,88.0) if slot<12 else rng.randf_range(73.0,81.0)
		start+=rng.randf_range(2.0,7.0)
	else:
		# A low starting skill is not a lifelong cap. Some casual rookies
		# have unusually high potential, others stay casual even with effort.
		var roll := rng.randf()
		if roll<0.10: peak=rng.randf_range(46.0,54.0)
		elif roll<0.35: peak=rng.randf_range(54.0,62.0)
		elif roll<0.75: peak=rng.randf_range(62.0,70.0)
		elif roll<0.95: peak=rng.randf_range(70.0,77.0)
		else: peak=rng.randf_range(77.0,81.5)
		# Initial attributes vary by ±10; even the weakest future specialist
		# must start below every individual cap without losing earned skill.
		start=minf(start,peak-17.0)
	var role_roll := rng.randi_range(0,99)
	var role := "RIFLER"
	for i in range(ROLES.size()):
		role_roll-=int(ROLE_WEIGHTS[i])
		if role_roll<0:
			role=str(ROLES[i])
			break
	var age := rng.randi_range(16,19)
	var birthday_offset := rng.randi_range(2,340)
	var peak_age := rng.randi_range(22,25)
	var name := nickname(rng)
	var spec := {"version":2,"serial":serial,"seed":str(rng.seed),"kind":kind,"target":snappedf(peak,0.01),"start":snappedf(start,0.01),"role":role,"age":age,"birthday_offset":birthday_offset,"peak_age":peak_age,"name":name}
	spec["direction"]=career_direction(spec)
	spec["role_model"]=1
	return spec

# Reused for separate FACEIT registrations without drawing the age, talent or
# skills of a fictional new person. Keep the original birth RNG order intact.
static func nickname(rng: RandomNumberGenerator) -> String:
	var root := str(ROOTS[rng.randi_range(0,ROOTS.size()-1)])
	var ending := str(ENDINGS[rng.randi_range(0,ENDINGS.size()-1)])
	var name := root+ending
	match rng.randi_range(0,4):
		0: name=root.capitalize()+ending
		1: name=root+"_"+ending
		2: name=root+str(rng.randi_range(10,99))
		3: name=root+str(ROOTS[rng.randi_range(0,ROOTS.size()-1)])
	return name

# Career ambition is independent of skill/cap draws. Saved early-v2 rookies
# can derive the same value without rerolling their existing identity.
static func career_direction(spec: Dictionary) -> String:
	var saved := str(spec.get("direction",""))
	if saved in ["COMPETITIVE","BALANCED","CASUAL"]: return saved
	var kind := str(spec.get("kind","ORDINARY"))
	var limits: Array = {"PRODIGY":[82,96],"TALENT":[65,90],"PROMISING":[35,80],"ORDINARY":[12,50]}.get(kind,[12,50])
	var roll := rng_for(str(spec.get("seed","")),"career-direction").randi_range(0,99)
	return "COMPETITIVE" if roll<int(limits[0]) else ("BALANCED" if roll<int(limits[1]) else "CASUAL")

# New births only: permute the already drawn attribute values toward the
# chosen specialization. The exact starting OVR, distribution and original
# RNG stream stay unchanged. Independent aptitude noise preserves variety.
static func specialize_start(attributes: Dictionary,spec: Dictionary,keys: Array) -> void:
	if int(spec.get("role_model",0))!=1 or keys.size()!=10: return
	var bias: Array=ROLE_BIAS.get(str(spec.get("role","")),ROLE_BIAS["RIFLER"])
	var rng:=rng_for(str(spec.get("seed","")),"initial-role-aptitude")
	var aptitude: Array[float]=[]
	var values: Array[float]=[]
	for i in range(keys.size()):
		aptitude.append(float(bias[i])+rng.randf_range(-4.0,4.0))
		values.append(float(attributes[keys[i]]))
	var order: Array=range(keys.size())
	order.sort_custom(func(a: int,b: int)->bool: return aptitude[a]<aptitude[b] if aptitude[a]!=aptitude[b] else a<b)
	values.sort()
	for i in range(keys.size()): attributes[keys[order[i]]]=values[i]

# Install ceilings only. No stat, role experience, match, rating or money grant.
# Rank the role's strongest attributes last, then scale offsets near 99.
static func apply(data: Dictionary, spec: Dictionary, keys: Array) -> void:
	if int(spec.get("version",0))!=2:
		return
	if bool(data.get("generation_caps_v2",false)) and data.get("attribute_caps",{}) is Dictionary:
		var existing: Dictionary=data["attribute_caps"]
		var valid := existing.size()==keys.size()
		for key in keys:
			var value: Variant=existing.get(key)
			if not (value is int or value is float) or not is_finite(float(value)) or float(value)<1.0 or float(value)>100.0:
				valid=false
		if valid: return
	var target := clampf(float(spec["target"]),40.0,99.0)
	var bias: Array = ROLE_BIAS.get(str(spec["role"]),ROLE_BIAS["RIFLER"])
	var order: Array = range(keys.size())
	order.sort_custom(func(a: int,b: int)->bool: return int(bias[a])<int(bias[b]) if bias[a]!=bias[b] else a<b)
	var spread := minf(1.0,(99.0-target)/7.0)
	var caps: Dictionary=data["attribute_caps"]
	var attrs: Dictionary=data["attributes"]
	var maximum := target
	for i in range(keys.size()):
		var key: String=keys[i]
		var limit := snappedf(clampf(target+float(OFFSETS[order.find(i)])*spread,1.0,99.0),0.01)
		caps[key]=maxf(float(attrs[key]),limit)
		maximum=maxf(maximum,float(caps[key]))
	data["potential"]=maximum
	data["talent_class"]=str(spec["kind"])
	data["peak_age"]=int(spec["peak_age"])
	data["generation_caps_v2"]=true
