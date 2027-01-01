extends HBoxContainer

# A browser rebuild can mount the next page before the old one exits the tree.
# Each signal targets this particular node (a bound static callable is not
# per-instance in Godot). Freeing this shell only disconnects its own signals.
var _fit:Callable
var _scroll:ScrollContainer
var _pending:=false

func bind_layout(fit: Callable, scroll: ScrollContainer) -> void:
	_fit=fit
	_scroll=scroll
	scroll.resized.connect(_layout)
	get_window().size_changed.connect(_layout)
	get_tree().node_added.connect(_on_added)
	_layout()
	_layout.call_deferred()

func _layout() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not _fit.is_valid(): return
	_fit.call()
	_queue_type()

func _on_added(node: Node) -> void:
	if node is Control and is_ancestor_of(node): _queue_type()

func _queue_type() -> void:
	if not _pending:
		_pending=true
		_type.call_deferred()

func _type() -> void:
	_pending=false
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_scroll): return
	var window:=get_window()
	var scale_factor:=maxf(.1,float(window.size.x)/maxf(1,window.get_visible_rect().size.x))
	var compact:=_scroll.size.x*scale_factor<=1300
	for node in find_children("*","Control",true,false):
		if not (node is Label or node is Button or node is LineEdit or node is RichTextLabel): continue
		var ctrl:=node as Control
		var rich:=node is RichTextLabel
		var keys:=["normal_font_size","bold_font_size"] if rich else ["font_size"]
		for key:String in keys:
			var meta:="link_relay_authored_"+key
			var original:=int(ctrl.get_meta(meta,ctrl.get_theme_font_size(key)))
			if not ctrl.has_meta(meta):
				if key=="font_size" and ctrl.has_meta(&"_nr_type_size"):
					var pair:Vector2i=ctrl.get_meta(&"_nr_type_size")
					if original==pair.y: original=pair.x
				ctrl.set_meta(meta,original)
			# Physical minimums only for type in a small LINK workspace. No
			# window, theme-scale, simulation or platform preference changes.
			var px:=18 if original>=23 else (14 if original>=16 else 12)
			var target:=maxi(original,ceili(float(px)/scale_factor)) if compact else original
			if ctrl.has_meta("relay_label") and scale_factor>1.10:
				target=clampi(roundi(15.0/scale_factor),12,original)
			if ctrl.get_theme_font_size(key)!=target: ctrl.add_theme_font_size_override(key,target)
		# This scope owns its type, including scaling it back when widened.
		ctrl.set_meta(&"nr_exact_design",true)
		if ctrl is Label and ctrl.name=="LinkRelayOwnName":
			var natural:=ctrl.get_theme_font("font").get_string_size(ctrl.text,HORIZONTAL_ALIGNMENT_LEFT,-1,ctrl.get_theme_font_size("font_size")).x
			(ctrl.get_parent() as Control).custom_minimum_size.x=clampf(ceilf(natural)+8,85,270)
		if ctrl is Label and ctrl.clip_text and not ctrl.text.is_empty() and ctrl.tooltip_text.is_empty():
			ctrl.tooltip_text=ctrl.text
		if ctrl is Button and not ctrl is OptionButton and not ctrl.text.is_empty():
			# Godot's ellipsis removes the intrinsic text width. An inline CTA
			# sharing a row with an expanding sibling must not become an empty
			# pill. Dynamic long roster names retain their own clipping.
			if not ctrl.has_meta("relay_label") and not ctrl.toggle_mode and (ctrl.size_flags_horizontal & Control.SIZE_SHRINK_END or ctrl.get_meta("relay_fit_caption",false)):
				ctrl.clip_text=false
				ctrl.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING

	_fit_row_heights.call_deferred()

# Buttons do not include anchored subtitle / avatar containers in their
# intrinsic minimum. Measure the final text, not the old fixed row height.
# This keeps the entire hit rectangle around every visible line on resize.
func _fit_row_heights() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	for raw in find_children("*","Button",true,false):
		var b:=raw as Button
		# AnchoredButtonFit owns both the authored minimum and the content
		# measurement. A second resize here can override its next reflow.
		if b.get_child_count()==0 or b.has_meta(preload("res://scripts/ui_anchored_button_fit.gd").META_KEY): continue
		var required:=0.0
		for child in b.get_children():
			var inset:=child as MarginContainer
			if inset==null or not inset.visible or inset.anchor_right<.99 or inset.anchor_bottom<.99: continue
			required=maxf(required,ceilf(inset.get_combined_minimum_size().y)+6.0)
		if required<=0.0: continue
		if not b.has_meta("relay_authored_height"): b.set_meta("relay_authored_height",b.custom_minimum_size.y)
		var wanted:=maxf(float(b.get_meta("relay_authored_height")),required)
		if absf(b.custom_minimum_size.y-wanted)>.5: b.custom_minimum_size.y=wanted

func _exit_tree() -> void:
	var win:=get_window()
	if is_instance_valid(win) and win.size_changed.is_connected(_layout): win.size_changed.disconnect(_layout)
	if is_instance_valid(_scroll) and _scroll.resized.is_connected(_layout): _scroll.resized.disconnect(_layout)
	var tree:=get_tree()
	if tree!=null and tree.node_added.is_connected(_on_added): tree.node_added.disconnect(_on_added)
	_fit=Callable()
