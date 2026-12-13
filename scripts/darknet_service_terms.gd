extends RefCounted
# Integer cents, no flat acceptance fee; both directions use the same bands.
const BOUNDS := [1000,1500,2000,2500,3000,3500,5001]
const RATES := [3,4,7,10,16,27,45]
const TARIFF_VERSION := 6
const WHOLE_DOLLAR_TARIFF_VERSION := 3
const PROGRESSIVE_TARIFF_VERSION := 4
const PREVIOUS_TARIFF_VERSION := 2
const LEGACY_TARIFF_VERSION := 1
const PRICE_PERCENT := 115
const V3_RATES := [5,6,10,25,40,65,100]
# v4 was the short-lived over-priced revision; keep its funded contracts intact.
const ECONOMY_BOUNDS := [1000,1500,2000,2500,2750,3000,3500,4000,4500,5001]
const V4_RATES := [120,160,230,400,1000,1900,2500,4800,10500,15000]
const V4_FEE_PERCENT := 20
# v5 schedule is retained for already funded contracts.
const V5_RATES := [8,10,16,30,65,100,150,250,400,800]
const V5_FEE_PERCENT := 8
# v6 lowers the 3000+ premium without making elite boosting ordinary.
# Values are cents per ELO point; 100 ELO costs $100/$140/$220/$350.
const CURRENT_RATES := [8,10,16,30,65,100,100,140,220,350]
const CURRENT_FEE_PERCENT := 8
const MIN_ORDER_ELO := 50
const MAX_ORDER_ELO := 1000
const MAX_TARGET_ELO := 5000

static func valid_new_order(start: int,target: int) -> bool:
	return start>=400 and target<=MAX_TARGET_ELO and target-start>=MIN_ORDER_ELO and target-start<=MAX_ORDER_ELO

static func fee(gross: int,version: int=TARIFF_VERSION) -> int:
	if gross<=0: return 0
	if version>=TARIFF_VERSION:
		return mini(gross,maxi(1,floori(float(gross)*CURRENT_FEE_PERCENT/100.0)))
	if version>=5:
		return mini(gross,maxi(1,floori(float(gross)*V5_FEE_PERCENT/100.0)))
	if version>=PROGRESSIVE_TARIFF_VERSION:
		return mini(gross,maxi(1,floori(float(gross)*V4_FEE_PERCENT/100.0)))
	if gross<=10: return 0
	var ordinary:=floori(float(gross)*0.05)
	return maxi(1,ordinary) if version>=WHOLE_DOLLAR_TARIFF_VERSION else ordinary

# Old funded orders retain their original price schedule, including reprices
# after a real rating change. Apply the uplift before whole-dollar rounding.
static func _quote_cents(start: int,target: int,version: int) -> int:
	if start<400 or start>5000 or target<400 or target>5000 or start==target: return 0
	var low:=mini(start,target)
	var high:=maxi(start,target)
	var cents:=0
	var bounds:=ECONOMY_BOUNDS if version>=PROGRESSIVE_TARIFF_VERSION else BOUNDS
	var rates:=CURRENT_RATES if version>=TARIFF_VERSION else (V5_RATES if version>=5 else (V4_RATES if version>=PROGRESSIVE_TARIFF_VERSION else (V3_RATES if version>=WHOLE_DOLLAR_TARIFF_VERSION else RATES)))
	for i in range(bounds.size()):
		var end:=mini(high,int(bounds[i]))
		if end>low:
			cents+=(end-low)*int(rates[i])
			low=end
		if low>=high: break
	return cents

static func quote(start: int,target: int,version: int = TARIFF_VERSION) -> int:
	var cents:=_quote_cents(start,target,version)
	if cents<=0: return 0
	var percent := PRICE_PERCENT if version==PREVIOUS_TARIFF_VERSION else 100
	return maxi(1,ceili(float(cents*percent)/10000.0))

static func distance(contract: Dictionary) -> int:
	return absi(int(contract.get("target",0))-int(contract.get("start",0)))

