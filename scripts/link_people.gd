extends VBoxContainer

# A public LINK directory, not the private inbox / FACEIT account lookup.
# The only persistent UI state is the user's filter selection on this screen.
const Desk = preload("res://scripts/link_workspace_ui.gd")
const Visuals = preload("res://scripts/link_visuals.gd")
const Art = preload("res://scripts/visual_assets.gd")
const Identity = preload("res://scripts/identity_link.gd")
const Connections = preload("res://scripts/link_faceit_connections.gd")
const Inbox = preload("res://scripts/link_private_inbox.gd")
const ClubBadge = preload("res://scripts/professional_club_badge.gd")
const Occupations = preload("res://scripts/link_occupations.gd")
const Audience = preload("res://scripts/streamer_audience_reference.gd")
const Badge = preload("res://scripts/faceit_level_badge.gd")

const Staff = preload("res://scripts/club_staff.gd")
const ScoutStaff = preload("res://scripts/club_scout_staff.gd")
const CATEGORIES := {
	"ALL":"Все", "PRO":"Киберспортсмены", "STREAM":"Стримеры", "COACHES":"Тренеры", "SCOUTS":"Скауты",
	"MUSIC":"Музыканты", "SPORT":"Спортсмены", "MEDIA":"Кино и медиа", "CS":"Игроки CS2"
}
const REACH := ["Вся аудитория", "Меньше 100 тыс.", "100–499 тыс.", "500–999 тыс.", "От 1 млн"]
const FILTERS := "link_people_filters"
var _ui
var _query: LineEdit
var _typing := Timer.new()
var _tabs := {}
var _band_picker: OptionButton
var _order_picker: OptionButton
var _summary: Label
var _legend: Label
var _previous: Button
var _next: Button
var _position: Label
var _grid := GridContainer.new()
var _group := "ALL"
var _band := 0
var _order := 0
var _page := 0
var _limit := 8

# Neither inbox is materialized by discovery. A block in either direction
# removes the result. A mute affects messages, not public profile access.
static func _blocked(c: Dictionary, peer: String) -> bool:
	if not c.has(Inbox.KEY): return false
	var root: Variant=c[Inbox.KEY]
	if not root is Dictionary or root.get("version")!=Inbox.VERSION or not root.get("people") is Dictionary: return true
	for owner in ["you",peer]:
		var uid := Identity.uid_for(owner)
		if not root["people"].has(uid): continue
		var inbox: Variant=root["people"][uid]
		if not inbox is Dictionary or inbox.get("owner_uid")!=uid: return true
		var blocks: Variant=inbox.get("blocked")
		if not blocks is Array or (peer if owner=="you" else "you") in blocks: return true
	return false

# Do not use visible(), which also permits a private disclosure to a
# specific viewer. A name match must not bypass either party's restrictions.
static func _public_author(c: Dictionary, person: Dictionary, verification: Dictionary) -> Dictionary:
	if verification.is_empty() or not Connections.npc_connected(person): return {}
	var id := str(person.get("id",""))
	if _blocked(c,id) or not Connections.public_npc(c,person,verification): return {}
	return Identity.npc_author(id,person)

static func _category(kind: String, person: Dictionary) -> String:
	if kind in ["CS_PRO","DOTA_PRO"]: return "PRO"
	if kind in ["STREAMER","DOTA_STREAMER"]: return "STREAM"
	if kind in ["FOOTBALL","BASKETBALL","ATHLETE"]: return "SPORT"
	if kind=="MUSIC": return "MUSIC"
	if kind in ["ACTOR","COMEDY","CREATOR","TECH","MEDIA","STYLE"]: return "MEDIA"
	# A free agent can still be a pro; a grinder or a veteran isn't
	# automatically one. Neither ELO nor audience confers the profession.
	if person.get("npc_category")=="PRO": return "PRO"
	if kind in ["COMPETITIVE","VETERAN","CASUAL"]: return "CS"
	return ""

static func _rating(raw: Variant) -> int:
	if not (raw is int or raw is float) or not is_finite(float(raw)) or float(raw)<100.0 or float(raw)>2147483647.0: return -1
	return int(raw) if float(raw)==floorf(float(raw)) else -1

