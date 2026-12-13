extends RefCounted
# Pricing and intentions only. No listing, account ownership or money is changed here.
const RATINGS := [400,500,1000,1500,2000,2500,2750,3000,3500,4000,4500]
const PRICES := [4,18,50,140,442,765,1105,1530,2720,4760,8160]
const PRICE_SCHEMA := 5
const BOOST_VALIDATION_MATCHES := 50
const LOW_ELO_PRICE_DIVISOR := 5.0
const LOW_ELO_CEILING := 2500
const REGISTRATION := 100
const ACCOUNT_LIMIT := 5
const MIN_SALE_ELO := 1000

static func sale_elo_allowed(elo: int) -> bool:
	return elo>=MIN_SALE_ELO

# ELO gained from a paid boost is not immediately market value. It becomes
# saleable value only after 50 real ranked matches on that account.
static func market_elo(account: Dictionary) -> int:
	var elo:=maxi(400,int(account.get("elo",650)))
	var boosted:=maxi(0,int(account.get("darknet_boosted_elo",0)))
	if boosted<=0: return elo
	var matches:=maxi(0,int(account.get("matches",0)))
	var match_start:=int(account.get("darknet_boost_match_start",matches))
	if matches-match_start>=BOOST_VALIDATION_MATCHES: return elo
	var base_elo:=int(account.get("darknet_boost_base_elo",maxi(400,elo-boosted)))
	if base_elo<=0: base_elo=maxi(400,elo-boosted)
	return mini(elo,maxi(base_elo,elo-boosted))

static func base_price(elo: int) -> int:
	if elo <= RATINGS[0]: return PRICES[0]
	for i in range(1,RATINGS.size()):
		if elo <= RATINGS[i]:
			var f := float(elo-RATINGS[i-1])/float(RATINGS[i]-RATINGS[i-1])
			return roundi(lerpf(float(PRICES[i-1]),float(PRICES[i]),f))
	return roundi(float(PRICES[-1])+float(mini(5500,elo-RATINGS[-1]))*13.6)

# Same ceiling for NPC and human orders: no manual ask can exceed the
# maximum legal quote. Above 2500 Elo a progressive scarcity premium applies.
static func max_listing_price(elo: int) -> int:
	return maxi(1,roundi(float(base_price(elo))*1.35))

static func quote(account: Dictionary, day: int, buyers: int = 0, sellers: int = 0) -> int:
	if account.is_empty() or bool(account.get("permanent_ban",false)) or int(account.get("banned_until",0))>day:
		return 0
	var elo := market_elo(account)
	var matches := maxi(0,int(account.get("matches",0)))
	# A blank low-rated account must not be a profitable $100 mint.
	if elo<=650 and matches<10:
		return mini(90,base_price(elo))
	var age := maxi(0,day-int(account.get("created",day)))
	var history: Variant = account.get("faceit_history",account.get("history",[]))
	var kills := 0
	var deaths := 0
	var rated := 0
	var rating_sum := 0.0
	if history is Array:
		for row in history.slice(maxi(0,history.size()-20)):
			if not row is Dictionary: continue
			kills += maxi(0,int(row.get("kills",0)))
			deaths += maxi(0,int(row.get("deaths",0)))
			if row.get("rating") is float or row.get("rating") is int:
				rating_sum += clampf(float(row["rating"]),0.0,3.0)
				rated += 1
	var performance := 0.0
	if kills+deaths>=100:
		performance += clampf((float(kills)/maxf(1.0,deaths)-1.0)*0.12,-0.10,0.10)
	if rated>=5:
		performance += clampf((rating_sum/rated-1.0)*0.15,-0.08,0.08)
	var maturity := minf(0.10,float(matches)/3000.0)+minf(0.08,float(age)/7300.0)
	var titles: Variant = account.get("faceit_social",{}).get("season_titles",{})
	var honors := minf(0.07,float(titles.size())*0.015) if titles is Dictionary else 0.0
	# Only actual supply/demand supplied by the trading engine may move the quote.
	var pressure := clampf(float(maxi(0,buyers)-maxi(0,sellers))/float(maxi(10,maxi(0,buyers)+maxi(0,sellers))),-0.20,0.20)
	return maxi(1,roundi(float(base_price(elo))*clampf(1.0+maturity+honors+performance+pressure,0.72,1.35)))

static func funds(c: Dictionary, owner: String) -> Dictionary:
	var f: Dictionary = c.get("pro_career",{}) if owner=="you" else c.get("skin_market",{}).get("npc",{}).get(owner,{})
	var balance := maxi(0,int(f.get("balance",0)))
	var reserve := 0 if owner=="you" else maxi(0,int(f.get("reserve",0)))
	return {"balance":balance,"reserve":reserve,"available":maxi(0,balance-reserve),"style":str(f.get("style","BALANCED"))}

