extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
const Art = preload("res://scripts/visual_assets.gd")
const TeamBackdrops = preload("res://scripts/team_backdrops.gd")
const MailUI = preload("res://scripts/player_mail_ui.gd")
const UI = preload("res://scripts/interface_ui.gd")
const Event = preload("res://scripts/news_event_snapshot.gd")
const CSUpdates = preload("res://scripts/cs_updates_ui.gd")
const FaceitTheme = preload("res://scripts/faceit_portal.gd")
const MatchBoard = preload("res://scripts/news_match_scoreboard.gd")
const CupBoard = preload("res://scripts/tournament_result_ui.gd")
const LIMIT := 60
const ORANGE := Color("#ff954c")
const GREEN := Color("#98dd91")
const Data = preload("res://scripts/personal_news_data.gd")
const Audience = preload("res://scripts/streamer_audience_reference.gd")
const Design = preload("res://scripts/cyber_design.gd")
const NewsArt = preload("res://scripts/ui_visuals.gd")
const Desk = preload("res://scripts/link_workspace_ui.gd")
const Icons = preload("res://scripts/link_visuals.gd")
const EDITORS_PICK := Color("#e0c58f")
const PAGE_SIZE := 10
const FEED_ROW_HEIGHT := 70
const FEED_GAP := 3
const TOPIC_FILTERS := ["STREAMERS","FACEIT_RECORDS","PRO_RECORDS","DM_RECORDS","AIM_NEWS","TRANSFERS","UPDATES"]
const SCOPE_FILTERS := ["PERSONAL","CONTACTS","SCENE","ALL"]
const JOURNAL_FILTERS := ["UNREAD","SAVED","ARCHIVE"]
const World = preload("res://scripts/faceit_world.gd")
const MatchArchive = preload("res://scripts/profile_match_archive.gd")

static func _dict(value: Variant) -> Dictionary:
	return Data._dict(value)

static func _array(value: Variant) -> Array:
	return Data._array(value)

static func primary(c: Dictionary) -> Dictionary:
	return Data.primary(c)

static func collect(c: Dictionary, category: String = "ALL") -> Array:
	return Data.collect(c,category)

static func _t(ui, ru: String, en: String) -> String:
	return ru if ui.ui_language == "ru" else en

# Keep stable club IDs in saved stories; translate them only for display.
static func _club_name(ui, tag: String) -> String:
	if tag.is_empty() or tag=="FREE":
		return _t(ui,"Свободный агент","Free agent")
	return ClubNames.club_display_name(tag)

static func _post_kind(ui,kind: String) -> String:
	match kind:
		"MATCH_RECAP": return _t(ui,"После матча","Match recap")
		"PRO_REACTION": return _t(ui,"Реакция на про-сцену","Pro scene reaction")
		"MEME": return _t(ui,"Мем","Meme")
		"PLAN": return _t(ui,"Планы","Plans")
		_: return _t(ui,"Мнение","Opinion")

