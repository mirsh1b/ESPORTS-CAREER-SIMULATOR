extends RefCounted

const Collection = preload("res://scripts/grani/data.gd")
const Mail = preload("res://scripts/player_mail.gd")
const ClubNames = preload("res://scripts/game_data.gd")
const Planner = preload("res://scripts/career_planner.gd")

# Only project existing career data. Some model accessors initialize missing
# fields in place, so give the planner its own shallow copy of the container.
static func plan_text(c: Dictionary, day: int) -> String:
	var raw: Variant = c.get("career_planner")
	var plan := Planner.plan({"career_planner":raw.duplicate() if raw is Dictionary else {}}, day)
	var parts := PackedStringArray()
	if not plan.training.is_empty(): parts.append("Тренировки ×%d" % plan.training.size())
	if plan.dm_minutes: parts.append("DM · %d мин" % plan.dm_minutes)
	if plan.aim_duels: parts.append("Дуэли ×%d" % plan.aim_duels)
	if plan.matches: parts.append("FACEIT ×%d" % plan.matches)
	return "   /   ".join(parts)

static func section(c: Dictionary, key: String) -> Dictionary:
	return c[key] if c.get(key) is Dictionary else {}

static func rows(data: Dictionary, key: String) -> Array:
	return data[key] if data.get(key) is Array else []

static func snapshot(c: Dictionary) -> Dictionary:
	var day := int(c.get("day",1))
	var unread := 0
	var next: Dictionary = {}
	for m in rows(section(c,"player_mail"),"messages"):
		if not m is Dictionary or m.get("archived",false): continue
		if not m.get("read",false): unread += 1
		if m.get("kind") not in ["TRIAL","OFFER"] or int(m.get("id",0)) <= 0: continue
		if not next.is_empty() and int(m.get("expires",0)) >= int(next.expires): continue
		if not Mail.opportunity(c,m).is_empty(): next = m

	var plan := plan_text(c,day)
	var heading := "Свободный день" if plan.is_empty() else "План на сегодня"
	var detail := "Выбери занятие или запланируй отдых." if plan.is_empty() else plan
	if day == 1 and rows(c,"match_archive").is_empty():
		heading = "С чего начнёшь?"
		detail = "Попробуй дуэль в AIM HUB или выбери аккаунт для матча на FACEIT."
	if not next.is_empty():
		heading = "Приглашение на просмотр" if next.kind == "TRIAL" else "Предложение контракта"
		detail = "%s   /   Последний день для ответа — %s" % [ClubNames.club_display_name(str(next.tag)), Planner.Calendar.date_text(int(next.expires)-1)]

	var tiles := {"mail":"Непрочитанных писем · %d" % unread if unread else "Нет новых писем"}
	var metrics := {"scene":["Без команды","Контракты и турниры"]}
	var collection := Collection.new()
	collection.collect(c)
	metrics.achievements = [collection.opened,collection.cards.size()]
	var signed_in := bool(section(c,"faceit_accounts").get("signed_in",true))
	var matches := rows(c,"match_archive")
	if signed_in and c.has("elo"):
		tiles.faceit = "%d ELO" % int(c.elo)
		metrics.faceit = [tiles.faceit,"Рейтинг FACEIT"]
		if not matches.is_empty() and matches.back() is Dictionary and matches.back().has("delta"):
			tiles.faceit += "  ·  Последний матч %+d" % int(matches.back().delta)
			metrics.faceit[1]="Последний матч: %+d"%int(matches.back().delta)
	elif not signed_in:
		tiles.faceit = "Выбрать аккаунт для игры"
		metrics.faceit=["Вход в FACEIT","Выбрать аккаунт для игры"]
	var social := section(c,"faceit_social")
	if signed_in and social.has("friends"):
		var invites := rows(social,"invites").size() + section(social,"duel_offers").size()
		tiles.messages = "Друзей · %d   /   Приглашений · %d" % [rows(social,"friends").size(),invites]
		metrics.messages=["Друзей: %d"%rows(social,"friends").size(),"Приглашений: %d"%invites]
	var tag := str(section(section(c,"pro_career"),"contract").get("tag",""))
	if not tag.is_empty():
		var club_name := ClubNames.club_display_name(tag)
		tiles.scene = "Моя команда · " + club_name
		metrics.scene=[club_name,"Контракты и турниры"]
	var duels := rows(section(c,"aim_hub"),"history")
	var wins := 0
	var count := 0
	for i in range(mini(10,duels.size())):
		if duels[i] is Dictionary and duels[i].has("won"):
			count += 1
			if duels[i].won: wins += 1
	if count:
		tiles.aim = "Побед в последних дуэлях · %d из %d" % [wins,count]
		metrics.aim=["%d / %d"%[wins,count],"Побед в последних дуэлях"]
	var dm := rows(section(c,"cybershoke"),"history")
	if not dm.is_empty() and dm[0] is Dictionary and dm[0].has("minutes"):
		tiles.cybershoke = "Последняя сессия · %d мин" % int(dm[0].minutes)
		metrics.cybershoke=["%d мин"%int(dm[0].minutes),"Последняя сессия"]
	var inventory := rows(section(c,"skin_market"),"own")
	if not inventory.is_empty(): tiles.skins = "Предметов в инвентаре · %d" % inventory.size()
	var condition := section(c,"condition")
	return {"heading":heading,"detail":detail,"letter":int(next.get("id",0)),"tiles":tiles,"metrics":metrics,
		"elo":int(c.get("elo",-1)) if signed_in else -1,
		"day":"КАРЬЕРА    /    ДЕНЬ %d" % day,
		"energy":percent(section(c,"calendar"),"energy"),
		"form":percent(condition,"form"),"fatigue":percent(condition,"fatigue")}

static func percent(data: Dictionary, key: String) -> String:
	return "%.0f%%" % float(data[key]) if data.has(key) else "—"
