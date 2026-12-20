extends RefCounted

# Fit a terminal region to actual available logical pixels. No font scaling,
# frame polling, data truncation or outer-scroll disabling.
class Budget extends Node:
	var target: Control
	var viewport_scroll: ScrollContainer
	var pending := false
	var footer_height := 0.0

	func _ready() -> void:
		viewport_scroll.resized.connect(_schedule)
		target.item_rect_changed.connect(_schedule)
		_schedule()

	func _schedule() -> void:
		if pending or not is_inside_tree(): return
		pending=true
		_fit.call_deferred()

	func _fit() -> void:
		pending=false
		if not is_instance_valid(target) or not is_instance_valid(viewport_scroll) or not target.is_inside_tree(): return
		if not viewport_scroll.is_ancestor_of(target): return
		var top := target.get_global_rect().position.y-viewport_scroll.get_global_rect().position.y+float(viewport_scroll.scroll_vertical)
		var horizontal := viewport_scroll.get_h_scroll_bar()
		var reserve := horizontal.size.y if horizontal.visible else 0.0
		var height := maxf(168.0,floorf(viewport_scroll.size.y-top-reserve-footer_height-10.0))
		if absf(target.custom_minimum_size.y-height)>0.5:
			target.custom_minimum_size.y=height

static func attach(ui,body: Control,footer_height: float=0.0) -> void:
	if not is_instance_valid(ui.page_scroll): return
	var fit := Budget.new()
	fit.name="ViewportHeightBudget"
	fit.target=body
	fit.footer_height=footer_height
	fit.viewport_scroll=ui.page_scroll
	body.add_child(fit)

static func scroller(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	parent.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",6)
	scroll.add_child(body)
	return body

static func tabs(ui,parent: Control,key: String,titles: Array,fit_height: bool=true) -> Array:
	var tabs_node := TabContainer.new()
	tabs_node.name=key+"Views"
	tabs_node.use_hidden_tabs_for_min_size=false
	tabs_node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tabs_node.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(tabs_node)
	var views: Array=[]
	for i in range(titles.size()):
		var tab := VBoxContainer.new()
		tab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tab.size_flags_vertical=Control.SIZE_EXPAND_FILL
		tabs_node.add_child(tab)
		tabs_node.set_tab_title(i,str(titles[i]))
		views.append(scroller(tab))
	tabs_node.current_tab=clampi(int(ui.get_meta(key,0)),0,views.size()-1)
	tabs_node.tab_changed.connect(func(index: int): ui.set_meta(key,index))
	if fit_height: attach(ui,tabs_node)
	return views
