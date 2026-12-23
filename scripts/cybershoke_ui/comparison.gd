extends "res://scripts/cybershoke_ui/kit.gd"

static func _comparison_number(stats: Dictionary,key: String) -> String:
	var value: Variant = stats.get(key)
	if value==null: return "—"
	return "%.1f%%"%float(value) if key=="hs_pct" else "%.2f"%float(value)

static func _comparison_period(stats: Dictionary) -> String:
	var start := int(stats["first"])
	var end := int(stats["last"])
	var period := Calendar.date_text(start)
	if end!=start: period+=" → "+Calendar.date_text(end)
	return "%s   ·   %d мин."%[period,int(stats["minutes"])]

static func _comparison_blank(index: Dictionary,query: String) -> String:
	if int(index["mine"])==0:
		return "В этом формате у тебя нет отрезков за последние 90 дней. Нужны полные 15 минут на сервере от 6 игроков."
	if int(index["pairs"])==0:
		return "Твоих отрезков: %d. Нужны хотя бы два с одинаковыми условиями."%int(index["mine"])
	if not index["people"].is_empty() and not query.strip_edges().is_empty():
		return "Среди игроков с подходящими отрезками этот ник не найден. Попробуй другую часть ника."
	return "У тебя уже есть пара отрезков. У других доступных игроков пока нет двух совпадений."

