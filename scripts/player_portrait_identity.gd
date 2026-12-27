extends RefCounted

# Save metadata needs the index rules without loading gallery controls.
const COUNT := 30
const LEGACY_COUNT := 10
const FIELD := "player_portrait"

static func valid(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and int(value) >= 0 and int(value) < COUNT

static func choice(c: Dictionary) -> int:
	var value: Variant = c.get(FIELD, -1)
	return int(value) if valid(value) else posmod(str(c.get("player_name", "ROOKIE")).hash(), LEGACY_COUNT)
