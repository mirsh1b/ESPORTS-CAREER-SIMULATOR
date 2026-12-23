extends "res://scripts/hltv_scene_ui/kit.gd"

static func catalog_width(ui) -> float:
	var available := D.width(ui)
	return available-RAIL_WIDTH-8.0 if available>=1400.0 else available

static func compact_player(ui,parent: Control,member: Dictionary,index: Dictionary,context: Dictionary={}) -> void:
	var id := str(member.get("id",""))
	var nick := str(member.get("name",id))
	var p: Dictionary=index.get(id,{})
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size.x=116
	cell.add_theme_constant_override("separation",1)
	parent.add_child(cell)
	# Five roster cells share the width remaining after the fixed club column.
	# Inline rank on wide tables, stacked rank only where it would truncate names.
	var inline_rank := catalog_width(ui)>=1130.0
	var identity: Control=cell
	if inline_rank:
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation",3)
		header.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cell.add_child(header)
		identity=header
	var player: Button=ui._profile_button(id,nick,24,76 if inline_rank else 90)
	ClubBadge.attach_current(ui,player,id,true,ClubBadge.INLINE_SIZE,context)
	player.name="HLTVCompactPlayer_"+id
	player.icon=D.Portal.portrait(ui,id)
	player.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	compact_skin(player)
	player.custom_minimum_size.y=44
	player.add_theme_constant_override("icon_max_width",38)
	identity.add_child(player)
	faceit_strip(ui,identity,id,member,not inline_rank)
	var b := link(ui,cell,"",open_player.bind(ui,id),true)
	b.name="HLTVPlayerMetrics_"+id
	compact_skin(b,TILE)
	b.custom_minimum_size.y=30
	b.tooltip_text="%s · %d карт\nK/D %s · ADR %s\nAVG %s · RTG %s\nОткрыть статистику"%[nick,int(p.get("maps",0)),metric(p,"kd"),metric(p,"adr"),metric(p,"avg_kills"),metric(p,"rating")]
	var values := HBoxContainer.new()
	values.mouse_filter=Control.MOUSE_FILTER_IGNORE
	values.add_theme_constant_override("separation",1)
	b.add_child(values)
	values.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for spec in METRIC_SPECS:
		var key := str(spec[1])
		var value := metric(p,key)
		# Integers in the dense list, full precision on hover and in the profile.
		if key in ["adr","avg_kills"] and int(p.get("maps",0))>0:
			value="%.0f"%float(p.get(key,0))
		var tint := MUTED if value=="—" else INK
		if key=="rating" and value!="—":
			var rating := float(p.get(key,0))
			tint=D.GREEN if rating>=1.15 else (D.RED if rating<0.90 else INK)
		var column := VBoxContainer.new()
		column.mouse_filter=Control.MOUSE_FILTER_IGNORE
		column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",0)
		values.add_child(column)
		var title := text(ui,column,str(spec[0]),10,MUTED,true,true)
		title.tooltip_text=str(spec[2])
		title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var label := text(ui,column,value,12,tint,key=="rating",true)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y=maxf(30.0,values.get_combined_minimum_size().y)

