extends Node

# Reading is a UI action, not a calendar tick. Track only rendered unread
# messages while the game window is focused, and batch the receipt mutation.
# No simulated time, RNG, full roster scan, or automatic rebuild.
var host: Control
var rows: Array=[]
var on_read: Callable
var elapsed:=0.0
var career_ref: Dictionary
var page_at_attach: String
var workspace_at_attach: bool
var born_ms:=0
var last_sample_ms:=-1
var jump_button: Button
var latest_button: Button
var navigation_scroll: ScrollContainer
var markers: Dictionary={}

static func attach(ui: Control,parent: Control,callback: Callable) -> Node:
	var observer=load("res://scripts/chat_read_visibility.gd").new()
	observer.host=ui
	observer.career_ref=ui.career
	observer.page_at_attach=str(ui.active_page)
	observer.workspace_at_attach=bool(ui.faceit_workspace)
	observer.on_read=callback
	parent.add_child(observer)
	return observer

func watch(control: Control,key: int,marker_parent: Control=null) -> void:
	if key<0: return
	rows.append({"node":control,"key":key,"visible_since":-1})
	if marker_parent!=null:
		var marker:=Label.new()
		marker.text="●  НОВОЕ" if host.ui_language=="ru" else "●  NEW"
		marker.add_theme_color_override("font_color",Color("#60cce0"))
		marker.add_theme_font_size_override("font_size",11)
		marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
		marker_parent.add_child(marker)
		markers[key]=marker
	_update_navigation()
	set_process(true)

func _ready() -> void:
	name="ChatReadObserver"
	born_ms=Time.get_ticks_msec()
	add_to_group("chat_read_observers")
	set_process(not rows.is_empty())

func _can_observe() -> bool:
	if not is_instance_valid(host) or not host.is_visible_in_tree() or not host.get_window().has_focus(): return false
	if not is_same(host.career,career_ref) or str(host.active_page)!=page_at_attach or bool(host.faceit_workspace)!=workspace_at_attach: return false
	if not is_inside_tree() or is_queued_for_deletion() or host.match_busy or host.activity_busy or host.planner_running or host.room_open or host.close_requested or host.closing_career: return false
	if not is_instance_valid(get_parent()) or get_parent().is_queued_for_deletion(): return false
	for window in host.find_children("*","Window",true,false):
		if window is Window and window.visible: return false
	return true

static func _visible(control: Control) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree(): return false
	var rect:=control.get_global_rect()
	if rect.size.x<=0.0 or rect.size.y<=0.0: return false
	var clipped:=rect.intersection(control.get_viewport_rect())
	var parent:=control.get_parent()
	while parent is Control:
		var box:=parent as Control
		if box is ScrollContainer or box.clip_contents:
			clipped=clipped.intersection(box.get_global_rect())
		if not clipped.has_area(): return false
		parent=parent.get_parent()
	# Long bubbles can exceed a viewport: require at least 75% of their
	# height or 100 visible pixels, and most of their width.
	return clipped.size.y>=minf(rect.size.y*0.75,100.0) and clipped.size.x>=rect.size.x*0.75

func _process(delta: float) -> void:
	elapsed+=delta
	if elapsed<0.25: return
	elapsed=0.0
	if rows.is_empty():
		set_process(false)
		return
	if not _can_observe():
		last_sample_ms=-1
		for item in rows: item["visible_since"]=-1
		return
	var ready: Array=[]
	var now:=Time.get_ticks_msec()
	# A suspended or stalled frame is not continuous visual exposure.
	if last_sample_ms<0 or now-last_sample_ms>600:
		for item in rows: item["visible_since"]=-1
	last_sample_ms=now
	for item in rows.duplicate():
		var control=item["node"]
		if not is_instance_valid(control) or control.is_queued_for_deletion():
			markers.erase(int(item["key"]))
			rows.erase(item)
			continue
		if not _visible(control):
			item["visible_since"]=-1
			continue
		if int(item["visible_since"])<0: item["visible_since"]=now
		if now-int(item["visible_since"])>=750:
			ready.append(int(item["key"]))
	if not ready.is_empty() and on_read.is_valid():
		var result: Variant=on_read.call(ready)
		var confirmed: Array=result.get("confirmed",[]) if result is Dictionary else (ready if result==true else [])
		for item in rows.duplicate():
			if int(item["key"]) in confirmed: rows.erase(item)
			elif int(item["key"]) in ready: item["visible_since"]=now
		for key in confirmed:
			var marker=markers.get(key)
			if is_instance_valid(marker):
				marker.text="✓  ПРОЧИТАНО" if host.ui_language=="ru" else "✓  READ"
				marker.add_theme_color_override("font_color",Color("#a3aec5"))
			markers.erase(key)
		# The read watermark is live state. Reading does not change the
		# next career autosave deadline.
	_update_navigation()
	if rows.is_empty(): set_process(false)