static func _title(ui, row: Dictionary) -> String:
	var m: Dictionary = row["data"]
	match row["source"]:
		"MATCH":
			if int(row["milestone"]) > 0: return _t(ui,"Рубеж %d ELO преодолён","%d ELO milestone reached")%int(row["milestone"])
			if int(m["kills"]) >= 30: return _t(ui,"%d убийств в матче FACEIT","%d kills in a FACEIT match")%int(m["kills"])
			if int(m["number"]) == 1: return _t(ui,"Первый матч FACEIT","First FACEIT match")
			return _t(ui,"Победа на FACEIT","FACEIT victory") if bool(m.get("won",false)) else _t(ui,"Матч FACEIT завершён","FACEIT match completed")
		"NPC_POST": return _t(ui,"%s · Личная запись","%s · Personal post")%str(row["person"])
		"STREAM_POST": return "%s · %s"%[row["person"],_post_kind(ui,str(m.get("kind","")))]
		"PRO_RECORD": return _t(ui,"%s · %.2f рейтинга","%s · %.2f rating")%[row["person"],float(m["rating"])]
		"DM_RECORD": return _t(ui,"%s · победитель сезона DM","%s · DM season winner")%str(row["person"]) if m.get("kind")=="SEASON" else _t(ui,"%s · лидер по фрагам DM","%s · DM career kills leader")%str(row["person"])
		"AIM_MONTH": return _t(ui,"%s выиграл месячный ладдер AIM","%s won the monthly AIM ladder")%str(row["person"])
		"AIM_RECORD": return "%s  %d:%d  %s"%[row["person"],int(m["score"]),int(m["against"]),m["opponent"]]
		"NPC_MATCH": return _t(ui,"%s набил %d убийств на FACEIT","%s dropped %d kills on FACEIT")%[row["person"],int(m["kills"])]
		"CS_UPDATE": return "CS2 · "+CSUpdates.version(int(m["serial"]))+" — "+CSUpdates.title(ui,str(m["kind"]))
		"DM": return _t(ui,"Встречи на DM: %s","DM encounters: %s")%str(row["person"])
		"MUSEUM":
			var titles := {"FIRST_CONTRACT":["Первый профессиональный контракт","First pro contract"],"FIRST_TROPHY":["Первый командный трофей","First team trophy"],"FIRST_PRO_WIN":["Первая победа над про на FACEIT","First FACEIT win against a pro"],"WORLD_TOP20":["В топ-20 мира","World Top 20"],"MILLION":["Первый миллион заработан","First million earned"],"MAJOR":["Дебют на Major","Major debut"]}
			var pair: Array = titles.get(m.get("kind",""),["Достижение","Achievement"])
			return _t(ui,pair[0],pair[1])
		"RIVAL":
			var titles := {"REVENGE":["Реванш против %s","Revenge against %s"],"RESPECT":["%s отметил твою игру","%s acknowledged your play"],"TEASE":["%s подколол тебя после матча","%s teased you after the match"],"FAMILIAR":["Снова встретились с %s","Another encounter with %s"]}
			var pair: Array = titles.get(m.get("remark",""),["Матч против %s","Match against %s"])
			return _t(ui,pair[0],pair[1])%str(row["person"])
		"YEAR": return _t(ui,"%s — #%d в итогах %d года","%s — #%d in the %d rankings")%[m["name"],int(m["rank"]),int(m["year"])]
		"CUP": return _t(ui,"Твой трофей: %s","Your trophy: %s")%str(m["name"]) if bool(m.get("personal_win",false)) else _t(ui,"%s выиграла %s","%s won %s")%[_club_name(ui,str(m["champion"])),m["name"]]
		"MAIL": return MailUI.subject(ui,m)
		"TRANSFER":
			var person := str(row["person"])
			match str(m["kind"]):
				"SIGN": return _t(ui,"%s подписал контракт","%s signed a contract")%person
				"TRANSFER": return _t(ui,"%s сменил команду","%s transferred")%person
				"RELEASE": return _t(ui,"%s покинул команду","%s left the team")%person
				"RENEW": return _t(ui,"%s продлил контракт","%s renewed their contract")%person
				"RETIREMENT": return _t(ui,"%s завершил карьеру","%s retired")%person
	return UI.event_text(str(m.get("text","")),ui.ui_language)

static func _detail(ui, row: Dictionary) -> String:
	var m: Dictionary = row["data"]
	match row["source"]:
		"MATCH": return "%s · %s  |  %d/%d/%d  |  %+.0f ELO"%[m.get("map",""),m.get("score",""),int(m["kills"]),int(m.get("deaths",0)),int(m.get("assists",0)),float(m["delta"])]
		"NPC_POST","STREAM_POST": return str(m.get("text","")) if ui.ui_language=="ru" else str(m.get("text_en",m.get("text","")))
		"PRO_RECORD": return "%s · %s · %s · %d/%d/%d"%[m.get("name",""),m.get("map",""),m.get("score",""),int(m["kills"]),int(m.get("deaths",0)),int(m.get("assists",0))]
		"DM_RECORD": return _t(ui,"%d фрагов · %d смертей · %d мин","%d kills · %d deaths · %d min")%[int(m["kills"]),int(m["deaths"]),int(m["minutes"])]
		"AIM_MONTH": return _t(ui,"%d ELO · %d побед / %d поражений","%d ELO · %d wins / %d losses")%[int(m["elo"]),int(m["wins"]),int(m["losses"])]
		"AIM_RECORD": return "%s · %s · %s"%[m.get("mode",""),m.get("map",""),m.get("kind","")]
		"NPC_MATCH": return "%s · %s  |  %d/%d/%d"%[m.get("map",""),m.get("score",""),int(m.get("kills",0)),int(m.get("deaths",0)),int(m.get("assists",0))]
		"CS_UPDATE":
			var parts := PackedStringArray()
			for change in _array(m.get("changes")):
				if change is Dictionary: parts.append(CSUpdates.key_name(ui,str(change.get("group","")),str(change.get("key","")))+" %+.1f"%(float(change.get("delta",0))*0.5))
			return " · ".join(parts) if not parts.is_empty() else _t(ui,"Изменений: %d","Changes: %d")%int(m.get("changes_count",0))
		"DM": return _t(ui,"За все встречи: %d побед / %d поражений в дуэлях","All encounters: %d duel wins / %d losses")%[int(m.get("wins",0)),int(m.get("losses",0))]
		"MUSEUM": return str(m.get("detail",""))
		"RIVAL":
			var detail := "%s · %s"%[m.get("map",""),m.get("score","")]
			if bool(m.get("known",false)): detail += _t(ui," · Личные дуэли %d/%d"," · Head-to-head %d/%d")%[int(m.get("kills",0)),int(m.get("deaths",0))]
			return detail
		"YEAR": return _t(ui,"Средний рейтинг %.2f","Average rating %.2f")%float(m["rating"]) if m.has("rating") else ""
		"CUP":
			var detail := "%s · %s"%[m.get("tier",""),_club_name(ui,str(m.get("champion","")))]
			if not str(m.get("mvp","")).is_empty(): detail += " · MVP %s (%.2f)"%[m["mvp"],float(m.get("rating",0.0))]
			return detail
		"MAIL":
			var detail := UI.event_text(str(m.get("detail","")),ui.ui_language)
			return MailUI.sender(ui,m) + (" · "+detail if not detail.is_empty() else "") + (_t(ui," · Исходное письмо больше не в ленте"," · Original mail no longer in feed") if bool(row.get("mail_missing",false)) else "")
		"TRANSFER":
			var origin := _club_name(ui,str(m.get("from","")))
			var destination := _club_name(ui,str(m.get("to","")))
			match str(m.get("kind","")):
				"RENEW": return _t(ui,"%s · Контракт продлён","%s · Contract renewed")%origin
				"RELEASE": return _t(ui,"%s → Свободный агент","%s → Free agent")%origin
				"RETIREMENT": return _t(ui,"Последняя команда: %s","Last team: %s")%origin
			return "%s → %s"%[origin,destination]
	return ""

