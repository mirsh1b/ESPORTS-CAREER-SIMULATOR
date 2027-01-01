extends SceneTree

const Readability = preload("res://scripts/ui_text_readability.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		push_error(message)

func _run() -> void:
	var host := Control.new()
	root.add_child(host)
	host.add_child(Readability.new())
	for field in [LineEdit.new(),TextEdit.new(),RichTextLabel.new()]:
		host.add_child(field)
		var menu: PopupMenu=field.get_menu()
		var original_ids: Array[int]=[]
		for i in menu.item_count: original_ids.append(menu.get_item_id(i))
		for pass_index in 2:
			menu.popup()
			await process_frame
			var copy_index := menu.get_item_index(RichTextLabel.MENU_COPY if field is RichTextLabel else LineEdit.MENU_COPY)
			check(copy_index>=0 and menu.get_item_text(copy_index)=="Копировать","Native Copy must stay localized")
			check(menu.item_count==original_ids.size(),"Menu length changed")
			for i in menu.item_count:
				check(original_ids[i]==menu.get_item_id(i),"Native command ID changed")
				var sub:=menu.get_item_submenu_node(i)
				if sub:
					check(sub.get_item_text(0) in ["Как в интерфейсе","Метка слева направо (LRM)"],"Untranslated edit submenu")
			menu.hide()
			await process_frame
	var picker:=OptionButton.new()
	host.add_child(picker)
	for i in 50: picker.add_item("Вариант %d"%i,i+100)
	picker.show_popup()
	await process_frame
	check(picker.get_popup().size.y<=372 and picker.get_popup().max_size.x>0,"Unbounded list")
	picker.get_popup().hide()
	picker.select(49)
	check(picker.get_selected_id()==149,"Lost last option")
	var custom:=OptionButton.new()
	custom.get_popup().max_size=Vector2i(640,320)
	host.add_child(custom)
	await process_frame
	check(custom.get_popup().max_size==Vector2i(640,320),"Explicit popup limits changed")
	# Compact LINK scales captions to 24 design pixels on a 720p display.
	var list:=VBoxContainer.new()
	list.size.x=360
	host.add_child(list)
	var contact:=preload("res://scripts/link_private_ui.gd")._contact_row(list,null,"Falcon","Слушаю. С чего начнём?","16:55",1,true)
	var excerpt:=contact.find_child("ContactPreview",true,false) as Label
	excerpt.add_theme_font_size_override("font_size",24)
	for frame in 5: await process_frame
	check(excerpt.get_line_count()==2 and excerpt.get_visible_line_count()==2,"LINK preview lost its second line")
	check(contact.get_global_rect().encloses(excerpt.get_global_rect()),"LINK preview extends outside its contact")
	host.queue_free()
	await process_frame
	print("MICRO MENUS failures=",failures)
	quit(1 if failures else 0)
