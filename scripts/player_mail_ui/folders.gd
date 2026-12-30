extends "res://scripts/player_mail_ui/kit.gd"

static func folder_matches(m: Dictionary,folder: String,active: bool=false) -> bool:
	if bool(m.get("archived",false))!=(folder=="ARCHIVE"): return false
	if folder=="PENDING": return active
	if folder=="UNREAD": return not bool(m.get("read",false))
	if folder=="OFFERS": return str(m.get("kind","")) in ["OFFER","TRIAL"]
	if folder=="NETWORK": return is_connection(m)
	return true

static func category_name(category: String) -> String:
	for entry in CATEGORY_FILTERS:
		if entry[0]==category: return str(entry[1])
	return "Сообщения"

# The letter is a historical receipt, never an input to standings or payouts.
# Accept integer JSON values after reload, but do not turn missing/invalid data into zeros.
static func _aim_mail_integer(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and value==floor(value))

static func _aim_mail_terms(m: Dictionary) -> Dictionary:
	if str(m.get("subject",""))!="AIM_MONTHLY_RESULT": return {}
	var stored: Variant = m.get("terms")
	if not stored is Dictionary: return {}
	var terms: Dictionary = stored
	for key in ["month","rank","elo","played","prize"]:
		if not _aim_mail_integer(terms.get(key)): return {}
	var month := int(terms["month"])
	if month<1 or Dates.month_bounds(month).x!=month: return {}
	if int(terms["rank"])<1 or int(terms["elo"])<0 or int(terms["played"])<1 or int(terms["prize"])<0: return {}
	return terms

static func _aim_mail_paid_day(career: Dictionary,month: int,amount: int) -> int:
	if amount<=0: return 0
	var monthly: Variant = career.get("aim_monthly")
	if not monthly is Dictionary: return 0
	var archive: Variant = monthly.get("archives")
	if not archive is Array: return 0
	for saved in archive:
		if not saved is Dictionary or not _aim_mail_integer(saved.get("start")) or int(saved["start"])!=month: continue
		var amounts: Variant = saved.get("awards")
		var paid: Variant = saved.get("paid_days")
		if not amounts is Dictionary or not paid is Dictionary: return 0
		var recorded: Variant = amounts.get("you")
		var day: Variant = paid.get("you")
		if not _aim_mail_integer(recorded) or int(recorded)!=amount or not _aim_mail_integer(day): return 0
		return int(day) if int(day)>Dates.month_bounds(month).y else 0
	return 0

static func _aim_mail_card(ui,parent: Control,terms: Dictionary,width: float,tint: Color) -> void:
	var month := int(terms["month"])
	var prize := int(terms["prize"])
	var paid := _aim_mail_paid_day(ui.career,month,prize)
	var card_skin := paint(PAPER.lerp(tint,0.045),14,16,14,PAPER.lerp(tint,0.30))
	card_skin.border_width_left = 3
	var panel := _panel(parent,card_skin)
	panel.name = "MailAimMonthly"
	var stack := _column(panel,12)
	var header := _row(stack,11)
	var badge := _panel(header,paint(PAPER.lerp(tint,0.16),10,9,9))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_image(badge,Art.icon("clock",tint,23),23)
	var heading := _column(header,2)
	_text(heading,"РЕЙТИНГОВЫЙ МЕСЯЦ  /  ЗАКРЫТ",12,tint,true,true)
	_text(heading,Dates.month_title(month,ui.ui_language),24,INK,true,true).name = "MailAimMonthlyPeriod"
	var last := Dates.month_bounds(month).y
	_text(heading,"%s – %s"%[Cal.date_text(month),Cal.date_text(last)],13,MUTED,false,true)
	var grid := GridContainer.new()
	grid.name = "MailAimMonthlyMetrics"
	grid.columns = 4 if width>=560.0 else (2 if width>=256.0 else 1)
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(grid)
	var metrics := [
		["Rank","Место","#%d"%int(terms["rank"]),INK],
		["Elo","Elo месяца",str(int(terms["elo"])),tint],
		["Duels","Рейтинговые дуэли",str(int(terms["played"])),INK],
		["Prize","Приз","$%d"%prize,AMBER if prize>0 else INK],
	]
	for metric in metrics:
		var tile := _panel(grid,paint(PAPER.lerp(tint,0.095),9,11,8))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number := _column(tile,3)
		_text(number,str(metric[1]),13,MUTED,false,true)
		_text(number,str(metric[2]),24,metric[3],true,true).name = "MailAimMonthly"+str(metric[0])
	var transfer := _row(stack,8)
	_image(transfer,Art.icon("reward",MINT if paid>0 else MUTED,18),18)
	var settlement := "Без денежного приза."
	if paid>0:
		settlement = "Зачислено на баланс · %s"%Cal.date_text(paid)
	elif prize>0:
		settlement = "Дата зачисления в архиве не сохранилась."
	var settlement_label := _text(transfer,settlement,14,MINT if paid>0 else MUTED,false,true)
	settlement_label.name = "MailAimMonthlySettlement"
	settlement_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rule(stack)
	_text(stack,"Новый месячный рейтинг начинается с нуля. Общий AIM Elo сохранён.",14,MUTED,false,true).name = "MailAimMonthlyNote"