static func _comparison_card(ui,root: Control,s: Dictionary) -> void:
	var box := studio_panel(root)
	box.name="DMCompare"
	Studio.title(box,"Сравнение с игроком","За последние 90 дней у каждого должно быть хотя бы два отрезка по 15 минут. Берём все подходящие отрезки для твоего последнего совпадения.")
	var prefs: Dictionary = ui.get_meta("dm_compare_prefs",{})
	var cache := {}
	# Keep only public labels through a clock-driven rebuild of this same view.
	# Opening a career or visiting the page normally always builds a fresh index.
	if ui.get("live_page_refreshing")==true and ui.has_meta("dm_compare_continuation"):
		var previous: Dictionary=ui.get_meta("dm_compare_continuation")
		cache=previous.duplicate()
	if ui.has_meta("dm_compare_continuation"): ui.remove_meta("dm_compare_continuation")
	var viewer := Compare.viewer(ui.career)
	if prefs.get("viewer",[])!=viewer: prefs={"viewer":viewer,"query":"","chosen":{}}
	ui.set_meta("dm_compare_prefs",prefs)
	var controls := row(box,5)
	var pace := studio_picker(_record_picker(controls,["Арена","Классика"],"DMCompareFormat",int(ui.get_meta("dm_compare_pace",0))))
	pace.tooltip_text=DM_PACE_HINT
	var search := studio_field(LineEdit.new())
	search.name = "DMCompareSearch"
	search.placeholder_text = "Ник соперника"
	search.clear_button_enabled=true
	search.text=str(prefs.get("query",""))
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(search)
	var picker := studio_picker(OptionButton.new())
	picker.name = "DMComparePlayer"
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.clip_text = true
	controls.add_child(picker)
	var pages := studio_picker(OptionButton.new(),128)
	pages.name="DMComparePage"
	pages.clip_text=true
	pages.tooltip_text="Показаны только игроки с сопоставимыми отрезками"
	pages.hide()
	controls.add_child(pages)
	var output := server_strong("",17,GREEN,true)
	output.name="DMCompareResult"
	box.add_child(output)
	var empty := Studio.empty(box,ui,"DMCompareEmpty","Сравниваем только похожие условия","В одном формате должны совпасть карта, оружие, диапазоны числа игроков и силы соперников. Арена и Классика считаются отдельно.",false)
	var display := stack(box,10)
	display.hide()
	var camps := studio_layout(ui,display)
	var spans: Array[Label]=[]
	var facts: Array[Label]=[]
	var names: Array[Label]=[]
	var portraits: Array[TextureRect]=[]
	var metrics := []
	for side in range(2):
		var tint := GREEN if side==0 else ICE
		var half := studio_panel(camps,BG,EDGE,14)
		var banner := row(half,12)
		portraits.append(studio_portrait(banner,ui.career,"you",72))
		var player := server_strong("",22,tint)
		player.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		names.append(player)
		banner.add_child(player)
		spans.append(Studio.copy(half,"",14,STUDIO_MUTE,false,true))
		facts.append(Studio.copy(half,"",15,WHITE,true,true))
		var strips := row(half)
		var fields := []
		for stat in ["Отрезки","K/D","HS%","Фраги/мин"]: fields.append(Studio.metric(strips,stat,"—",tint,23))
		metrics.append(fields)
	Studio.title(display,"Твоя динамика","Ранние и поздние отрезки в тех же условиях. Без смертей нет K/D, без фрагов нет HS%.")
	var parts := Studio.copy(display,"",14,STUDIO_MUTE,false,true)
	var change := row(display)
	var deltas: Array[Label]=[]
	for stat in ["K/D","HS%","Фраги/мин"]: deltas.append(Studio.metric(change,stat,"—",WHITE,22))
	var book_for_view := func() -> Dictionary:
		if not is_same(ui.career.get("cybershoke"),s): return {}
		if pace.selected!=0: return s
		return s["arena_records"] if s.get("arena_records") is Dictionary else {}
	var render := func(i: int):
		var options: Array = cache.get("page",[])
		if i<0 or i>=options.size(): return
		var option: Dictionary = options[i]
		var id := str(option["id"])
		var nickname := Compare.current_name(ui.career,option)
		var allowed: bool=is_same(ui.career.get("cybershoke"),s) and Compare.viewer(ui.career)==prefs["viewer"] and ContactView.permitted(ContactView.visibility(ui.career),id)
		if not allowed or nickname.is_empty() or nickname!=str(option["name"]):
			prefs["chosen"].erase(pace.selected)
			portraits[1].texture=null
			names[1].text=""
			names[1].tooltip_text=""
			display.hide()
			empty.show()
			output.text="Список игроков изменился. Обнови поиск."
			cache.clear()
			if ui.has_meta("dm_compare_continuation"): ui.remove_meta("dm_compare_continuation")
			picker.clear()
			picker.disabled=true
			pages.hide()
			return
		prefs["chosen"][pace.selected]=id
		if cache.get("rendered","")==id and display.visible: return
		var book: Dictionary = book_for_view.call()
		var samples: Dictionary=book["comparison_samples"] if book.get("comparison_samples") is Dictionary else {}
		var r := Compare.compare(samples,id,int(ui.career.get("day",1)),DM.WEAPONS,DM.WINDOW)
		if r.is_empty():
			display.hide()
			empty.show()
			output.text="Недостаточно сопоставимых отрезков: "+nickname
			return
		cache["rendered"]=id
		var a: Dictionary = r["own"]
		var b: Dictionary = r["npc"]
		var e: Dictionary = r["early"]
		var l: Dictionary = r["late"]
		var density := str(Compare.DENSITY[int(r["density"])])
		display.show()
		empty.hide()
		output.text="%s   /   %s   /   %s игроков   /   Сила соперников %d–%d"%[r["map"],r["weapon"],density,int(r["opposition"])*15,mini(100,int(r["opposition"])*15+14)]
		names[0].text=str(ui.career.get("player_name","Игрок"))+" (ты)"
		names[1].text=nickname
		portraits[1].texture=Art.portrait(id)
		for side in range(2):
			var source: Dictionary=a if side==0 else b
			names[side].tooltip_text=names[side].text
			spans[side].text=_comparison_period(source)
			facts[side].text="Фраги: %d    ·    Смерти: %d    ·    В голову: %d"%[source["k"],source["d"],source["hs"]]
			metrics[side][0].text=str(source["windows"])
			for j in range(3):
				var key: String=["kd","hs_pct","kpm"][j]
				metrics[side][j+1].text=_comparison_number(source,key)
		parts.text=_comparison_period(e)+"     /     "+_comparison_period(l)
		for j in range(3):
			var stat: String=["kd","hs_pct","kpm"][j]
			deltas[j].text=_comparison_number(e,stat)+"  →  "+_comparison_number(l,stat)
			var ink := WHITE
			if e[stat]!=null and l[stat]!=null:
				ink=GREEN if l[stat]>e[stat] else (Studio.GOLD if l[stat]<e[stat] else WHITE)
			_stable_ink(deltas[j],ink)
	var fill := func(requested: int):
		var book: Dictionary = book_for_view.call()
		var signature := Compare.stamp(ui.career,book,pace.selected==0)
		if prefs["viewer"]!=signature[0]:
			prefs["viewer"]=signature[0]
			prefs["chosen"]={}
			search.text=""
		if cache.get("stamp",[])!=signature:
			cache.clear()
			cache["stamp"]=signature
			cache["index"]=Compare.directory(ui.career,book,DM.WEAPONS)
		# Restrict the selector before counting and paging. Restrictions can
		# change without any new match or change to the comparison revision.
		var index: Dictionary=cache["index"].duplicate(false)
		var eligible := []
		for candidate in ContactView.visible_options(ui.career,index["people"]):
			if Compare.current_name(ui.career,candidate)==candidate["name"]: eligible.append(candidate)
		index["people"]=eligible
		ui.set_meta("dm_compare_continuation",{"stamp":signature,"index":index})
		prefs["query"]=search.text
		var matching := Compare.filter_people(index["people"],search.text)
		var count := matching.size()
		var page_count := ceili(float(count)/Compare.PAGE)
		var current := clampi(requested,0,maxi(0,page_count-1))
		var choice := 0
		if requested<0:
			var preferred := str(prefs["chosen"].get(pace.selected,""))
			if not preferred.is_empty():
				for j in matching.size():
					if matching[j]["id"]==preferred:
						current=floori(float(j)/Compare.PAGE)
						choice=j%Compare.PAGE
						break
		pages.clear()
		pages.visible=page_count>1
		if pages.visible:
			for page in range(page_count):
				pages.add_item("%d–%d / %d"%[page*Compare.PAGE+1,mini(count,(page+1)*Compare.PAGE),count])
			pages.select(current)
		picker.clear()
		picker.disabled=count==0
		picker.tooltip_text="Подходящих игроков: %d"%count
		if count==0:
			display.hide()
			empty.show()
			output.text=_comparison_blank(index,search.text)
			portraits[1].texture=null
			names[1].text=""
			names[1].tooltip_text=""
			cache["page"]=[]
			cache.erase("rendered")
			return
		var first := current*Compare.PAGE
		var options := matching.slice(first,mini(count,first+Compare.PAGE))
		cache["page"]=options
		for option in options:
			if Compare.current_name(ui.career,option)!=str(option["name"]):
				picker.clear()
				picker.disabled=true
				display.hide()
				empty.show()
				output.text="Список игроков изменился. Обнови поиск."
				cache.clear()
				pages.hide()
				ui.remove_meta("dm_compare_continuation")
				return
			picker.add_item(str(option["name"]))
			picker.set_item_metadata(picker.item_count-1,option["id"])
		picker.select(choice)
		render.call(choice)
	search.text_changed.connect(func(_value: String): fill.call(0))
	pages.item_selected.connect(fill)
	picker.item_selected.connect(func(selected: int):
		var signature := Compare.stamp(ui.career,book_for_view.call(),pace.selected==0)
		if signature!=cache.get("stamp",[]): fill.call(-1)
		else: render.call(selected))
	pace.item_selected.connect(func(selected: int):
		ui.set_meta("dm_compare_pace",selected)
		fill.call(-1))
	# Personal has five subviews. Do no cohort work in the other four.
	box.visibility_changed.connect(func():
		if box.is_visible_in_tree(): fill.call(-1)
		else: cache.clear())
	if box.is_visible_in_tree(): fill.call(-1)

