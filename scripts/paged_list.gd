extends VBoxContainer

# Paginate real controls rather than clipping or recreating them.
# An oversized individual card stays accessible; callers split long content.
var body: VBoxContainer
var nav: HBoxContainer
var previous: Button
var next: Button
var counter: Label
var page := 0
var page_count := 1
var _budget := 160.0
var _latest := false
var _first := true
var _queued := false
var _updating := false
var _pages: Array = []
var _rows: Array[Control] = []
var _layout_width := -1.0
var _layout_budget := -1.0
var _fit_scroll: ScrollContainer
var _fit_bottom := 24.0
var _heights: Array[float] = []
var _language := "en"

# Only wrapping labels shape text synchronously for unseen rows. Keep this
# bounded per list; compound and still-changing rows use their real minimum.
const WRAP_CACHE_MIN_ROWS := 16
const WRAP_CACHE_MAX_ROWS := 512
var _cache_width := -1.0
var _cache_wrap := false
var _wrapped_heights := {}
var _watched_fonts := {}
var _used_fonts := {}

static func language_for(node: Node) -> String:
	while node != null:
		if node.has_meta("nr_ui_language"):
			return str(node.get_meta("nr_ui_language"))
		node = node.get_parent()
	return "en"

static func decorate_arrow(button: Button) -> void:
	button.custom_minimum_size = Vector2(38,32)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size",16)

static func update_hints(prev: Button, following: Button, count: Label, index: int, total: int, language: String) -> void:
	var ru := language=="ru"
	prev.tooltip_text = ("Первая страница" if prev.disabled else "Предыдущая страница") if ru else ("First page" if prev.disabled else "Previous page")
	following.tooltip_text = ("Последняя страница" if following.disabled else "Следующая страница") if ru else ("Last page" if following.disabled else "Next page")
	count.tooltip_text = ("Страница %d из %d" if ru else "Page %d of %d") % [index+1,total]
	prev.mouse_default_cursor_shape = Control.CURSOR_ARROW if prev.disabled else Control.CURSOR_POINTING_HAND
	following.mouse_default_cursor_shape = Control.CURSOR_ARROW if following.disabled else Control.CURSOR_POINTING_HAND

func _ready() -> void:
	_language = language_for(self)

func setup(height: float, start_latest: bool = false) -> VBoxContainer:
	_budget = maxf(64.0,height-34.0)
	_latest = start_latest
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",4)
	body = VBoxContainer.new()
	body.name = "PageRows"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",5)
	add_child(body)
	nav = HBoxContainer.new()
	nav.name = "PageNavigation"
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(nav)
	previous = Button.new()
	previous.name = "ListPrevious"
	previous.text = "‹"
	decorate_arrow(previous)
	previous.pressed.connect(func(): select_page(page-1))
	nav.add_child(previous)
	counter = Label.new()
	counter.name = "ListPageCounter"
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.mouse_filter = Control.MOUSE_FILTER_PASS
	nav.add_child(counter)
	next = Button.new()
	next.name = "ListNext"
	next.text = "›"
	decorate_arrow(next)
	next.pressed.connect(func(): select_page(page+1))
	nav.add_child(next)
	nav.hide()
	body.child_entered_tree.connect(_watch_row)
	body.child_order_changed.connect(_schedule)
	resized.connect(_schedule)
	visibility_changed.connect(_schedule)
	_schedule()
	return body

# Opt-in for a list that is the last content on a dedicated page.
# Measure the real viewport after headers/tabs have been laid out.
# The list's own height is deliberately not part of the budget.
func fit_to_viewport(scroll: ScrollContainer, bottom_reserve: float = 24.0) -> void:
	if not is_instance_valid(scroll): return
	if is_instance_valid(_fit_scroll) and _fit_scroll.resized.is_connected(_schedule):
		_fit_scroll.resized.disconnect(_schedule)
	_fit_scroll = scroll
	_fit_bottom = maxf(0.0,bottom_reserve)
	scroll.resized.connect(_schedule)
	if not item_rect_changed.is_connected(_schedule): item_rect_changed.connect(_schedule)
	_schedule()

