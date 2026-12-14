extends RefCounted

# One-time removal from live inventories only. Never infer removals from the
# current storefront: future catalog changes must not enlarge this migration.
const Catalog = preload("res://scripts/skin_catalog.gd")
const RETIRED_SKUS := {
	"skin-034dafc33fbe":true, "skin-080ca3f34d18":true, "skin-0963c34fee78":true, "skin-0c162dc3dadb":true,
	"skin-172ec6f4e94b":true, "skin-2da1ee3a50e4":true, "skin-2efacc35df16":true, "skin-319e3413b40b":true,
	"skin-33383206120a":true, "skin-38b1b885d5d4":true, "skin-3cb4d80d3243":true, "skin-3ce5120e2b90":true,
	"skin-41e01b452fce":true, "skin-460eb201131c":true, "skin-467b73d88989":true, "skin-50ccad9f2ecc":true,
	"skin-5816114a2e7c":true, "skin-674317d93e09":true, "skin-747c96cb8106":true, "skin-758678f3176d":true,
	"skin-7624dea4a3a2":true, "skin-768cf60065ba":true, "skin-7c123868ae50":true, "skin-7dfb8d58c579":true,
	"skin-80643791f393":true, "skin-8d1c8d592ffb":true, "skin-8d4e3d97f75d":true, "skin-8d7feec0f6e3":true,
	"skin-9103fb9db3f3":true, "skin-91e671371a10":true, "skin-91f502dd8899":true, "skin-927dacf99b7b":true,
	"skin-985b9e77b38c":true, "skin-994bf96d44d4":true, "skin-99e9ef5072fe":true, "skin-9ae29431fe9d":true,
	"skin-ad93599cbfb9":true, "skin-b0cfd706f37d":true, "skin-be9ae71d9e43":true, "skin-c0b7375a375d":true,
	"skin-c164eb99de39":true, "skin-cae293d76ade":true, "skin-d1fdc1f566f3":true, "skin-d2bf9bb223d5":true,
	"skin-e56f49876bdd":true, "skin-ee71937714b6":true, "skin-ee7b966c7ea7":true, "skin-f2dd022eab22":true,
	"skin-f4f7b9b303a2":true, "skin-fb1c2c16ef09":true,
}

static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _retired_sku(value: Variant) -> bool:
	return value is String and RETIRED_SKUS.has(value)

# Copy on write. Preserve order and every unrelated entry (even if unknown
# to this version); repeated copies of a retired SKU must all disappear.
static func _inventory(delta: Dictionary, source: Dictionary, field: Variant) -> void:
	var ids: Variant = source.get(field)
	if ids is Array and ids.any(_retired_sku):
		delta[field] = ids.filter(func(id): return not _retired_sku(id))

static func _indexed(delta: Dictionary, source: Dictionary, field: Variant) -> void:
	var table := _dict(source.get(field))
	for id in table:
		if not _retired_sku(id): continue
		if not delta.has(field): delta[field] = table.duplicate()
		delta[field].erase(id)

static func _collection_value(ids: Array, prices: Dictionary) -> int:
	# Same per-ID quote as SkinMarket.price_in; only refresh the derived
	# collection value, never charge, refund or adjust transaction counters.
	var total := 0
	for id in ids:
		if not id is String: continue
		var quote: Variant = prices.get(id)
		if not (quote is int or quote is float):
			quote = Catalog.item(id).get("price",0)
		total += int(quote)
	return total

static func _retired_owners(career: Dictionary) -> Dictionary:
	var generations := _dict(career.get("npc_generations"))
	var retired := {}
	for key in ["retired","retired_aliases"]:
		for owner in _dict(generations.get(key)): retired[owner] = true
	var players: Variant = career.get("faceit_players")
	if players is Array:
		for row in players:
			if row is Dictionary and (row.has("retired_day") or bool(row.get("retired",false))):
				retired[row.get("id","")] = true
	return retired

# Return replacement fields, not a second career. SaveManager protects the
# original checkpoint before publishing this delta into the detached restore.
static func plan(career: Dictionary) -> Dictionary:
	var market := _dict(career.get("skin_market"))
	if market.is_empty(): return {}
	var delta := {}
	_inventory(delta,market,"own")
	_inventory(delta,market,"favorites")
	_indexed(delta,market,"player_listings")
	_indexed(delta,market,"stock")
	var retired := _retired_owners(career)
	var accounts := _dict(market.get("account_items"))
	var changed := {}
	for uid in accounts:
		if not retired.has(uid): _inventory(changed,accounts,uid)
	if not changed.is_empty():
		delta["account_items"] = accounts.merged(changed,true)

	# Supply ownership is keyed by account UID for the human and by player
	# ID for NPCs. Do not retain sale rights after removing the actual item.
	var owners := _dict(market.get("earned_skin_owners"))
	changed = {}
	for owner in owners:
		if not retired.has(owner): _indexed(changed,owners,owner)
	if not changed.is_empty():
		var remaining := owners.duplicate()
		for owner in changed:
			if changed[owner].is_empty(): remaining.erase(owner)
			else: remaining[owner] = changed[owner]
		delta["earned_skin_owners"] = remaining

	var prices := _dict(market.get("prices"))
	var finances := _dict(market.get("npc"))
	changed = {}
	for owner in finances:
		if retired.has(owner): continue
		var record := _dict(finances[owner])
		var edits := {}
		_inventory(edits,record,"ids")
		_indexed(edits,record,"costs")
		if edits.has("ids"): edits["value"] = _collection_value(edits["ids"],prices)
		if _retired_sku(record.get("wish")):
			edits["wish"] = ""
			edits["wish_until"] = 0
		if not edits.is_empty(): changed[owner] = record.merged(edits,true)
	if not changed.is_empty(): delta["npc"] = finances.merged(changed,true)

	# Posting a listing/offer never moved cash or held a second copy.
	# NPC reserve is a living-expense budget, not escrow for a listing.
	var listings := _dict(market.get("listings"))
	for owner in listings:
		if not _retired_sku(_dict(listings[owner]).get("id")): continue
		if not delta.has("listings"): delta["listings"] = listings.duplicate()
		delta["listings"].erase(owner)
	var offer := _dict(market.get("friend_offer"))
	if _retired_sku(offer.get("id")) or (offer.get("kind")=="SWAP" and _retired_sku(offer.get("want"))):
		delta["friend_offer"] = {}
	# Case receipts and mint counters, mail, match records, transaction
	# history, prices and the current day's already earned flow stay intact.
	return delta
