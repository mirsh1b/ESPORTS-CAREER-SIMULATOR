extends "res://scripts/player_mail_ui/kit.gd"

const Folders = preload("res://scripts/player_mail_ui/folders.gd")
const Letters = preload("res://scripts/player_mail_ui/letters.gd")

static func build(ui,parent: Control) -> void:
	Mail.sync(ui.career)
	var messages: Array=Mail.state(ui.career).messages
	var selected:=Mail.find(ui.career,ui.mail_selected)
	if selected.is_empty(): ui.mail_selected=0
	var reading:=not selected.is_empty()
	if not reading and ui.has_meta("mail_read_order"): ui.remove_meta("mail_read_order")
	var size:=UISizes.workspace_size(ui)
	var wide:=size.x>=1480.0
	var compact:=size.x<1110.0
	var counts:={"PENDING":0}
	var waiting: Array=[]
	var reward_id:=0
	for spec in FOLDERS: counts[spec[0]]=0
	for m in ([] if reading else messages):
		if not m is Dictionary: continue
		for spec in FOLDERS:
			if Folders.folder_matches(m,spec[0]): counts[spec[0]]+=1
		if not bool(m.get("archived",false)):
			if not Mail.opportunity(ui.career,m).is_empty(): waiting.append(m)
			if reward_id==0 and Mail.requires_open(m): reward_id=int(m.id)
	waiting.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return int(a.get("expires",0))<int(b.get("expires",0)))
	counts.PENDING=waiting.size()

	var bar:=_row(_panel(parent,paint(BG,0,9,3 if size.y<750 else 10)),16)
	bar.name="MailToolbar"
	var brand:=_row(bar,11)
	brand.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	brand.custom_minimum_size.x=246 if wide else 131
	_image(brand,Art.icon("brand",BRICK,45),45)
	_text(brand,"Почта",28,INK,true).name="MailPageTitle"
	var search: LineEdit
	var adjacent: Array=[]
	if reading:
		adjacent=Letters._reader_nav(ui,bar,messages,selected,compact)
	else:
		var frame:=_panel(bar,paint(RAISED,30,17,5))
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		frame.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var search_row:=_row(frame,14)
		_image(search_row,Art.icon("search",MUTED,24),24)
		search=LineEdit.new()
		search.name="MailSearch"
		search.placeholder_text="Поиск по отправителю, теме и тексту"
		search.accessibility_name=search.placeholder_text
		search.text=ui.mail_query
		search.clear_button_enabled=true
		search.max_length=120
		search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		search.custom_minimum_size.y=42
		search.add_theme_font_size_override("font_size",17)
		search.add_theme_color_override("font_placeholder_color",DIM)
		search.add_theme_color_override("font_color",INK)
		search.add_theme_color_override("caret_color",BRICK)
		search.add_theme_color_override("selection_color",BRICK_SOFT)
		for state in ["normal","focus","read_only"]: search.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		search_row.add_child(search)
		search.focus_entered.connect(func(): frame.add_theme_stylebox_override("panel",paint(RAISED,30,17,5,BRICK)))
		search.focus_exited.connect(func(): frame.add_theme_stylebox_override("panel",paint(RAISED,30,17,5)))
		if wide:
			var gap:=Control.new()
			gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			gap.size_flags_stretch_ratio=0.36
			bar.add_child(gap)
		if counts.PENDING>0 and not compact:
			var jump:=_button(bar,"Ждут ответа  ·  %d"%counts.PENDING,"MailFilter_PENDING",Callable(ui,"_mail_filter").bind("PENDING"),"clock",false,AMBER)
			jump.add_theme_stylebox_override("normal",paint(Color("#59432e") if ui.mail_filter=="PENDING" else Color("#433526"),22,18,8))
			jump.tooltip_text="Показать письма, на которые ещё можно ответить"
	if not compact:
		_rule(bar,true)
		var account:=_row(bar,10)
		account.size_flags_horizontal=Control.SIZE_SHRINK_END
		account.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		var names:=_column(account,1)
		names.custom_minimum_size.x=150
		var user_name:=_fit(_text(names,str(ui.career.get("player_name","Игрок")),17,INK,true))
		user_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_text(names,"Личная почта",14,DIM).horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		_image(account,ClubArt.account_avatar(ui.career,"you"),42)
	var box:=_column(parent,10)
	box.name="PlayerMailbox"
	box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if not ui.mail_notice.is_empty():
		var notice:=_panel(box,paint(RAISED,9,16,10))
		_text(notice,ui.mail_notice,16,AMBER,true,true).name="MailNotice"
	if reading:
		Letters.letter_view(ui,box,selected,size,adjacent)
		return

	var workspace:=_box(box,wide,16 if wide else 10)
	workspace.name="MailWorkspace"
	workspace.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_folders(ui,workspace,counts,waiting,wide,compact,size)
	var card:=_panel(workspace,paint(PAPER,18))
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var list:=_column(card,0)
	list.name="MailList"
	var tools:=_row(_panel(list,paint(Color.TRANSPARENT,0,14 if compact else 20,6 if compact else 10)),8 if compact else 12)
	if not compact: _text(tools,Folders._folder_name(ui.mail_filter),21,INK,true)
	var count:=_text(tools,"",15,MUTED,true)
	count.name="MailResultCount"
	count.visible=not compact and size.x>=1170
	var busy:=Folders._busy(ui)
	var gift: Button
	if reward_id>0 and size.x>=1750 and ui.mail_filter in ["ALL","UNREAD"]:
		gift=_button(tools,"Подарок ELITE","MailOpenReward",Letters._open_one.bind(ui,reward_id),"reward",false,MINT)
		gift.add_theme_stylebox_override("normal",paint(Color("#2e3b32"),20,14,7))
		gift.disabled=busy
		UISizes.set_button_hint(gift,ui._t("Finish the current activity first."),"Открыть непрочитанное письмо с наградой")
	var filler:=Control.new()
	filler.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tools.add_child(filler)
	var category:=_picker(tools,"MailCategory",CATEGORY_FILTERS.map(func(entry):return entry[1]),ui.mail_category,"filter",176)
	var sort:=_picker(tools,"MailSort",SORT_LABELS,ui.mail_sort,"sort",292)
	_rule(tools,true)
	# Reserve the page controls even for three-digit counts, long folder
	# names, and a live query in a narrow workspace.
	var dense_toolbar:=size.x-(271.0 if wide else 0.0)<1300.0
	var read:=_button(tools,"" if dense_toolbar else "Прочитать все","MailReadAll",Callable(ui,"_mail_read_all"),"read",false,MUTED,true)
	read.accessibility_name="Отметить все входящие как прочитанные"
	read.disabled=Mail.bulk_unread(ui.career)==0 or busy
	var reason: String=ui._t("Finish the current activity first.") if busy else "Нет новых писем." if reward_id==0 else "Подарки отмечаются прочитанными только при открытии."
	UISizes.set_button_hint(read,reason,read.accessibility_name+("\nПисьмо с подарком нужно открыть отдельно." if reward_id>0 and not read.disabled else ""))
	var pages:=_row(tools,6)
	pages.name="MailPagination"
	pages.size_flags_horizontal=Control.SIZE_SHRINK_END
	_rule(list)
	var results:=_column(list,0)
	results.name="MailResults"
	results.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var search_index: Dictionary={}
	var update:=func():
		if is_instance_valid(gift): gift.visible=ui.mail_query.strip_edges().is_empty() and ui.mail_category==0
		_render_results(ui,results,count,pages,messages,size,search_index)
	update.call()
	search.text_changed.connect(func(value: String):
		ui.mail_query=value
		ui.mail_page=0
		update.call())
	# Enter from the search box focuses, but never silently reads a letter.
	search.text_submitted.connect(func(_value: String):
		var first:=results.find_child("MailOpen_*",true,false) as Button
		if is_instance_valid(first) and not first.disabled: first.grab_focus())
	category.item_selected.connect(func(index: int):
		ui.mail_category=index
		ui.mail_page=0
		update.call())
	sort.item_selected.connect(func(index: int):
		ui.mail_sort=index
		ui.mail_page=0
		update.call())