func _available_budget() -> float:
	if not is_instance_valid(_fit_scroll) or not _fit_scroll.is_ancestor_of(self) or _fit_scroll.size.y<=0.0:
		return _budget
	var top := get_global_rect().position.y-_fit_scroll.get_global_rect().position.y+float(_fit_scroll.scroll_vertical)
	var scrollbar := _fit_scroll.get_h_scroll_bar()
	var scrollbar_height := scrollbar.size.y if scrollbar.visible else 0.0
	var nav_height := maxf(36.0,nav.get_combined_minimum_size().y+float(get_theme_constant("separation")))
	return maxf(64.0,floorf(_fit_scroll.size.y-maxf(0.0,top)-scrollbar_height-_fit_bottom-nav_height))

func _watch_row(node: Node) -> void:
	if node is Control and not node.minimum_size_changed.is_connected(_schedule):
		node.minimum_size_changed.connect(_schedule)
	_schedule()

func _schedule() -> void:
	if _queued or _updating or is_queued_for_deletion():
		return
	_queued = true
	_rebuild.call_deferred()

func _rebuild() -> void:
	_queued = false
	if not is_inside_tree() or not is_instance_valid(body) or not is_visible_in_tree() or is_queued_for_deletion():
		return
	# Hidden wrapping labels otherwise retain their original narrow minimum size.
	# Measure them at the actual list width, then keep page boundaries stable
	# until the width or row identities change (not when a page is shown).
	var width := floorf(size.x)
	if width <= 0.0: return
	var rows: Array[Control] = []
	for node in body.get_children():
		if node is Control and not node.is_queued_for_deletion(): rows.append(node)
	# The fast path is strictly for text shaping. Compound controls still
	# take the original sizing, visibility and page-change path.
	_cache_wrap=rows.size()>=WRAP_CACHE_MIN_ROWS and rows.size()<=WRAP_CACHE_MAX_ROWS
	if not _wrapped_heights.is_empty() and (not _cache_wrap or width!=_cache_width or rows!=_rows):
		_wrapped_heights.clear()
	_cache_width=width
	if not _used_fonts.is_empty(): _used_fonts.clear()
	var heights: Array[float] = []
	for row in rows: heights.append(_row_height(row,width))
	if not _watched_fonts.is_empty(): _prune_fonts()
	var budget := _available_budget()
	# A single page needs no navigation reserve. Avoid an unnecessary second page.
	if is_instance_valid(_fit_scroll):
		var total_height := 0.0
		for height in heights: total_height+=height
		total_height+=maxi(0,rows.size()-1)*float(body.get_theme_constant("separation"))
		var reserve := maxf(36.0,nav.get_combined_minimum_size().y+float(get_theme_constant("separation")))
		if total_height<=budget+reserve: budget+=reserve
	if width == _layout_width and budget == _layout_budget and rows == _rows and heights == _heights:
		return
	var anchor: Variant = null
	if not _pages.is_empty() and not _pages[page].is_empty():
		anchor = _pages[page][0]
	_updating = true
	_layout_width = width
	_layout_budget = budget
	_rows = rows
	_heights = heights
	_pages.clear()
	var current: Array[Control] = []
	var used := 0.0
	var gap := float(body.get_theme_constant("separation"))
	for i in range(_rows.size()):
		var row := _rows[i]
		var height := _heights[i]
		if not current.is_empty() and used+gap+height>budget:
			_pages.append(current)
			current = []
			used = 0.0
		used += (gap if not current.is_empty() else 0.0)+height
		current.append(row)
	if not current.is_empty(): _pages.append(current)
	page_count = maxi(1,_pages.size())
	if _latest or (_first and not _rows.is_empty()):
		page = page_count-1 if _latest else 0
		_first = false
	elif is_instance_valid(anchor):
		for index in range(_pages.size()):
			if anchor in _pages[index]:
				page = index
				break
	_apply_page(clampi(page,0,page_count-1))
	_updating = false

func _invalidate_wrapping() -> void:
	_wrapped_heights.clear()
	_schedule()

func _watch_font(font: Font) -> void:
	var id:=font.get_instance_id()
	_used_fonts[id]=true
	if _watched_fonts.has(id): return
	font.changed.connect(_invalidate_wrapping)
	_watched_fonts[id]=weakref(font)

func _prune_fonts() -> void:
	for id in _watched_fonts.keys():
		if _used_fonts.has(id): continue
		var font:=(_watched_fonts[id] as WeakRef).get_ref() as Font
		if is_instance_valid(font) and font.changed.is_connected(_invalidate_wrapping):
			font.changed.disconnect(_invalidate_wrapping)
		_watched_fonts.erase(id)