static func _category(ui, key: String) -> String:
	match key:
		"FRONT": return _t(ui,"ГЛАВНОЕ","TOP STORIES")
		"STREAMERS": return _t(ui,"СТРИМЕРЫ","STREAMERS")
		"FACEIT_RECORDS": return _t(ui,"FACEIT · РЕКОРДЫ","FACEIT · RECORDS")
		"PRO_RECORDS": return _t(ui,"ПРО-СЦЕНА","PRO SCENE")
		"DM_RECORDS": return _t(ui,"DM · РЕКОРДЫ","DM · RECORDS")
		"AIM_NEWS": return "AIM HUB"
		"TRANSFERS": return _t(ui,"ТРАНСФЕРЫ","TRANSFERS")
		"PERSONAL": return _t(ui,"МОЯ КАРЬЕРА","MY CAREER")
		"CONTACTS": return _t(ui,"ЗНАКОМЫЕ","CONTACTS")
		"SCENE": return _t(ui,"МИР CS2","CS2 WORLD")
		"UPDATES": return _t(ui,"ОБНОВЛЕНИЯ CS2","CS2 UPDATES")
		"SAVED": return _t(ui,"СОХРАНЁННОЕ","SAVED")
		"UNREAD": return _t(ui,"НОВОЕ","UNREAD")
		"ARCHIVE": return _t(ui,"АРХИВ","ARCHIVE")
	return _t(ui,"ВСЕ","ALL")

static func _post_filter(row: Dictionary,ui,query: String,kind: String) -> bool:
	var value := str(_dict(row.get("data")).get("kind",""))
	if kind=="PERSONAL":
		if row.get("source","")!="NPC_POST" or value=="MATCH_REACTION": return false
	elif kind=="MATCH_RECAP":
		if value not in ["MATCH_RECAP","MATCH_REACTION"]: return false
	elif kind!="ALL" and value!=kind: return false
	return query.is_empty() or _matches_query(row,ui,query)

static func _matches_query(row: Dictionary,ui,query: String) -> bool:
	var m := _dict(row.get("data"))
	var parts := [_title(ui,row),_detail(ui,row),str(row.get("person","")),_category(ui,Data.topic(row)),_category(ui,str(row["category"]))]
	for key in ["team","team_a","team_b","map","opponent","name","champion","runner_up","mvp","text","text_en"]:
		if m.has(key): parts.append(str(m[key]))
	for p in _array(m.get("pro_board")):
		if p is Array and p.size()>1: parts.append(str(p[1]))
	for p in _array(m.get("podium")):
		if p is Dictionary: parts.append(str(p.get("name","")))
	var haystack := " ".join(PackedStringArray(parts)).to_lower()
	for term in query.to_lower().split(" ",false):
		if not haystack.contains(term): return false
	return true