static func _body(ui,selected: Dictionary) -> String:
	var content := ""
	match str(selected["subject"]):
		"WELCOME_MAIL": content="Сюда будут приходить реальные приглашения на просмотр и контракты клубов. Проверяй почту после перемотки времени."
		"TRIAL_REPORT": return str(selected.get("detail",""))
		"TRIAL_INVITE":
			content="Приглашаем тебя на просмотр из трёх карт. По результатам решим, предложить ли контракт."
			content+=preload("res://scripts/club_scout_vacancy.gd").letter(selected.get("terms"),true)
			if not str(selected.get("terms",{}).get("recommended_name","")).is_empty():
				content="%s порекомендовал тебя нашему тренерскому штабу. "%str(selected["terms"].get("recommended_name",""))+content
		"NETWORK_INTRO":
			content="%s рассказал мне о тебе. Давай добавимся и будем на связи."%str(selected.get("terms",{}).get("recommended_name",""))
		"NETWORK_MIX":
			content="Сыграем втроём в рейтинговом 5×5? После вступления откроется FACEIT → Играть. Ты капитан: чтобы начать поиск, нажми «Найти матч». «Готов» нажимать не нужно."
			if not str(selected.get("status","")).is_empty(): content="Приглашение в пати для рейтингового 5×5. Напарники: "+_mix_roster(selected.get("terms",{}))+"."
		"CONTRACT_OFFER":
			content="Хотим предложить тебе место в составе. Ознакомься с условиями ниже."
			content+=preload("res://scripts/club_scout_vacancy.gd").letter(selected.get("terms"),false)
		"EXPIRY_REMINDER": content="Крайний срок ответа: %s включительно."%_last_day(selected) if int(selected.get("expires",0))>1 else "В письме не указана дата. Проверь действующие предложения."
		"SCRIM_BOOKED","SCRIM_CANCELLED","SCRIM_MISSED": content=str(selected.get("detail",""))
		"TRIAL_CALENDAR":
			var terms: Dictionary=selected.get("terms",{})
			if int(terms.get("expires",0))<2: return "Просмотр принят. Дата окончания в письме не сохранена."
			content="Просмотр в клубе %s: три карты по %s включительно. Время каждой карты выбираешь сам."%[sender(ui,selected),Cal.date_text(int(terms["expires"])-1)]
		"BATTLE_DRAW","BATTLE_INVITE","BATTLE_REPORT": return str(selected.get("detail",""))
		"CUP_DRAW":
			var terms: Dictionary=selected.get("terms",{})
			content="%s  ·  %s\n%s занимает #%d в мире на дату отбора.\n\n"%[terms.cup,terms.tier,sender(ui,selected),int(terms.rank)]
			if terms.get("groups",false):
				content+=("Нас пригласили в группу." if terms.direct else "Победа в отборочном BO1 даёт место в группе.")+" Для выхода в плей-офф нужно выиграть две серии."
			elif terms.direct:
				content+="Организаторы пригласили нас в четвертьфинал. Результат матча лиги не повлияет на участие."
			elif int(terms.slots)==8:
				content+="Нужна победа в отборочном BO1. Все восемь победителей проходят в сетку."
			else:
				content+="Нам нужно выиграть BO1. Среди победителей без инвайта пройдут %d лучших по рейтингу на дату отбора."%int(terms.slots)
			content+=("\nСтарт групп — " if terms.get("groups",false) else "\nЧетвертьфиналы — ")+Cal.date_text(int(terms.start))+"."
		"CUP_LINEUP":
			var terms: Dictionary=selected.get("terms",{})
			if not terms.has_all(["opponent","cup","tier","edition","map","names","playing"]): return "Полные сведения о составе на эту карту не сохранились."
			var opponent:=preload("res://scripts/game_data.gd").club_display_name(str(terms.get("opponent","")))
			var names:=", ".join(PackedStringArray(terms.get("names",[])))
			content="%s · %s, выпуск №%d\n%s против %s · %s\n\nСтартовая пятёрка: %s.\n%s"%[str(terms.get("cup","")),str(terms.get("tier","")),int(terms.get("edition",0)),sender(ui,selected),opponent,str(terms.get("map","")),names,"Ты в составе на эту карту." if terms.get("playing",false) else "Тебя нет в составе на эту карту."]
		"CALENDAR_WEEK":
			var terms: Dictionary=selected.get("terms",{})
			if not terms.has_all(["first","last","count","faceit","aim"]): return "Полная сводка за неделю в письме не сохранилась."
			content="%s — %s. Записей в журнале матчей: %d. FACEIT: %d, дуэлей AIM: %d, остальных: %d.\n\nСводка учитывает только сохранённые к концу недели записи календаря."%[Cal.date_text(int(terms.get("first",1))),Cal.date_text(int(terms.get("last",1))),int(terms.get("count",0)),int(terms.get("faceit",0)),int(terms.get("aim",0)),int(terms.get("count",0))-int(terms.get("faceit",0))-int(terms.get("aim",0))]
		"MEDICAL_INJURY":
			var injury: Dictionary = selected.get("terms",{})
			if not injury.has_all(["end","leave_until"]): return "Травма игрока. Сроки восстановления в письме не сохранились."
			content = "%s. Полное восстановление: %s. Возвращение к игре: %s. Пока идёт восстановление, эффективность тренировок и игр снижена." % [Injuries.title(injury,ui.ui_language=="ru"),Cal.date_text(int(injury.get("end",selected["day"]))),Cal.date_text(int(injury.get("leave_until",selected["day"])))]
		"MEDICAL_RETURNED":
			var episode: Dictionary=selected.get("terms",{})
			content="Ограничение на участие в матчах и тренировках снято."
			if episode.has("end"): content+=" %s. Полное восстановление: %s."%[Injuries.title(episode,true),Cal.date_text(int(episode["end"]))]
		"MEDICAL_RECOVERED":
			var episode: Dictionary=selected.get("terms",{})
			content="Восстановление завершено. Эта травма больше не снижает эффективность."
			if episode.has("start"): content+="\n%s · с %s."%[Injuries.title(episode,true),Cal.date_text(int(episode["start"]))]
		"DM_ELITE_DROP":
			var reward: Dictionary = selected.get("terms",{})
			if not reward.has_all(["value","map","wear"]): return "Предмет зачислен в инвентарь при получении. Полные сведения о выдаче не сохранились."
			content = "Редкий подарок за реальную тренировку на CYBERSHOKE (%s): %s (%s). Стоимость на момент получения: $%d игровых денег. На момент выдачи предмет зачислен в инвентарь."%[str(reward.get("map","")),str(reward.get("name",selected.get("detail",""))),str(reward.get("wear","")),int(reward.get("value",0))]
		"DM_PRO_ONLINE":
			if str(selected.get("detail","")).is_empty() or str(selected.get("tag","")).is_empty(): return "Уведомление с DM. Данные сервера и состава не сохранились."
			content="На момент уведомления %s тренировались на %s. Открой CYBERSHOKE, чтобы проверить, кто сейчас на сервере."%[str(selected.get("detail","")),str(selected.get("tag",""))]
		"BIRTHDAY": content="Поздравляем! Тебе исполнилось %s."%str(selected["detail"])
		"FACEIT_ELO_REFUND":
			var terms: Dictionary = selected.get("terms", {})
			if not terms.has_all(["case","elo","account","matches"]): return "Возврат Elo. Полные сведения о возврате в письме не сохранились."
			content = "Жалоба №%d подтверждена. +%d Elo возвращено на аккаунт %s. Матчей с компенсацией: %d. Результаты матчей не изменены." % [int(terms.get("case", 0)), int(terms.get("elo", 0)), str(terms.get("account", "")), int(terms.get("matches", 0))]
		"SALARY":
			var net:=int(selected.get("terms",{}).get("net",selected.get("detail",0)))
			if net<=0: return "Сумма зарплаты в этом письме не сохранилась."
			content="Чистая зарплата за расчётный период: $%d. Деньги уже зачислены на баланс."%net
		"AIM_MONTHLY_RESULT":
			var terms := _aim_mail_terms(selected)
			if terms.is_empty():
				var legacy := "" if selected.get("detail")==null else str(selected["detail"])
				return legacy if not legacy.strip_edges().is_empty() else "Итоги месяца AIM HUB. Полные сведения в письме не сохранились."
			content = "%s: место #%d, %d Elo месяца, %d рейтинговых дуэлей. Приз: $%d. Новый месяц начинается с нуля; общий AIM Elo сохранён."%[Dates.month_title(int(terms["month"]),ui.ui_language),int(terms["rank"]),int(terms["elo"]),int(terms["played"]),int(terms["prize"])]
		"DM_MONTHLY_RESULT":
			var terms: Dictionary=selected.get("terms",{})
			if not terms.has_all(["month","rank","points","prize"]): return "Итоги сезона CYBERSHOKE. Полные сведения в письме не сохранились."
			content="%s: место #%d, %d очков. Начислено: $%d. Новый сезон начался; общая статистика DM сохранена."%[Dates.month_title(int(terms.get("month",1)),ui.ui_language),int(terms.get("rank",0)),int(terms.get("points",0)),int(terms.get("prize",0))]
		_:
			var detail := "" if selected.get("detail")==null else str(selected["detail"])
			if not detail.strip_edges().is_empty():
				return UISizes.event_text(detail,ui.ui_language)
			# DynamicCareer records phase changes and transfer decisions by subject
			# alone. Explain the rules, never infer past stats from today's career.
			match str(selected["subject"]):
				"BREAKTHROUGH":
					content="В карьере начался «Прорыв». Для него нужны мотивация от 72% и рейтинг не ниже 1,15 хотя бы в четырёх из пяти последних матчей.\n\nСкауты могут рассмотреть твою кандидатуру раньше, но это ещё не приглашение на просмотр."
				"CAREER CRISIS":
					content="В карьере начался кризис. Он наступает, если мотивация падает до 30% или ниже. Другая возможная причина: мотивация ниже 55% и рейтинг ниже 0,85 хотя бы в четырёх из пяти последних матчей."
				"TRANSFER REQUEST APPROVED": content="Клуб одобрил твой запрос на трансфер. Само по себе одобрение не означает переход в другой клуб."
				"TRANSFER REQUEST REJECTED": content="Клуб отклонил твой запрос на трансфер."
				"TRANSFER REQUEST EXPIRED": content="Срок действия твоего запроса на трансфер истёк."
				_:
					if selected.get("kind")=="CAREER": content="Подробности этого события в письме не сохранились."
	return content

