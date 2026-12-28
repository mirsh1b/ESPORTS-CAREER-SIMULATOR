extends "res://scripts/stats_ui/kit.gd"

const Archive = preload("res://scripts/stats_ui/archive.gd")
const Ladder = preload("res://scripts/stats_ui/ladder.gd")
const FaceitCore = preload("res://scripts/stats_ui/faceit_core.gd")
const FaceitChrome = preload("res://scripts/stats_ui/faceit_stats_chrome.gd")
# Load these scripts with the background StatsUI request, before the first tab click.
const FaceitMaps = preload("res://scripts/stats_ui/faceit_maps.gd")
const FaceitLast = preload("res://scripts/stats_ui/faceit_last_match.gd")

const ArchiveTrend = Archive.ArchiveTrend
const ArchiveColumns = Archive.ArchiveColumns

static func build_stats(ui) -> void:
	var career: Dictionary = ui.career
	var totals := Stats.safe_stats(career.get("stats_totals", {}))
	if ui.faceit_workspace:
		_build_faceit_stats(ui,totals)
		return
	var n := int(totals["matches"])
	var rounds := int(totals["rounds"])
	var kills := int(totals["kills"])
	var deaths := int(totals["deaths"])
	var assists := int(totals["assists"])
	var played := int(career["matches"])
	var wins := int(career["wins"])
	ui._add_page_header("CAREER / PERFORMANCE LAB","Know your game.",ui._t("Personal performance comes from simulated round events. Detailed data covers %d of %d career matches; legacy results are not invented.")%[n,played])
	var tabs: Array=[["SUMMARY","Обзор","Overview"],["DETAILS","Показатели","Performance"],["RECORDS","Рекорды","Records"],["MAPS","Карты","Maps"]]
	tabs.append(["ARCHIVE","Матчи","Matches"])
	tabs.append(["LAST","Последний матч","Last match"])
	ui._section_bar("PERSONAL_STATS",tabs,"SUMMARY")
	var summary: VBoxContainer=ui._section_content("SUMMARY")
	var detail: VBoxContainer=ui._section_content("DETAILS")
	var records: VBoxContainer=ui._section_content("RECORDS")
	var map_page: VBoxContainer=ui._section_content("MAPS")
	var archive_page: VBoxContainer=ui._section_content("ARCHIVE")
	var last_page: VBoxContainer=ui._section_content("LAST")
	var overview := _grid(summary, 4 if Design.width(ui)>=740.0 else 2)
	_metric(ui, overview, "ELO", str(int(career["elo"])), "Current ladder rating")
	_metric(ui, overview, "PEAK ELO", str(maxi(int(career["elo"]), int(career.get("peak_elo", 650)))), "Highest recorded")
	_metric(ui, overview, "MATCHES", str(played), "%dW / %dL" % [wins, int(career["losses"])])
	var known_results:=wins+int(career["losses"])
	_metric(ui, overview, "WIN RATE", Stats.percent(wins, known_results), "Known results: %d / %d" % [known_results,played])
	_metric(ui, overview, "CAREER RATING", Stats.ratio(float(totals["rating_sum"]), n), "Все версии рейтинга")
	_metric(ui, overview, "K/D", Stats.ratio(kills, deaths), "Kills per death")
	_metric(ui, overview, "ADR", Stats.ratio(float(totals["damage"]), rounds), "Simulated damage / round")
	_metric(ui, overview, "HEADSHOTS", Stats.percent(float(totals["headshots"]), kills), "Share of kills")
	var cards := _grid(detail, 4 if Design.width(ui)>=740.0 else 2)
	_metric(ui, cards, "KILLS", str(kills), "Personal eliminations")
	_metric(ui, cards, "DEATHS", str(deaths), "Personal deaths")
	_metric(ui, cards, "ASSISTS", str(assists), "Team support")
	_metric(ui, cards, "KAS", Stats.percent(float(totals["kas"]), rounds), "Kill, assist or survival")
	_metric(ui, cards, "KPR", Stats.ratio(kills, rounds), "Kills per round")
	_metric(ui, cards, "DPR", Stats.ratio(deaths, rounds), "Deaths per round")
	_metric(ui, cards, "APR", Stats.ratio(assists, rounds), "Assists per round")
	_metric(ui, cards, "MULTI-KILLS", str(int(totals["multi"])), "2+ kills in a round")
	cards = _grid(records, 4 if Design.width(ui)>=740.0 else 2)
	cards.set_meta("record_grid",true)
	_metric(ui, cards, "CT WIN RATE", Stats.side_percent(totals,"ct"), "Round wins on CT")
	_metric(ui, cards, "T WIN RATE", Stats.side_percent(totals,"t"), "Round wins on T")
	_metric(ui, cards, "ROUND WIN RATE", Stats.percent(float(totals["round_wins"]), rounds), "Учтено раундов · %d" % rounds)
	_metric(ui, cards, "MVP AWARDS", str(int(totals["mvps"])), "Top match rating")
	_metric(ui, cards, "BEST KILLS", str(int(totals["best_kills"])), "Single match record")
	_metric(ui, cards, "BEST RATING", "%.2f" % float(totals["best_rating"]) if n > 0 else "—", "Все версии рейтинга")
	_metric(ui, cards, "OVERTIMES", str(int(totals["overtimes"])), "Матчи с дополнительными раундами")
	_metric(ui, cards, "CURRENT STREAK", "%+d" % int(career["streak"]), "Consecutive wins / losses")
	var by_rating := Stats.RatingV2.rating_records(totals)
	for version in ["1","2"]:
		var r: Dictionary=by_rating.get(version,{})
		var samples:=int(r.get("matches",0))
		_metric(ui,cards,"RATING "+version+".0 · СРЕДНИЙ",Stats.ratio(float(r.get("rating_sum",0.0)),samples),"Учтено карт · %d"%samples)
		_metric(ui,cards,"RATING "+version+".0 · ЛУЧШИЙ","%.2f"%float(r.get("best_rating",0.0)) if samples>0 else "—","Рекорд на одной карте")
	var by_format := Stats.format_records(totals)
	for format in ["MR12","MR15"]:
		var record: Dictionary = by_format.get(format,{})
		var played_format := int(record.get("matches",0))
		_metric(ui,cards,format+" · РЕКОРД УБИЙСТВ",str(int(record.get("best_kills",0))) if played_format>0 else "—","Учтено карт · %d" % played_format)
		_metric(ui,cards,format+" · ЛУЧШИЙ РЕЙТИНГ","%.2f" % float(record.get("best_rating",0.0)) if played_format>0 else "—","Учтено карт · %d" % played_format)
	var map_card: VBoxContainer = ui._card(map_page, "MAP PERFORMANCE", "TRACKED MATCHES BY MAP", 0)
	var map_table := _grid(map_card, 9)
	map_table.set_meta("map_breakdown",true)
	map_table.add_theme_constant_override("h_separation",0)
	map_table.add_theme_constant_override("v_separation",2)
	_cells(ui, map_table, ["MAP", "PLAYED", "W", "WIN %", "K/D", "ADR", "RATING", "CT %", "T %"], MUTED, true)
	var maps: Dictionary = career.get("map_stats", {})
	for map_name in Stats.MAPS:
		var d := Stats.safe_stats(maps.get(map_name, {}))
		_cells(ui, map_table, [map_name, str(int(d["matches"])), str(int(d["wins"])), Stats.percent(d["wins"], d["matches"]), Stats.ratio(d["kills"], d["deaths"]), Stats.ratio(d["damage"], d["rounds"]), Stats.ratio(d["rating_sum"], d["matches"]), Stats.side_percent(d,"ct"), Stats.side_percent(d,"t")])
	if archive_page!=null: Archive.build_match_archive(ui,archive_page)
	Archive.build_scoreboard(ui, last_page, career.get("last_match", {}))
	var missing_board:=last_page.get_child_count()==0
	if missing_board:
		ui._card(last_page,"Нет полной таблицы последнего матча","Здесь появится статистика всех десяти игроков после матча с сохранённым отчётом.",0)
	ui._finish_sections("SUMMARY")