static func compact_club_row(ui,parent: Control,team: Dictionary,rank: Dictionary,contract: Dictionary,index: Dictionary,alternate: bool,context: Dictionary={}) -> void:
	var tag := str(team.get("tag",""))
	if tag.is_empty(): return
	var body := block(parent,ROW if alternate else DARK,3)
	body.name="HLTVSceneTeam_"+tag
	var available := catalog_width(ui)
	var horizontal := available>=825.0
	var row := D.row(body,horizontal,4)
	var identity := HBoxContainer.new()
	identity.add_theme_constant_override("separation",3)
	identity.custom_minimum_size.x=192 if horizontal else 0
	identity.size_flags_horizontal=Control.SIZE_FILL if horizontal else Control.SIZE_EXPAND_FILL
	row.add_child(identity)
	var position := text(ui,identity,"#%d"%int(rank["rank"]) if rank.has("rank") else "—",15,BLUE,true)
	position.custom_minimum_size.x=38
	position.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	position.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var club := VBoxContainer.new()
	club.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	club.add_theme_constant_override("separation",0)
	identity.add_child(club)
	var title := link(ui,club,str(team.get("name",tag)),Callable(ui,"_open_club_page").bind(tag),true)
	title.name="HLTVSceneClub_"+tag
	compact_skin(title)
	title.icon=Art.logo(tag)
	title.expand_icon=true
	title.add_theme_constant_override("icon_max_width",23)
	title.custom_minimum_size.y=25
	title.add_theme_font_size_override("font_size",16)
	title.tooltip_text=str(team.get("name",tag))+" · Открыть клуб"
	var detail := "%s · %d оч. · %d OVR"%[str(team.get("tier",rank.get("tier","—"))),int(rank.get("points",0)),int(team.get("rating",rank.get("rating",0)))]
	var own := tag==str(contract.get("tag",""))
	if own: detail="● "+detail
	var caption := text(ui,club,detail,10,D.GREEN if own else MUTED,false,true)
	caption.tooltip_text=detail
	var roster := GridContainer.new()
	roster.columns=5 if horizontal or available>=620.0 else (3 if available>=380.0 else 2)
	roster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	roster.add_theme_constant_override("h_separation",4)
	roster.add_theme_constant_override("v_separation",2)
	row.add_child(roster)
	var human:=own and int(Contract.state(ui.career)["bench_since"])==0
	var lineup: Array=team["_ui_lineup"] if not human and team.has("_ui_lineup") else Pro.lineup(ui.career,team,human)
	for member in lineup: compact_player(ui,roster,member,index,context)
	if lineup.is_empty(): text(ui,roster,"Состав пока не опубликован",12,MUTED)
	preload("res://scripts/club_staff_ui.gd").bar(body,tag,true)

# Ranking is a real table; no roster lookups or avatar allocation for its rows.
static func _rank_cell(ui,parent: Control,value: String,width: float,tint: Color=MUTED,strong: bool=false) -> Label:
	var item := text(ui,parent,value,14,tint,strong)
	item.custom_minimum_size.x=width
	item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	item.autowrap_mode=TextServer.AUTOWRAP_OFF
	item.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	return item

static func _rank_row(ui,parent: Control,team: Dictionary,wide: bool,alternate: bool,header: bool=false) -> void:
	var box := block(parent,HEADER if header else (ROW if alternate else DARK),3)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	box.add_child(row)
	_rank_cell(ui,row,"В мире" if header else "#%d"%int(team.rank) if team.get("rank")!=null and int(team.rank)>0 else "—",56,BLUE,true)
	if header:
		text(ui,row,"Команда",14,INK,true,true)
	else:
		var tag := str(team.get("tag",""))
		var title := link(ui,row,str(team.get("name",tag)),Callable(ui,"_open_club_page").bind(tag),true)
		title.name="HLTVSceneClub_"+tag
		title.icon=Art.logo(tag)
		title.expand_icon=true
		title.add_theme_constant_override("icon_max_width",40)
		compact_skin(title)
		title.custom_minimum_size.y=48
		title.add_theme_font_size_override("font_size",16)
	_rank_cell(ui,row,"Тир" if header else str(team.get("tier","—")),44,BLUE,header)
	_rank_cell(ui,row,"Очки" if header else str(int(team.get("points",0))),78,INK,true)
	_rank_cell(ui,row,"Состав" if header else str(int(team.get("rating",0))),66,INK,header)
	if wide:
		_rank_cell(ui,row,"Победы" if header else "%d / %d"%[int(team.get("wins",0)),int(team.get("series",0))],94,D.GREEN if not header else MUTED,header)
		_rank_cell(ui,row,"Трофеи" if header else str(int(team.get("titles",0))),68,D.GOLD if not header else MUTED,header)