static func _picker(parent: Control,id: String,options: Array,index: int,icon: String,width: int) -> OptionButton:
	var picker:=OptionButton.new()
	picker.name=id
	picker.fit_to_longest_item=false
	picker.accessibility_name="Тип письма" if id=="MailCategory" else "Порядок писем"
	for option in options:
		picker.add_icon_item(Art.icon(icon,MUTED,20),str(option))
	picker.select(clampi(index,0,options.size()-1))
	_style(picker,false,MUTED)
	picker.custom_minimum_size.x=width
	parent.add_child(picker)
	return picker

static func _folders(ui,parent: Control,counts: Dictionary,waiting: Array,wide: bool,compact: bool,size: Vector2) -> void:
	var nav: BoxContainer=_box(parent,not wide,4)
	nav.name="MailFolders"
	nav.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN if wide else Control.SIZE_EXPAND_FILL
	if wide: nav.custom_minimum_size.x=255
	var specs:=FOLDERS.duplicate()
	if compact and (counts.PENDING>0 or ui.mail_filter=="PENDING"): specs.insert(2,["PENDING","Ждут ответа","clock"])
	for entry in specs:
		var key:=str(entry[0])
		var active: bool=ui.mail_filter==key
		var tone:=BRICK if active else INK if counts[key]>0 else DIM
		var item:=_panel(nav,paint(BRICK_SOFT if active else Color.TRANSPARENT,24))
		item.custom_minimum_size.y=51 if wide else 43
		if not wide: item.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var content:=_row(_panel(item,paint(Color.TRANSPARENT,0,16 if wide else 9,4)),12 if wide else 8)
		if not compact: _image(content,Art.icon(entry[2],tone),22)
		var label:=_text(content,entry[1],17 if wide else 15,tone,active)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_text(content,str(counts[key]),15,tone,active or key=="UNREAD")
		var hit:=_hit_area(item,"MailFilter_"+key,Callable(ui,"_mail_filter").bind(key),"%s: %d"%[entry[1],counts[key]],false,24)
		hit.accessibility_name=("%s: %d"%[entry[1],counts[key]])+(" · выбрана" if active else "")
	if not wide or waiting.is_empty() or size.y<550.0: return
	var soon: Dictionary=waiting.front()
	var note:=_column(_panel(nav,paint(Color.TRANSPARENT,0,16,20)),12)
	_rule(note)
	_text(note,"Ближайший срок ответа",14,DIM,true)
	var tile:=_panel(note,paint(PAPER,12))
	var copy:=_column(_panel(tile,paint(Color.TRANSPARENT,0,14,14)),8)
	var author:=_row(copy,8)
	var tint:=sender_tint(soon)
	_sender_face(ui,author,soon,32,tint)
	_fit(_text(author,sender(ui,soon),16,tint,true))
	_text(copy,subject(ui,soon),15,MUTED,false,true)
	var time:=_row(copy,6)
	_image(time,Art.icon("clock",AMBER,19),19)
	_text(time,"По "+Folders._last_day(soon),15,AMBER,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_image(time,Art.icon("open",AMBER,18),18)
	_hit_area(tile,"MailClosestDeadline",Letters._open_one.bind(ui,int(soon.id)),"Открыть письмо от "+sender(ui,soon),Folders._busy(ui),12)

static func _reset_search(ui) -> void:
	ui.mail_query=""
	ui.mail_category=0
	ui.mail_page=0
	ui._mail_refresh()

static func _clear(control: Control) -> void:
	for child in control.get_children():
		control.remove_child(child)
		child.queue_free()

static func _render_results(ui,parent: VBoxContainer,count: Label,tools: HBoxContainer,messages: Array,size: Vector2,search_index: Dictionary) -> void:
	_clear(parent)
	_clear(tools)
	var found:=Folders.filtered(ui,messages,search_index)
	var searching: bool=not ui.mail_query.strip_edges().is_empty() or ui.mail_category!=0
	count.text="Найдено: %d"%found.size() if searching else str(found.size())
	var pages:=maxi(1,ceili(float(found.size())/PAGE_SIZE))
	ui.mail_page=clampi(ui.mail_page,0,pages-1)
	var start:=int(ui.mail_page)*PAGE_SIZE
	var end:=mini(start+PAGE_SIZE,found.size())
	tools.visible=pages>1
	if pages>1:
		_rule(tools,true)
		_text(tools,"%d–%d из %d"%[start+1,end,found.size()],15,MUTED)
		for step in [-1,1]:
			var back: bool=step<0
			var turn:=_button(tools,"","MailPrev" if back else "MailNext",Callable(ui,"_mail_page").bind(step),"prev" if back else "next",false,MUTED,true)
			turn.disabled=ui.mail_page==0 if back else ui.mail_page==pages-1
			turn.accessibility_name="Предыдущая страница" if back else "Следующая страница"
			UISizes.set_button_hint(turn,"Первая страница" if back else "Последняя страница",turn.accessibility_name)
	var scroll:=_scroll(parent,"MailListScroll")
	_remember_scroll(ui,scroll)
	var rows:=_column(scroll,0)
	if found.is_empty():
		rows.size_flags_vertical=Control.SIZE_EXPAND_FILL
		_empty(ui,rows,size)
		return
	var order:=PackedInt64Array()
	for m in found: order.append(int(m.id))
	var first_letter: bool=messages.size()==1 and found[0].get("subject","")=="WELCOME_MAIL" and ui.mail_filter=="ALL" and not searching
	var line_height:=clampi(floori((size.y-140.0)/PAGE_SIZE),47,74)
	for i in range(start,end):
		var message: Dictionary=found[i]
		var open:=Letters._read.bind(ui,int(message.id),order)
		if first_letter:
			_welcome(ui,rows,message,open,size)
		else:
			Letters._letter_row(ui,rows,message,open,size.x,line_height)

static func _empty(ui,parent: Control,size: Vector2) -> void:
	var holder:=CenterContainer.new()
	holder.name="MailEmptyState"
	holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(holder)
	var copy:=_column(holder,12)
	copy.custom_minimum_size.x=minf(480,size.x-60)
	var art:=Art.new()
	art.custom_minimum_size.y=175 if size.y>730 else 104
	copy.add_child(art)
	var searching: bool=not ui.mail_query.strip_edges().is_empty() or ui.mail_category!=0
	var titles:={"UNREAD":"Всё прочитано","OFFERS":"Предложений пока нет","NETWORK":"Нет приглашений","PENDING":"Все письма разобраны","ARCHIVE":"Архив пуст"}
	var notes:={"UNREAD":"Новые письма будут отмечены точкой.","OFFERS":"Здесь появятся приглашения на просмотр и предложения контрактов.","NETWORK":"Здесь появятся знакомства по рекомендации и приглашения в миксы.","PENDING":"Сейчас ни одно письмо не требует ответа.","ARCHIVE":"Сюда можно перенести прочитанные письма и вернуть их во входящие в любой момент."}
	var heading:=_text(copy,"Ничего не найдено" if searching else str(titles.get(ui.mail_filter,"Входящие пусты")),24,INK,true)
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var hint:=_text(copy,"Попробуй другую тему, имя отправителя или тип письма." if searching else str(notes.get(ui.mail_filter,"Приглашения, новости и награды карьеры появятся здесь.")),16,MUTED,false,true)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if searching:
		var reset:=_button(copy,"Сбросить поиск","MailClearSearch",_reset_search.bind(ui),"close",false,BRICK)
		reset.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	elif ui.mail_filter!="ALL":
		var back:=_button(copy,"Ко входящим","MailEmptyBack",Callable(ui,"_mail_filter").bind("ALL"),"back",false,BRICK)
		back.size_flags_horizontal=Control.SIZE_SHRINK_CENTER

static func _welcome(ui,rows: Control,m: Dictionary,open: Callable,size: Vector2) -> void:
	# A fresh career normally has a single welcome letter.
	rows.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var holder:=CenterContainer.new()
	holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	rows.add_child(holder)
	var tile:=_panel(holder,paint(PAPER,18))
	tile.custom_minimum_size.x=minf(size.x-(340.0 if size.x>=1480.0 else 80.0),1120.0)
	var body:=_row(_panel(tile,paint(Color.TRANSPARENT,0,14,12)),34)
	var copy:=_column(body,14)
	copy.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var sender_row:=_row(copy,12)
	var fresh:=not bool(m.get("read",false))
	_chip(sender_row,"Новое" if fresh else "Прочитано",BRICK if fresh else MUTED)
	_text(sender_row,sender(ui,m),16,sender_tint(m),true)
	_text(sender_row,Cal.date_text(int(m.day)),15,DIM)
	_text(copy,subject(ui,m),31,INK,true,true)
	_text(copy,"Здесь будут приглашения на просмотр, контракты клубов и сообщения от игроков.",17,MUTED,false,true)
	var link:=_chip(copy,"Открыть письмо   →",BRICK,true)
	link.add_theme_stylebox_override("normal",paint(BRICK,11,18,12))
	link.add_theme_font_size_override("font_size",16)
	if size.x>=1110 and size.y>470:
		var art:=Art.new()
		art.custom_minimum_size=Vector2(clampf(size.x*0.22,260,400),245)
		body.add_child(art)
	_hit_area(tile,"MailOpen_"+str(m.id),open,subject(ui,m),Folders._busy(ui),18)

static func folder_matches(m: Dictionary,folder: String,active: bool=false) -> bool:
	return Folders.folder_matches(m, folder, active)

static func category_name(category: String) -> String:
	return Folders.category_name(category)

static func _body(ui,selected: Dictionary) -> String:
	return Folders._body(ui, selected)

static func preview(ui,m: Dictionary) -> String:
	return Folders.preview(ui, m)

static func _folder_name(value: String) -> String:
	return Folders._folder_name(value)

static func _last_day(m: Dictionary) -> String:
	return Folders._last_day(m)

static func _busy(ui) -> bool:
	return Folders._busy(ui)

static func filtered(ui,messages: Array,search_index: Dictionary={}) -> Array:
	return Folders.filtered(ui, messages, search_index)

static func _letter_row(ui,rows: Control,m: Dictionary,open: Callable,width: float,height: int) -> void:
	Letters._letter_row(ui, rows, m, open, width, height)

static func _read(ui,id: int,order: PackedInt64Array) -> void:
	Letters._read(ui, id, order)

static func _reader_nav(ui,bar: Control,messages: Array,selected: Dictionary,compact: bool) -> Array:
	return Letters._reader_nav(ui, bar, messages, selected, compact)

static func letter_view(ui,box: VBoxContainer,m: Dictionary,size: Vector2,adjacent: Array) -> void:
	Letters.letter_view(ui, box, m, size, adjacent)

static func mix_gate(ui) -> String:
	return Letters.mix_gate(ui)
