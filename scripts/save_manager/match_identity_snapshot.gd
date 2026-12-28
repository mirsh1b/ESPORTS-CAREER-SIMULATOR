extends RefCounted

# A match records the account, operator, owner, slot and visible name at
# kickoff. Share only exact observations, never infer them from today's roster.
const ARCHIVE:="profile_match_archive"
const FIELD:="identity_by_match"
const FIELDS:=["account_uid","operator_id","owner_id","slot","nick"]
const MAX_PLAYERS:=4096

# The pool lives only for one private restore, generation or periodic snapshot.
# A changed owner, spelling or field order starts a new immutable row.
static func _ordinary(board: Dictionary) -> bool:
	if board.size()!=10 or board.is_typed(): return false
	for player in board:
		var row: Variant=board[player]
		if not player is String or not row is Dictionary or row.is_typed() or row.size()!=FIELDS.size() or not row.has_all(FIELDS): return false
		if board.is_read_only() and not row.is_read_only(): return false
		for field in row:
			if not field is String or not row[field] is String: return false
	return true

static func _share(board: Dictionary,pool: Dictionary,owned: bool) -> Dictionary:
	# Only private data can be sealed in place. Never freeze live aliases.
	var result:=board if owned else board.duplicate()
	for player in board:
		var row: Dictionary=board[player]
		var prior: Variant=pool.get(player)
		if prior!=null and (is_same(prior,row) or (prior==row and prior.keys()==row.keys())):
			result[player]=prior
			continue
		if not row.is_read_only():
			if not owned: row=row.duplicate()
			row.make_read_only()
		result[player]=row
		if prior!=null or pool.size()<MAX_PLAYERS: pool[player]=row
	result.make_read_only()
	return result

# Called on a detached decode or completed generation. Keep the directory writable for
# new matches and pruning. Leave unknown or partial records untouched.
static func compact_owned(career: Dictionary) -> void:
	var archive: Variant=career.get(ARCHIVE)
	if not archive is Dictionary: return
	var matches: Variant=archive.get(FIELD)
	if not matches is Dictionary or matches.is_read_only(): return
	var pool: Dictionary={}
	for id in matches:
		var board: Variant=matches[id]
		if board is Dictionary and not board.is_read_only() and _ordinary(board):
			_share(board,pool,true)

# Recheck only new or replaced boards. A cache entry certifies both the
# directory of ten rows and every scalar leaf in it. Drop pruned boards.
var verified: Dictionary={}

func capture(matches: Dictionary) -> Dictionary:
	var previous:=verified
	verified={}
	var pool: Dictionary={}
	var result:=matches.duplicate()
	for id in matches:
		if not id is String: return matches.duplicate(true)
		var board: Variant=matches[id]
		if board is Dictionary and is_same(previous.get(id),board):
			verified[id]=board
		elif board is Dictionary and _ordinary(board):
			if board.is_read_only():
				verified[id]=board
				continue
			result[id]=_share(board,pool,false)
		elif board is Dictionary or board is Array:
			result[id]=board.duplicate(true)
	return result
