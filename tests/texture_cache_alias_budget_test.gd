extends SceneTree

# Cache-only check; separate UI keys never stand in for player identities here.
const Cache = preload("res://scripts/texture_cache.gd")

func _texture(side: int) -> Texture2D:
	var image := Image.create_empty(side,side,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)

func _check_budget_and_key_recency() -> void:
	var shared := _texture(16)
	var other := _texture(16)
	var size := Cache.estimate(shared)
	var cache := Cache.new(3,2*size)
	cache.store("other",other)
	cache.store("first tile label",shared)
	cache.store("second tile label",shared)
	assert(cache.lookup("other")==other)
	assert(int(cache.metrics()["entries"])==3 and int(cache.metrics()["estimated_bytes"])==2*size)
	cache.store("third tile label",shared)
	assert(cache.lookup("first tile label")==null)
	assert(cache.lookup("second tile label")==shared and cache.lookup("other")==other)
	assert(cache.lookup("third tile label")==shared)
	cache.store("second tile label",other)
	assert(cache.lookup("second tile label")==other)
	assert(int(cache.metrics()["entries"])==3 and int(cache.metrics()["estimated_bytes"])==2*size)
	assert(cache.store("second tile label",null)==null and cache.lookup("second tile label")==other)
	cache.clear()
	assert(int(cache.metrics()["entries"])==0 and int(cache.metrics()["estimated_bytes"])==0)

func _check_no_extra_owner() -> void:
	var shared := _texture(16)
	var size := Cache.estimate(shared)
	var vanished := weakref(shared) as WeakRef
	var cache := Cache.new(3,size)
	cache.store("first",shared)
	cache.store("last",shared)
	shared=null
	assert(vanished.get_ref()!=null)
	var different := _texture(16)
	var replacement := weakref(different) as WeakRef
	cache.store("next",different)
	different=null
	assert(cache.lookup("first")==null and cache.lookup("last")==null and vanished.get_ref()==null)
	assert(int(cache.metrics()["entries"])==1 and int(cache.metrics()["estimated_bytes"])==size)
	var oversized := _texture(64)
	assert(cache.store("next",oversized)==oversized and cache.lookup("next")==null)
	assert(replacement.get_ref()==null and int(cache.metrics()["estimated_bytes"])==0)
	var released := weakref(oversized) as WeakRef
	var other_cache := Cache.new(2,2*Cache.estimate(oversized))
	other_cache.store("a",oversized)
	other_cache.store("b",oversized)
	oversized=null
	assert(released.get_ref()!=null)
	other_cache.clear()
	assert(released.get_ref()==null and int(other_cache.metrics()["entries"])==0)

func _check_preferred_budget() -> void:
	var mark:=_texture(16)
	var size:=Cache.estimate(mark)
	var cache:=Cache.new(2,2*size)
	cache.store("mark",mark,true,true)
	cache.store("preview",_texture(16))
	cache.store("other",_texture(16))
	assert(cache.lookup("preview")==null and cache.lookup("mark")==mark)
	cache.store("new mark",_texture(16),true,true)
	cache.store("last mark",_texture(16),true,true)
	assert(cache.lookup("mark")==null and cache.metrics().estimated_bytes==2*size)

func _initialize() -> void:
	_check_preferred_budget()
	_check_budget_and_key_recency()
	_check_no_extra_owner()
	print("PASS: aliases share one charge, keys keep LRU order, and clear/eviction release the last owner")
	quit(0)
