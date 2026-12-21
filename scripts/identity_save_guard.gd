extends RefCounted

# Legacy UID diagnostics for compatibility checks. The save manager no
# longer calls this policy or writes migration snapshots.
const Audit = preload("res://scripts/identity_uid_audit.gd")
const BACKUP_SUFFIX := ".pre_identity_uid_v1.bak"

static func requires_backup(c: Dictionary) -> bool:
	var accounts: Variant=c.get("faceit_accounts")
	# The old UID audit only applied to v5 accounts.
	if not accounts is Dictionary or not bool(accounts.get("account_schema_v5",false)):
		return false
	return not Audit.ready_for_normalization(c)

static func protect(c: Dictionary, backup: Callable) -> bool:
	if not requires_backup(c): return true
	return backup.is_valid() and bool(backup.call())
