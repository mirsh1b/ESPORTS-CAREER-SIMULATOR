extends RefCounted

const Scene=preload("res://scripts/hltv_scene_ui.gd")
const Maps=preload("res://scripts/hltv_statistics/cup_index.gd")
const Sheet=preload("res://scripts/hltv_fixture_view.gd")
const SERIES_PATH:="res://scripts/hltv_statistics/series_index.gd"

static func identity(event: Dictionary) -> Dictionary:
	return {"id":str(event.get("id","")),"name":str(event.get("name","")),"tier":str(event.get("tier","")),"edition":int(event.get("edition",0)),"start":int(event.get("start",0))}

static func _valid_serials(cache: Dictionary) -> Dictionary:
	if cache.get("tournament_receipts") is Dictionary: return cache["tournament_receipts"]
	var indexed: Dictionary={}
	for row in cache.get("valid",[]):
		var serial:=int(row.get("id",0))
		if serial<=0: continue
		# Two claims to a supposedly unique serial never make a link.
		indexed[serial]=row if not indexed.has(serial) else {}
	cache["tournament_receipts"]=indexed
	return indexed

static func _same_pair(a: String,b: String,row: Dictionary) -> bool:
	return (a==str(row.get("a","")) and b==str(row.get("b",""))) or (a==str(row.get("b","")) and b==str(row.get("a","")))

static func _identity_date(report: Dictionary,a: String,b: String,tier: String,day: int,final: bool,caption: String="") -> bool:
	if a==b or a.is_empty() or b.is_empty() or report.is_empty() or not _same_pair(a,b,report): return false
	var report_day:=int(report.get("day",0))
	if str(report.get("tier",""))!=tier or day<=0 or (report_day!=day and not (final and report_day==day+1)): return false
	return caption.is_empty() or str(report.get("event",""))==caption

static func facts(ui,event: Dictionary,records: Array) -> Dictionary:
	if records.is_empty() and event.get("qualifiers",[]).is_empty(): return {"confirmed_ids":{}}
	var cache:=Scene.archive_cache(ui)
	var receipts:=_valid_serials(cache)
	var alternate: Dictionary={}
	var cup:=Maps._snapshot(event)
	var catalog:=Maps.catalog(ui.career,cache)
	var edition: Dictionary=catalog.get("by_key",{}).get(str(cup.get("key","")),{})
	var exact: Array=edition.get("records",[])
	var has_series:=ResourceLoader.exists(SERIES_PATH)
	var series_api: Script=load(SERIES_PATH) if has_series else null
	var by_series: Dictionary={}
	if is_instance_valid(series_api):
		# Only the shared verified registry can mint an aggregate series link.
		var registry: Dictionary=series_api.catalog(ui.career,cache,catalog)
		by_series=registry.get("by_key",{})
		alternate=registry.get("records",{})
	var links: Dictionary={}
	var stamp:=identity(event)
	for e in records:
		if not e is Dictionary: continue
		var m:=Maps._series(e,false)
		var explicit: bool=str(event.get("format","")) in ["PLAYOFF_8","GSL_16"]
		var series_key: String=""
		var actual: Dictionary={}
		if is_instance_valid(series_api):
			var key: String=series_api.key(str(cup.get("key","")),m)
			actual=by_series.get(key,{})
			if not actual.is_empty() and int(actual.get("length",0))>1 and int(actual.get("present",0))>0: series_key=key
		if not series_key.is_empty(): e["series_report_key"]=series_key
		var maps: Array=e.get("maps",[])
		var games: Array=actual.get("games",[])
		for i in range(maps.size()):
			if not maps[i] is Dictionary: continue
			var tile: Dictionary=maps[i]
			var serial:=int(tile.get("map_id",0)) if explicit else (int(games[i].get("id",0)) if i<games.size() else Maps.report_id(exact,m,tile))
			var original: Dictionary=receipts.get(serial,alternate.get(serial,{}))
			if serial<=0 or not _identity_date(original,m.a,m.b,stamp.tier,int(m.day),bool(m.final),stamp.name): continue
			if not Maps._matches_map(m,tile,original): continue
			tile["report_id"]=serial
			links[serial]=true
	for q in event.get("qualifiers",[]):
		if not q is Dictionary or str(q.get("status",""))!="PLAYED": continue
		var serial:=int(q.get("map_id",0))
		if serial<=0: continue
		var receipt: Dictionary=receipts.get(serial,alternate.get(serial,{}))
		if _identity_date(receipt,str(q.get("a","")),str(q.get("b","")),stamp.tier,int(q.get("day",0)),false):
			links[serial]=true
	return {"confirmed_ids":links}

static func _origin(ui,event: Dictionary,focus: String) -> Dictionary:
	var dialog:=ui.get_node_or_null("TournamentResultDialog") as Window
	var inside:=0
	var modal: bool=is_instance_valid(dialog)
	if modal:
		var scroll:=dialog.find_child("TournamentResultScroll",true,false) as ScrollContainer
		if is_instance_valid(scroll): inside=scroll.scroll_vertical
	return {"page":"TOURNAMENTS","event":identity(event),"modal":modal,"inside":inside,"focus":focus,"scroll":ui.page_scroll.scroll_vertical}

static func route(value: Variant,focus: String,ui,event: Dictionary) -> void:
	if not is_instance_valid(ui) or ui.active_page!="TOURNAMENTS" or Sheet.locked(ui): return
	var origin:=_origin(ui,event,focus)
	var show_series: bool=value is String
	if show_series and (str(value).is_empty() or not ResourceLoader.exists(SERIES_PATH)): return
	if not show_series and int(value)<=0: return
	var dialog:=ui.get_node_or_null("TournamentResultDialog") as Window
	if is_instance_valid(dialog):
		dialog.hide()
		dialog.get_parent().remove_child(dialog)
		dialog.queue_free()
	if show_series:
		origin["key"]=str(value)
		ui.set_meta("hltv_pending_series_route",origin)
		ui._open_career_page("PRO_STATS")
		if ui.has_meta("hltv_pending_series_route"): ui.remove_meta("hltv_pending_series_route")
	else:
		ui.set_meta("hltv_meeting_origin",origin)
		Scene.open_results(ui,int(value))
		if ui.has_meta("hltv_meeting_origin"): ui.remove_meta("hltv_meeting_origin")

# Defer once after the modal's pressed callback has returned, not a spin on the
# match report route, and preserve the original exact edition on Back.
static func queue(value: Variant,focus: String,ui,event: Dictionary) -> void:
	route.call_deferred(value,focus,ui,event)