static func _terms_preview(m: Dictionary) -> String:
	var terms: Dictionary=m.get("terms",{})
	match str(m.get("subject","")):
		"CONTRACT_OFFER":
			if terms.has("daily") and terms.has("duration"):
				if not terms.has("win_bonus"): return "$%d в день, срок %d дн."%[int(terms.daily),int(terms.duration)]
				return "$%d в день, бонус за победу $%d, срок %d дн."%[int(terms.daily),int(terms.get("win_bonus",0)),int(terms.duration)]
		"NETWORK_MIX":
			return "Рейтинг 5×5   ·   "+_mix_roster(terms)
		"DM_ELITE_DROP":
			if not terms.has("value"): return ""
			return "%s   ·   $%d   ·   Дроп зачислен"%[str(terms.get("name",m.get("detail",""))),int(terms.get("value",0))]
	return ""

static func preview(ui,m: Dictionary) -> String:
	var specific:=_terms_preview(m)
	if not specific.is_empty(): return specific
	return _body(ui,m).replace("\n"," ").replace("\r"," ").strip_edges()

static func _searchable(value: String) -> String:
	return value.strip_edges().to_lower().replace("ё","е")

static func _folder_name(value: String) -> String:
	if value=="PENDING": return "Ждут ответа"
	for spec in FOLDERS:
		if value==spec[0]: return str(spec[1])
	return "Входящие"

