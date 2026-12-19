extends RefCounted

const ID := "ECS-2026.12.19"

static func diagnostic() -> String:
	var engine := Engine.get_version_info()
	var hash_value := FileAccess.get_sha256("res://scripts/main.gd").left(12)
	return "%s | Godot %s | main %s" % [ID, str(engine.get("string", "?")), hash_value if not hash_value.is_empty() else "packed"]