static func _profiles(c: Dictionary) -> Array:
	var people: Variant=c.get("faceit_players",[])
	if not people is Array or people.is_empty() or not c.get("faceit_accounts",{}) is Dictionary: return []
	# One short-lived ownership/club snapshot for this synchronous render.
	# Nothing obtained from it is kept as a permission for a later click.
	var context := ClubBadge.ui_context(c)
	var verification: Dictionary=context["verification"]
	if verification.is_empty(): return []
	var rows: Array=[]
	for person in people:
		if not person is Dictionary or Staff.is_staff(str(person.get("id",""))): continue
		var author := _public_author(c,person,verification)
		if author.is_empty(): continue
		var id := str(author["id"])
		var tag := str(context["affiliations"].get(id,""))
		var occupation := Occupations.describe(person,true) if person.get("career_life",{}) is Dictionary and person.get("development",{}) is Dictionary else {}
		var category := _category(str(occupation.get("kind","")),person)
		# A contracted streamer can be found through both public roles,
		# but has only one result in the complete directory.
		var pro: bool = not tag.is_empty() or category=="PRO" or str(person.get("npc_category",""))=="PRO"
		var title := str(occupation.get("title",""))
		if pro and occupation.get("kind") not in ["DOTA_PRO","CS_PRO"]:
			if category in ["","CS","PRO"]:
				title="Профессиональный игрок CS2"
				category="PRO"
			elif not tag.is_empty():
				title="CS2  ·  "+title
		var elo := _rating(person.get("elo"))
		var audience := Audience.count(id) if category=="STREAM" and not person.has("generation_v2") else -1
		rows.append({
			"id":id,"name":str(author["name"]),"binding":Connections.primary_uid(person),
			"title":(tag+"  ·  " if not tag.is_empty() else "")+title,"pro":pro,
			"group":category,"audience":audience,"elo":elo,"level":Badge.level(elo) if elo>=100 else -1
		})
	return rows

# Staff cards show public club jobs without disclosing any account binding.
static func _coaches(c: Dictionary) -> Array:
	var people: Array=[]
	for tag in Staff.COACHES:
		var id:=Staff.coach_id(tag)
		if _blocked(c,id) or Connections._link_restricted(c,"you",id): continue
		people.append({"id":id,"name":Staff.COACHES[tag],"title":"Тренер · "+ScoutStaff.Data.club_display_name(tag),
			"group":"COACHES","tag":tag,"focus":ScoutStaff.division(c,tag),"elo":-1,"pro":false,"level":-1,"audience":-1})
	return people

static func _scouts(c: Dictionary) -> Array:
	var people: Array=[]
	for tag in ScoutStaff.STAFF:
		var p:=ScoutStaff.for_club(str(tag))
		var id:=str(p["id"])
		if _blocked(c,id) or Connections._link_restricted(c,"you",id): continue
		people.append({"id":id,"name":p["name"],"title":ScoutStaff.title(c,p),
			"group":"SCOUTS","tag":tag,"focus":"%s · %s"%[p["focus"],p["method_title"]],"elo":-1,"pro":false,"level":-1,"audience":-1})
	return people

func _open(row: Dictionary, compose: bool=false) -> void:
	if not _current(): return
	if not _typing.is_stopped():
		_render_people()
		return
	var c: Dictionary=_ui.career
	var id := str(row["id"])
	if row.get("group")=="COACHES":
		if compose or _blocked(c,id) or Connections._link_restricted(c,"you",id): return
		_ui._open_profile(id,"FACEIT")
		return
	if row.get("group")=="SCOUTS":
		if _blocked(c,id) or Connections._link_restricted(c,"you",id) or not ScoutStaff.is_scout(id): return
		if compose:
			_ui._open_link_dm(id)
			return
		load("res://scripts/club_scout_profile.gd").open(_ui,id)
		return
	var verification := Connections.visibility_snapshot(c)
	if verification.is_empty():
		_render_people()
		return
	var person := Inbox.person(c,id)
	var author := _public_author(c,person,verification)
	if author.is_empty() or author["name"]!=row["name"] or Connections.primary_uid(person)!=row["binding"]:
		_render_people()
		return
	if compose: _ui._open_link_dm(id)
	else: _ui._open_link_identity(id)

func _current() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(_ui) and _ui.active_page=="SOCIAL" and not _ui.faceit_workspace and _ui.social_tab=="LINK_PEOPLE"

func _matches_group(row: Dictionary) -> bool:
	return _group=="ALL" or row["group"]==_group or (_group=="PRO" and bool(row["pro"]))

func _band_for(row: Dictionary) -> int:
	if _group=="PRO": return int(row["level"])
	if _group!="STREAM": return 0
	var n := int(row["audience"])
	if n<0: return -1
	if n<100000: return 1
	if n<500000: return 2
	if n<1000000: return 3
	return 4