static func _render(ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	# A detached/old list owns no live row jobs. Search/sort cancel the old timer.
	if list.is_in_group("hltv_building"): list.remove_from_group("hltv_building")
	list.custom_minimum_size.y=0.0
	for child in list.get_children():
		if child is Timer: child.stop()
		list.remove_child(child)
		child.queue_free()
	var query := str(state.get("query","")).strip_edges().to_lower()
	var tier := str(state.get("tier",""))
	var filtered: Array=[]
	for team in teams:
		var tag := str(team.get("tag",""))
		var rank: Dictionary=ranks.get(tag,{})
		if not tier.is_empty() and str(rank.get("tier",team.get("tier","")))!=tier: continue
		if not query.is_empty() and not (str(team.get("name","")).to_lower().contains(query) or tag.to_lower().contains(query)): continue
		filtered.append(team)
	var ranking: bool=bool(state.get("ranking",false))
	var sort_key := str(state.get("sort","rank"))
	filtered.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ra: Dictionary=ranks.get(str(a.get("tag","")),{})
		var rb: Dictionary=ranks.get(str(b.get("tag","")),{})
		if sort_key=="name":
			var na:=str(a.get("name","")).to_lower()
			var nb:=str(b.get("name","")).to_lower()
			if na!=nb: return na<nb
		elif sort_key!="rank":
			var va:=int(ra.get(sort_key,a.get(sort_key,0)))
			var vb:=int(rb.get(sort_key,b.get(sort_key,0)))
			if va!=vb: return va>vb
		var pa:=int(ra.get("rank",99999))
		var pb:=int(rb.get("rank",99999))
		if pa!=pb: return pa<pb
		return str(a.get("tag",""))<str(b.get("tag","")))
	var compact := bool(state.get("compact",true))
	var page_size := RANK_PAGE if ranking else (PER_PAGE if compact else CARD_PAGE)
	var pages := maxi(1,ceili(float(filtered.size())/float(page_size)))
	var page := clampi(int(state.get("page",0)),0,pages-1)
	state["page"]=page
	var first := page*page_size
	counter.text="%d–%d / %d"%[first+1 if not filtered.is_empty() else 0,mini(first+page_size,filtered.size()),filtered.size()]
	counter.tooltip_text="Страница %d из %d. Показаны номера строк; места клубов — среди всех тиров."%[page+1,pages]
	previous.disabled=page==0
	next.disabled=page>=pages-1
	var contract: Dictionary=Contract.state(ui.career)["contract"]
	var wide := D.width(ui)>=780.0
	if ranking and not filtered.is_empty(): _rank_row(ui,list,{},wide,false,true)
	var index: Dictionary=player_index(ui) if compact and not ranking and not filtered.is_empty() else {}
	var context:=ClubBadge.ui_context(ui.career,false) if not ranking and not filtered.is_empty() else {}
	if not ranking and compact and not filtered.is_empty():
		var legend := block(list,HEADER,4)
		var guide := text(ui,legend,"МЕСТО / КЛУБ / ОЧКИ  ·  FACEIT: уровень и ELO  ·  K/D: убийства/смерти  ·  ADR: урон/раунд  ·  AVG: убийства/карта  ·  RTG: рейтинг",11,INK,true)
		guide.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if filtered.is_empty():
		var empty := block(list,DARK)
		text(ui,empty,"Команды не найдены" if not query.is_empty() else "Нет команд в этой категории",14,MUTED)
		state.erase("_render_height")
		return
	# Keep the old vertical extent while a clock refresh streams the same page.
	# This preserves the user's scroll position, even before the last row exists.
	var height_key := [page,query,tier,sort_key,compact,ranking]
	if bool(ui.get("live_page_refreshing")) and state.get("_height_key",[])==height_key:
		list.custom_minimum_size.y=float(state.get("_render_height",0.0))
	var job := {"cursor":first,"end":mini(first+page_size,filtered.size()),"teams":filtered,"ranks":ranks,"ranking":ranking,"compact":compact,"wide":wide,"contract":contract,"index":index,"context":context,"height_key":height_key}
	# A frame-local budget, not a reduction in page size. All rows remain clickable.
	# Keep construction synchronous when used in an unattached editor preview.
	if not list.is_inside_tree():
		while int(job["cursor"])<int(job["end"]):
			_append_rows(ui,list,job)
		return
	list.add_to_group("hltv_building")
	var timer := Timer.new()
	timer.name="HLTVRowBudget"
	timer.wait_time=0.001
	timer.one_shot=false
	list.add_child(timer)
	timer.timeout.connect(_row_tick.bind(ui,list,job,state,timer))
	_row_tick(ui,list,job,state,timer)
	if not timer.is_queued_for_deletion(): timer.start()

