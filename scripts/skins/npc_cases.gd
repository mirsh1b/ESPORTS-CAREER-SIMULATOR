extends RefCounted

const Cases = preload("res://scripts/skin_cases.gd")
const Catalog = preload("res://scripts/skin_catalog.gd")

# Separate from financial style. The visit interval and probability are
# appetite, never a quota. A visit with no disposable cash costs nothing.
const PROFILES := {
	"RARE": {"days":Vector2i(12,21), "chance":0.012, "share":0.025},
	"CASUAL": {"days":Vector2i(5,9), "chance":0.24, "share":0.05},
	"FAN": {"days":Vector2i(2,5), "chance":0.32, "share":0.08},
	"HUNTER": {"days":Vector2i(4,8), "chance":0.23, "share":0.09},
	"ENTHUSIAST": {"days":Vector2i(2,4), "chance":0.36, "share":0.12},
}

static func profile(roll: float) -> String:
	if roll<0.25: return "RARE"
	if roll<0.65: return "CASUAL"
	if roll<0.85: return "FAN"
	if roll<0.95: return "HUNTER"
	return "ENTHUSIAST"

static func due(f: Dictionary,owner: String,day: int,wages: int,prizes: int) -> bool:
	if not PROFILES.has(f.get("case_taste","")):
		# Stagger first visits for new and existing careers, including old cooldowns.
		var seed_rng:=RandomNumberGenerator.new()
		seed_rng.seed=hash("case-taste:"+owner)
		f["case_taste"]=profile(seed_rng.randf())
		var window: Vector2i=PROFILES[f.case_taste].days
		f["case_next"]=day+seed_rng.randi_range(0,window.y-1)
	if wages>0: f["case_paid"]=day
	if prizes>0: f["case_prize"]=day
	return day>=int(f.get("case_next",0))

static func chance(f: Dictionary,day: int) -> float:
	var base:=float(PROFILES[f.case_taste].chance)
	if day-int(f.get("case_paid",-10))<7: base*=1.2
	if day-int(f.get("case_prize",-10))<7: base*=1.6
	return minf(base,0.8)

# Current quotes are immutable until the close of the market day. This cache
# belongs to one advance() call, never to the career or another save.
static func choose(prices: Array[int],budget: int,f: Dictionary,p: Dictionary,rng: RandomNumberGenerator) -> int:
	var hunter: bool=f.case_taste=="HUNTER"
	var wish:=str(f.get("wish",""))
	var sniper:=str(p.get("preferred_role",""))=="AWP"
	var premium:=int(f.get("recent_salary",0))>=700 and budget>=250
	var weights:=PackedFloat32Array()
	weights.resize(prices.size())
	var total:=0.0
	for i in prices.size():
		var cost:=prices[i]
		if cost<=0 or cost>budget: continue
		var weight:=1.0
		if premium:
			weight+=minf(4.0,float(cost)/150.0)
		else:
			weight=1.0/(1.0+float(cost)/45.0)
		var label:=str(Cases.LABELS[i])
		if sniper and label=="AWP": weight*=9.0
		elif not sniper and label in ["AK-47","M4A1-S","M4A4"]: weight*=3.5
		if hunter and not wish.is_empty() and Cases.item_probability(i,wish)>0.0:
			weight*=20.0
		weights[i]=weight
		total+=weight
	return rng.rand_weighted(weights) if total>0.0 else -1

static func visit(s: Dictionary,f: Dictionary,p: Dictionary,day: int,prices: Array[int],rng: RandomNumberGenerator) -> Array[Dictionary]:
	var results: Array[Dictionary]=[]
	var spec: Dictionary=PROFILES[f.case_taste]
	f["case_next"]=day+rng.randi_range(spec.days.x,spec.days.y)
	var odds:=chance(f,day)
	# Income boosts one decision, even if a series is opened.
	f.erase("case_paid")
	f.erase("case_prize")
	var free:=int(f.balance)-int(f.reserve)
	var slots: int=mini(Cases.MAX_ITEMS,int(f.collection_goal))-f.ids.size()
	if free<=0 or slots<=0 or rng.randf()>=odds: return results
	var budget:=floori(float(free)*float(spec.share))
	if budget<1: return results
	var count:=1
	if f.case_taste=="ENTHUSIAST" and slots>1 and rng.randf()<0.45:
		count=mini(slots,rng.randi_range(2,3))
	if prices.is_empty():
		for i in Cases.LABELS.size(): prices.append(Cases.price(s,i))
	var index:=choose(prices,floori(float(budget)/count),f,p,rng)
	if index<0 and count>1:
		count=1
		index=choose(prices,budget,f,p,rng)
	if index<0: return results
	for i in count:
		var drop:=Cases._open_npc_at_price(s,f,index,prices[index],rng,day,str(p.id))
		if drop.is_empty(): break
		results.append(drop)
	return results

static func unwanted(id: String,f: Dictionary,p: Dictionary,rng: RandomNumberGenerator) -> bool:
	if id==str(f.get("wish","")) or not Catalog.is_marketable(id): return false
	var item:=Catalog.item(id)
	var favorite:=str(item.get("kind",""))==str(f.get("favorite",""))
	if str(p.get("preferred_role",""))=="AWP" and item.weapon=="AWP": favorite=true
	if f.ids.size()>=int(f.collection_goal) and not favorite: return true
	return rng.randf()<(0.22 if favorite else 0.72)
