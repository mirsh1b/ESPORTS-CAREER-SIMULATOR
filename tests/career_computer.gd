extends RefCounted

# Saved careers open in the apartment. Browser tests follow the same wake-up
# and F6 transition as the player without bypassing the normal input guards.
static func enter(tree:SceneTree) -> void:
	var game:=tree.current_scene
	var layer:=game.get_node("ApartmentLayer")
	var host:=layer.get_child(0)
	assert(host.get("state")=="room" and not game.can_process())
	var actor:Node=host.get("actor")
	var deadline:=Time.get_ticks_msec()+15000
	while actor.get("mode")=="busy" and Time.get_ticks_msec()<deadline:
		await tree.physics_frame
	assert(actor.get("mode")=="walk")
	var key:=InputEventKey.new()
	key.keycode=KEY_F6
	key.physical_keycode=KEY_F6
	key.pressed=true
	tree.root.push_input(key,true)
	key=key.duplicate()
	key.pressed=false
	tree.root.push_input(key,true)
	await tree.process_frame
	assert(host.get("state")=="computer" and game.can_process())
