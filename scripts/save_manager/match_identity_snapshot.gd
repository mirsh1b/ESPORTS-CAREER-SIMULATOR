extends RefCounted

# A match records the account, operator, owner, slot and visible name at
# kickoff. Share only exact observations, never infer them from today's roster.
const ARCHIVE:="profile_match_archive"
const FIELD:="identity_by_match"
const FIELDS:=["account_uid","operator_id","owner_id","slot","nick"]
const MAX_PLAYERS:=4096

# Only retain the already decoded and verified NRZ3 blocks for a directory
# made entirely of sealed ten-player boards. The live directory stays mutable.
class PackedBoards:
	const MAX_BOARDS:=65536
	const MAX_CHARS:=4*1024*1024
	var _boards: Dictionary={}
	var _blocks: Array=[]

	func remember(matches: Dictionary,wire: Array) -> void:
		if matches.is_empty() or matches.size()>MAX_BOARDS: return
		var size:=0
		var blocks: Array=[wire[0]]
		for i in range(1,wire.size()):
			# Block.decode already checked the size, base64 and decompression.
			size+=wire[i][1].length()
			if size>MAX_CHARS: return
			blocks.append([int(wire[i][0]),wire[i][1]])
		_boards=matches.duplicate()
		_blocks=blocks

	func accepts_count(matches: Variant) -> bool:
		return not _blocks.is_empty() and matches is Dictionary and matches.size()==_boards.size()

	func unchanged(matches: Dictionary) -> Array:
		if not accepts_count(matches): return []
		for id in matches:
			if not id is String or not _boards.has(id) or not is_same(matches[id],_boards[id]): return []
		return _blocks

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
static func compact_owned(career: Dictionary,cache: PackedBoards=null,wire: Variant=null) -> void:
	var archive: Variant=career.get(ARCHIVE)
	if not archive is Dictionary: return
	var matches: Variant=archive.get(FIELD)
	if not matches is Dictionary or matches.is_read_only(): return
	var pool: Dictionary={}
	for id in matches:
		var board: Variant=matches[id]
		if board is Dictionary and not board.is_read_only() and _ordinary(board):
			_share(board,pool,true)
		else:
			cache=null
	if cache!=null and wire is Array: cache.remember(matches,wire)

# Recheck only new or replaced boards. A cache entry certifies both the
# directory of ten rows and every scalar leaf in it. Drop pruned boards.
var verified: Dictionary={}

# Only the capture owner reads these boards. A single immutable identity
# can appear in thousands of matches. Reuse its exact JSON, including the
# escaped player key, only while the board points at the same scalar row.
class ExitEncoder:
	var _rows: Dictionary={}
	var _parts: Dictionary={}

	func board(value: Variant) -> String:
		if not value is Dictionary or not value.is_read_only() or value.size()!=10:
			return JSON.stringify(value,"",true,true)
		var keys: Array=value.keys()
		for key in keys:
			if not key is String: return JSON.stringify(value,"",true,true)
		keys.sort()
		var parts:=PackedStringArray()
		for key in keys:
			var row: Variant=value[key]
			if row is Dictionary and is_same(_rows.get(key),row):
				parts.append(_parts[key])
				continue
			var text:=JSON.stringify(key)+":"+JSON.stringify(row,"",true,true)
			parts.append(text)
			if not row is Dictionary or not row.is_read_only() or row.size()!=FIELDS.size(): continue
			if not row.has_all(FIELDS) or not row.values().all(func(v): return v is String): continue
			if text.length()>1024 or (_rows.size()>=MAX_PLAYERS and not _rows.has(key)): continue
			_rows[key]=row
			_parts[key]=text
		return "{"+",".join(parts)+"}"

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
