extends RefCounted

# Presentation only. Rows are the already sorted result of DM.records. Never
# recompute the podium or swap a selected PB for a different recent one.
const DM = preload("res://scripts/cybershoke.gd")
const Rules = preload("res://scripts/faceit_rules.gd")
const Contacts = preload("res://scripts/dm_contact_view.gd")
const Calendar = preload("res://scripts/career_calendar.gd")
const Period = preload("res://scripts/dm_period_view.gd")
const PAGE_SIZE := 100
const REFRESH := -1
const MINE := -2

static func _has_ancient(bucket: Variant) -> bool:
	if not bucket is Dictionary: return false
	for key in bucket:
		var record: Variant = bucket[key]
		if record is Dictionary and str(record.get("map",""))=="ANCIENT": return true
	return false

static func record_maps(state: Dictionary) -> Array:
	# Menu-local names. Do not append the retired map to the live slots.
	var names := Array(DM.MAPS).duplicate()
	if names.has("ANCIENT"): return names
	for book in [state,state.get("arena_records",{})]:
		if not book is Dictionary: continue
		if _has_ancient(book.get("record_scopes")) or _has_ancient(book.get("legacy_combat_records")):
			names.append("ANCIENT")
			break
		# Pruning can drop a scope while its 30-day entry still exists.
		var days: Variant = book.get("record_days")
		if not days is Dictionary: continue
		for day in days:
			if _has_ancient(days[day]):
				names.append("ANCIENT")
				return names
	return names

static func page_of(index: int) -> int:
	return floori(float(maxi(0,index))/PAGE_SIZE)

static func _button(parent: Control,key: String,caption: String,width: int,hint: String) -> Button:
	var button := Button.new()
	button.name=key
	button.text=caption
	button.custom_minimum_size=Vector2(width,30)
	button.add_theme_font_size_override("font_size",15)
	button.tooltip_text=hint
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	return button

static func build_pager(parent: Control,jump: Callable) -> void:
	var bar := HBoxContainer.new()
	bar.name="DMRecordsPager"
	bar.alignment=BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation",5)
	parent.add_child(bar)
	var first := _button(bar,"Prev","‹",36,"Предыдущие места")
	var menu := OptionButton.new()
	menu.name="Page"
	menu.custom_minimum_size=Vector2(98,30)
	menu.clip_text=true
	menu.add_theme_font_size_override("font_size",14)
	menu.tooltip_text="Перейти на страницу"
	bar.add_child(menu)
	var last := _button(bar,"Next","›",36,"Следующие места")
	var mine := _button(bar,"Mine","Моё место",104,"Показать свой результат по этим фильтрам")
	first.pressed.connect(func():
		if menu.selected>0: jump.call(menu.selected-1))
	last.pressed.connect(func():
		if menu.selected+1<menu.item_count: jump.call(menu.selected+1))
	menu.item_selected.connect(jump)
	mine.pressed.connect(func(): jump.call(MINE))

static func update_pager(parent: Node,count: int,page: int,rank: int) -> void:
	var bar := parent.get_node("DMRecordsPager") as HBoxContainer
	var pages := page_of(count-1)+1
	bar.visible=count>0 and (pages>1 or rank>0)
	var first := bar.get_node("Prev") as Button
	var last := bar.get_node("Next") as Button
	var menu := bar.get_node("Page") as OptionButton
	var mine := bar.get_node("Mine") as Button
	first.visible=pages>1
	last.visible=pages>1
	menu.visible=pages>1
	first.disabled=page<=0
	last.disabled=page>=pages-1
	mine.disabled=rank<1
	mine.tooltip_text="Показать мой результат: #%d"%rank if rank>0 else "Нет личного результата по этим фильтрам."
	if menu.item_count!=pages:
		menu.clear()
		for i in range(pages): menu.add_item("%d / %d"%[i+1,pages])
	menu.select(page)

