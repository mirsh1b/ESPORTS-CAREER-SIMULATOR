extends SceneTree
const Pager = preload("res://scripts/paged_list.gd")
func _initialize() -> void:
	call_deferred("_run")
func settle() -> void:
	for i in range(6): await process_frame
func _run() -> void:
	var host := VBoxContainer.new()
	host.size = Vector2(500,500)
	host.set_meta("nr_ui_language","ru")
	root.add_child(host)
	var pager := Pager.new()
	var body := pager.setup(180)
	host.add_child(pager)
	for i in range(25):
		var b := Button.new()
		b.name = "Record%d" % i
		b.text = "Record %d" % i
		b.custom_minimum_size.y = 25
		body.add_child(b)
	await settle()
	assert(pager.page_count>1)
	assert(pager.previous.disabled and pager.previous.tooltip_text=="Первая страница")
	assert(not pager.next.disabled and pager.next.tooltip_text=="Следующая страница")
	assert(pager.counter.tooltip_text=="Страница 1 из %d"%pager.page_count)
	var seen := {}
	for index in range(pager.page_count):
		pager.select_page(index)
		await settle()
		for child in body.get_children():
			if child.is_visible_in_tree():
				assert(not seen.has(child.name))
				seen[child.name]=true
	assert(seen.size()==25)
	assert(pager.next.disabled and pager.next.tooltip_text=="Последняя страница")
	assert(pager.previous.tooltip_text=="Предыдущая страница")
	# Wrapped labels used to change page boundaries when first revealed.
	var wrap_host := VBoxContainer.new()
	wrap_host.size = Vector2(700,500)
	root.add_child(wrap_host)
	var wrap_pager := Pager.new()
	var wrap_body := wrap_pager.setup(240)
	wrap_host.add_child(wrap_pager)
	var shared_font:=FontVariation.new()
	shared_font.base_font=wrap_host.get_theme_default_font()
	for i in range(100):
		var row := Label.new()
		row.add_theme_font_override("font",shared_font)
		row.name = "Activity%d" % i
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.text = "Record %03d · 09:00 → 10:00 · Training and calendar activity" % i
		wrap_body.add_child(row)
	await settle()
	var pages := wrap_pager.page_count
	assert(pages>1 and pages<25,"Hidden labels must use the actual list width")
	var reached := {}
	for index in range(pages):
		wrap_pager.select_page(index)
		await settle()
		assert(wrap_pager.page_count==pages,"Pagination changed during navigation")
		for row in wrap_body.get_children():
			if row.is_visible_in_tree():
				assert(not reached.has(row.name),"Duplicate record")
				reached[row.name]=true
	assert(reached.size()==100,"Wrapped records skipped")
	print("PASS wrapped history: 100 unique records across ",pages," stable pages")
	wrap_pager.select_page(0)
	var hidden_wrap:=wrap_body.get_child(49) as Label
	assert(not hidden_wrap.visible)
	var original_text:=hidden_wrap.text
	hidden_wrap.text=original_text+" Подробности игрового события и архивного матча.".repeat(60)
	wrap_pager.select_page(0)
	assert(wrap_pager.page_count>pages,"Cached wrap must see edits to unseen labels")
	hidden_wrap.text=original_text
	wrap_pager.select_page(0)
	assert(wrap_pager.page_count==pages)
	shared_font.spacing_top=40
	wrap_pager.select_page(0)
	assert(wrap_pager.page_count>pages,"A live change to the same font must invalidate measurement")
	shared_font.spacing_top=0
	wrap_pager.select_page(0)
	assert(wrap_pager.page_count==pages)
	wrap_pager.next.grab_focus()
	wrap_pager.next.pressed.emit()
	assert(wrap_pager.page==1 and root.gui_get_focus_owner()==wrap_pager.next)
	var anchor: Control
	for row in wrap_body.get_children():
		if row.visible:
			anchor=row
			break
	wrap_host.size.x=265
	await settle()
	assert(is_instance_valid(anchor) and anchor.visible,"Resize must retain first record from current page")
	wrap_host.size.x=700
	await settle()
	print("PASS hidden text, shared font mutation, keyboard-focus and resize anchor")
	# Reflow existing controls even when their identities and the list width stay unchanged.
	var dynamic_pager := Pager.new()
	var dynamic_body := dynamic_pager.setup(200)
	host.add_child(dynamic_pager)
	for i in range(5):
		var entry := Label.new()
		entry.text = "Record %d" % i
		entry.custom_minimum_size.y = 25
		dynamic_body.add_child(entry)
	await settle()
	assert(dynamic_pager.page_count==1)
	dynamic_body.get_child(0).custom_minimum_size.y=145
	await settle()
	assert(dynamic_pager.page_count==2,"Growing rows must invalidate cached page boundaries")
	dynamic_body.get_child(0).custom_minimum_size.y=25
	await settle()
	assert(dynamic_pager.page_count==1,"Shrinking rows must recombine pages")
	print("PASS dynamic list reflow: 1 -> 2 -> 1 pages")
	var hidden_pager := Pager.new()
	var hidden_body := hidden_pager.setup(180)
	host.add_child(hidden_pager)
	for i in range(8):
		var entry := Label.new()
		entry.text = str(i)
		entry.custom_minimum_size.y=25
		hidden_body.add_child(entry)
	await settle()
	assert(hidden_pager.page_count==2)
	var hidden := hidden_body.get_child(5) as Label
	assert(not hidden.visible)
	hidden.custom_minimum_size.y=135
	await settle()
	hidden_pager.select_page(1)
	assert(hidden_pager.page_count==3,"Hidden rows must reflow before navigation")
	await settle()
	assert(hidden_body.get_combined_minimum_size().y<=146)
	hidden.custom_minimum_size.y=25
	hidden_pager.select_page(0)
	await settle()
	assert(hidden_pager.page_count==2)
	print("PASS hidden row reflow 2 -> 3 -> 2")
	assert(host.find_children("*","ScrollContainer",true,false).is_empty())
	var original := "История игрока. \n".repeat(80)+"Конец"
	var label := Label.new()
	host.add_child(label)
	Pager.attach_text(host,label,original)
	var all := label.text
	var next := host.find_child("TextNext",true,false) as Button
	assert(next.tooltip_text=="Следующая страница")
	while not next.disabled:
		next.pressed.emit()
		all+=label.text
	assert(all==original)
	assert(next.tooltip_text=="Последняя страница")
	print("PASS pagination: ",pager.page_count," pages, 25 controls, ",original.length()," chars, no lost text or rows")
	quit()