static func achieved(contract: Dictionary,elo: int,maps: int) -> int:
	if maps<=0: return 0
	var direction:=1 if int(contract["target"])>int(contract["start"]) else -1
	var rating_progress:=maxi(0,direction*(elo-int(contract["start"])))
	# Legacy loans retain their original price and observed progress. New loans
	# require match-earned delta as well, so refunds/resets cannot earn a fee.
	var match_progress:=maxi(0,direction*int(contract.get("net_match_delta",direction*rating_progress)))
	return mini(distance(contract),mini(rating_progress,match_progress))

# One optional extension; neither escrow nor target changes.
static func can_extend(contract: Dictionary, elo: int, day: int) -> bool:
	if contract.is_empty() or bool(contract.get("extended",false)) or int(contract.get("ready_day",0))>0: return false
	var remaining:=int(contract.get("deadline",0))-day
	var maps:=int(contract.get("completed_maps",0))
	var total:=distance(contract)
	var progress:=achieved(contract,elo,maps)
	return remaining>=0 and remaining<=5 and total>0 and progress*2>=total and progress<total

static func extend(contract: Dictionary,elo: int,day: int) -> bool:
	if not can_extend(contract,elo,day): return false
	contract["deadline"]=int(contract["deadline"])+7
	contract["extended"]=true
	contract["extension_day"]=day
	return true

# Classify observed outcomes, not guessed causes such as fatigue or work.
static func failure_reason(row: Dictionary) -> String:
	var status:=str(row.get("status",""))
	if status=="COMPLETED": return ""
	if status=="UNASSIGNED": return str(row.get("unassigned_reason","UNASSIGNED"))
	if status!="EXPIRED": return status
	var maps:=int(row.get("maps",0))
	if maps==0: return "NO_MATCHES"
	var progress:=achieved(row,int(row.get("final_elo",row.get("start",0))),maps)
	if progress<=0: return "NO_NET_ELO"
	return "TARGET_NOT_REACHED"

static func settlement(contract: Dictionary,progress: int,completed: bool,banned: bool=false) -> Dictionary:
	var escrow:=maxi(0,int(contract.get("escrow",0)))
	var total:=distance(contract)
	var gross:=0
	var version:=int(contract.get("tariff_version",LEGACY_TARIFF_VERSION))
	if not banned and total>0:
		if completed:
			gross=escrow
		elif version>=PROGRESSIVE_TARIFF_VERSION:
			var start:=int(contract["start"])
			var target:=int(contract["target"])
			var direction:=1 if target>start else -1
			var reached:=start+direction*clampi(progress,0,total)
			var full_cost:=_quote_cents(start,target,version)
			var earned_cost:=_quote_cents(start,reached,version)
			if full_cost>0:
				gross=clampi(ceili(float(escrow)*earned_cost/full_cost),0,escrow)
		else:
			gross=floori(float(escrow)*clampi(progress,0,total)/total)
	var commission:=fee(gross,version)
	return {"gross":gross,"fee":commission,"paid":gross-commission,"refund":escrow-gross}

static func record(contract: Dictionary,match_id: String,delta: int,elo: int,day: int) -> bool:
	if contract.is_empty() or match_id.is_empty() or day<int(contract.get("accepted",1)) or day>int(contract.get("deadline",0)) or int(contract.get("ready_day",0))>0: return false
	# A malformed match receipt list is not proof that no match was credited.
	if not contract.get("settled_matches",[]) is Array or not contract.get("recent_results",[]) is Array: return false
	var seen: Array=contract.get("settled_matches",[])
	if match_id in seen: return false
	seen.append(match_id)
	contract["settled_matches"]=seen
	contract["net_match_delta"]=int(contract.get("net_match_delta",0))+delta
	contract["observed_delta_count"]=int(contract.get("observed_delta_count",0))+1
	contract["observed_delta_sum"]=int(contract.get("observed_delta_sum",0))+delta
	contract["observed_delta_sq"]=int(contract.get("observed_delta_sq",0))+delta*delta
	contract["completed_maps"]=int(contract.get("completed_maps",0))+1
	# A bounded public activity feed; idempotence is enforced above.
	var recent: Array=contract.get("recent_results",[])
	recent.push_front({"day":day,"delta":delta,"elo":elo})
	if recent.size()>12: recent.resize(12)
	contract["recent_results"]=recent
	if distance(contract)>0 and achieved(contract,elo,int(contract["completed_maps"]))>=distance(contract):
		contract["ready_day"]=day
	return true