static func _build_faceit_stats(ui,totals: Dictionary) -> void:
	FaceitChrome.mount(ui,totals)
	var tabs: Array=[["SUMMARY","Обзор","Overview"],["DETAILS","Показатели","Performance"],["MAPS","Карты","Maps"],["RECORDS","Рекорды","Records"],["LAST","Последний матч","Last match"]]
	var bar: HFlowContainer=ui._section_bar("PERSONAL_STATS",tabs,"SUMMARY")
	FaceitChrome.tabs(ui,bar)
	# Register every destination, including the saved one, before selecting it.
	# A page refresh discards these sections together with the old account UI.
	for item in tabs:
		ui._section_content(item[0])
	ui._finish_sections("SUMMARY")
	FaceitChrome.finish(ui)

static func build_faceit_section(ui,id: String,section: VBoxContainer) -> void:
	var c: Dictionary=ui.career
	var totals := Stats.safe_stats(c.get("stats_totals",{}))
	match id:
		"SUMMARY": FaceitCore.overview(ui,section,c,totals)
		"DETAILS": FaceitCore.metrics(ui,section,c,totals)
		"MAPS": FaceitMaps.build(ui,section,c,totals)
		"RECORDS": FaceitCore.records(ui,section,c,totals)
		"LAST": FaceitLast.build(ui,section,c)

static func build_ladder(ui) -> void:
	Ladder.build_ladder(ui)

static func _faceit_stats_overview(ui,parent: Control,career: Dictionary,t: Dictionary) -> void:
	FaceitCore.overview(ui, parent, career, t)

static func build_match_archive(ui,parent: Control,return_page: String="STATS") -> int:
	return Archive.build_match_archive(ui, parent, return_page)

static func scoreboard_value(p: Dictionary, key: String, rounds: int) -> float:
	return Archive.scoreboard_value(p, key, rounds)

static func sorted_team(players: Array, team_id: int, key: String, ascending: bool, rounds: int) -> Array:
	return Archive.sorted_team(players, team_id, key, ascending, rounds)

static func build_scoreboard(ui, parent: Control, result: Dictionary) -> void:
	Archive.build_scoreboard(ui, parent, result)