# As in DM._best_records, use the first saved witness of a K/D tie. Reading
# newest-first can swap the date and HS even when both scorelines are equal.
# One exact scope lookup per stored day key; never iterate the player buckets.
static func _matching_personal(c: Dictionary,rival: Dictionary,version: int) -> Dictionary:
	var state: Variant=c.get("cybershoke")
	if not state is Dictionary: return {}
	var book: Variant=state.get("arena_records") if version==3 else state
	if not book is Dictionary or not book.get("record_days") is Dictionary: return {}
	var days: Dictionary=book["record_days"]
	var today := int(c.get("day",1))
	var first := maxi(1,today-29)
	var scope := DM._record_key({"id":"you","map":rival["map"],"weapon":rival["weapon"],"elo":rival["elo"]})
	var best := {}
	# Old int and canonical string keys may coexist. They compete for the
	# same single PB under the book's strict comparator, never add together.
	for key in days:
		if not (key is int or (key is String and key.is_valid_int())): continue
		var day := int(key)
		if day<first or day>today: continue
		var bucket: Variant=days[key]
		if not bucket is Dictionary: continue
		var candidate: Variant=bucket.get(scope)
		if not candidate is Dictionary or candidate.get("id")!="you": continue
		if Period.count(candidate,"day")!=day or Period.count(candidate,"combat_version")!=version: continue
		if Period.count(candidate,"elo")<=0 or DM._record_key(candidate)!=scope: continue
		if Period.count(candidate,"k")<0 or Period.count(candidate,"d")<0: continue
		if best.is_empty() or DM._better(candidate,best): best=candidate
	return best

static func _line(who: String,record: Dictionary) -> String:
	var day := Period.count(record,"day")
	var stamp := Calendar.date_text(day) if day>0 else "Дата не сохранена"
	var k := Period.count(record,"k")
	var rate := "%.2f"%(float(k)/DM.WINDOW) if k>=0 else "—"
	return "%s   ·   %s   ·   %s   ·   K/D %s   ·   HS %s   ·   K/min %s"%[who,stamp,Period.score(record),Period.ratio(record),Period.heads(record),rate]

static func selection_text(c: Dictionary,record: Dictionary,pace: int) -> String:
	var id := str(record.get("id",""))
	if id=="you": return ""
	var subject := Contacts.profile(c,id)
	if subject.is_empty(): return ""
	var name := str(subject["name"]).strip_edges()
	var version := Period.count(record,"combat_version")
	if pace==2 or version==1:
		return "Архив до ребаланса. Сравнение с новыми правилами недоступно.\n"+_line(name,record)
	if version!=(3 if pace==0 else 2): return "Нет подтверждённых данных о формате этого рекорда."
	var selected := _line(name,record)
	if Period.count(record,"elo")<=0: return selected+"\nУровень FACEIT на момент рекорда не сохранён. Сравнение недоступно."
	if record.get("map") not in DM.Maps.ARCHIVE or record.get("weapon") not in DM.WEAPONS:
		return selected+"\nНет сопоставимых данных о карте или оружии."
	var caption := "%s   /   %s   /   %s   ·   FACEIT %d"%["Арена" if pace==0 else "Классика",record["map"],record["weapon"],Rules.level(int(record["elo"]))]
	var own := _matching_personal(c,record,version)
	var yours := "Нет твоего рекорда за последние 30 дней в тех же условиях." if own.is_empty() else _line("Ты, лучшие 15 мин за 30 дней",own)
	return caption+"\n"+selected+"\n"+yours

static func sync_selection(c: Dictionary,tree: Tree,comparison: Label) -> void:
	if not is_instance_valid(comparison): return
	var selected := tree.get_selected()
	var current: Variant = selected.get_metadata(0) if selected!=null else null
	var note := selection_text(c,current,int(tree.get_meta("dm_record_pace",0))) if current is Dictionary else ""
	if comparison.text!=note: comparison.text=note
	comparison.visible=not note.is_empty()