func _before(a: Dictionary,b: Dictionary) -> bool:
	if _group in ["PRO","STREAM"] and _order!=2:
		var metric := "level" if _group=="PRO" else "audience"
		var left := int(a[metric])
		var right := int(b[metric])
		if left!=right:
			# Unknown is last in both directions. Equal ranks use the name,
			# not raw ELO as a second hidden ranking.
			if left<0 or right<0: return left>=0
			return left>right if _order==0 else left<right
	var cmp := str(a["name"]).naturalnocasecmp_to(str(b["name"]))
	return cmp<0 if cmp!=0 else str(a["id"])<str(b["id"])

static func _button(parent: Control, caption: String, handler: Callable, width: int=0) -> Button:
	var b := Desk.action(Button.new(),false,"",width)
	b.text=caption
	b.custom_minimum_size.y=34
	b.add_theme_font_size_override("font_size",15)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

static func _picker(parent: Control, key: String, width: int) -> OptionButton:
	var picker := OptionButton.new()
	picker.name=key
	Desk.action(picker,false,"",width)
	picker.alignment=HORIZONTAL_ALIGNMENT_LEFT
	picker.fit_to_longest_item=false
	picker.clip_text=true
	picker.custom_minimum_size.y=34
	picker.add_theme_font_size_override("font_size",15)
	parent.add_child(picker)
	return picker

func setup(ui) -> void:
	_ui=ui
	name="LinkPeople"
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",10)
	var saved: Dictionary=ui.get_meta(FILTERS,{})
	_group=str(saved.get("group","ALL"))
	if not CATEGORIES.has(_group): _group="ALL"
	_band=int(saved.get("band",0)) if _group in ["PRO","STREAM"] else 0
	_order=clampi(int(saved.get("order",0)),0,2)
	_page=maxi(0,int(saved.get("page",0)))
	var top := Desk.card(self,1.0,Desk.SURFACE,16)
	top.add_theme_constant_override("separation",8)
	var tools := Desk.h(top)
	_query=Desk.search(tools,"LinkPeopleSearch","Ник в LINK")
	_query.max_length=32
	_query.text=str(saved.get("query",""))
	var find := _button(tools,"Найти",func(): _submit(_query.text))
	find.name="LinkPeopleFind"
	Desk.action(find,true,"LFG")
	_button(tools,"Очистить",_reset).name="LinkPeopleReset"
	_typing.one_shot=true
	_typing.wait_time=0.16
	_typing.ignore_time_scale=true
	_typing.timeout.connect(_render_people)
	add_child(_typing)
	_query.text_changed.connect(_search_changed)
	_query.text_submitted.connect(_submit)
	var rail := HFlowContainer.new()
	rail.name="LinkPeopleCategories"
	rail.add_theme_constant_override("h_separation",5)
	rail.add_theme_constant_override("v_separation",5)
	top.add_child(rail)
	var selection := ButtonGroup.new()
	for key in CATEGORIES:
		var b := _button(rail,CATEGORIES[key],_category_selected.bind(key))
		b.name="LinkPeopleCategory"+str(key)
		b.toggle_mode=true
		b.button_group=selection
		b.add_theme_stylebox_override("normal",Desk.box(Desk.WELL,Color.TRANSPARENT,11,5,8))
		b.add_theme_stylebox_override("pressed",Desk.box(Color("#2b2541"),Desk.ACCENT,11,5,8))
		b.add_theme_color_override("font_color",Desk.DIM)
		b.add_theme_color_override("font_pressed_color",Desk.TEXT)
		_tabs[key]=b
	_legend=Desk.line(top,"",14,Desk.DIM)
	var controls := HFlowContainer.new()
	controls.add_theme_constant_override("h_separation",8)
	controls.add_theme_constant_override("v_separation",4)
	top.add_child(controls)
	_summary=Desk.line(controls,"",16,Desk.TEXT)
	_summary.name="LinkPeopleCount"
	_band_picker=_picker(controls,"LinkPeopleBand",222)
	_band_picker.item_selected.connect(_band_selected)
	_order_picker=_picker(controls,"LinkPeopleOrder",184)
	_order_picker.item_selected.connect(_order_selected)
	_previous=_button(controls,"‹",_turn.bind(-1),38)
	_previous.tooltip_text="Предыдущая страница"
	_position=Desk.line(controls,"",15,Desk.ACCENT,false)
	_position.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_position.custom_minimum_size.x=58
	_next=_button(controls,"›",_turn.bind(1),38)
	_next.tooltip_text="Следующая страница"
	_grid.name="LinkPeopleResults"
	_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation",14)
	_grid.add_theme_constant_override("v_separation",14)
	var extent: Vector2=ui.page_scroll.size
	_grid.columns=3 if extent.x>=1260 else (2 if extent.x>=840 else 1)
	_limit=_grid.columns*clampi(floori((extent.y-230.0)/162.0),2,5)
	add_child(_grid)
	_render_people()