# An opportunity stops being actionable when day == expires. Match the
# home page and show the final playable day, never a day the player cannot use.
static func _last_day(m: Dictionary) -> String:
	return Cal.date_text(maxi(1,int(m.get("expires",0))-1))

static func _deadline(m: Dictionary,day: int) -> String:
	var expires := int(m.get("expires",0))
	if expires<=0: return "Ждёт ответа"
	if expires-day==1: return "Ответить сегодня"
	return "По "+_last_day(m).left(5)

static func _busy(ui) -> bool:
	return ui.match_busy or ui.activity_busy or ui.planner_running

static func filtered(ui,messages: Array,search_index: Dictionary={}) -> Array:
	var result: Array=[]
	var query: String=_searchable(ui.mail_query)
	var category_index := clampi(int(ui.mail_category),0,CATEGORY_FILTERS.size()-1)
	var category := str(CATEGORY_FILTERS[category_index][0])
	var sort_mode: int=ui.mail_sort
	var priority := {}
	var words := query.split(" ",false)
	for m in messages:
		if not m is Dictionary: continue
		var waiting: bool=ui.mail_filter=="PENDING" and not Mail.opportunity(ui.career,m).is_empty()
		if not folder_matches(m,ui.mail_filter,waiting): continue
		var kind := letter_category(m)
		if not category.is_empty() and kind!=category: continue
		if not query.is_empty():
			# Build each localized search record at most once while this
			# mailbox is mounted. A fresh render discards the entire index.
			var id:=int(m.id)
			if not search_index.has(id):
				var fields:=PackedStringArray([
					sender(ui,m),subject(ui,m),_terms_preview(m),_body(ui,m),
					category_name(kind),_received(m),
					str(m.get("tag","")),str(m.get("sender","")),str(m.get("detail","")),
					str(m.get("terms",{}).get("recommended_name",""))
				])
				search_index[id]=_searchable(" ".join(fields))
			var haystack: String=search_index[id]
			var matches := true
			for word in words:
				if not haystack.contains(word):
					matches=false
					break
			if not matches: continue
		if sort_mode==3: priority[int(m["id"])]=not Mail.opportunity(ui.career,m).is_empty()
		result.append(m)
	result.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if sort_mode==2 and bool(a.get("read",false))!=bool(b.get("read",false)):
			return not bool(a.get("read",false))
		if sort_mode==3:
			var aa := bool(priority.get(int(a["id"]),false))
			var bb := bool(priority.get(int(b["id"]),false))
			if aa!=bb: return aa
			if aa and int(a.get("expires",0))!=int(b.get("expires",0)):
				return int(a.get("expires",0))<int(b.get("expires",0))
		var ad := int(a.get("day",0))
		var bd := int(b.get("day",0))
		if ad!=bd: return ad<bd if sort_mode==1 else ad>bd
		var am:=int(a.get("minute",-1))
		var bm:=int(b.get("minute",-1))
		if am!=bm: return am<bm if sort_mode==1 else am>bm
		return int(a["id"])<int(b["id"]) if sort_mode==1 else int(a["id"])>int(b["id"])
	)
	return result

static func _received(m: Dictionary) -> String:
	var date:=Cal.date_text(int(m.get("day",1)))
	var minute:=int(m.get("minute",-1))
	return date+", "+Cal.clock_text(minute) if minute>=0 and minute<1440 else date

static func _mix_roster(terms: Dictionary) -> String:
	var names: Variant=terms.get("names",[])
	if not names is Array or names.size()!=2: return "Состав не сохранился"
	if not names[0] is String or not names[1] is String or names[0].is_empty() or names[1].is_empty(): return "Состав не сохранился"
	return "%s + %s"%[names[0],names[1]]
