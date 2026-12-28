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

func _process(_delta: float) -> void:
	if _importing:
		if ResourceLoader.load_threaded_get_status(_path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		_importing=false
		Art.warm_imported_map(_path,ResourceLoader.load_threaded_get(_path) as Texture2D)
		return
	if _worker!=null:
		if _worker.is_alive(): return
		var image:=_worker.wait_to_finish() as Image
		_worker=null
		Art.warm_map_photo(_path,image)
		return
	if not _paths.is_empty():
		_path=_paths.pop_front()
		if Art.has_map_photo(_path): return
		# Exported packs can contain only the imported texture.
		if not FileAccess.file_exists(_path):
			if ResourceLoader.exists(_path,"Texture2D"):
				_importing=ResourceLoader.load_threaded_request(_path,"Texture2D")==OK
			return
		_worker=Thread.new()
		if _worker.start(Art.decode_map_photo.bind(_path),Thread.PRIORITY_LOW)!=OK:
			_worker=null
		return
	# Keep inventory uploads separate and only do them under the loading screen.
	if not _weapons.is_empty() and not get_parent().startup_complete:
		Loadout.icon(_weapons.pop_front())
		return
	queue_free()

func _exit_tree() -> void:
	if _importing:
		ResourceLoader.load_threaded_get(_path)
		_importing=false
	if _worker!=null:
		_worker.wait_to_finish()
		_worker=null