func _search_changed(_value: String) -> void:
	_page=0
	_typing.start()

func _submit(_value: String) -> void:
	_page=0
	_render_people()

func _category_selected(key: String) -> void:
	if _group==key: return
	_group=key
	_band=0
	_order=0
	_page=0
	_render_people()

func _band_selected(index: int) -> void:
	_band=int(_band_picker.get_item_metadata(index))
	_page=0
	_render_people()

func _order_selected(index: int) -> void:
	_order=index
	_page=0
	_render_people()

func _turn(offset: int) -> void:
	if _typing.is_stopped(): _page+=offset
	_render_people()

func _reset() -> void:
	_query.text=""
	_group="ALL"
	_band=0
	_order=0
	_page=0
	_render_people()
	_query.grab_focus()

func _option(title: String, key: int, n: int) -> void:
	_band_picker.add_item("%s  ·  %d"%[title,n])
	var idx := _band_picker.item_count-1
	_band_picker.set_item_metadata(idx,key)
	if _band==key: _band_picker.select(idx)

func _filters(groups: Dictionary, bands: Dictionary, n: int) -> void:
	for key in _tabs:
		var b: Button=_tabs[key]
		b.visible=key in ["ALL","PRO","STREAM","COACHES","SCOUTS"] or groups.has(key) or _group==key or (_group in ["SCOUTS","COACHES"] and b.visible)
		b.button_pressed=key==_group
	_query.placeholder_text="Имя, клуб или специализация" if _group=="SCOUTS" else "Ник в LINK"
	_legend.text="Профили сотрудников клубов  ·  Выбери скаута, чтобы посмотреть его задачи и написать в LINK" if _group=="SCOUTS" else "Только публичные профили LINK с привязанным основным аккаунтом FACEIT"
	if _group=="COACHES":
		_query.placeholder_text="Тренер или клуб"
		_legend.text="Тренеры клубов  ·  Выбери тренера, чтобы открыть его клуб и состав"
	_band_picker.visible=_group in ["PRO","STREAM"]
	_order_picker.visible=_band_picker.visible
	if not _band_picker.visible: return
	_band_picker.clear()
	_order_picker.clear()
	if _group=="PRO":
		_legend.text="Киберспортсмены CS2 и Dota 2  ·  Уровень FACEIT основного аккаунта"
		_option("Все уровни FACEIT",0,n)
		for value in range(20,0,-1):
			if bands.has(value) or _band==value: _option("Уровень %d"%value,value,int(bands.get(value,0)))
		_order_picker.add_item("Уровень ↓")
		_order_picker.add_item("Уровень ↑")
	else:
		_legend.text="Популярность в игре  ·  Аудитория одной площадки, не зрители онлайн"
		_option(REACH[0],0,n)
		for value in [4,3,2,1]:
			_option(REACH[value],value,int(bands.get(value,0)))
		_order_picker.add_item("Популярность ↓")
		_order_picker.add_item("Популярность ↑")
	_option("Нет данных",-1,int(bands.get(-1,0)))
	_order_picker.add_item("По нику А–Я")
	_order_picker.select(_order)

