extends Node

const Art=preload("res://scripts/visual_assets.gd")
const Loadout=preload("res://scripts/dm_loadout_art.gd")

# One capture in flight. The scene never waits for optional artwork and
# neither the renderer nor the bounded texture caches run on the worker.
var _paths:=Art.MAP_PHOTOS.values()
var _weapons:=Loadout.FILES.keys()
var _worker: Thread
var _path: String
var _importing:=false
var _waiting: Dictionary={}
const JOB:=&"site_art_loader"

func _ready() -> void:
	get_parent().set_meta(JOB,self)

# A cold page or an eviction can beat startup prefetch. Share the in-flight
# photo across cards without holding the page, its controls or its career.
static func map_texture(host: Node,map_name: String) -> Texture2D:
	var key:=map_name.strip_edges().to_upper()
	var path:=str(Art.MAP_PHOTOS.get(key,""))
	if path.is_empty() or Art.has_map_photo(path) or OS.has_feature("web") or not is_instance_valid(host) or not host.is_inside_tree():
		return Art.map_art(key)
	return _loader(host)._request(path)

# Imported inventory previews share the same bounded queue as the maps.
# Unlike maps, retain catalogue order so the first visible row loads first.
static func skin_texture(host: Node,path: String) -> Texture2D:
	var cached:=Art.cached_skin_preview(path)
	if cached!=null: return cached
	if OS.has_feature("web") or not is_instance_valid(host) or not host.is_inside_tree():
		return Art.skin_preview(path)
	return _loader(host)._request(path,true)

static func _loader(host: Node) -> Node:
	var job: Node=host.get_meta(JOB) if host.has_meta(JOB) else null
	if not is_instance_valid(job) or job.is_queued_for_deletion():
		job=new()
		job._paths.clear()
		job._weapons.clear()
		host.add_child(job,false,Node.INTERNAL_MODE_BACK)
	return job

func _request(path: String,skin: bool=false) -> Texture2D:
	if not _waiting.has(path):
		_waiting[path]=AtlasTexture.new()
		if skin:
			_paths.append(path)
		elif path!=_path:
			_paths.erase(path)
			_paths.push_front(path)
	return _waiting[path]

func _publish(imported: Texture2D=null) -> void:
	if _waiting.has(_path):
		# The atlas spans the entire original. Godot notifies all live
		# TextureRects on assignment, even after rapid tab changes.
		var photo: AtlasTexture=_waiting[_path]
		if _path.begins_with("res://assets/skins/"):
			photo.atlas=Art.skin_preview(_path,imported)
		else:
			photo.atlas=Art.map_art(Art.MAP_PHOTOS.find_key(_path))
		_waiting.erase(_path)
	_path=""

func _process(_delta: float) -> void:
	if _importing:
		if ResourceLoader.load_threaded_get_status(_path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		_importing=false
		var texture:=ResourceLoader.load_threaded_get(_path) as Texture2D
		if _path in Art.MAP_PHOTOS.values(): Art.warm_imported_map(_path,texture)
		_publish(texture)
		# Start the next import in the same frame, with one upload per frame.
	if _worker!=null:
		if _worker.is_alive(): return
		var image:=_worker.wait_to_finish() as Image
		_worker=null
		Art.warm_map_photo(_path,image)
		_publish()
		return
	if not _paths.is_empty():
		_path=_paths.pop_front()
		if _path.begins_with("res://assets/skins/"):
			_importing=ResourceLoader.load_threaded_request(_path,"Texture2D")==OK
			if not _importing: _publish()
			return
		if Art.has_map_photo(_path):
			_publish()
			return
		# Exported packs can contain only the imported texture.
		if not FileAccess.file_exists(_path):
			if ResourceLoader.exists(_path,"Texture2D"):
				_importing=ResourceLoader.load_threaded_request(_path,"Texture2D")==OK
			if not _importing: _publish()
			return
		_worker=Thread.new()
		if _worker.start(Art.decode_map_photo.bind(_path),Thread.PRIORITY_LOW)!=OK:
			_worker=null
			_publish()
		return
	# Keep inventory uploads separate and only do them under the loading screen.
	if not _weapons.is_empty() and not get_parent().startup_complete:
		Loadout.icon(_weapons.pop_front())
		return
	queue_free()

func _exit_tree() -> void:
	var host:=get_parent()
	if host.has_meta(JOB) and host.get_meta(JOB)==self: host.remove_meta(JOB)
	if _importing:
		ResourceLoader.load_threaded_get(_path)
		_importing=false
	if _worker!=null:
		_worker.wait_to_finish()
		_worker=null
