extends RefCounted

const AgeUI = preload("res://scripts/player_age_ui.gd")
const HLTVScene = preload("res://scripts/hltv_scene_ui.gd")
const ContractData = preload("res://scripts/career_contract_data.gd")
const LivingWorld = preload("res://scripts/living_world.gd")
const Generations = preload("res://scripts/npc_generations.gd")
const FaceitWorld = preload("res://scripts/faceit_world.gd")
const ProCareer = preload("res://scripts/pro_career.gd")
const ClubMarket = preload("res://scripts/club_market.gd")
const InterfaceUI = preload("res://scripts/interface_ui.gd")
const Tournaments = preload("res://scripts/tournaments.gd")
const MUTED := InterfaceUI.MUTED


static func build(ui: Control) -> void:
	ui._add_page_header("HLTV / COUNTER-STRIKE 2", "Профессиональная сцена", "Каталог команд · рейтинги · турниры · новости игрового мира")
	ui._section_bar("PRO_SCENE",[["T3","T3 · Регион","Tier 3"],["T2","T2 · Претенденты","Tier 2"],["T1","T1 · Элита","Tier 1"],["MIXES","Миксы","Mixes"],["NEWS","Новости","News"],["GENERATIONS","Поколения","Generations"]],"T3")
	var tier_pages := {"T3":ui._section_content("T3"),"T2":ui._section_content("T2"),"T1":ui._section_content("T1")}
	var mix_page: VBoxContainer = ui._section_content("MIXES")
	var news_page: VBoxContainer = ui._section_content("NEWS")
	var generations_page: VBoxContainer = ui._section_content("GENERATIONS")
	var selected:=str(ui.section_preferences.get("PRO_SCENE","T3"))
	if not ui.page_sections.has(selected): selected="T3"
	ui.page_sections[selected].set_meta("hltv_built",true)
	if selected=="GENERATIONS":
		var generations := Generations.state(ui.career)
		HLTVScene.heading(ui,generations_page,"Поколения игроков","Дебюты и завершение карьеры")
		var generations_card := HLTVScene.block(generations_page,HLTVScene.DARK)
		ui._career_line(generations_card,"%s: %d · %s: %d" % [ui._t("RETIRED"),int(generations["retired_count"]),ui._t("NEW PLAYERS"),int(generations["newcomers"])],true)
		var generation_news := InterfaceUI.bounded_list(generations_card,130,"GenerationNewsList")
		for event in generations["news"].slice(0,10):
			var row := HFlowContainer.new()
			generation_news.add_child(row)
			row.add_child(ui._label("%s %d · %s" % [ui._t("DAY"),int(event["day"]),ui._t(str(event["kind"]))],12,MUTED,false))
			row.add_child(ui._profile_button(str(event["id"]),str(event["name"]),24,0))
		if not generations["retired"].is_empty():
			var search := LineEdit.new()
			search.placeholder_text = ui._t("SEARCH RETIRED PLAYERS")
			generations_card.add_child(search)
			var archive := ItemList.new()
			archive.name = "RetiredPlayerArchive"
			archive.auto_height = true
			archive.max_columns = 1
			archive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			generations_card.add_child(archive)
			var open_archive: Button = ui._button("OPEN PROFILE", Callable(ui,"_open_retired_archive").bind(archive), false)
			open_archive.name = "RetiredOpenProfile"
			generations_card.add_child(open_archive)
			archive.item_activated.connect(func(index: int): ui._open_profile(str(archive.get_item_metadata(index))))
			var archive_nav := HBoxContainer.new()
			generations_card.add_child(archive_nav)
			var prev: Button = ui._button("‹",func(): fill_retired_archive(ui, search.text,archive,open_archive,int(archive.get_meta("archive_page",0))-1),false)
			prev.name="RetiredPrevious"
			archive_nav.add_child(prev)
			var count: Label = ui._label("",12,MUTED,true)
			count.name="RetiredPageCounter"
			archive_nav.add_child(count)
			var next: Button = ui._button("›",func(): fill_retired_archive(ui, search.text,archive,open_archive,int(archive.get_meta("archive_page",0))+1),false)
			next.name="RetiredNext"
			archive_nav.add_child(next)
			search.text_changed.connect(func(query: String): fill_retired_archive(ui, query, archive, open_archive))
			fill_retired_archive(ui, "", archive,open_archive)
	elif selected in ["T1","T2","T3"]:
		var current_elo := int(ui.career.get("elo",650))
		FaceitWorld.ensure_world(ui.career)
		var scene_data: Array[Dictionary] = LivingWorld.scene(ui.career,selected)
		var rankings: Array = Tournaments.rankings(ui.career,scene_data)
		var ranks: Dictionary = HLTVScene.rank_index(rankings)
		var life := LivingWorld.ensure(ui.career)
		for tier_data in scene_data:
			var tier_name := str(tier_data["tier"])
			if tier_name==selected and tier_pages.has(tier_name):
				HLTVScene.tier_page(ui,tier_pages[tier_name],tier_data,current_elo,rankings,ranks,life)
	elif selected=="NEWS":
		var life:=LivingWorld.ensure(ui.career)
		HLTVScene.heading(ui,news_page,"Новости Counter-Strike")
		var feed := HLTVScene.block(news_page,HLTVScene.DARK)
		ui._career_line(feed, ui._t("%d amateur teams  ·  %d signings  ·  %d teams formed  ·  %d disbanded") % [life["mixes"].size(), int(life["transfers"]), int(life["created"]), int(life["disbanded"])], true)
		var news_rows := InterfaceUI.bounded_list(feed,235,"SceneNewsList")
		for event in life["events"].slice(0, 12):
			ui._career_line(news_rows, ui._t("DAY %d  ·  %s") % [int(event["day"]), InterfaceUI.event_text(str(event["text"]),ui.ui_language)])
		if life["events"].is_empty():
			ui._career_line(feed, "World events will appear as the career calendar advances.")
	elif selected=="MIXES":
		var life:=LivingWorld.ensure(ui.career)
		HLTVScene.heading(ui,mix_page,"Любительские команды")
		var mixes := HLTVScene.block(mix_page,HLTVScene.DARK)
		var mix_rows := InterfaceUI.bounded_list(mixes,280,"SceneMixList")
		for id in life["mixes"]:
			var mix: Dictionary = life["mixes"][id]
			var group := VBoxContainer.new()
			mix_rows.add_child(group)
			ui._career_line(group, ui._t("%s  ·  %d maps / %d wins") % [mix["name"], int(mix["maps"]), int(mix["wins"])], true)
			var flow := HFlowContainer.new()
			group.add_child(flow)
			for member in mix["roster"]:
				var p := FaceitWorld.profile(ui.career, str(member))
				flow.add_child(ui._profile_button(str(member), AgeUI.append_caption(str(p["name"]),p,int(ui.career.get("day",1)),ui.ui_language), 24, 0))
		if life["mixes"].is_empty():
			ui._career_line(mixes, "No amateur teams yet. NPCs form lineups during weekly reviews.")
	ui._finish_sections("T3")