func _render_people() -> void:
	if not _current(): return
	_typing.stop()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var needle := _query.text.strip_edges().to_lower()
	var groups := {}
	var bands := {}
	var matches: Array=[]
	var eligible := 0
	var rows: Array
	match _group:
		"SCOUTS": rows=_scouts(_ui.career)
		"COACHES": rows=_coaches(_ui.career)
		_: rows=_profiles(_ui.career)
	for row in rows:
		groups[row["group"]]=true
		if not _matches_group(row): continue
		var searchable:=str(row["name"])
		if _group in ["SCOUTS","COACHES"]: searchable+=" "+str(row["title"])+" "+str(row["focus"])
		if not needle.is_empty() and not searchable.to_lower().contains(needle): continue
		eligible+=1
		var value := _band_for(row)
		bands[value]=int(bands.get(value,0))+1
		if _band==0 or _band==value: matches.append(row)
	_filters(groups,bands,eligible)
	matches.sort_custom(_before)
	var n := matches.size()
	var pages := maxi(1,ceili(float(n)/_limit))
	_page=clampi(_page,0,pages-1)
	var start := _page*_limit
	var end := mini(n,start+_limit)
	_summary.text="%d–%d из %d"%[start+1,end,n] if n>0 else "Нет результатов"
	_position.text="%d / %d"%[_page+1,pages]
	_previous.disabled=_page<=0
	_next.disabled=_page>=pages-1
	_ui.set_meta(FILTERS,{"query":_query.text,"group":_group,"band":_band,"order":_order,"page":_page})
	if matches.is_empty():
		var empty := Desk.card(_grid,1.0,Desk.WELL,18)
		Desk.line(empty,"Нет публичных профилей" if rows.is_empty() else "Никого не нашли",19,Desk.TEXT)
		var hint := "Здесь появятся люди с публичной привязкой LINK к FACEIT." if rows.is_empty() else "Попробуй другой ник или сбрось фильтры."
		if _group=="COACHES": hint="Попробуй имя тренера или название клуба."
		if _group=="SCOUTS": hint="Попробуй имя скаута, название клуба или другую специализацию."
		Desk.line(empty,hint,15,Desk.DIM).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		return
	for i in range(start,end): _contact(matches[i])
	# A final partial row should have the same column widths as earlier pages.
	for i in range(end-start,_grid.columns):
		var spacer := Control.new()
		spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		_grid.add_child(spacer)

func _contact(row: Dictionary) -> void:
	var id := str(row["id"])
	var elo := int(row["elo"])
	var tail := HBoxContainer.new()
	tail.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tail.add_theme_constant_override("separation",10)
	var detail := "FACEIT  ·  нет данных"
	var tint := Desk.DIM
	var tip := str(row["name"])+"\n"+str(row["title"])
	if elo>=100:
		var badge := Badge.make(elo,true,34.0)
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tail.add_child(badge)
		detail="FACEIT  ·  Ур. %d  ·  %d ELO"%[int(row["level"]),elo]
		tint=Desk.ACCENT
		tip+="\nFACEIT  ·  "+Badge.description(elo,true)
	if row["group"]=="STREAM" and _group!="PRO":
		detail=Audience.caption(id,true) if int(row["audience"])>=0 else "Аудитория  ·  нет данных"
		if int(row["audience"])>=0 and not Audience.estimated(id): detail="В игре  ·  "+detail
		tint=Audience.tint(id) if int(row["audience"])>=0 else Desk.DIM
		tip+="\n"+detail
	if row["group"] in ["COACHES","SCOUTS"]:
		var mark:=Art.view(Art.logo(str(row["tag"])),Vector2(36,36))
		mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tail.add_child(mark)
		if row["group"]=="SCOUTS":
			var online:=ScoutStaff.presence(_ui.career,id)=="ONLINE"
			detail=str(row["focus"])+("  ·  В сети" if online else "  ·  Не в сети")
			tint=Desk.MINT if online else Desk.ACCENT
		else:
			detail=str(row["focus"])+"  ·  Открыть FACEIT"
			tint=Desk.ACCENT
		tip+="\n"+detail
	var card := Desk.card(_grid,1.0,Desk.SURFACE,14)
	card.add_theme_constant_override("separation",7)
	var head := Desk.h(card,10)
	head.add_child(Visuals.avatar(Art.avatar(id),40))
	var identity := Desk.v(head,2)
	var nick := Desk.line(identity,str(row["name"]),17,Desk.TEXT)
	nick.tooltip_text=tip
	var job := Desk.line(identity,str(row["title"]),14,Desk.DIM)
	job.tooltip_text=str(row["title"])
	head.add_child(tail)
	var meta := Desk.line(card,detail,14,tint)
	meta.tooltip_text=detail
	var actions := Desk.h(card,7)
	var profile := _button(actions,"Профиль FACEIT" if row["group"]=="COACHES" else "Профиль",_open.bind(row))
	profile.tooltip_text=tip
	if row["group"]!="COACHES":
		var dm := _button(actions,"Написать",_open.bind(row,true))
		Desk.action(dm,true,"MESSAGES")
		dm.name="LinkPeopleWrite_"+id
		dm.tooltip_text="Открыть личный диалог с "+str(row["name"])
