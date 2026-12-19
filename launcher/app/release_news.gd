extends RefCounted
const Style = preload("res://ui/launcher_style.gd")
const BuildInfo = preload("res://build_info.gd")
const U = preload("res://updater.gd")
const MAX_ENTRIES := 100
const PAGE_SIZE := 4
const CATEGORIES := ["Игра","Карьера","FACEIT","LINK","Интерфейс","Производительность","Лаунчер"]

static func clean_text(value: Variant, limit: int, russian: RegEx) -> bool:
	if not value is String or value.is_empty() or value.length()>limit or value!=value.strip_edges(): return false
	for i in range(value.length()):
		var code: int=value.unicode_at(i)
		if code<32 or (code>=127 and code<=159) or code in [8232,8233]: return false
	return russian.search(value)!=null

static func entries(raw: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	if not raw is Array: return result
	var russian := RegEx.new()
	russian.compile("[А-Яа-яЁё]")
	var identifier := RegEx.new()
	identifier.compile("^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9][a-z0-9-]{0,63}$")
	var seen := {}
	for item in raw.slice(0,MAX_ENTRIES):
		if not item is Dictionary: continue
		var id: Variant=item.get("id")
		var date: Variant=item.get("date")
		if not id is String or identifier.search(id)==null or not date is String or date!=id.left(10) or seen.has(id): continue
		if not item.get("category") in CATEGORIES or not clean_text(item.get("title"),64,russian) or not clean_text(item.get("body"),180,russian): continue
		seen[id]=true
		result.append({"id":id,"date":date,"category":item["category"],"title":item["title"],"body":item["body"]})
	result.sort_custom(func(a: Dictionary,b: Dictionary): return str(a["id"])>str(b["id"]))
	return result

static func snapshot(manifest: Dictionary) -> Dictionary:
	var commit := str(manifest.get("commit",""))
	if not U.hex(commit,40): return {}
	var out := BuildInfo.metadata(manifest)
	out["commit"]=commit
	out["news"]=entries(manifest.get("news",[]))
	return out

static func date_caption(date: String) -> String:
	return date.substr(8,2)+"."+date.substr(5,2)+"."+date.left(4)

static func page_count(items: Array) -> int:
	return maxi(1,ceili(float(items.size())/PAGE_SIZE))

static func render(ui, parent: Control, manifest: Dictionary, page: int, offline: bool) -> void:
	var items := entries(manifest.get("news",[]))
	var count := page_count(items)
	page=clampi(page,0,count-1)
	var caption := ("Последняя известная · " if offline else "Новости игры · ")+BuildInfo.title(manifest) if not manifest.is_empty() else "История версий"
	var header: Label=ui.label(caption,Rect2(35,82,1450,35),20,ui.ACCENT,true,parent)
	header.name="NewsBuild"
	header.mouse_filter=Control.MOUSE_FILTER_PASS
	header.tooltip_text=BuildInfo.tooltip(manifest) if not manifest.is_empty() else ""
	if not items.is_empty():
		ui.label("Важные изменения для игроков  ·  "+("Сохранённая лента" if offline else "История обновлений"),Rect2(35,120,1450,30),16,ui.MUTED,false,parent)
	var scroll := ScrollContainer.new()
	scroll.name="NewsScroll"
	scroll.position=Vector2(35,160)
	scroll.size=Vector2(1498,465)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.name="NewsCards"
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",10)
	scroll.add_child(list)
	if items.is_empty():
		var empty := Panel.new()
		empty.name="NewsEmpty"
		empty.custom_minimum_size.y=380
		empty.add_theme_stylebox_override("panel",ui.style(Style.SHEET,Style.EDGE,10))
		list.add_child(empty)
		Style.icon(empty,"news",Rect2(710,78,78,78),Style.BLUE)
		var heading: Label=ui.label("Новостей пока нет",Rect2(50,181,1398,48),30,Style.WHITE,true,empty)
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var hint: Label=ui.label("Здесь появятся описания новых версий игры.",Rect2(50,241,1398,42),20,Style.MUTED,false,empty)
		hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for item in items.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE):
		var card := PanelContainer.new()
		card.name="NewsCard"
		card.custom_minimum_size.y=132
		var skin: StyleBoxFlat=ui.style(Style.SHEET,Style.EDGE,10)
		skin.border_width_left=4
		skin.border_color=Color("295972")
		card.add_theme_stylebox_override("panel",skin)
		list.add_child(card)
		var margin := MarginContainer.new()
		for edge in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,18 if edge in ["left","right"] else 10)
		card.add_child(margin)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation",5)
		margin.add_child(stack)
		var meta := Label.new()
		meta.text=str(item["category"]).to_upper()+"  ·  "+date_caption(str(item["date"]))
		meta.add_theme_font_override("font",Style.BOLD)
		meta.add_theme_font_size_override("font_size",15)
		meta.add_theme_color_override("font_color",ui.ACCENT)
		stack.add_child(meta)
		var title := Label.new()
		title.name="NewsHeadline"
		title.text=item["title"]
		title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		title.add_theme_font_size_override("font_size",23)
		title.add_theme_font_override("font",Style.BOLD)
		title.add_theme_color_override("font_color",ui.WHITE)
		stack.add_child(title)
		var body := Label.new()
		body.name="NewsDescription"
		body.text=item["body"]
		body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size",18)
		body.add_theme_color_override("font_color",ui.MUTED)
		stack.add_child(body)
	var previous: Button=ui.button("‹  Назад",Rect2(1000,640,150,48),Callable(ui,"change_news_page").bind(-1),false,parent)
	previous.name="NewsPrevious"
	previous.disabled=page==0
	var counter: Label=ui.label("%d / %d"%[page+1,count],Rect2(1164,640,140,48),20,ui.WHITE,true,parent)
	counter.name="NewsPageCounter"
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var next: Button=ui.button("Далее  ›",Rect2(1320,640,210,48),Callable(ui,"change_news_page").bind(1),false,parent)
	next.name="NewsNext"
	next.disabled=page>=count-1