static func fill_retired_archive(ui: Control, query: String, archive: ItemList, open_button: Button, page: int = 0) -> void:
	archive.clear()
	var needle := query.strip_edges().to_lower()
	var rows: Array = Generations.state(ui.career)["retired"].values()
	rows = rows.filter(func(p): return needle.is_empty() or str(p.get("name","")).to_lower().contains(needle))
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("retired_day",0)) > int(b.get("retired_day",0)) if int(a.get("retired_day",0)) != int(b.get("retired_day",0)) else str(a["id"]) < str(b["id"]))
	const PAGE_SIZE := 4
	var pages := maxi(1,ceili(float(rows.size())/PAGE_SIZE))
	page = clampi(page,0,pages-1)
	archive.set_meta("archive_page",page)
	archive.set_meta("archive_pages",pages)
	for p in rows.slice(page*PAGE_SIZE,mini(rows.size(),(page+1)*PAGE_SIZE)):
		var index := archive.item_count
		archive.add_item("%s · %d ELO · %s %d" % [p["name"],int(p["elo"]),ui._t("DAY"),int(p["retired_day"])])
		archive.set_item_metadata(index,p["id"])
	if archive.item_count>0: archive.select(0)
	open_button.disabled = archive.item_count==0 or ui.match_busy or ui.activity_busy
	var parent := archive.get_parent()
	var prev := parent.find_child("RetiredPrevious",true,false) as Button
	var next := parent.find_child("RetiredNext",true,false) as Button
	var count := parent.find_child("RetiredPageCounter",true,false) as Label
	if prev!=null: prev.disabled=page==0
	if next!=null: next.disabled=page>=pages-1
	if count!=null: count.text="%d / %d · %d" % [page+1,pages,rows.size()]


static func build_roster(ui: Control) -> void:
	var state:=ContractData.state(ui.career)
	if not state["contract"].is_empty():
		var tag:=str(state["contract"]["tag"])
		# The roster table needs the coach's actual five and assigned roles,
		# not deep copies of all their development and match archives.
		var lookup:=ClubMarket.lineup_context(ui.career,true)
		var lineup:=ClubMarket.lineup(ui.career,tag,int(state["bench_since"])==0,Callable(),lookup,true)
		HLTVScene.roster_page(ui,true,[],{},tag,lineup)
		return
	HLTVScene.roster_page(ui,ProCareer.AmateurRoster.active(ui.career),ProCareer.AmateurRoster.members(ui.career),ProCareer.assessment(ui.career,0))
