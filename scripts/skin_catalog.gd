# Generated from ByMykel/CSGO-API; prices are fictional career dollars.
extends RefCounted
# Stable IDs and source grades are kept intact for saved inventories,
# historical results, cosmetic selection and CYBERSHOKE's original price bands.
# All 300 remain eligible for their original non-market uses. Only
# MARKET_ITEMS are eligible for exchange purchases and public listings.
const RARITIES := ["Редкий", "Эпический", "Реликтовый", "Легендарный", "Мифический"]
const RARITY_COLORS := ["#5699ff", "#a374ff", "#e365dc", "#ffae46", "#ff546b"]
const ARCHIVE_LABEL := "Архивный"
# The first case pool has always included both low grades and blue items.
const CASE_TIER_LABELS := ["Базовый / редкий", "Эпический", "Реликтовый", "Легендарный", "Мифический"]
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
		row["archived"] = tier < 0
		# Do not re-bucket items by their market label: that would silently
		# change case prices and individual odds. Contraband stays out.
		row["case_tier"] = -1 if grade == "Контрабанда" else maxi(0, tier)
		row["rarity"] = RARITIES[tier] if tier >= 0 else ARCHIVE_LABEL
		row["color"] = RARITY_COLORS[tier] if tier >= 0 else "#929ead"
		row.make_read_only()
		_by_id[str(source["id"])] = row
		ITEMS.append(row)
		if tier >= 0:
			MARKET_ITEMS.append(row)
	ITEMS.make_read_only()
	MARKET_ITEMS.make_read_only()
	_by_id.make_read_only()

static func item(id: String) -> Dictionary:
	return _by_id.get(id, {})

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
