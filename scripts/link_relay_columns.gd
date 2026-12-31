extends Container

# Relay is one conversation canvas with two independently scrollable rails.
# A narrow workspace reflows the two rails above the full-width conversation.
# Move rectangles, not nodes: focus, read observers and drafts survive resizing.
const GAP := 16.0
var viewport_scroll: ScrollContainer
var _mode := 0
var _viewport_height := 500.0
var _available_width := 1200.0
var _compact := false

# Physical extent of the allocated scroll area, not monitor resolution.
# The same logical viewport can be used by both 720p and 1080p windows.
static func display_scale(ctrl: Control) -> float:
	var win:=ctrl.get_window()
	if win==null: return 1.0
	return maxf(0.1,float(win.size.x)/maxf(1.0,win.get_visible_rect().size.x))

func configure(scroll: ScrollContainer) -> void:
	viewport_scroll=scroll
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.resized.connect(_measure)
	if get_window()!=null: get_window().size_changed.connect(_measure)
	resized.connect(_measure)
	_measure.call_deferred()

func mount(frame: PanelContainer) -> void:
	var index:=get_child_count()
	if index!=0 and index!=2:
		add_child(frame)
		frame.minimum_size_changed.connect(_refresh_minimum)
		return
	var pane:=ScrollContainer.new()
	pane.name="RelayDirectoryScroll" if index==0 else "RelayContextScroll"
	pane.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	pane.follow_focus=true
	pane.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	add_child(pane)
	pane.add_child(frame)
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.minimum_size_changed.connect(_refresh_minimum)

func _refresh_minimum() -> void:
	update_minimum_size()
	queue_sort()

func _measure() -> void:
	if not is_inside_tree() or not is_instance_valid(viewport_scroll): return
	# Absolute top of the canvas in the scroll document, independent of scrolling.
	var inset:=global_position.y-viewport_scroll.global_position.y+float(viewport_scroll.scroll_vertical)
	var available:=maxf(340.0,viewport_scroll.size.y-maxf(0.0,inset)-(90.0 if name=="LinkPrivateWorkspace" else 18.0))
	var physical_width:=viewport_scroll.size.x*display_scale(viewport_scroll)
	var mode:=2 if size.x<680.0 else (1 if size.x<1015.0 or physical_width<=1050.0 else 0)
	var compact:=physical_width<=1300.0
	if _mode!=mode or _compact!=compact or absf(available-_viewport_height)>1.0 or absf(size.x-_available_width)>1.0:
		_mode=mode
		_compact=compact
		_viewport_height=available
		_available_width=size.x
		_refresh_minimum()

func _center_min_y() -> float:
	var mid:=get_child(1) as Control if get_child_count()>1 else null
	return maxf(330.0,mid.get_combined_minimum_size().y) if mid!=null else 330.0

func _upper_height() -> float:
	return clampf((165.0 if _mode==1 else 130.0)/display_scale(self),180.0,_viewport_height*.32)

func _get_minimum_size() -> Vector2:
	var upper:=_upper_height() if is_inside_tree() else 220.0
	var rows:=0 if _mode==0 else (1 if _mode==1 or get_child_count()<3 else 2)
	return Vector2(0,maxf(_viewport_height, _center_min_y()+rows*(upper+GAP)))

func _place(index: int, x: float,y: float,w: float,ht: float) -> void:
	if index>=get_child_count(): return
	var child:=get_child(index) as Control
	if child!=null: fit_child_in_rect(child,Rect2(x,y,maxf(0,w),maxf(0,ht)))

func _notification(what: int) -> void:
	if what!=NOTIFICATION_SORT_CHILDREN or get_child_count()==0: return
	var w:=size.x
	var ht:=size.y
	var context:=get_child_count()>=3
	if _mode==0:
		var scale_factor:=display_scale(self)
		var list_w:=clampf((200.0 if _compact else 250.0)/scale_factor,180.0,w*.26)
		var side_w:=clampf((220.0 if _compact else 260.0)/scale_factor,180.0,w*.27)
		if name=="LinkPrivateWorkspace":
			list_w=clampf(w*.238,258,452)
			side_w=clampf(w*.207,248,386)
		# The center keeps its actual controls, even in a short desktop browser.
		var mid:=get_child(1) as Control if get_child_count()>1 else null
		var mid_min:=mid.get_combined_minimum_size().x if mid!=null else 0.0
		if context and w-list_w-side_w-2.0*GAP<mid_min:
			list_w=minf(list_w,maxf(178.0,(w-mid_min-2.0*GAP)*.49))
			side_w=minf(side_w,maxf(180.0,w-mid_min-list_w-2.0*GAP))
		var tail:=side_w+GAP if context else 0.0
		_place(0,0,0,list_w,ht)
		_place(1,list_w+GAP,0,w-list_w-GAP-tail,ht)
		if context: _place(2,w-side_w,0,side_w,ht)
	elif _mode==1:
		var top:=_upper_height()
		var half:=(w-GAP)*.5 if context else w
		_place(0,0,0,half,top)
		if context: _place(2,half+GAP,0,half,top)
		_place(1,0,top+GAP,w,ht-top-GAP)
	else:
		var top:=_upper_height()
		_place(0,0,0,w,top)
		if context: _place(2,0,top+GAP,w,top)
		var y:=(top+GAP)*(2 if context else 1)
		_place(1,0,y,w,ht-y)