static func can_buy(c: Dictionary, owner: String, price: int, account_count: int) -> bool:
	return price>0 and account_count>=0 and account_count<ACCOUNT_LIMIT and int(funds(c,owner)["available"])>=price

static func intent(p: Dictionary, wallet: Dictionary, owned: Array, day: int) -> Dictionary:
	var count := owned.size()
	# Registration may use only spendable cash, never the protected wallet reserve.
	var available := maxi(0,int(wallet.get("available",wallet.get("balance",0))))
	if count==0:
		return {"kind":"REENTER" if available>=REGISTRATION else "SAVE", "budget":available,"registration_cost":REGISTRATION}
	# Stable low-frequency interest, not a transaction or a guaranteed buyer.
	var roll := posmod(hash(str(p.get("id",""))+"/account-intent/"+str(day/7)),1000)
	var style := str(wallet.get("style","BALANCED"))
	var urgency := available<int(wallet.get("reserve",0))/2
	if roll<(45 if urgency else 8):
		var best := {}
		var best_price := 0
		for account in owned:
			if bool(account.get("locked",false)) or not sale_elo_allowed(int(account.get("elo",650))): continue
			var price := quote(account,day)
			if price>best_price and (count>1 or price>=REGISTRATION*3):
				best = account
				best_price = price
		if not best.is_empty():
			return {"kind":"SELL","account_id":str(best.get("id","")),"ask":best_price,"reentry_cost":REGISTRATION if count==1 else 0}
	# A cash-poor casual may take a break after selling their only account;
	# do not assume everyone has an alternate account.
	if day>=14 and roll>=810 and roll<900 and (count>1 or (available<REGISTRATION and style in ["TRADER","SAVER","FAMILY","SPENDER"])):
		var cheapest := {}
		var ask := 10000000
		for account in owned:
			if bool(account.get("locked",false)) or not sale_elo_allowed(int(account.get("elo",650))) or int(account.get("elo",650))>1250: continue
			var value := quote(account,day)
			if value>=8 and value<ask and (count>1 or int(account.get("matches",0))>=10):
				cheapest=account
				ask=value
		if not cheapest.is_empty(): return {"kind":"SELL","account_id":str(cheapest.get("id","")),"ask":ask,"reentry_cost":REGISTRATION if count==1 else 0}
	var skill := float(p.get("skill",34.0))
	if count<ACCOUNT_LIMIT and available>=50 and roll>=900 and roll<950 and style in ["TRADER","GRINDER","COLLECTOR"]:
		return {"kind":"BUY","budget":mini(available,80),"target_elo":1000+50*(roll%5),"max_gap":150}
	if count<ACCOUNT_LIMIT and available>=250 and roll>=950 and style in ["SPENDER","TRADER","COLLECTOR","GRINDER"]:
		return {"kind":"BUY","budget":mini(available,roundi(available*0.50)),"target_elo":clampi(roundi(650+skill*25),MIN_SALE_ELO,4000)}
	if available>=20 and roll>=985 and style in ["SPENDER","GRINDER"]:
		return {"kind":"BOOST","account_id":str(owned[0].get("id","")),"budget":mini(available,roundi(available*0.10))}
	return {}

static func refresh(c: Dictionary, day: int, protected_identity: Callable) -> void:
	if day%7!=0: return
	var s: Dictionary = c.get("faceit_account_economy",{})
	if day<=int(s.get("last_day",0)): return
	var aliases := {}
	for a in c.get("faceit_accounts",{}).get("npc",{}).values():
		var owner := str(a.get("owner",""))
		if not aliases.has(owner): aliases[owner]=[]
		aliases[owner].append(a)
	var intentions := {}
	for p in c.get("faceit_players",[]):
		if p.has("retired_day") or protected_identity.call(p): continue
		var id := str(p.get("id",""))
		if id.is_empty() or not c.get("skin_market",{}).get("npc",{}).has(id): continue
		# Primary accounts still use the legacy identity projection until task 1
		# migration is complete. Never fabricate a replacement or a listing.
		var owned: Array = ([] if bool(p.get("faceit_no_account",false)) else [p])+aliases.get(id,[])
		var choice := intent(p,funds(c,id),owned,day)
		if not choice.is_empty(): intentions[id]=choice
	s["last_day"]=day
	s["intentions"]=intentions
	c["faceit_account_economy"]=s