static func _legends_card(ui,root: Control,s: Dictionary) -> void:
	var box := studio_panel(root)
	box.name="DMLegends"
	Studio.title(box,"Легенды DM",DM_LEGEND_RULES)
	Studio.copy(box,"Выше тот, у кого больше фрагов, при равенстве — меньше смертей. Выпал из тройки — потерял значок. При нехватке отрезков место не переходит четвёртому.",14,MUTED,false,true)
	var count := 0
	var listing := StandingView.new()
	var titles: Array=s.get("arena_records",{}).get("legends",{}).values()
	titles.append_array(s.get("legends",{}).values())
	listing.snapshot(ui.career,titles)
	for arena in [true,false]:
		var book: Dictionary = s.get("arena_records",{}) if arena else s
		var legends: Dictionary = book.get("legends",{})
		var field: int = book.get("record_podium",{}).get("proof",{}).size()
		var format_name := "Арена" if arena else "Классика"
		Studio.copy(box,"%s  ·  %d из %d  ·  В таблице: %d" % [format_name,legends.size(),DM.RecordPodium.PLACES,field],16,WHITE,true,true)
		if legends.is_empty():
			Studio.copy(box,"До открытия зачёта: ещё %d разных игроков." % (DM.RecordPodium.FIELD-field) if field<DM.RecordPodium.FIELD else "Пока никто из тройки не выполнил условия.",14,MUTED,false,true)
			continue
		var ids := legends.keys()
		ids.sort_custom(func(a,b): return int(legends[a]["rank"])<int(legends[b]["rank"]))
		for key in ids:
			var id := str(key)
			var r: Dictionary = legends[id]
			var line := row(Studio.tile(box,ALT,9),9)
			Studio.copy(line,"№%d"%int(r["rank"]),18,Studio.GOLD,true)
			line.add_child(Art.view(listing.portrait(ui.career,id),Vector2(48,48)))
			if listing.names.has(id):
				var nickname := studio_button(line,listing.caption(id),Callable(ui,"_dm_open_platform_profile").bind(id),"NicknameLink")
				nickname.alignment=HORIZONTAL_ALIGNMENT_LEFT
				nickname.add_theme_font_size_override("font_size",17)
				nickname.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
			else:
				Studio.copy(line,StandingView.HIDDEN,15,MUTED,false,true)
			var result := Studio.copy(line,"%d / %d"%[int(r["k"]),int(r["d"])],17,GREEN,true)
			result.tooltip_text = "%s · %s · Фраги / смерти за 15 мин" % [str(r["map"]),Calendar.date_text(int(r["day"]))]
			result.mouse_filter = Control.MOUSE_FILTER_PASS
			if listing.names.has(id):
				var link := studio_button(line,"Профиль  ›",Callable(ui,"_dm_open_platform_profile").bind(id),"DMLegend%d"%count)
				link.size_flags_horizontal=Control.SIZE_FILL
				link.custom_minimum_size.x=125
			count+=1