static func _append_rows(ui,list: VBoxContainer,job: Dictionary) -> void:
	var started := Time.get_ticks_usec()
	var count := 0
	while int(job["cursor"])<int(job["end"]):
		var i := int(job["cursor"])
		var team: Dictionary=job["teams"][i]
		var rank: Dictionary=job["ranks"].get(str(team.get("tag","")),{})
		if bool(job["ranking"]):
			_rank_row(ui,list,team,bool(job["wide"]),i%2==1)
		elif bool(job["compact"]):
			compact_club_row(ui,list,team,rank,job["contract"],job["index"],i%2==1,job["context"])
		else:
			_club_row(ui,list,team,rank,job["contract"],i%2==1,job["context"])
		job["cursor"]=i+1
		count+=1
		if count>=ROW_BATCH_LIMIT or Time.get_ticks_usec()-started>=ROW_BUDGET_USEC: break

static func _row_tick(ui,list: VBoxContainer,job: Dictionary,state: Dictionary,timer: Timer) -> void:
	if not is_instance_valid(list) or not list.is_inside_tree() or not is_instance_valid(timer) or timer.is_queued_for_deletion(): return
	_append_rows(ui,list,job)
	if int(job["cursor"])<int(job["end"]): return
	timer.stop()
	list.remove_from_group("hltv_building")
	list.custom_minimum_size.y=0.0
	state["_height_key"]=job["height_key"]
	var content_height := 0.0
	var visible_rows := 0
	for child in list.get_children():
		if child is Control and child.visible:
			content_height+=child.get_combined_minimum_size().y
			visible_rows+=1
	state["_render_height"]=content_height+maxi(0,visible_rows-1)*list.get_theme_constant("separation")
	timer.queue_free()

