extends RefCounted
## Presentation only: no timers for game rules, no input delay, no layout motion.
## Tweens are bound to their target and cancelled on rapid navigation.

const REVEAL := &"_nr_motion_reveal"
const ALPHA := &"_nr_motion_alpha"
const FEEDBACK := &"_nr_motion_feedback"
const WATCH := &"_nr_motion_lifecycle"

static func enabled(root: Node) -> bool:
	return is_instance_valid(root) and root.get("animate_pages")==true

# Locally rebuilt widgets can inherit the root's animation preference without
# holding a reference to the game controller.
static func enabled_in_tree(node: Node) -> bool:
	while is_instance_valid(node):
		var preference: Variant = node.get("animate_pages")
		if preference is bool: return preference
		node=node.get_parent()
	return false

# Reused controls can leave the tree without being freed. Restore their
# authored colors before detachment and when a parent hides them.
static func _watch_lifecycle(control: Control) -> void:
	if control.has_meta(WATCH): return
	control.set_meta(WATCH,true)
	control.tree_exiting.connect(func(): _restore_control(control))
	control.visibility_changed.connect(func():
		if not control.is_visible_in_tree(): _restore_control(control))

static func _restore_control(control: Control) -> void:
	reset(control)
	if control is Button: clear_feedback(control as Button)

static func reset(control: Control) -> void:
	if not is_instance_valid(control) or not control.has_meta(REVEAL): return
	var old: Tween = control.get_meta(REVEAL)
	if old!=null and old.is_valid(): old.kill()
	control.modulate.a=float(control.get_meta(ALPHA,1.0))
	control.remove_meta(REVEAL)
	control.remove_meta(ALPHA)

static func reveal(control: Control, duration: float = 0.12, strength: float = 0.86) -> Tween:
	if not is_instance_valid(control): return null
	reset(control)
	if control.is_queued_for_deletion() or not control.is_inside_tree() or not control.is_visible_in_tree(): return null
	_watch_lifecycle(control)
	var alpha := control.modulate.a
	if alpha<=0.0: return null
	control.set_meta(ALPHA,alpha)
	control.modulate.a=alpha*strength
	var tween := control.create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	control.set_meta(REVEAL,tween)
	tween.tween_property(control,"modulate:a",alpha,duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var tween_id:=tween.get_instance_id()
	tween.finished.connect(func():
		if is_instance_valid(control) and control.has_meta(REVEAL) and control.get_meta(REVEAL).get_instance_id()==tween_id:
			control.remove_meta(REVEAL)
			control.remove_meta(ALPHA))
	return tween

static func watch_tabs(tabs: TabContainer, root: Node) -> void:
	if tabs.has_meta(&"_nr_motion_tabs"): return
	tabs.set_meta(&"_nr_motion_tabs",true)
	tabs.tab_changed.connect(func(index: int):
		if index<0 or index>=tabs.get_tab_count(): return
		# Hidden tabs must not keep running transitions after rapid switching.
		for i in range(tabs.get_tab_count()):
			if i!=index: reset(tabs.get_tab_control(i))
		if not enabled(root) or not tabs.is_visible_in_tree(): return
		var page := tabs.get_tab_control(index)
		reveal(page,0.11,0.88))

# Animate authored content only, not the native window frame or its hit area.
# PopupMenu and native dialogs without authored content need no extra tween.
static func watch_window(window: Window, root: Node) -> void:
	if window.has_meta(&"_nr_motion_window"): return
	window.set_meta(&"_nr_motion_window",true)
	window.visibility_changed.connect(func():
		if window.visible:
			_reveal_window(window,root)
		else:
			for child in window.get_children():
				if child is Control: reset(child))
	if window.visible: _reveal_window(window,root)

static func _reveal_window(window: Window, root: Node) -> void:
	if not enabled(root): return
	for child in window.get_children():
		if child is Control and child.visible:
			reveal(child,0.12,0.84)

# Only the hovered button receives feedback. No per-button processing, no
# layout scaling and no mutation of theme resources or click handling.
static func feedback(button: Button, target: Color, duration: float = 0.075) -> void:
	if not is_instance_valid(button): return
	if button.is_queued_for_deletion() or not button.is_inside_tree() or not button.is_visible_in_tree():
		clear_feedback(button)
		return
	if button.has_meta(FEEDBACK):
		var old: Tween = button.get_meta(FEEDBACK)
		if old!=null and old.is_valid(): old.kill()
	elif button.self_modulate!=Color.WHITE:
		return # Preserve authored color effects.
	if button.self_modulate==target:
		if target==Color.WHITE and button.has_meta(FEEDBACK): button.remove_meta(FEEDBACK)
		return
	_watch_lifecycle(button)
	var tween := button.create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	button.set_meta(FEEDBACK,tween)
	tween.tween_property(button,"self_modulate",target,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if target==Color.WHITE:
		var tween_id:=tween.get_instance_id()
		tween.finished.connect(func():
			if is_instance_valid(button) and button.has_meta(FEEDBACK) and button.get_meta(FEEDBACK).get_instance_id()==tween_id:
				button.remove_meta(FEEDBACK))

static func clear_feedback(button: Button) -> void:
	if not is_instance_valid(button) or not button.has_meta(FEEDBACK): return
	var old: Tween = button.get_meta(FEEDBACK)
	if old!=null and old.is_valid(): old.kill()
	button.self_modulate=Color.WHITE
	button.remove_meta(FEEDBACK)
