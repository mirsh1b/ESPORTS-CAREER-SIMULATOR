extends VBoxContainer
# Data-first pagination: only the current page owns controls and closures.
const Hints=preload("res://scripts/paged_list.gd")
var body: VBoxContainer
var nav: HBoxContainer
var previous: Button
var next: Button
var counter: Label
var page:=0
var page_count:=1
var _count:=0
var _per_page:=8
var _renderer:=Callable()

func setup(count: int,per_page: int,renderer: Callable,initial_page: int = 0) -> void:
	_count=maxi(0,count)
	_per_page=maxi(1,per_page)
	_renderer=renderer
	page_count=maxi(1,ceili(float(_count)/float(_per_page)))
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",4)
	body=VBoxContainer.new()
	body.name="PageRows"
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",5)
	add_child(body)
	nav=HBoxContainer.new()
	nav.name="PageNavigation"
	nav.alignment=BoxContainer.ALIGNMENT_CENTER
	add_child(nav)
	previous=Button.new()
	previous.name="ListPrevious"
	previous.text="‹"
	Hints.decorate_arrow(previous)
	previous.pressed.connect(_turn.bind(-1))
	nav.add_child(previous)
	counter=Label.new()
	counter.name="ListPageCounter"
	counter.mouse_filter=Control.MOUSE_FILTER_PASS
	nav.add_child(counter)
	next=Button.new()
	next.name="ListNext"
	next.text="›"
	Hints.decorate_arrow(next)
	next.pressed.connect(_turn.bind(1))
	nav.add_child(next)
	select_page(initial_page)

func _turn(delta: int) -> void:
	select_page(page+delta)

func select_page(index: int) -> void:
	if not is_instance_valid(body) or not _renderer.is_valid(): return
	page=clampi(index,0,page_count-1)
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var first:=page*_per_page
	_renderer.call(body,first,mini(first+_per_page,_count))
	nav.visible=page_count>1
	previous.disabled=page==0
	next.disabled=page==page_count-1
	counter.text="%d / %d"%[page+1,page_count]
	Hints.update_hints(previous,next,counter,page,page_count,Hints.language_for(self))

func _exit_tree() -> void:
	_renderer=Callable()
