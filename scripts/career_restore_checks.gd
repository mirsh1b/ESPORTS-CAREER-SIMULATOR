extends RefCounted

# These predicates are also used by the repair modules themselves. Keep
# the scene, marketplace, simulation and replay dependencies out of this file.
const Policy=preload("res://scripts/darknet_worker_policy.gd")
const COMBAT_VERSION:=1

static func needs_combat_history(c: Dictionary) -> bool:
	return int(c.get("combat_history_recovery_v1",0))<COMBAT_VERSION

static func has_results(c: Dictionary) -> bool:
	var rows: Variant=c.get("recovery_faceit_results",[])
	return rows is Array and not rows.is_empty()

static func has_legacy_loan_profiles(c: Dictionary) -> bool:
	var s: Dictionary=c.get("darknet_service",{})
	var human: Dictionary=s.get("active",{})
	if not human.is_empty() and not bool(human.get("account_profile_v2",false)): return true
	for row in s.get("npc_active",{}).values():
		if not bool(row.get("account_profile_v2",false)): return true
	return false

static func has_removed_services(c: Dictionary) -> bool:
	var s: Dictionary=c.get("darknet_service",{})
	var human: Dictionary=s.get("active",{})
	if not human.is_empty() and not Policy.is_boost(human): return true
	for key in ["posted","npc_active"]:
		for row in s.get(key,{}).values():
			if not Policy.is_boost(row): return true
	return false
