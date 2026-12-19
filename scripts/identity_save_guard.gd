extends RefCounted

# Preserve the original v5 save before existing normalization can erase UID
# evidence. This does not materialize UIDs or modify the loaded career.
const Audit = preload("res://scripts/identity_uid_audit.gd")
const BACKUP_SUFFIX := ".pre_identity_uid_v1.bak"

static func requires_backup(c: Dictionary) -> bool:
	var accounts: Variant=c.get("faceit_accounts")
	# Pre-v5 careers already have their own exact pre-migration backup.
	if not accounts is Dictionary or not bool(accounts.get("account_schema_v5",false)):
		return false
	return not Audit.ready_for_normalization(c)

static func protect(c: Dictionary, backup: Callable) -> bool:
	if not requires_backup(c): return true
	return backup.is_valid() and bool(backup.call())