static func stamp(c: Dictionary) -> int:
	return (int(c.get("day",1))-1)*1440+clampi(int(c.get("calendar",{}).get("minute",0)),0,1439)

static func delivery(ru: bool,read: bool,at: Variant=null) -> String:
	if not read: return "Отправлено" if ru else "Sent"
	if not (at is int or at is float) or not is_finite(float(at)) or float(at)<0.0 or float(at)>9007199254740991.0 or floor(float(at))!=float(at): return "Прочитано" if ru else "Read"
	var minute:=int(at)
	return ("Прочитано · D%d %02d:%02d" if ru else "Read · D%d %02d:%02d")%[floori(float(minute)/1440.0)+1,floori(float(posmod(minute,1440))/60.0),posmod(minute,60)]

# A focus-out event resets continuous exposure even if it happens between
# two 250 ms samples. Time spent in another window never counts.
func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		for item in rows: item["visible_since"]=-1


# Navigation is only a scroll action. It never advances a read watermark.
# Search-hidden rows remain unread and are not jump targets.
func navigation(parent: Control,scroll: ScrollContainer) -> void:
	if not is_instance_valid(scroll): return
	navigation_scroll=scroll
	var bar:=HBoxContainer.new()
	bar.name="ChatUnreadNavigation"
	bar.add_theme_constant_override("separation",8)
	parent.add_child(bar)
	if scroll.get_parent()==parent: parent.move_child(bar,scroll.get_index())
	jump_button=Button.new()
	jump_button.name="ChatJumpUnread"
	jump_button.text="↓ К непрочитанным" if host.ui_language=="ru" else "↓ Jump to unread"
	jump_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	jump_button.pressed.connect(jump_unread)
	bar.add_child(jump_button)
	latest_button=Button.new()
	latest_button.name="ChatJumpLatest"
	latest_button.text="↓ Последние" if host.ui_language=="ru" else "↓ Latest"
	latest_button.pressed.connect(func():
		if is_instance_valid(navigation_scroll):
			navigation_scroll.set_deferred("scroll_vertical",int(navigation_scroll.get_v_scroll_bar().max_value)))
	bar.add_child(latest_button)
	_update_navigation()

func _jumpable(item: Dictionary) -> bool:
	var control=item.get("node")
	return is_instance_valid(control) and control.is_visible_in_tree() and not control.is_queued_for_deletion()

func _update_navigation() -> void:
	if not is_instance_valid(jump_button): return
	var count:=0
	for item in rows:
		if _jumpable(item): count+=1
	jump_button.disabled=count==0
	jump_button.text=("↓ К непрочитанным · %d" if host.ui_language=="ru" else "↓ Jump to unread · %d")%count
	jump_button.tooltip_text=("Только непрочитанные сообщения в открытой истории" if host.ui_language=="ru" else "Unread messages in the currently loaded history")

func jump_unread() -> void:
	if not is_instance_valid(navigation_scroll): return
	for item in rows:
		if not _jumpable(item): continue
		var control: Control=item["node"]
		navigation_scroll.ensure_control_visible(control)
		return

# Fast career clocks must not rebuild a visible chat every 750 ms before
# its continuous read timer can finish. Bound grace to 1.3 s per observer.
func protects_refresh(ui: Control) -> bool:
	if host!=ui or rows.is_empty() or Time.get_ticks_msec()-born_ms>=1300 or not _can_observe(): return false
	for item in rows:
		if _jumpable(item) and _visible(item["node"]): return true
	return false


# A batch can contain stale or rejected rows. Only the exact persisted
# receipt may turn a NEW marker into READ; a bool for the whole batch
# cannot prove that every requested row was accepted.
static func confirmed(entries: Array,keys: Array,field: String,predicate: Callable) -> Array:
	var result: Array=[]
	for entry in entries:
		if not entry is Dictionary: continue
		var key: Variant=entry.get(field,-1)
		if not (key is int or key is float) or not is_finite(float(key)) or floor(float(key))!=float(key): continue
		var serial:=int(key)
		if serial in keys and serial not in result and predicate.call(entry): result.append(serial)
	return result
