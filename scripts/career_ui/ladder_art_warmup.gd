extends Node

const Art=preload("res://scripts/visual_assets.gd")
const Clubs=preload("res://scripts/professional_club_badge.gd")
const Order=preload("res://scripts/roster_lookup.gd")
const Levels=preload("res://scripts/faceit_level_badge.gd")
const LIMIT=10

var _requests: Dictionary={}
var _pending: Dictionary={}
var _levels: Dictionary={}
var _market: Array=Art.ClubMarks.MARKS.keys()
var _tag: String
var _path: String
var _worker: Thread

# Hints for the first page only. Ignore alternate accounts and custom
# avatars. The actual ranking and visibility checks still run on click.
static func candidates(players: Array) -> Array:
	var top: Array=[]
	for p in players:
		if p.get("faceit_no_account",false) or p.get("is_alias",false): continue
		if top.size()==LIMIT and not Order.precedes(p,top.back()): continue
		var index:=top.bsearch_custom(p,Order.precedes)
		top.insert(index,p)
		if top.size()>LIMIT: top.pop_back()
	return top

func _init(career: Dictionary) -> void:
	var tags: Dictionary=Clubs.ui_context(career,false).affiliations
	for player in candidates(career.get("faceit_players",[])):
		var id:=str(player.id)
		var elo:=int(player.elo)
		_levels[Levels.level(elo)]=elo
		var choice:=int(player.get("avatar_choice",player.get("faceit_avatar_choice",-1)))
		var portrait:=int(player.get("avatar_portrait",player.get("faceit_avatar_portrait",-1)))
		if choice<0 and portrait<0:
			var seed:=str(player.get("avatar_seed",player.get("faceit_avatar_seed",id)))
			var path:=Art.bundled_face_path(seed)
			if not path.is_empty(): _requests[path]=Art.facepack_texture.bind(seed)
		var tag:=str(tags.get(id,""))
		if Art.ClubMarks.MARKS.has(tag):
			_requests[Art.ClubMarks.ROOT+str(Art.ClubMarks.MARKS[tag])]=Art.logo.bind(tag)

# Resolve one optional mark at a time after the ladder. Keep texture reads
# and uploads on the main thread, and scale only private images on the worker.
func _warm_market() -> void:
	if _worker!=null:
		if _worker.is_alive(): return
		Art.warm_club_mark(_tag,_worker.wait_to_finish() as Image)
		_worker=null
		return
	if not _path.is_empty():
		if ResourceLoader.load_threaded_get_status(_path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		var source:=ResourceLoader.load_threaded_get(_path) as Texture2D
		_path=""
		if source==null or Art.has_club_mark(_tag): return
		_worker=Thread.new()
		if _worker.start(Art.ClubMarks.prepare_image.bind(_tag,source.get_image()),Thread.PRIORITY_LOW)!=OK:
			_worker=null
		return
	if _market.is_empty():
		queue_free()
		return
	_tag=_market.pop_front()
	if Art.has_club_mark(_tag): return
	var path:=Art.ClubMarks.ROOT+str(Art.ClubMarks.MARKS[_tag])
	if ResourceLoader.exists(path,"Texture2D") and ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
		_path=path

func _process(_delta: float) -> void:
	# Hand back at most one result per frame. Keep the source alive until
	# the usual loader has stored its final texture in the bounded LRU.
	for path in _pending.keys():
		if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var complete: Callable=_pending[path]
		_pending.erase(path)
		var source:=ResourceLoader.load_threaded_get(path)
		if source!=null: complete.call()
		break
	if not _requests.is_empty() and _pending.size()<2:
		var path: String=_requests.keys()[0]
		if ResourceLoader.exists(path,"Texture2D") and ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
			_pending[path]=_requests[path]
		_requests.erase(path)
	elif _pending.is_empty():
		if _levels.is_empty() or get_parent().startup_complete:
			_warm_market()
			return
		var level: int=_levels.keys()[0]
		Levels.texture(_levels[level])
		_levels.erase(level)

func _exit_tree() -> void:
	if _worker!=null: _worker.wait_to_finish()
	if not _path.is_empty(): ResourceLoader.load_threaded_get(_path)
	for path in _pending: ResourceLoader.load_threaded_get(path)
	_pending.clear()
