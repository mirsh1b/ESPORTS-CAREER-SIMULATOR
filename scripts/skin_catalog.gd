extends RefCounted
# Historical IDs still resolve through item(). Only priced, playable items
# participate in new case rolls, CYBERSHOKE drops, wishes and exchange trades.
const Quotes = preload("res://scripts/skins/quotes.gd")
const RARITIES := ["Редкий", "Эпический", "Реликтовый", "Легендарный", "Мифический"]
const RARITY_COLORS := ["#5699ff", "#a374ff", "#e365dc", "#ffae46", "#ff546b"]
const ARCHIVE_LABEL := "Архивный"
# The first case pool has always included both low grades and blue items.
const CASE_TIER_LABELS := ["Редкий", "Эпический", "Реликтовый", "Легендарный", "Мифический"]
const _SOURCE_TIERS := {
	"Армейское": 0, "Армейское качество": 0,
	"Запрещённое": 1, "Засекреченное": 2, "Тайное": 3,
	"Экстраординарное": 4, "Контрабанда": 4,
}
static var ITEMS: Array = []
static var MARKET_ITEMS: Array = []
static var _by_id: Dictionary = {}

static func _static_init() -> void:
	for source: Dictionary in SOURCE_ITEMS:
		var row := source.duplicate()
		var grade := str(source["rarity"])
		var tier := int(_SOURCE_TIERS.get(grade, -1))
		var quote: Array = Quotes.USD.get(source["id"], [])
		if quote.is_empty():
			tier = -1
		else:
			row["usd_cents"] = int(quote[0])
			row["price_source"] = Quotes.SOURCES[quote[1]]
			row["price"] = maxi(1, roundi(float(quote[0]) / 100.0))
		row["archived"] = tier < 0
		row["case_tier"] = -1 if grade == "Контрабанда" else tier
		row["rarity"] = RARITIES[tier] if tier >= 0 else ARCHIVE_LABEL
		row["color"] = RARITY_COLORS[tier] if tier >= 0 else "#929ead"
		row.make_read_only()
		_by_id[str(source["id"])] = row
		if tier >= 0:
			ITEMS.append(row)
			MARKET_ITEMS.append(row)
	ITEMS.make_read_only()
	MARKET_ITEMS.make_read_only()
	_by_id.make_read_only()

static func item(id: String) -> Dictionary:
	return _by_id.get(id, {})

static func resale(amount: int) -> int:
	# Positive integer-dollar trades must never settle as a zero payout.
	return maxi(1, floori(float(amount)*0.95)) if amount>0 else 0

static func is_marketable(id: String) -> bool:
	return _by_id.has(id) and not bool(_by_id[id]["archived"])

# Keep the ordered preload list in sync with tools/fetch_skin_art.py.
const SOURCE_ITEMS := (
	preload("res://scripts/skins/catalog/001_060.gd").SOURCE_ITEMS
	+ preload("res://scripts/skins/catalog/061_120.gd").SOURCE_ITEMS
	+ preload("res://scripts/skins/catalog/121_180.gd").SOURCE_ITEMS
	+ preload("res://scripts/skins/catalog/181_240.gd").SOURCE_ITEMS
	+ preload("res://scripts/skins/catalog/241_300.gd").SOURCE_ITEMS
)
