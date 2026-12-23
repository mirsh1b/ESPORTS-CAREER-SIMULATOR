extends RefCounted

const Attributes = preload("res://scripts/player_attributes.gd")

# A frozen combat input has no need for the owner's lifetime diaries.
# Detach before copying, never erase anything from the persistent profile.
static func field(key: String,value: Variant) -> Variant:
	if value is Dictionary:
		if key!="development" and key!="condition": return value.duplicate(true)
		var shallow: Dictionary=value.duplicate()
		shallow.erase(Attributes.NpcPages.FIELD)
		if key=="development":
			shallow.erase("history_v1")
		elif key=="condition":
			shallow.erase("history")
			shallow.erase("injury_history")
		return shallow.duplicate(true)
	if value is Array: return value.duplicate(true)
	return value

# Preserve all other profile fields for club/team callers.
static func profile(person: Dictionary) -> Dictionary:
	var shallow:=person.duplicate()
	shallow.erase("development")
	shallow.erase("condition")
	var copy:=shallow.duplicate(true)
	for key in ["development","condition"]:
		if person.has(key): copy[key]=field(key,person[key])
	return copy

# The engine creates one development sample for profiles without a diary.
# On Windows the age curve's pow() can differ by one ULP on pool threads.
# Finalize that derived sample on the coordinator using the serial formula.
# No supplied history, combat input or match statistic is changed.
static func finish_lobby_history(original: Dictionary,owned: Dictionary) -> void:
	for side in ["ours","theirs"]:
		var source: Array=original.get(side,[])
		var team: Array=owned.get(side,[])
		if source.size()!=team.size(): continue
		for i in range(team.size()):
			var person: Dictionary=team[i]
			var data: Variant=person.get("development")
			if not data is Dictionary or not data.has("age_exact") or not data.has("peak_age"): continue
			if float(data["age_exact"])<=Attributes.AgeModel.decline_start(data): continue
			var prior: Variant=source[i].get("development")
			if prior is Dictionary and prior.has("history_v1"): continue
			var history: Variant=data.get("history_v1")
			if history is Array and history.size()==1 and person.get("id")==source[i].get("id"):
				Attributes.record_history(person,int(history[0]["day"]))