static func _query_changed(query: String,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	state["query"]=query
	state["page"]=0
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func _tier_changed(index: int,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	var filters := ["","T1","T2","T3"]
	state["tier"]=filters[clampi(index,0,filters.size()-1)]
	state["page"]=0
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func _sort_changed(index: int,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	state["sort"]=SORT_KEYS[clampi(index,0,SORT_KEYS.size()-1)]
	state["page"]=0
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func _turn(delta: int,ui,list: VBoxContainer,teams: Array,ranks: Dictionary,state: Dictionary,counter: Label,previous: Button,next: Button) -> void:
	state["page"]=int(state["page"])+delta
	_render(ui,list,teams,ranks,state,counter,previous,next)

static func directory(ui,parent: Control,source: Array,ranks: Dictionary,filter_tier: bool=false,scope: String="ranking") -> void:
	var teams: Array=source.duplicate()
	teams.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var ra: int=int(ranks.get(str(a.get("tag","")),{}).get("rank",99999))
		var rb: int=int(ranks.get(str(b.get("tag","")),{}).get("rank",99999))
		if ra!=rb: return ra<rb
		return str(a.get("tag",""))<str(b.get("tag","")))
	var controls := block(parent,DARK,4)
	var filters := HFlowContainer.new()
	filters.add_theme_constant_override("h_separation",6)
	filters.add_theme_constant_override("v_separation",5)
	controls.add_child(filters)
	var search := LineEdit.new()
	search.name="HLTVSceneSearch"
	search.placeholder_text="Поиск команды или тега…"
	search.add_theme_font_size_override("font_size",13)
	search.clear_button_enabled=true
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.custom_minimum_size=Vector2(170,30)
	filters.add_child(search)
	var tier_picker := OptionButton.new()
	if filter_tier:
		tier_picker.add_item("Все тиры")
		for tier in ["Tier 1","Tier 2","Tier 3"]: tier_picker.add_item(tier)
		filters.add_child(tier_picker)
	else:
		tier_picker.free()
	var sort_picker := OptionButton.new()
	sort_picker.name="HLTVSceneSort"
	for title in ["По месту в мире","По рейтингу состава","По победам","По трофеям","По названию"]: sort_picker.add_item(title)
	sort_picker.custom_minimum_size=Vector2(146,30)
	filters.add_child(sort_picker)
	var list := VBoxContainer.new()
	list.name="HLTVSceneDirectory"
	list.add_theme_constant_override("separation",2)
	var pager := HBoxContainer.new()
	pager.add_theme_constant_override("separation",8)
	pager.custom_minimum_size.x=210
	filters.add_child(pager)
	parent.add_child(list)
	var previous := Button.new()
	previous.text="‹"
	previous.tooltip_text="Предыдущая страница"
	previous.custom_minimum_size=Vector2(32,30)
	previous.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pager.add_child(previous)
	var counter := text(ui,pager,"",12,MUTED,true,true)
	counter.custom_minimum_size.x=104
	counter.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	counter.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var next := Button.new()
	next.text="›"
	next.tooltip_text="Следующая страница"
	next.custom_minimum_size=Vector2(32,30)
	next.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	pager.add_child(next)
	var state_key := "hltv_directory_"+scope
	var state: Dictionary=ui.get_meta(state_key,{"page":0,"query":"","tier":"","sort":"rank"})
	state["ranking"]=filter_tier
	if not filter_tier:
		var density := OptionButton.new()
		density.name="HLTVDensity"
		density.add_item("Список · 20")
		density.add_item("Карточки · 6")
		density.custom_minimum_size=Vector2(122,30)
		filters.add_child(density)
		density.select(0 if bool(state.get("compact",true)) else 1)
		density.item_selected.connect(func(selected: int):
			state["compact"]=selected==0
			state["page"]=0
			_render(ui,list,teams,ranks,state,counter,previous,next))
	sort_picker.select(maxi(0,SORT_KEYS.find(str(state.get("sort","rank")))))
	ui.set_meta(state_key,state)
	search.text=str(state.get("query",""))
	if filter_tier:
		var selected := ["","T1","T2","T3"].find(str(state.get("tier","")))
		tier_picker.select(maxi(0,selected))
	var debounce := Timer.new()
	debounce.one_shot=true
	debounce.wait_time=0.16
	search.add_child(debounce)
	debounce.timeout.connect(func(): _query_changed(search.text,ui,list,teams,ranks,state,counter,previous,next))
	search.text_changed.connect(func(value: String):
		state["query"]=value
		state["page"]=0
		debounce.start())
	search.text_submitted.connect(func(value: String):
		debounce.stop()
		_query_changed(value,ui,list,teams,ranks,state,counter,previous,next))
	if filter_tier:
		tier_picker.item_selected.connect(_tier_changed.bind(ui,list,teams,ranks,state,counter,previous,next))
	sort_picker.item_selected.connect(_sort_changed.bind(ui,list,teams,ranks,state,counter,previous,next))
	previous.pressed.connect(_turn.bind(-1,ui,list,teams,ranks,state,counter,previous,next))
	next.pressed.connect(_turn.bind(1,ui,list,teams,ranks,state,counter,previous,next))
	_render(ui,list,teams,ranks,state,counter,previous,next)

# Cache a small set of validated official results, not full scoreboards.
# Refresh only when the archive changes or the world moves to a new day.
# A five-row sidebar does not need to sort thousands of archived maps.
static func latest_maps(maps: Array,limit: int) -> Array:
	var recent: Array=[]
	for entry in maps:
		var pos := recent.size()
		while pos>0:
			var prior: Dictionary=recent[pos-1]
			if int(entry["day"])<int(prior["day"]) or (int(entry["day"])==int(prior["day"]) and int(entry["id"])<=int(prior["id"])): break
			pos-=1
		if pos>=limit: continue
		recent.insert(pos,entry)
		if recent.size()>limit: recent.pop_back()
	return recent

static func recent_results(ui) -> Array:
	var cached := archive_cache(ui)
	if cached.has("recent"): return cached["recent"]
	var results := latest_maps(cached["valid"],5)
	var preview: Array=[]
	for m in results.slice(0,5):
		preview.append({"id":m["id"],"day":m["day"],"a":m["a"],"b":m["b"],"score_a":m["score_a"],"score_b":m["score_b"],"map":m["map"]})
	cached["recent"]=preview
	return preview