func _row_height(row: Control, width: float) -> float:
	if not row is Label or row.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return row.get_combined_minimum_size().y
	# Font measurement works even before a hidden label has received a layout.
	var label := row as Label
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var padding := label.get_theme_stylebox("normal").get_minimum_size()
	var available := maxf(1.0,width-padding.x)
	var line_spacing:=maxi(0,label.get_theme_constant("line_spacing"))
	var minimum:=label.custom_minimum_size.y
	var signature: Array=[]
	var row_id:=0
	if _cache_wrap:
		_watch_font(font)
		row_id=label.get_instance_id()
		signature=[font.get_instance_id(),font_size,available,padding.y,label.autowrap_mode,line_spacing,minimum,label.text]
		var cached: Array=_wrapped_heights.get(row_id,[])
		if not cached.is_empty() and cached[0]==signature: return float(cached[1])
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	if label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART:
		flags |= TextServer.BREAK_ADAPTIVE
	elif label.autowrap_mode == TextServer.AUTOWRAP_ARBITRARY:
		flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_GRAPHEME_BOUND
	var height := font.get_multiline_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,available,font_size,-1,flags).y
	var lines := maxi(1,ceili(height/maxf(1.0,font.get_height(font_size))))
	var measured:=maxf(minimum,ceilf(height+padding.y+line_spacing*(lines-1)))
	if _cache_wrap: _wrapped_heights[row_id]=[signature,measured]
	return measured

func select_page(index: int) -> void:
	if _pages.is_empty(): return
	_latest = false
	# Hidden rows may not emit minimum_size_changed until they become visible.
	_rebuild()
	_updating = true
	_apply_page(clampi(index,0,page_count-1))
	_updating = false

func _apply_page(index: int) -> void:
	page = index
	var shown: Array = _pages[page] if not _pages.is_empty() else []
	for row in _rows:
		if is_instance_valid(row): row.visible = row in shown
	nav.visible = page_count>1
	previous.disabled = page==0
	next.disabled = page>=page_count-1
	counter.text = "%d / %d" % [page+1,page_count]
	update_hints(previous,next,counter,page,page_count,_language)
	body.queue_sort()
	queue_sort()
	var ancestor := get_parent()
	while ancestor!=null and not ancestor is ScrollContainer:
		ancestor=ancestor.get_parent()
	if ancestor is ScrollContainer: ancestor.queue_sort.call_deferred()

# Preserve exact text, including whitespace, and never truncate the remainder.
static func text_pages(text: String, limit: int = 360) -> PackedStringArray:
	var result := PackedStringArray()
	limit = maxi(32,limit)
	var pos := 0
	while pos<text.length():
		var end := mini(text.length(),pos+limit)
		if end<text.length():
			var cut := end
			while cut>pos+limit/2 and not text.substr(cut-1,1) in [" ","\n","\t"]: cut -= 1
			if cut>pos+limit/2: end=cut
		result.append(text.substr(pos,end-pos))
		pos=end
	if result.is_empty(): result.append("")
	return result

static func attach_text(parent: Control, label: Label, text: String, limit: int = 360) -> void:
	var pages := text_pages(text,limit)
	label.text = pages[0]
	label.set_meta("full_text",text)
	label.set_meta("text_pages",pages)
	label.set_meta("text_page",0)
	if pages.size()==1: return
	var row := HBoxContainer.new()
	row.name = "TextPageNavigation"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	var prev := Button.new()
	prev.name = "TextPrevious"
	prev.text = "‹"
	decorate_arrow(prev)
	row.add_child(prev)
	var count := Label.new()
	count.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(count)
	var following := Button.new()
	following.name = "TextNext"
	following.text = "›"
	decorate_arrow(following)
	row.add_child(following)
	var show_page := func(index: int):
		index = clampi(index,0,pages.size()-1)
		label.text = pages[index]
		label.set_meta("text_page",index)
		count.text = "%d / %d" % [index+1,pages.size()]
		prev.disabled = index==0
		following.disabled = index==pages.size()-1
		update_hints(prev,following,count,index,pages.size(),language_for(parent))
	prev.pressed.connect(func(): show_page.call(int(label.get_meta("text_page"))-1))
	following.pressed.connect(func(): show_page.call(int(label.get_meta("text_page"))+1))
	show_page.call(0)
