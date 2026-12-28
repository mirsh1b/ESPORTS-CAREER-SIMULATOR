extends SceneTree

const Home = preload("res://scripts/career_home_view.gd")
var size_changes := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720)
	await process_frame
	var career := Control.new()
	root.add_child(career)
	var home := Home.new(false,career)
	career.add_child(home)
	home.size=Vector2(2100,1020)
	home.present({"day":"День 1","letter":4})
	for i in 3: await process_frame
	var arena:=home._artwork
	var extent:=arena.size
	assert(extent.x>100 and home._sky.get_child_count()==Home.Arena.Layer.size())
	assert(home.letter_id==4)
	print("OVERVIEW first layout ",extent)
	home.free()
	assert(is_instance_valid(arena))
	arena.size_changed.connect(func(): size_changes+=1)
	home=Home.new(false,career)
	career.add_child(home)
	home.present({"day":"День 2"})
	# Sidebar and scrollbar geometry can change several times in one frame.
	for width in [1800,1890,1990,2100]:
		home.size=Vector2(width,1020)
	for i in 3: await process_frame
	assert(home._artwork==arena and home._painting.texture==arena.get_texture())
	assert(home._sky.get_child_count()==Home.Arena.Layer.size() and size_changes==0)
	assert(home.letter_id==0 and not home._letter.visible and home._day.text=="День 2")
	print("OVERVIEW reused arena with fresh career data")
	home.size=Vector2(1650,1040)
	home.size=Vector2(1460,1040)
	for i in 3: await process_frame
	assert(arena.size!=extent and size_changes==1)
	assert(home._sky.size==home._hero.size)
	career.free()
	assert(not is_instance_valid(arena))
	print("PASS: arena reused, resized once and released with its career")
	quit(0)
