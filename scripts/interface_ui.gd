extends RefCounted

const ClubNames = preload("res://scripts/game_data.gd")
const ListPager = preload("res://scripts/paged_list.gd")
const ControlFinish = preload("res://scripts/ui_control_finish.gd")
const SurfaceDetails = preload("res://scripts/ui_surface_details.gd")
const TextReadability = preload("res://scripts/ui_text_readability.gd")
const AnchoredButtonFit = preload("res://scripts/ui_anchored_button_fit.gd")
const ANCHORED_FIT_META := "_nr_anchored_button_fit_driver"

# Shared presentation tokens, original identity marks and interface preferences.
const PREFS_PATH := "user://next_round_ui.cfg"
# The previous 75% density is now baked into project.godot's logical viewport.
# 100% preserves legacy physical sizing; do not apply another 0.75 multiplier.
const SCALE_MIN := 1.0
const SCALE_MAX := 1.0
const SCALE_DEFAULT := 1.0
const SCALE_LABELS := ["100%"]
const DENSITY_VERSION := 3
const DESIGN_RESOLUTION := Vector2i(1920,1080)
const LOGICAL_VIEWPORT := Vector2i(2133,1200)
const FONT_BODY := 15
const FONT_SECONDARY := 13
const FONT_HEADING := 19
const BUTTON_HEIGHT := 38
const PLAYER_CARD_HEIGHT := 58
const LIST_AVATAR := 40
const PROFILE_AVATAR := 88
const BG := Color("#090e17")
const SIDEBAR := Color("#0e1928")
const PANEL := Color("#132133")
const PANEL_ALT := Color("#1a2b40")
const LINE := Color("#2a4057")
const TEXT := Color("#edf3fa")
const MUTED := Color("#b1c0d0")
const FAINT := Color("#a1b1c3")
const ACCENT := Color("#c4f447")
const ACCENT_DARK := Color("#303e22")
const MAPS := ["MIRAGE", "INFERNO", "ANCIENT", "NUKE", "ANUBIS"]
const MAP_COLORS := [Color("#d4a36f"), Color("#c66e50"), Color("#73a585"), Color("#73a1c8"), Color("#bfa769")]
const NAV_ITEMS := [["OVERVIEW","OVERVIEW","ОБЗОР"],["FACEIT","FACEIT","FACEIT"],["AIM","AIM 1V1","АИМ 1 НА 1"],["ROSTER","SQUAD","СОСТАВ"],["SCENE","PRO SCENE","ПРО-СЦЕНА"],["PRO_STATS","PRO STATS","ПРО-СТАТИСТИКА"],["TRAINING","TRAINING","ТРЕНИРОВКИ"],["LADDER","RANKING","РЕЙТИНГ"],["STATS","STATISTICS","СТАТИСТИКА"],["CAREER","TRANSFERS","ТРАНСФЕРЫ"],["TOURNAMENTS","TOURNAMENTS","ТУРНИРЫ"],["SOCIAL","FRIENDS","ДРУЗЬЯ"],["LIVE","LIVE MATCHES","ТЕКУЩИЕ МАТЧИ"],["INBOX","MAIL","ПОЧТА"],["MENU","INTERFACE","ИНТЕРФЕЙС"],["CALENDAR","CALENDAR","КАЛЕНДАРЬ"],["AWARDS","AWARDS","НАГРАДЫ"],["FACEIT_SEASON","FACEIT TOP 20","ТОП-20 FACEIT"]]

const RU := {
	"Starting main menu": "Запуск главного меню",
	"Save could not be read; original files retained": "Не удалось прочитать сохранение; исходные файлы сохранены",
	"Restoring role data": "Восстановление данных ролей",
	"Loading FACEIT world": "Загрузка мира FACEIT",
	"World population incomplete; original save retained": "Население мира загружено не полностью; исходное сохранение не изменено",
	"Restoring live rooms": "Восстановление текущих матчей",
	"Restoring social and season data": "Восстановление социальных данных и сезона",
	"Social state initialization failed; original save retained": "Не удалось восстановить социальные данные; исходное сохранение не изменено",
	"Restoring FACEIT season": "Восстановление сезона FACEIT",
	"Season initialization failed; original save retained": "Не удалось восстановить сезон; исходное сохранение не изменено",
	"Restoring professional contract data": "Восстановление профессиональных контрактов",
	"Restoring NPC finances": "Восстановление финансов NPC",
	"Restoring tournament calendar": "Восстановление календаря турниров",
	"Preparing interface": "Подготовка интерфейса",
	"Building career overview": "Создание главной страницы карьеры",
	"Ready": "Готово",
	"Awaiting match acceptance.": "Ожидается подтверждение матча.",
	"Your party members are on a break.": "У напарников перерыв. Дождись их возвращения.",
	"Current day cannot be moved back.": "Нельзя менять расписание прошедших дней.",
	"No more days in this month.": "Это последний день текущего месяца.",
	"WINS": "ПОБЕДЫ",
	"OFFICIAL MAPS": "ОФИЦИАЛЬНЫЕ КАРТЫ",
	"LAST REQUEST: ": "ПОСЛЕДНЯЯ ЗАЯВКА: ",
	"CHANGE AVATAR": "СМЕНИТЬ АВАТАР",
	"CREATE ACCOUNT · $100": "СОЗДАТЬ АККАУНТ · $100",
	"FACEIT / STATISTICS": "FACEIT / СТАТИСТИКА",
	"Sign in to FACEIT to use friends and messages.": "Войди в FACEIT, чтобы пользоваться списком друзей и перепиской.",
	"REMATCH": "РЕВАНШ",
	"AMATEUR CIRCUIT": "ЛЮБИТЕЛЬСКАЯ СЦЕНА",
	"CONTRACT DETAILS": "УСЛОВИЯ КОНТРАКТА",
	"No completed activities": "Пока нет завершённых занятий",
	"Elo trend": "Динамика Elo",
	"No notifications": "Нет уведомлений",
	"Finish the current activity first.": "Сначала заверши текущую активность.",
	"Resolution is available only in windowed mode.": "Разрешение можно выбрать только в оконном режиме.",
	"Enter a valid nickname: 2–20 characters, no control characters.": "Введи никнейм из 2–20 символов без управляющих символов.",
	"Already signed in.": "Ты уже вошёл в этот аккаунт.",
	"No free account slots.": "Нет свободных слотов для аккаунтов.",
	"Sign in to FACEIT first.": "Сначала войди в аккаунт FACEIT.",
	"This role is already preferred.": "Эта роль уже выбрана основной.",
	"Role mastery has reached its training limit.": "Достигнут предел владения этой ролью для тренировок.",
	"Join a community first.": "Сначала вступи в сообщество.",
	"At least 1400 Elo is required.": "Требуется минимум 1400 Elo.",
	"At least 15 FACEIT matches are required.": "Нужно сыграть минимум 15 матчей FACEIT.",
	"Qualification is already in progress.": "Квалификация уже идёт.",
	"The attempt for this season has already been used.": "Попытка в этом сезоне уже использована.",
	"Career is still loading.": "Карьера ещё загружается.",
	"Simulation is already running.": "Симуляция уже идёт.",
	"Choose the number of days to simulate.": "Выбери количество дней для симуляции.",
	"Stopping after the current activity.": "Остановка после текущей активности.",
	"No simulation is running.": "Симуляция не запущена.",
	"PRO STATS": "ПРО-СТАТИСТИКА",
	"PRO STATS / HLTV": "ПРО-СТАТИСТИКА / HLTV",
	"CAREER PLANNER": "ПЛАНИРОВЩИК КАРЬЕРЫ",
	"CHOOSE A DAY IN THE CALENDAR BELOW": "ВЫБЕРИ ДЕНЬ В КАЛЕНДАРЕ НИЖЕ",
	"SAVE THIS DATE": "СОХРАНИТЬ ПЛАН НА ЭТУ ДАТУ",
	"REPEAT EVERY WEEK": "ПОВТОРЯТЬ КАЖДУЮ НЕДЕЛЮ",
	"USE WEEKLY PLAN": "ИСПОЛЬЗОВАТЬ НЕДЕЛЬНЫЙ ПЛАН",
	"Training runs first, then solo FACEIT. Rest and club fixtures take priority when required.": "Сначала тренировки, затем одиночный FACEIT. При необходимости приоритет у отдыха и матчей клуба.",
	"SIMULATE DAYS": "ПРОПУСК ДНЕЙ",
	"REAL MATCHES AND TRAINING · CANCEL ANY TIME BETWEEN ACTIVITIES": "РЕАЛЬНЫЕ МАТЧИ И ТРЕНИРОВКИ · ОСТАНОВКА МЕЖДУ ЗАНЯТИЯМИ",
	"DAYS TO SIMULATE": "СКОЛЬКО ДНЕЙ",
	"START SIMULATION": "ЗАПУСТИТЬ СИМУЛЯЦИЮ",
	"STOP SIMULATION": "ОСТАНОВИТЬ",
	"TIME SIMULATION IN PROGRESS": "ИДЁТ СИМУЛЯЦИЯ КАРЬЕРЫ",
	"SIMULATION STOPPED": "СИМУЛЯЦИЯ ОСТАНОВЛЕНА",
	"NONE": "НЕТ",
	"DAYS": "ДНЕЙ",
	"NEXT MORNING": "СЛЕДУЮЩЕЕ УТРО",
	"TIME SPEED": "СКОРОСТЬ ВРЕМЕНИ",
	"NIGHT / NEXT MORNING": "НОЧЬ · ДО УТРА",
	"Dashboard recovery mode. Career data is retained.": "Резервный режим интерфейса. Данные карьеры сохранены.",
	"SENT YOU A FRIEND REQUEST": "ОТПРАВИЛ ТЕБЕ ЗАЯВКУ В ДРУЗЬЯ",
	"5 REQUESTS PER DAY · REPLIES DURING THE DAY": "5 ЗАЯВОК В ДЕНЬ · ОТВЕТЫ В ТЕЧЕНИЕ ДНЯ",
	"WAIT": "ОЖИДАНИЕ",
	"WAITING FOR THEIR RESPONSE": "ОЖИДАНИЕ ОТВЕТА ИГРОКА",
	"WANTS TO PLAY AGAIN": "ХОЧЕТ СЫГРАТЬ ЕЩЁ",
	"MADE A GOOD IMPRESSION": "ТЫ ПРОИЗВЁЛ ХОРОШЕЕ ВПЕЧАТЛЕНИЕ",
	"BAD MATCH IMPRESSION": "ПЛОХОЕ ВПЕЧАТЛЕНИЕ ПОСЛЕ МАТЧА",
	"REMEMBERS YOUR GAMES": "ПОМНИТ ВАШИ МАТЧИ",
	"RECOGNIZES YOU FROM A MATCH": "УЗНАЁТ ТЕБЯ ПО МАТЧУ",
	"DOES NOT KNOW YOU YET": "ПОКА НЕ ЗНАЕТ ТЕБЯ",
	"REMEMBERS YOUR CLUTCH": "ЗАПОМНИЛ ТВОЙ КЛАТЧ",
	"LIKED YOUR TEAMPLAY": "ОЦЕНИЛ ТВОЮ КОМАНДНУЮ ИГРУ",
	"IMPRESSED BY YOUR PERFORMANCE": "ВПЕЧАТЛЁН ТВОЕЙ ИГРОЙ",
	"LIKED YOUR OPENING DUELS": "ОЦЕНИЛ ТВОИ ПЕРВЫЕ КИЛЛЫ",
	"RESPECTS YOU AS AN OPPONENT": "УВАЖАЕТ ТЕБЯ КАК СОПЕРНИКА",
	"SEARCH RETIRED PLAYERS": "НАЙТИ ИГРОКОВ, ЗАВЕРШИВШИХ КАРЬЕРУ",
	"ROUNDS": "РАУНДЫ",
	"K / D / A · RATING": "K / D / A · РЕЙТИНГ",
	"PLAYER NOT FOUND": "ИГРОК НЕ НАЙДЕН",
	"COMMUNICATION RESTRICTED": "ОБЩЕНИЕ ОГРАНИЧЕНО",
	"ALREADY FRIENDS": "УЖЕ В ДРУЗЬЯХ",
	"FRIEND LIST FULL": "СПИСОК ДРУЗЕЙ ЗАПОЛНЕН",
	"ELO GAP TOO LARGE": "СЛИШКОМ БОЛЬШАЯ РАЗНИЦА ELO",
	"PLAY MORE MATCHES TOGETHER": "СЫГРАЙ БОЛЬШЕ МАТЧЕЙ С ИГРОКОМ",
	"BUILD TRUST FIRST": "СНАЧАЛА ЗАСЛУЖИ ДОВЕРИЕ",
	"REQUEST ALREADY OPEN": "ЗАЯВКА УЖЕ ОТПРАВЛЕНА",
	"REQUEST COOLDOWN": "ПОВТОРНАЯ ЗАЯВКА ПОКА НЕДОСТУПНА",
	"DAILY REQUEST LIMIT": "ДНЕВНОЙ ЛИМИТ ЗАЯВОК",
	"FRIEND REQUEST SENT": "ЗАЯВКА В ДРУЗЬЯ ОТПРАВЛЕНА",
	"NOT AN ACCEPTED FRIEND": "НЕТ СОГЛАСИЯ ИГРАТЬ ВМЕСТЕ",
	"PARTY ELO GAP TOO LARGE": "СЛИШКОМ БОЛЬШАЯ РАЗНИЦА ELO ДЛЯ ПАТИ",
	"RELATIONSHIP STRAINED": "НАПРЯЖЁННЫЕ ОТНОШЕНИЯ",
	"PARTY INVITE COOLDOWN": "ПРИГЛАШЕНИЕ В ПАТИ ПОКА НЕДОСТУПНО",
	"PARTY INVITATION DECLINED": "ИГРОК ОТКЛОНИЛ ПРИГЛАШЕНИЕ В ПАТИ",
	"PLAYER UNAVAILABLE": "ИГРОК НЕДОСТУПЕН",
	"PARTY FULL": "В пати нет свободных мест. Максимум 3 игрока вместе с тобой.",
	"PARTY TOO LARGE": "Максимум 3 игрока в пати. Убери лишних участников или покинь пати.",
	"FOUR STACK NOT ALLOWED": "В пати можно играть максимум втроём.",
	"ASK TO JOIN PARTY": "ПОПРОСИТЬСЯ В ПАТИ",
	"NPC PARTIES": "ЧУЖИЕ ПАТИ",
	"NPC PARTY": "ПАТИ ИГРОКА",
	"NPC FRIENDS": "ДРУЗЬЯ ИГРОКА",
	"NO NPC FRIENDS": "У ИГРОКА ПОКА НЕТ ДРУЗЕЙ",
	"NO AVAILABLE NPC PARTY": "СЕЙЧАС У ИГРОКА НЕТ ДОСТУПНОЙ ПАТИ",
	"JOINED NPC PARTY": "ТЕБЯ ПРИНЯЛИ В ПАТИ",
	"LEAVE YOUR PARTY FIRST": "СНАЧАЛА ВЫЙДИ ИЗ СВОЕЙ ПАТИ",
	"DUPLICATE PLAYER": "ИГРОК УЖЕ В ПАТИ",
	"FRIEND REQUESTS": "ЗАЯВКИ В ДРУЗЬЯ",
	"SEND FRIEND REQUEST": "ОТПРАВИТЬ ЗАЯВКУ В ДРУЗЬЯ",
	"REQUEST PENDING · RESPONSE TOMORROW": "ЗАЯВКА ОТПРАВЛЕНА · ОТВЕТ ЗАВТРА",
	"CANCEL REQUEST": "ОТМЕНИТЬ ЗАЯВКУ",
	"ACCEPT FRIEND REQUEST": "ПРИНЯТЬ ЗАЯВКУ",
	"FRIEND REQUEST ACCEPTED": "ЗАЯВКА ПРИНЯТА",
	"FRIEND REQUEST DECLINED": "ЗАЯВКА ОТКЛОНЕНА",
	"FRIEND REQUEST UNAVAILABLE": "ЗАЯВКА НЕДОСТУПНА",
	"FRIEND REQUEST CANCELLED": "ЗАЯВКА ОТМЕНЕНА",
	"FRIEND REMOVED": "ДРУГ УДАЛЁН",
	"FRIENDSHIP ENDED": "ДРУЖБА ЗАВЕРШЕНА",
	"PARTY RANGE": "ДИАПАЗОН ПАТИ",
	"MIXED PARTY ACTIVE: REDUCED ELO": "РАЗНОРАНГОВАЯ ПАТИ: ПОНИЖЕННЫЕ СТАВКИ ELO",
	"TRUSTED FRIENDS CAN SOMETIMES QUEUE ACROSS RANKS": "БЛИЗКИЕ ДРУЗЬЯ ИНОГДА МОГУТ ИГРАТЬ С БОЛЬШОЙ РАЗНИЦЕЙ ELO",
	"LEGACY CONTACTS": "ПРЕЖНИЕ КОНТАКТЫ",
	"3 REQUESTS PER DAY · REPLY NEXT DAY": "3 ЗАЯВКИ В ДЕНЬ · ОТВЕТ НА СЛЕДУЮЩИЙ ДЕНЬ",
	"No open requests. Meet players in matches first.": "Открытых заявок нет. Знакомься с игроками в матчах.",
	"These old connections need renewed consent. Match history is preserved.": "Прежним контактам нужно подтвердить дружбу. История матчей сохранена.",
	"Remove incompatible party members.": "Убери из пати игроков, с которыми поиск недоступен.",
	"INCOMING REQUESTS": "ВХОДЯЩИЕ",
	"OUTGOING REQUESTS": "ИСХОДЯЩИЕ",
	"PARTY INVITES": "ПРИГЛАШЕНИЯ В ПАТИ",
	"PENDING REQUEST LIMIT": "ЛИМИТ ЗАЯВОК БЕЗ ОТВЕТА",
	"FOLLOW": "ПОДПИСАТЬСЯ",
	"UNFOLLOW": "ОТПИСАТЬСЯ",
	"INCOMING": "ВХОДЯЩАЯ",
	"DECLINED": "ОТКЛОНЕНА",
	"CANCELLED": "ОТМЕНЕНА",
	"SEND REQUEST": "ОТПРАВИТЬ ЗАЯВКУ",
	"REMATCH UNAVAILABLE — roster changed or party incompatible.": "РЕВАНШ НЕДОСТУПЕН: СОСТАВ ИЗМЕНИЛСЯ ИЛИ НЕ СООТВЕТСТВУЕТ УСЛОВИЯМ ПОИСКА.",
	"PLAYER GENERATIONS": "ПОКОЛЕНИЯ ИГРОКОВ",
	"CAREER DEBUTS AND RETIREMENTS": "ДЕБЮТЫ И ЗАВЕРШЕНИЯ КАРЬЕРЫ",
	"RETIRED": "ЗАВЕРШИЛ КАРЬЕРУ",
	"RETIREMENT": "ЗАВЕРШЕНИЕ КАРЬЕРЫ",
	"DEBUT": "ДЕБЮТ",
	"NEW PLAYERS": "НОВЫЕ ИГРОКИ",
	"CAREER ARCHIVE": "АРХИВ КАРЬЕРЫ",
	"RETIREMENT DAY": "ДЕНЬ ЗАВЕРШЕНИЯ КАРЬЕРЫ",
	"Retired players retain their historical records.": "История завершивших карьеру игроков сохранена.",
	"SETTINGS": "НАСТРОЙКИ",
	"KEY STATISTICS": "ОСНОВНЫЕ ПОКАЗАТЕЛИ",
	"ALL TRACKED FACEIT MATCHES": "ВСЕ УЧТЁННЫЕ МАТЧИ FACEIT",
	"TOP 5 / AVG ELO": "ТОП-5 / СРЕДНИЙ ELO",
	"ALL LIVE MATCHES": "ВСЕ LIVE-МАТЧИ",
	"REQUESTS & REACTIONS": "ЗАПРОСЫ И РЕАКЦИИ",
	"No active matches. Open LIVE to load the feed.": "Нет активных матчей. Открой LIVE для загрузки ленты.",
	"No friends yet.": "Друзей пока нет.",
	"Career, current form and upcoming events": "Карьера, текущая форма и ближайшие события",
	"No active transfer request.": "Нет активной заявки на трансфер.",
	"SEASON": "СЕЗОН",
	"CONFIDENCE": "УВЕРЕННОСТЬ",
	"FORM": "ФОРМА",
	"EARLIER": "РАНЬШЕ",
	"NOW": "СЕЙЧАС",
	"Complete two tracked matches to see your ELO trend.": "Сыграй два матча, чтобы увидеть динамику Elo.",
	"AIM ARENA": "АРЕНА ВИНТОВОК",
	"PISTOL BOX": "ПИСТОЛЕТНАЯ АРЕНА",
	"SNIPER YARD": "СНАЙПЕРСКИЙ ДВОР",
	"ELIMINATION": "УНИЧТОЖЕНИЕ КОМАНДЫ",
	"DEFUSE": "БОМБА ОБЕЗВРЕЖЕНА",
	"BOMB EXPLODED": "БОМБА ВЗОРВАЛАСЬ",
	"TIME EXPIRED": "ВРЕМЯ ВЫШЛО",
	"ECO UPSET": "ПОБЕДА НА ЭКО",
	"CLUTCH": "КЛАТЧ",
	"Round timer expired": "Время раунда вышло",
	"CT saved equipment · bomb exploded": "Защита сохранила оружие · бомба взорвалась",
	"Site secured · bomb exploded": "Позиция удержана · бомба взорвалась",
	"Opening fights / space": "Первые дуэли / создание пространства",
	"Long-range picks": "Дальние дуэли",
	"Utility / assists": "Гранаты / ассисты",
	"Rifle duels / trades": "Дуэли / размены",
	"Team coordination": "Координация команды",
	"LEADS": "РУКОВОДИТ",
	"SUPPORTS": "ПОДДЕРЖИВАЕТ",
	"ACCEPTS": "СОГЛАСЕН",
	"NEGOTIATES": "ОБСУЖДАЕТ",
	"RELUCTANT": "НЕОХОТНО СОГЛАШАЕТСЯ",
	"FRUSTRATED": "НЕДОВОЛЕН",
	"ARGUES": "СПОРИТ",
	"WITHDRAWS": "ОТСТРАНЯЕТСЯ",
	"AUTO": "АВТО",
	"FAST": "БЫСТРО",
	"DEFAULT": "СТАНДАРТ",
	"FULL": "ПОЛНЫЙ ЗАКУП",
	"FORCE": "ФОРС",
	"SAVE": "ЭКОНОМИЯ",
	"A ANCHOR": "ОПОРНИК A",
	"B ANCHOR": "ОПОРНИК B",
	"CONNECTOR": "КОННЕКТОР",
	"WINDOW": "ОКНО",
	"SHORT": "ШОРТ",
	"A PIT": "ЯМА A",
	"A SITE": "ПЛЕНТ A",
	"B SITE": "ПЛЕНТ B",
	"ARCH": "АРКА",
	"BANANA": "БАНАН",
	"MID": "МИД",
	"DONUT": "ПОНЧИК",
	"CAVE": "ПЕЩЕРА",
	"RAMP": "РАМПА",
	"OUTSIDE": "УЛИЦА",
	"SECRET": "СЕКРЕТ",
	"CANAL": "КАНАЛ",
	"Constructive coach meeting.": "Конструктивная встреча с тренером.",
	"Public disagreement with coach.": "Публичный спор с тренером.",
	"Amateur cup champion — $150 personal prize.": "Чемпион любительского кубка — личные призовые $150.",
	"Coach restored your starting spot.": "Тренер вернул тебя в основной состав.",
	"Declined current opportunities.": "Текущие предложения отклонены.",
	"Transfer blocked: club cannot afford the contract.": "Трансфер недоступен: клубу не хватает средств на контракт.",
	"Club cannot fund a contract extension.": "Клуб не может оплатить продление контракта.",
	"Coach benched you. Train or perform well in FACEIT to regain trust.": "Тренер отправил тебя в запас. Тренируйся и показывай хорошие результаты на FACEIT, чтобы вернуть доверие.",
	"ROOKIE": "НОВИЧОК",
	"AIM DUEL": "ДУЭЛЬ 1 НА 1",
	"Unknown activity.": "Неизвестное действие.",
	"Report a player": "Пожаловаться на игрока",
	"MATCH CONTROL · NEXT ROUND": "УПРАВЛЕНИЕ МАТЧЕМ · СЛЕДУЮЩИЙ РАУНД",
	"OVERVIEW": "ОБЗОР",
	"FACEIT HUB": "FACEIT",
	"SOCIAL": "ДРУЗЬЯ",
	"INBOX": "УВЕДОМЛЕНИЯ",
	"INTERFACE": "ИНТЕРФЕЙС",
	"TOURNAMENTS": "ТУРНИРЫ",
	"STATISTICS": "СТАТИСТИКА",
	"TRANSFERS": "ТРАНСФЕРЫ",
	"PRO SCENE": "ПРО-СЦЕНА",
	"CLUB MARKET": "РЫНОК КЛУБОВ",
	"CAREER": "КАРЬЕРА",
	"LADDER": "РЕЙТИНГ",
	"STATS": "СТАТИСТИКА",
	"MY PROFILE": "МОЙ ПРОФИЛЬ",
	"OPPONENT": "СОПЕРНИК",
	"SCENE": "ПРО-СЦЕНА",
	"CLUBS": "КЛУБЫ",
	"MARKET": "РЫНОК",
	"AIM": "АИМ",
	"UTILITY": "ГРАНАТЫ",
	"GAME SENSE": "ПОНИМАНИЕ ИГРЫ",
	"MOVEMENT": "ДВИЖЕНИЕ",
	"Aim": "Стрельба",
	"Reaction": "Реакция",
	"Spray control": "Контроль спрея",
	"Movement": "Движение",
	"Crosshair placement": "Положение прицела",
	"Game sense": "Понимание игры",
	"Positioning": "Позиционирование",
	"Utility": "Гранаты",
	"Communication": "Коммуникация",
	"Clutch": "Клатч",
	"MOVEMENT LAB": "ТРЕНИРОВКА ДВИЖЕНИЯ",
	"TARGETED TRAINING": "ЦЕЛЕВАЯ ТРЕНИРОВКА",
	"PLAYER OVR": "ОБЩИЙ РЕЙТИНГ",
	"CHANGE ROLE / TRAINING": "СМЕНИТЬ РОЛЬ / ТРЕНИРОВКА",
	"TOP TIER  ·  T1": "ВЫСШИЙ УРОВЕНЬ · T1",
	"INTERNATIONAL STAGE UNLOCKED": "МЕЖДУНАРОДНАЯ СЦЕНА ОТКРЫТА",
	"TOP TIER REACHED  ·  KEEP YOUR PLACE": "ВЫСШИЙ УРОВЕНЬ · УДЕРЖИ МЕСТО",
	"T1 / INTERNATIONAL STAGE": "T1 / МЕЖДУНАРОДНАЯ СЦЕНА",
	" SCENE ACCESS": " ДОСТУП К СЦЕНЕ",
	"CAREER / SEASON %02d": "КАРЬЕРА / СЕЗОН %02d",
	"%d ELO TO QUALIFY": "%d ELO ДО КВАЛИФИКАЦИИ",
	"%dW  /  %dL": "%d побед / %d поражений",
	"%d matches played": "Матчей сыграно: %d",
	"PREFERRED ROLE: %s": "ОСНОВНАЯ РОЛЬ: %s",
	"NEXT GATE  ·  %s": "СЛЕДУЮЩИЙ ЭТАП · %s",
	"%d ELO REQUIRED": "ТРЕБУЕТСЯ %d ELO",
	"ELO gain/loss is based on both five-player team averages.": "Изменение Elo зависит от среднего рейтинга обеих пятёрок.",
	"TEAM / TEMPORARY STACK": "КОМАНДА / ВРЕМЕННЫЙ СОСТАВ",
	"Your first lineup is a pickup squad. Develop your own level, then earn the attention of established teams.": "Ваш первый состав — временная пятёрка. Развивайтесь, чтобы привлечь внимание клубов.",
	"01  CONSISTENCY": "01  СТАБИЛЬНОСТЬ",
	"Build a positive match record instead of chasing one big scoreboard.": "Стремись к стабильным результатам, а не к одному удачному матчу.",
	"02  INDIVIDUAL IMPACT": "02  ЛИЧНЫЙ ВКЛАД",
	"Improve aim, utility and game sense to raise your player rating.": "Развивайте аим, гранаты и понимание игры.",
	"03  COMPETITIVE RESULTS": "03  РЕЗУЛЬТАТЫ",
	"Reach 1,400 ELO to enter the fictional T3 regional circuit.": "Наберите 1400 Elo для выхода на сцену T3.",
	"THE ECOSYSTEM / TIER 01—03": "ЭКОСИСТЕМА / УРОВНИ 01—03",
	"One competitive EU circuit with three professional tiers. Earn the rating to enter each tier.": "Единая европейская сцена с тремя профессиональными уровнями.",
	"CLUB MARKET & FINANCES": "РЫНОК И ФИНАНСЫ КЛУБОВ",
	"%d ELO TO ENTER": "%d ELO ДЛЯ ВХОДА",
	"STAR  /  %s     TEAM RATING  %d": "ЗВЕЗДА / %s · РЕЙТИНГ КОМАНДЫ %d",
	"LIVING WORLD": "ЖИВОЙ МИР",
	"INDEPENDENT CAREERS / WORLD NEWS": "НЕЗАВИСИМЫЕ КАРЬЕРЫ / НОВОСТИ",
	"%d amateur teams  ·  %d signings  ·  %d teams formed  ·  %d disbanded": "Любительских команд: %d · подписаний: %d · создано: %d · распущено: %d",
	"ADVANCE TO NEXT MORNING": "ПЕРЕЙТИ К СЛЕДУЮЩЕМУ УТРУ",
	"DAY %d  ·  %s": "ДЕНЬ %d · %s",
	"World events will appear as the career calendar advances.": "События мира появятся по мере продвижения календаря.",
	"AMATEUR TEAMS": "ЛЮБИТЕЛЬСКИЕ КОМАНДЫ",
	"PLAYER-CREATED MIXES": "СОСТАВЫ, СОЗДАННЫЕ ИГРОКАМИ",
	"%s  ·  %d maps / %d wins": "%s · карт: %d / побед: %d",
	"No amateur teams yet. NPCs form lineups during weekly reviews.": "Любительских команд пока нет. NPC формируют составы еженедельно.",
	"PLAYER DEVELOPMENT / OFF-SERVER": "РАЗВИТИЕ ИГРОКА / ТРЕНИРОВКИ",
	"Practice improves individual attributes; OVR is their average.": "Тренировки повышают характеристики, из которых складывается общий рейтинг.",
	"Crosshair placement, first bullet accuracy and controlled sprays.": "Положение прицела, точность первого выстрела и контроль спрея.",
	"Smokes, flashes, map control and reliable team setups.": "Дымовые и световые гранаты, контроль карты и командные заготовки.",
	"Decision-making, rotations, trading and clutch discipline.": "Решения, перемещения, размены и игра в клатче.",
	"Movement, crosshair placement and reaction.": "Движение, положение прицела и реакция.",
	"Searching · ELO ±100 · %ds": "Поиск · ELO ±100 · %d с",
	"ACCEPT WITHIN 15 SECONDS": "ПРИМИ МАТЧ ЗА 15 СЕКУНД",
	"ACCEPT WITHIN %02d SECONDS": "ПРИМИ МАТЧ ЗА %02d СЕКУНД",
	"MAP VOTE": "ГОЛОСОВАНИЕ ЗА КАРТУ",
	"SERVER  ·  EU CENTRAL": "СЕРВЕР · ЦЕНТРАЛЬНАЯ ЕВРОПА",
	"%s · Negotiate your T role and CT position before warmup.": "%s · Согласуй роль за атаку и позицию за защиту до разминки.",
	"BACK ": "ПОДДЕРЖАТЬ ",
	"Assigned: %s / %s": "Назначено: %s / %s",
	"Friction: %.1f · disputes reduce team coordination.": "Напряжение: %.1f · споры ухудшают координацию команды.",
	"Team commitment: %+.2f": "Настрой команды: %+.2f",
	"%s · commitment %+.2f": "%s · настрой %+.2f",
	"MATCH COMPLETE": "МАТЧ ЗАВЕРШЁН",
	" · ECONOMY RESET": " · СБРОС ЭКОНОМИКИ",
	"PLAYER / ELO": "ИГРОК / ELO",
	"Not played": "Не сыграно",
	"Waiting for round one...": "Ожидание первого раунда...",
	"REMATCH UNAVAILABLE — player blocked or roster changed.": "РЕВАНШ НЕДОСТУПЕН — игрок заблокирован или состав изменился.",
	"FACEIT  /  MATCHROOM": "FACEIT / МАТЧ",
	"LIVE": "В ЭФИРЕ",
	"FINISHED": "ЗАВЕРШЁН",
	"%.0f AVG ELO": "%.0f СР. ELO",
	"HIDE ADVANCED STATS": "СКРЫТЬ ПОДРОБНОСТИ",
	"ADVANCED STATS": "ПОДРОБНАЯ СТАТИСТИКА",
	"K/D · HS% · KAS · sortable statistics": "K/D · HS% · KAS · сортировка показателей",
	"CT fit %.1f · T fit %.1f · team friction %.1f": "Защита %.1f · атака %.1f · напряжение %.1f",
	" · YOU": " · ВЫ",
	"%s  ·  %.1f ROLE SKILL  ·  CT %s": "%s · владение ролью %.1f · позиция CT %s",
	"THIS MATCH  ·  %d K / %d D  ·  %d HS": "В ЭТОМ МАТЧЕ · %d K / %d D · %d HS",
	"ROUND %d / %s": "РАУНД %d / %s",
	"ROUND 1 · LIVE": "РАУНД 1 · ИДЁТ",
	"PAUSED · ": "ПАУЗА · ",
	"MAP POOL": "ПУЛ КАРТ",
	"PREFERRED MAP / FINAL MAP DECIDED BY VOTE": "ЖЕЛАЕМАЯ КАРТА / ИТОГ ПО ГОЛОСОВАНИЮ",
	"Open profile: ": "Открыть профиль: ",
	"SAVE FAILED — progress is only in memory.": "ОШИБКА СОХРАНЕНИЯ — прогресс пока только в памяти.",
	"CAREER / TRANSFER MARKET": "КАРЬЕРА / ТРАНСФЕРНЫЙ РЫНОК",
	"Earn trials through FACEIT and training. Official team matches are separate from the FACEIT ladder.": "Добивайся приглашений на просмотры через FACEIT и тренировки. Официальные командные матчи не влияют на Elo FACEIT.",
	"REPUTATION %.0f / 100  ·  PROFESSIONALISM %.0f / 100  ·  WIN BONUSES $%d": "РЕПУТАЦИЯ %.0f / 100 · ПРОФЕССИОНАЛИЗМ %.0f / 100 · БОНУСЫ $%d",
	"BALANCE  $%d    |    LIFETIME SALARY  $%d    |    OFFICIAL MAPS  %d    |    WINS  %d": "БАЛАНС $%d | ЗАРПЛАТА ЗА КАРЬЕРУ $%d | ОФИЦ. КАРТЫ %d | ПОБЕДЫ %d",
	"AVERAGE RATING  %.2f   ·   T3 %d / T2 %d / T1 %d appearances": "СРЕДНИЙ РЕЙТИНГ %.2f · ИГРЫ T3 %d / T2 %d / T1 %d",
	"BEST OFFICIAL RATING %.2f · T1 TITLES %d · TRANSFER FEES $%d": "ЛУЧШИЙ РЕЙТИНГ %.2f · ТИТУЛЫ T1 %d · ТРАНСФЕРЫ $%d",
	"Team name (2–24 characters)": "Название команды (2–24 символа)",
	"Requires 10 FACEIT matches and four available friends.": "Нужно 10 матчей FACEIT и четыре доступных друга.",
	"%s · %d wins / %d maps · %d trophies · cup round %d / 3": "%s · победы %d / карты %d · кубки %d · этап %d / 3",
	"Free agent. Play FACEIT, develop skill and earn an invitation.": "Свободный агент. Играй на FACEIT, развивай навыки и получай приглашения.",
	"%s  ·  %s  ·  $%d / WEEK  ·  %d DAYS REMAINING": "%s · %s · $%d / НЕД. · ОСТАЛОСЬ %d ДНЕЙ",
	"Coach trust %d / 100  ·  Club buyout $%d": "Доверие тренера %d / 100 · Выкуп $%d",
	"Win bonus $%d / map · Coach relationship %d / 100": "Бонус за выигранную карту $%d · Отношения с тренером %d / 100",
	"ON LOAN FROM %s · return day %d": "В АРЕНДЕ ИЗ %s · возврат в день %d",
	"REQUEST LOAN TO ": "ЗАПРОСИТЬ АРЕНДУ В ",
	"STARTING FIVE": "ОСНОВНАЯ ПЯТЁРКА",
	"BENCHED — regain 55 trust through training or strong FACEIT results. Release after 14 days without recovery.": "В ЗАПАСЕ — восстановите доверие до 55 тренировками или результатами FACEIT. Через 14 дней без улучшения возможен уход.",
	"%s · %s · $%d/week + $%d/win · %d days · expires day %d": "%s · %s · $%d/нед. + $%d/победа · %d дней · до дня %d",
	"Negotiation attempts %d / 3 · Buyout $%d": "Попытки переговоров %d / 3 · Выкуп $%d",
	"ACCEPT CONTRACT — ": "ПРИНЯТЬ КОНТРАКТ — ",
	"Transfer currently unavailable: budget or active loan.": "Трансфер пока недоступен: ограничения бюджета или действующая аренда.",
	"TRIAL %s · %d / 3 maps · avg %.2f · expires day %d": "ПРОСМОТР %s · %d / 3 карт · средний %.2f · до дня %d",
	"ACCEPT TRIAL — ": "ПРИНЯТЬ ПРОСМОТР — ",
	"No active offers. Scouts evaluate your performances regularly.": "Активных предложений нет. Скауты регулярно оценивают твои результаты.",
	"ELIGIBLE": "ДОСТУПНО",
	"DEVELOPING": "В РАЗВИТИИ",
	"OFFICIAL MAPS AND TRIALS": "ОФИЦИАЛЬНЫЕ КАРТЫ И ПРОСМОТРЫ",
	"SAVE FAILED — role preference is only in memory.": "ОШИБКА СОХРАНЕНИЯ — выбранная роль пока только в памяти.",
	"SAVE FAILED — social changes are only in memory.": "ОШИБКА СОХРАНЕНИЯ — социальные изменения пока только в памяти.",
	"FORM %.0f · FATIGUE %.0f · CONFIDENCE %.0f": "ФОРМА %.0f · УСТАЛОСТЬ %.0f · УВЕРЕННОСТЬ %.0f",
	"FACEIT / LIVE": "FACEIT / ПРЯМОЙ ЭФИР",
	"This match has left the recent feed.": "Матч больше не отображается в ленте.",
	"TEAM %s  ·  %.0f AVG ELO": "КОМАНДА %s · %.0f СР. ELO",
	"%s  ·  %.0f AVG ELO": "%s · %.0f СР. ELO",
	"Finish or decline the match before returning to the main menu.": "Заверши или отклони матч перед выходом в главное меню.",
	"Career could not be saved. Stay here and retry.": "Не удалось сохранить карьеру. Не выходи из игры и повтори сохранение.",
	"Searching · ELO ±%d": "Поиск · ELO ±%d",
	"Searching · open range": "Поиск · без ограничения рейтинга",
	"Matchmaking failed. Ready to retry.": "Поиск не удался. Можно повторить.",
	"Not enough available players. Try again later.": "Не хватает свободных игроков. Попробуй позже.",
	"Match found · choose map, then accept.": "Матч найден · выбери карту и прими матч.",
	"Search cancelled. Ready to queue.": "Поиск отменён. Можно начать снова.",
	"Acceptance expired. Ready to search again.": "Время подтверждения истекло. Можно начать новый поиск.",
	"Match complete: %d - %d  |  %s ELO": "Матч завершён: %d — %d | %s ELO",
	"NEXT ROUND · TEAM BANK $%d · %d/5 rifle-ready · %s\nOPPONENT · $%d · %d/5 rifle-ready · %s%s": "СЛЕДУЮЩИЙ РАУНД · БАНК $%d · %d/5 готовы с винтовкой · %s\nСОПЕРНИК · $%d · %d/5 готовы с винтовкой · %s%s",
	"%d ELO  /  DAY %d  /  %d MATCHES": "%d ELO / ДЕНЬ %d / МАТЧЕЙ %d",
	"e.g. rook1e": "например, rook1e",
	"Master volume · %d%%": "Общая громкость · %d%%",
	"COMPETITIVE / EU RANKINGS": "СОРЕВНОВАНИЯ / РЕЙТИНГ ЕВРОПЫ",
	"Offline fictional ladder. Other players' ratings evolve after each career day. Recent statistics cover up to 20 games.": "Вымышленный рейтинг. NPC развиваются каждый игровой день. Статистика охватывает до 20 матчей.",
	"of %d players": "из %d игроков",
	"Live rating": "Текущий рейтинг",
	"TOP %": "ТОП %",
	"ELO rank percentile": "Место в рейтинге Elo",
	"EU RANKING / SEASON SORT SHOWS SEASON RANK": "РЕЙТИНГ ЕВРОПЫ / СОРТИРОВКА ПО СЕЗОНУ",
	"Find player": "Найти игрока",
	" (YOU)": " (ВЫ)",
	"PAGE %d / %d  ·  %d PLAYERS": "СТР. %d / %d · ИГРОКОВ %d",
	"CAREER / PERFORMANCE LAB": "КАРЬЕРА / АНАЛИТИКА",
	"Personal performance comes from simulated round events. Detailed data covers %d of %d career matches; legacy results are not invented.": "Показатели основаны на событиях раундов. Подробные данные есть для %d из %d матчей; старые результаты не выдумываются.",
	"Current ladder rating": "Текущий рейтинг",
	"Highest recorded": "Лучшее сохранённое значение",
	"%dW / %dL": "%d побед / %d поражений",
	"All career matches": "Все матчи карьеры",
	"From FACEIT to Legend rating": "Рейтинг From FACEIT to Legend",
	"Kills per death": "Убийств на смерть",
	"Simulated damage / round": "Урон за раунд",
	"Share of kills": "Доля убийств",
	"Personal eliminations": "Личные убийства",
	"Personal deaths": "Личные смерти",
	"Team support": "Помощь команде",
	"Kill, assist or survival": "Убийство, помощь или выживание",
	"Kills per round": "Убийств за раунд",
	"Deaths per round": "Смертей за раунд",
	"Assists per round": "Ассистов за раунд",
	"2+ kills in a round": "2+ убийства за раунд",
	"CT WIN RATE": "ПОБЕДЫ ЗА CT, %",
	"Round wins on CT": "Раунды за защиту",
	"T WIN RATE": "ПОБЕДЫ ЗА T, %",
	"Round wins on T": "Раунды за атаку",
	"ROUND WIN RATE": "ДОЛЯ ВЫИГРАННЫХ РАУНДОВ",
	"%d rounds tracked": "Учтено %d раундов",
	"Top match rating": "Лучший рейтинг матча",
	"Single match record": "Рекорд за матч",
	"Matches beyond MR12": "Матчи с овертаймом",
	"Consecutive wins / losses": "Победы / поражения подряд",
	"LAST 200 DETAILED MATCHES / NEWEST FIRST": "ПОСЛЕДНИЕ 200 МАТЧЕЙ / СНАЧАЛА НОВЫЕ",
	"Play a match to unlock detailed statistics.": "Сыграй матч, чтобы открыть подробную статистику.",
	"PAGE %d / %d": "СТР. %d / %d",
	"%s  ·  %d ROUNDS  ·  From FACEIT to Legend RATING": "%s · %d РАУНДОВ · РЕЙТИНГ From FACEIT to Legend",
	"YOUR PERFORMANCE  ·  %d / %d / %d  K/D/A  ·  ADR %.1f  ·  RATING %.2f": "ТВОЯ СТАТИСТИКА · %d / %d / %d K/D/A · ADR %.1f · РЕЙТИНГ %.2f",
	"%s  ·  %d ROUNDS WON": "%s · ВЫИГРАНО РАУНДОВ: %d",
	"★ MVP · KAS: kill, assist or survival · 2K+: multi-kill rounds · —: no denominator": "★ MVP · KAS: убийство, помощь или выживание · 2K+: мультикиллы · —: нет данных",
	"EU CENTRAL · %d / 1000 NPC ONLINE": "ЦЕНТРАЛЬНАЯ ЕВРОПА · %d / 1000 NPC В СЕТИ",
	"%02d:00  ·  CAREER CLOCK": "%02d:00 · ИГРОВОЕ ВРЕМЯ",
	"PARTY  ·  %d / 5 PLAYERS": "ГРУППА · %d / 3 ИГРОКОВ",
	"FRIENDS & INVITATIONS (%d)": "ДРУЗЬЯ И ПРИГЛАШЕНИЯ (%d)",
	"SEASON %02d  ·  %d DAYS LEFT": "СЕЗОН %02d · ОСТАЛОСЬ ДНЕЙ: %d",
	"Season ELO change: %+d": "Изменение Elo за сезон: %+d",
	"Next season reset (3000 cap): %d → %d (%+d)": "Сброс сезона (порог 3000): %d → %d (%+d)",
	"Previous season reset: -%d ELO": "Прошлый сброс: -%d ELO",
	"%d ELO to %s": "%d ELO до %s",
	"Friends, invitations and five-player parties. All players are local NPCs.": "Друзья, приглашения и группы до пяти игроков. Все игроки — NPC.",
	"%d PENDING": "ОЖИДАЕТ: %d",
	"No invitations. Friendly teammates may invite you after a match.": "Нет приглашений. Дружелюбные тиммейты могут пригласить после матча.",
	"%s · expires day %d": "%s · до дня %d",
	"%d FRIENDS  /  %d PARTY MEMBERS": "%d ДРУЗЕЙ / %d В ГРУППЕ",
	"Open a player profile to add a friend.": "Открой профиль игрока, чтобы добавить его в друзья.",
	"Season %d · %+d ELO · #%d · %d matches · %s": "Сезон %d · %+d ELO · #%d · %d матчей · %s",
	"Season reset: %d → %d ELO": "Сброс сезона: %d → %d ELO",
	"LIVING CAREER": "ЖИВАЯ КАРЬЕРА",
	"PERMANENT PLAYER ID / INDEPENDENT CAREER": "ПОСТОЯННЫЙ ID / НЕЗАВИСИМАЯ КАРЬЕРА",
	"%d years  ·  %s  ·  Form %.1f / 100  ·  Peak Elo %d": "Возраст %d · %s · форма %.1f / 100 · пик Elo %d",
	"Training days %d  ·  Pro maps %d  ·  Pro wins %d": "Дни тренировок %d · проф. карты %d · победы %d",
	"Professional rating %.2f": "Профессиональный рейтинг %.2f",
	"Contract offer: %s": "Предложение контракта: %s",
	"FRIEND": "ДРУГ",
	"RIVAL": "СОПЕРНИК",
	"Player not found.": "Игрок не найден.",
	"SEASON ELO": "ELO ЗА СЕЗОН",
	"Current season gain": "Прирост за сезон",
	"Career total": "За карьеру",
	"Last 20": "Последние 20",
	"AVERAGE KILLS": "СРЕДНИЕ УБИЙСТВА",
	"Personality: %s  ·  Relationship: %+d": "Характер: %s · отношения: %+d",
	"TEAMMATE REPUTATION: %d / 100": "РЕПУТАЦИЯ ТИММЕЙТА: %d / 100",
	"%d MATCHES · %d WINS": "%d МАТЧЕЙ · %d ПОБЕД",
	"Against: %d games · %d wins | Disputes: %d": "Против: %d игр · %d побед | Споры: %d",
	"Average teammate rating: %.2f": "Средний рейтинг тиммейта: %.2f",
	"Day %d · %s · %s %s · %s · %s": "День %d · %s · %s %s · %s · %s",
	"%s  ·  %d K / %d D  ·  %d HS": "%s · %d У / %d С · %d В ГОЛОВУ",
	"No tracked matches yet.": "В истории пока нет матчей.",
	"Negotiation: %s · commitment %+.2f · tension %.1f": "Переговоры: %s · настрой %+.2f · напряжение %.1f",
	"PREFERRED: %s · INDIVIDUAL PROFICIENCY": "ОСНОВНАЯ: %s · МАСТЕРСТВО РОЛИ",
	"%.1f / 100  ·  %d games": "%.1f / 100 · игр: %d",
	"MAIN ROLE": "ОСНОВНАЯ РОЛЬ",
	"30D": "30 ДН.",
	"365D": "365 ДН.",
	"%d maps": "%d карт",
	"%d maps · %d kills / %d deaths": "%d карт · %d убийств / %d смертей",
	"%s · %d MEMBERS%s": "%s · участников: %d%s",
	" · JOINED": " · ВЫ ВСТУПИЛИ",
	"%s · %d points · %d wins / %d matches": "%s · очков %d · победы %d / матчи %d",
	"%s · %d/5 played · %d wins · %d badges": "%s · %d/5 сыграно · побед %d · наград %d",
	"NOT ENTERED": "НЕ УЧАСТВУЕТ",
	"Scout priority until day %d (normal professional eligibility still applies).": "Приоритет у скаутов до дня %d (обычные требования сохраняются).",
	"PLAYER ATTRIBUTES": "ХАРАКТЕРИСТИКИ ИГРОКА",
	"Individual development and specialization": "Индивидуальное развитие и специализация",
	"%.1f OVR · Age %d · Potential %.0f · Consistency %.0f": "%.1f OVR · возраст %d · потенциал %.0f · стабильность %.0f",
	"PRODIGY": "ВУНДЕРКИНД",
	"TALENT": "ТАЛАНТ",
	"ALL MESSAGES": "ВСЕ СООБЩЕНИЯ",
	"CURRENT CONDITION": "ТЕКУЩАЯ ФОРМА",
	"TEMPORARY PERFORMANCE / PERMANENT OVR IS UNCHANGED": "ВРЕМЕННАЯ ФОРМА / ПОСТОЯННЫЙ РЕЙТИНГ НЕ МЕНЯЕТСЯ",
	"%s · %.1f OVR / %.1f readiness · %+.1f power": "%s · %.1f OVR / %.1f готовность · %+.1f сила",
	"Matches and training build fatigue. Rest reduces fatigue by 8 points; overnight recovery removes up to 28. Form fluctuates naturally.": "Матчи и тренировки повышают усталость. Час отдыха снижает усталость на 8 и переутомление на 1,6; 8 часов сна — на 48 и 12 соответственно. Форма меняется естественно.",
	"RECENT FORM  ·  ": "НЕДАВНЯЯ ФОРМА · ",
	"%s · %s · %d ELO · %d matches": "%s · %s · %d ELO · матчей %d",
	"ROLE COMPETITION / ": "КОНКУРЕНЦИЯ ЗА РОЛЬ / ",
	"YOUR SELECTION SCORE %.1f / 100": "ТВОЙ БАЛЛ ОТБОРА %.1f / 100",
	"Score %.1f · Role %.1f · Form %.2f": "Балл %.1f · роль %.1f · форма %.2f",
	"Selection uses role skill, current form and coach trust. A reserve can overtake you.": "Отбор учитывает владение ролью, текущую форму и доверие тренера. Запасной может занять твоё место.",
	"Club cash $%d · daily payroll $%d": "Касса клуба $%d · зарплаты в день $%d",
	"EU / CLUB ECONOMY": "ЕВРОПА / ЭКОНОМИКА КЛУБОВ",
	"Club market": "Рынок клубов",
	"NPC contracts, payroll, sponsors, prize money and transfer activity share a persistent ledger.": "Контракты NPC, зарплаты, спонсоры, призовые и трансферы учитываются в общем реестре.",
	"TRANSFER NEWS": "НОВОСТИ ТРАНСФЕРОВ",
	"LATEST MARKET MOVES": "ПОСЛЕДНИЕ СДЕЛКИ",
	"No moves yet. Clubs review contracts every seven career days.": "Сделок пока нет. Клубы пересматривают контракты каждые семь дней.",
	"DAY %d · %s · %s · %s → %s · $%d": "ДЕНЬ %d · %s · %s · %s → %s · $%d",
	"CASH $%d · DAILY WAGES $%d": "КАССА $%d · ЗАРПЛАТЫ В ДЕНЬ $%d",
	"FINANCIAL DEFICIT — new signings blocked.": "ДЕФИЦИТ БЮДЖЕТА — новые контракты недоступны.",
	"Projected 7-day operating balance: $%d (excluding transfers and prizes)": "Прогноз изменения кассы за 7 дней: $%d (без трансферов и призовых)",
	"SPONSORS $%d · PRIZES $%d · WAGES PAID $%d · OPERATIONS $%d": "СПОНСОРЫ $%d · ПРИЗОВЫЕ $%d · ЗАРПЛАТЫ $%d · РАСХОДЫ $%d",
	"TRANSFER IN $%d · TRANSFER OUT $%d · BONUSES $%d": "ДОХОД ТРАНСФЕРОВ $%d · РАСХОД $%d · БОНУСЫ $%d",
	"YOU · STARTER · ": "ВЫ · ОСНОВА · ",
	"%s · %s · %.2f form · $%d/week · until day %d": "%s · %s · форма %.2f · $%d/нед. · до дня %d",
	"STARTER": "ОСНОВА",
	"RESERVE": "ЗАПАС",
	"FREE AGENTS": "СВОБОДНЫЕ АГЕНТЫ",
	"TOP 20 OF %d AVAILABLE PLAYERS": "ТОП-20 ИЗ %d ДОСТУПНЫХ ИГРОКОВ",
	"%s · %d ELO · %.0f SKILL": "%s · %d ELO · навык %.0f",
	"COMPETITION / EU CIRCUIT": "СОРЕВНОВАНИЯ / ЕВРОПЕЙСКАЯ СЦЕНА",
	"Tournament centre": "Турнирный центр",
	"One circuit. Three tiers. Group matches are BO1; the top two clubs reach a BO3 final.": "Единая сцена, три уровня. Группы BO1, два лучших клуба играют финал BO3.",
	"T%d  /  START DAY %d": "T%d / НАЧАЛО В ДЕНЬ %d",
	"%s  /  DAY %d–%d  /  $%d PRIZE": "%s / ДНИ %d–%d / ПРИЗ $%d",
	"%dW / %dL   ·   %+d RD": "%d побед / %d поражений · %+d разница",
	"MVP: %s · %.2f RTG": "MVP: %s · рейтинг %.2f",
	"PRO SCENE / EU CLUBS": "ПРО-СЦЕНА / КЛУБЫ ЕВРОПЫ",
	"Club rankings": "Рейтинг клубов",
	"One combined club table. Cup placements award points; higher-tier events are worth more.": "Общий рейтинг клубов. Места в кубках приносят очки; высокий уровень ценится выше.",
	"%d POINTS  ·  %d TITLES  ·  %d/%d SERIES WON  ·  $%d PRIZE": "%d ОЧКОВ · %d ТИТУЛОВ · %d/%d СЕРИЙ · $%d ПРИЗОВЫХ",
	"FRIENDLY": "ДРУЖЕЛЮБНЫЙ",
	"TOXIC": "ТОКСИЧНЫЙ",
	"SILENT": "МОЛЧАЛИВЫЙ",
	"WARMUP": "РАЗМИНКА",
	"HALFTIME · SIDE SWITCH": "ПЕРЕРЫВ · СМЕНА СТОРОН",
	"OVERTIME · MR3": "ОВЕРТАЙМ · MR3",
	"OVERTIME · SIDE SWITCH": "ОВЕРТАЙМ · СМЕНА СТОРОН",
	"WARMUP · %ds": "РАЗМИНКА · %d с",
	"RIFLE": "ВИНТОВКИ",
	"PISTOL": "ПИСТОЛЕТЫ",
	"QUALIFIED": "КВАЛИФИЦИРОВАЛСЯ",
	"ELIMINATED": "ВЫБЫЛ",
	"CHAMPION": "ЧЕМПИОН",
	"DAY 01": "ДЕНЬ 01",
	"SLOTS": "СЛОТЫ",
	"Complete 5 training sessions": "Выполни 5 тренировок",
	"4 FACEIT matches with rating 1.05+": "4 матча FACEIT с рейтингом 1.05+",
	"3 trial or official maps with rating 1.00+": "3 карты на просмотре или в официальных матчах с рейтингом 1.00+",
	"4 competitive maps with rating 1.05+": "4 соревновательные карты с рейтингом 1.05+",
	"DYNAMIC CAREER": "ДИНАМИКА КАРЬЕРЫ",
	"MOTIVATION": "МОТИВАЦИЯ",
	"MATCH POWER": "ВЛИЯНИЕ НА МАТЧ",
	"STEADY CAREER": "СТАБИЛЬНАЯ КАРЬЕРА",
	"CAREER CRISIS": "КАРЬЕРНЫЙ КРИЗИС",
	"BREAKTHROUGH": "ПРОРЫВ",
	"RECOVERING": "ВОССТАНОВЛЕНИЕ",
	"BREAKTHROUGHS": "ПРОРЫВЫ",
	"CRISES": "КРИЗИСЫ",
	"COMEBACKS": "ВОЗВРАЩЕНИЯ",
	"PERSONAL GOAL": "ЛИЧНАЯ ЦЕЛЬ",
	"CHOOSE A 14-DAY GOAL": "ЦЕЛЬ НА 14 ДНЕЙ",
	"DEVELOPMENT": "ТРЕНИРОВКИ",
	"FACEIT FORM": "ФОРМА FACEIT",
	"PRO FORM": "ПРОФЕССИОНАЛЬНАЯ ФОРМА",
	"COMEBACK": "ВОЗВРАЩЕНИЕ",
	"GOAL SET": "ЦЕЛЬ ВЫБРАНА",
	"GOAL COMPLETED": "ЦЕЛЬ ВЫПОЛНЕНА",
	"GOAL MISSED": "ЦЕЛЬ ПРОВАЛЕНА",
	"CONTRACT LOST": "КОНТРАКТ ПОТЕРЯН",
	"CAREER COMEBACK": "ВОЗВРАЩЕНИЕ В ПРОФИ",
	"NEW CONTRACT": "НОВЫЙ КОНТРАКТ",
	"CAREER TRANSFER": "ПЕРЕХОД В КЛУБ",
	"TRANSFER REQUEST": "ТРАНСФЕРНЫЙ ЗАПРОС",
	"REQUEST TRANSFER": "ЗАПРОСИТЬ ТРАНСФЕР",
	"WITHDRAW TRANSFER REQUEST": "ОТОЗВАТЬ ЗАПРОС",
	"TRANSFER REQUEST SUBMITTED": "ЗАПРОС ОТПРАВЛЕН",
	"TRANSFER REQUEST APPROVED": "ЗАПРОС ОДОБРЕН",
	"TRANSFER REQUEST REJECTED": "ЗАПРОС ОТКЛОНЁН",
	"TRANSFER REQUEST EXPIRED": "СРОК ЗАПРОСА ИСТЁК",
	"TRANSFER REQUEST WITHDRAWN": "ЗАПРОС ОТОЗВАН",
	"DECISION DAY": "ДАТА РЕШЕНИЯ",
	"REDUCED BUYOUT": "СНИЖЕННЫЕ ОТСТУПНЫЕ",
	"LOAN STARTED": "АРЕНДА НАЧАЛАСЬ",
	"LOAN ENDED": "АРЕНДА ЗАКОНЧИЛАСЬ",
	"STARTING SPOT REGAINED": "ВОЗВРАТ В ОСНОВУ",
	"TRIAL PASSED": "ПРОСМОТР УСПЕШЕН",
	"TRIAL FAILED": "ПРОСМОТР НЕ ПРОЙДЕН",
	"APPROVED": "ОДОБРЕНО",
	"REJECTED": "ОТКЛОНЕНО",
	"WITHDRAWN": "ОТОЗВАНО",
	"EXPIRED": "ИСТЕКЛО",
	"COMPLETED": "ВЫПОЛНЕНО",
	"FAILED": "ПРОВАЛЕНО",
	"AIM HUB": "АИМ · 1 НА 1",
	"AIM HUB / 1V1": "АИМ / 1 НА 1",
	"AIM_DUEL": "ДУЭЛЬ",
	"Daily aim duel limit reached.": "Достигнут дневной лимит дуэлей.",
	"Shared known contacts": "Общие знакомые",
	"EVIDENCE STRENGTH": "УБЕДИТЕЛЬНОСТЬ ДОКАЗАТЕЛЬСТВ",
	"Recent results and account activity": "История матчей и активность аккаунта",
	"Role and play-style similarities": "Сходство ролей и стиля игры",
	"Shared competitive contacts": "Общие игровые контакты",
	"Private conversation": "Личная переписка",
	"NPC: Why do you need to know? Just play.": "NPC: А зачем тебе знать? Просто играй.",
	"NPC: This is my account. Nothing to share.": "NPC: Это мой аккаунт. Рассказывать нечего.",
	"Possible connection found. More evidence needed.": "Найдена возможная связь. Нужны дополнительные зацепки.",
	"POSSIBLE MAIN ACCOUNTS — UNCONFIRMED": "ВОЗМОЖНЫЕ ОСНОВНЫЕ АККАУНТЫ — НЕ ПОДТВЕРЖДЕНО",
	"ANALYZE MATCH HISTORY": "ИЗУЧИТЬ ИСТОРИЮ МАТЧЕЙ",
	"COMPARE PLAY STYLE": "СРАВНИТЬ СТИЛЬ ИГРЫ",
	"ASK MUTUAL CONTACTS": "РАССПРОСИТЬ ЗНАКОМЫХ",
	"FACEIT MODERATION": "МОДЕРАЦИЯ FACEIT",
	"REPORT CENTER": "ЦЕНТР ЖАЛОБ",
	"REPORT A PLAYER": "ПОЖАЛОВАТЬСЯ НА ИГРОКА",
	"Select a player to open their report form.": "Выбери игрока для подачи жалобы.",
	"Reports are reviewed. Suspicion alone is not proof.": "Жалобы проверяются. Подозрение не является доказательством.",
	"SUBMIT REPORT": "ОТПРАВИТЬ ЖАЛОБУ",
	"SMURFING": "СМУРФИНГ",
	"ACCOUNT BUYING": "ПОКУПКА АККАУНТА",
	"TOXICITY": "ТОКСИЧНОСТЬ",
	"CHEATING": "ЧИТЕРСТВО",
	"GRIEFING": "САБОТАЖ",
	"PENDING": "НА ПРОВЕРКЕ",
	"BANNED": "ЗАБАНЕН",
	"NO_ACTION": "БЕЗ САНКЦИЙ",
	"CONFIRMED": "ЖАЛОБА ПОДТВЕРЖДЕНА",
	"INSUFFICIENT": "НЕДОСТАТОЧНО ДОКАЗАТЕЛЬСТВ",
	"SENT REPORT": "ОТПРАВЛЕНА ЖАЛОБА",
	"REPORT AGAINST YOU": "ЖАЛОБА НА ТЕБЯ",
	"REVIEW DAY": "ДЕНЬ ПРОВЕРКИ",
	"UNTIL DAY": "ДО ДНЯ",
	"FACEIT matchmaking suspended.": "Поиск матчей FACEIT заблокирован.",
	"A party member is suspended from FACEIT.": "Участник пати заблокирован в FACEIT.",
	"No active matchmaking suspension.": "Активных блокировок нет.",
	"No reports for this account.": "Жалоб по этому аккаунту нет.",
	"Report unavailable: recent match required or cooldown active.": "Жалоба недоступна: нужен недавний матч или действует ограничение.",
	"FACEIT ACCOUNTS": "АККАУНТЫ FACEIT",
	"ACCOUNT MANAGER": "УПРАВЛЕНИЕ АККАУНТАМИ",
	"MAIN ACCOUNT": "ОСНОВА",
	"ALT ACCOUNT": "СМУРФ",
	"SWITCH ACCOUNT": "ПЕРЕКЛЮЧИТЬСЯ",
	"ACTIVE": "АКТИВЕН",
	"FACEIT nickname": "Никнейм FACEIT",
	"CREATE ALT ACCOUNT": "СОЗДАТЬ СМУРФ-АККАУНТ",
	"SET MAIN NICKNAME": "ЗАДАТЬ НИК ОСНОВЫ",
	"ACCOUNT UPDATED": "АККАУНТ ОБНОВЛЁН",
	"ACCOUNT ACTION FAILED": "ПРОВЕРЬ НИКНЕЙМ И ЛИМИТ АККАУНТОВ",
	"Potential smurf": "Потенциальный смурф",
	"Unusually strong recent results for this account. Not proof.": "Слишком сильная статистика для этого аккаунта. Это не доказательство.",
	"Skill and career are shared. Elo, friends and match history are separate.": "Навыки и карьера общие. Elo, друзья и история матчей отдельные.",
	"ACCOUNT INVESTIGATION": "ПОИСК ОСНОВЫ",
	"IDENTITY CLUES": "ПРОВЕРКА АККАУНТА",
	"SEARCH FOR MAIN ACCOUNT": "ПОПРОБОВАТЬ НАЙТИ ОСНОВУ",
	"ASK ABOUT MAIN": "СПРОСИТЬ ПРО ОСНОВУ",
	"Linked main account confirmed.": "Связь с основным аккаунтом подтверждена.",
	"No reliable account link found.": "Не удалось найти надёжную связь с другим аккаунтом.",
	"NPC: I prefer not to discuss my main account.": "NPC: Не хочу рассказывать про основу.",
	"NPC shared his main account.": "NPC рассказал, какой у него основной аккаунт.",
	"One attempt per game day. A failed search is not proof.": "Одна попытка в игровой день. Неудачный поиск ничего не доказывает.",
	"Potential account buyer": "Потенциальный аккбаер",
	"High Elo, low recent performance. Not proof.": "Высокий Elo и слабая статистика. Это не доказательство.",
	"12   TOURNAMENTS": "12   ТУРНИРЫ",
	"TOURNAMENT CENTRE": "ТУРНИРНЫЙ ЦЕНТР",
	"CLUB RANKINGS": "РЕЙТИНГ КЛУБОВ",
	"PRO CAREER SIMULATOR": "СИМУЛЯТОР КАРЬЕРЫ",
	"COMPETITIVE / FACEIT": "СОРЕВНОВАНИЯ / FACEIT",
	"FACEIT / PRE-MATCH": "FACEIT / ПЕРЕД МАТЧЕМ",
	"Who goes where?": "Кто куда идёт?",
	"YOUR REQUEST": "ТВОЁ ПРЕДЛОЖЕНИЕ",
	"CHOOSE A ROLE AND CT POSITION": "ВЫБЕРИ РОЛЬ И ПОЗИЦИЮ CT",
	"NEGOTIATION APPROACH": "СТИЛЬ ПЕРЕГОВОРОВ",
	"NO SPECIFIC ALLY": "БЕЗ ПОДДЕРЖКИ ИГРОКА",
	"LOCK ROLES & START WARMUP": "ПОДТВЕРДИТЬ РОЛИ",
	"TEAM PLAN": "ПЛАН КОМАНДЫ",
	"PREFERENCE / ASSIGNMENT / CT POSITION": "ПРЕДПОЧТЕНИЕ / РОЛЬ / ПОЗИЦИЯ CT",
	"TEAM VOICE / TEXT": "ОБЩЕНИЕ КОМАНДЫ",
	"NPC RESPONSES TO YOUR PROPOSAL": "РЕАКЦИИ НА ТВОЁ ПРЕДЛОЖЕНИЕ",
	"BALANCED": "БАЛАНС",
	"SHOW SKILL": "ДОКАЗАТЬ НАВЫК",
	"TEAM FIRST": "КОМАНДА ПРЕЖДЕ ВСЕГО",
	"FIRM": "НАСТОЯТЬ НА СВОЁМ",
	"ROLE MASTERY": "МАСТЕРСТВО РОЛЕЙ",
	"SET ROLE": "ВЫБРАТЬ РОЛЬ",
	"PREFERRED": "ОСНОВНАЯ",
	"TRAIN +2.4": "ТРЕНИРОВКА +2.4",
	"MUTE": "ЗАГЛУШИТЬ",
	"UNMUTE": "СНЯТЬ МУТ",
	"BLOCK": "ЗАБЛОКИРОВАТЬ",
	"UNBLOCK": "РАЗБЛОКИРОВАТЬ",
	"COMMUNICATION FILTERS": "ФИЛЬТРЫ ОБЩЕНИЯ",
	"MANAGE MUTED AND BLOCKED PLAYERS": "МУТ И БЛОКИРОВКИ",
	"PLAYED TOGETHER": "СОВМЕСТНЫЕ МАТЧИ",
	"COMMEND TEAMWORK": "ПОХВАЛИТЬ",
	"POOR TEAMWORK": "ПЛОХАЯ СЫГРАННОСТЬ",
	"AMATEUR COMMUNITIES": "ЛЮБИТЕЛЬСКИЕ СООБЩЕСТВА",
	"JOIN A COMMUNITY AND FIND TEAMMATES": "ВСТУПИТЕ И НАЙДИТЕ ТИММЕЙТОВ",
	"LEAVE COMMUNITY": "ПОКИНУТЬ СООБЩЕСТВО",
	"PROSPECT QUALIFIER": "КВАЛИФИКАЦИЯ ТАЛАНТОВ",
	"ENTER QUALIFIER": "НАЧАТЬ КВАЛИФИКАЦИЮ",
	"1400 ELO · 15 MATCHES · COMMUNITY MEMBERSHIP": "1400 ELO · 15 МАТЧЕЙ · СООБЩЕСТВО",
	"Win 3 of your next 5 FACEIT matches. One attempt per season.": "Выиграйте 3 из 5 следующих матчей. Одна попытка за сезон.",
	"TEAM CHAT / VOTING RESULTS": "ЧАТ И ГОЛОСОВАНИЕ",
	"PLAYER IDENTITY": "ДАННЫЕ ИГРОКА",
	"MALE COMPETITOR / FACEIT": "ИГРОК FACEIT",
	"LAST 20 TRACKED RESULTS": "ПОСЛЕДНИЕ 20 РЕЗУЛЬТАТОВ",
	"CURRENT SEASON GAIN": "ПРИРОСТ ЗА СЕЗОН",
	"182 CAREER DAYS PER SEASON": "182 ДНЯ В СЕЗОНЕ",
	"TOURNAMENT CALENDAR": "КАЛЕНДАРЬ ТУРНИРОВ",
	"YOUR TOURNAMENT CAREER": "ВАШИ ТУРНИРЫ",
	"VIEW TOURNAMENTS": "К ТУРНИРАМ",
	"PAST CHAMPIONS": "ПРОШЛЫЕ ЧЕМПИОНЫ",
	"LAST 30 COMPLETED CUPS": "ПОСЛЕДНИЕ 30 КУБКОВ",
	"No completed events yet.": "Завершённых турниров пока нет.",
	"AMATEUR TEAM": "ЛЮБИТЕЛЬСКАЯ КОМАНДА",
	"FORM A FIVE / OPEN CUP": "СОБЕРИТЕ ПЯТЁРКУ / КУБОК",
	"FOUND TEAM WITH FOUR FRIENDS": "СОЗДАТЬ КОМАНДУ",
	"PLAY AMATEUR CUP MAP": "ИГРАТЬ КУБОК",
	"COMPARE SIMULTANEOUS OFFERS": "СРАВНИТЕ ПРЕДЛОЖЕНИЯ",
	"REQUEST +15% SALARY": "ЗАПРОСИТЬ +15% К ЗАРПЛАТЕ",
	"REQUEST +25% WIN BONUS": "ЗАПРОСИТЬ +25% К БОНУСУ",
	"DECLINE ALL OPPORTUNITIES": "ОТКЛОНИТЬ ВСЕ ПРЕДЛОЖЕНИЯ",
	"SCOUT REPORT": "ОТЧЁТ СКАУТА",
	"ELO IS ONLY ONE OF EIGHT FACTORS": "ELO — ОДИН ИЗ ВОСЬМИ ФАКТОРОВ",
	"DISCUSS DEVELOPMENT WITH COACH": "ОБСУДИТЬ РАЗВИТИЕ",
	"CHALLENGE COACH DECISION": "ОСПОРИТЬ РЕШЕНИЕ ТРЕНЕРА",
	"LIVE SCOREBOARD": "ТАБЛИЦА ТЕКУЩЕГО МАТЧА",
	"ROUND JOURNAL": "ЖУРНАЛ РАУНДОВ",
	"PAUSE": "ПАУЗА",
	"RESUME": "ПРОДОЛЖИТЬ",
	"No valid backup found.": "Нет исправной резервной копии.",
	"2–20 characters. Your career starts at 650 Elo.": "2–20 символов. Карьера начнётся с 650 Elo.",
	"Defaults selected. Press Apply & Save.": "Выбраны настройки по умолчанию. Нажми «Применить и сохранить».",
	"Display, frame rate and master volume. Settings are shared by all three careers.": "Экран, FPS и громкость. Настройки общие для трёх карьер.",
	"Resolution applies in windowed mode. Fullscreen uses the desktop resolution. VSync may cap FPS to your display refresh rate.": "Разрешение меняется в оконном режиме. Полноэкранный режим использует разрешение рабочего стола. VSync может ограничивать FPS частотой обновления монитора.",
	"Develop your skills, climb the simulated FACEIT leaderboard, earn trials and join professional teams.": "Развивайте навыки, поднимайтесь в рейтинге и получайте контракты.",
	"All opponents and teams are simulated. No live FACEIT account, server or internet connection is required.": "Все игроки и команды симулируются. Аккаунт FACEIT и интернет не нужны.",
	"Your saves are stored locally in the Godot user data folder.": "Сохранения находятся в локальной папке данных игры.",
	"From FACEIT to Legend     //     THE ROAD TO PRO STARTS HERE": "From FACEIT to Legend // ПУТЬ В ПРОФИ НАЧИНАЕТСЯ ЗДЕСЬ",
	"Master volume": "Общая громкость",
	"Insist on my requested role": "Настоять на выбранной роли",
	"ENTRY": "ЭНТРИ",
	"AWP": "СНАЙПЕР",
	"SUPPORT": "ПОДДЕРЖКА",
	"RIFLER": "РИФЛЕР",
	"IGL": "КАПИТАН",
	"FREE AGENT": "СВОБОДНЫЙ АГЕНТ",
	"UNKNOWN PLAYER": "НЕИЗВЕСТНЫЙ ИГРОК",
	"FACEIT PROSPECT": "ТАЛАНТ FACEIT",
	"SEMI-PRO": "ПОЛУПРОФИ",
	"T3 PROFESSIONAL": "ПРОФИ T3",
	"T2 PROFESSIONAL": "ПРОФИ T2",
	"T1 STAR": "ЗВЕЗДА T1",
	"SCENE LEGEND": "ЛЕГЕНДА СЦЕНЫ",
	"SOCIAL MESSAGES": "ЛИЧНЫЕ СООБЩЕНИЯ",
	"PRIVATE REACTIONS / FRIEND MEMORY": "РЕАКЦИИ И ПАМЯТЬ ДРУЗЕЙ",
	"MESSAGE": "НАПИСАТЬ",
	"SEARCH FRIENDS": "ПОИСК ДРУЗЕЙ",
	"TRUST": "ДОВЕРИЕ",
	"CHEMISTRY": "СЫГРАННОСТЬ",
	"TENSION": "НАПРЯЖЕНИЕ",
	"PATIENCE": "ТЕРПЕНИЕ",
	"SOCIABILITY": "ОБЩИТЕЛЬНОСТЬ",
	"AMBITION": "АМБИЦИИ",
	"UNPIN FRIEND": "ОТКРЕПИТЬ",
	"PIN FRIEND": "ЗАКРЕПИТЬ",
	"CHECKIN": "КАК ДЕЛА?",
	"PRAISE": "ПОХВАЛИТЬ",
	"TACTICS": "ОБСУДИТЬ ТАКТИКУ",
	"APOLOGY": "ИЗВИНИТЬСЯ",
	"CLOSE FRIEND": "БЛИЗКИЙ ДРУГ",
	"TRUSTED": "ПРОВЕРЕННЫЙ",
	"FAMILIAR": "ЗНАКОМЫЙ",
	"ACQUAINTANCE": "НОВЫЙ ЗНАКОМЫЙ",
	"STRAINED": "НАПРЯЖЁННЫЕ",
	"CALM": "СПОКОЙНЫЙ",
	"COMPETITIVE": "АЗАРТНЫЙ",
	"WARM": "ДРУЖЕЛЮБНЫЙ",
	"RESERVED": "СДЕРЖАННЫЙ",
	"ANALYTICAL": "АНАЛИТИК",
	"IMPULSIVE": "ИМПУЛЬСИВНЫЙ",
	"LOYAL": "ВЕРНЫЙ",
	"AMBITIOUS": "АМБИЦИОЗНЫЙ",
	"IN MATCH": "В МАТЧЕ",
	"QUEUED FOR FACEIT": "ИЩЕТ МАТЧ",
	"FACEIT ACCEPTED": "ПОДТВЕРДИЛ МАТЧ",
	"ONLINE": "В СЕТИ",
	"OFFLINE": "НЕ В СЕТИ",
	"PARTY INVITATION ACCEPTED": "ПРИГЛАШЕНИЕ ПРИНЯТО",
	"PLAYER UNAVAILABLE OR COOLDOWN": "ИГРОК НЕДОСТУПЕН ИЛИ НУЖНО ПОДОЖДАТЬ",
	"One conversation action per in-game hour.": "Одно действие в переписке за игровой час.",
	"No messages yet. Choose a friend and start a conversation.": "Сообщений пока нет. Выберите друга и начните общение.",
	"THE CAREER  /  5V5": "КАРЬЕРА / 5 НА 5",
	"LAST PLAYED": "ПОСЛЕДНЯЯ КАРЬЕРА",
	"MANAGE CAREERS": "УПРАВЛЕНИЕ КАРЬЕРАМИ",
	"THE ROAD TO PRO": "ПУТЬ В ПРОФЕССИОНАЛЫ",
	"01   OVERVIEW": "01   ОБЗОР",
	"02   FACEIT HUB": "02   FACEIT",
	"03   YOUR SQUAD": "03   СОСТАВ",
	"04   PRO SCENE": "04   ПРО-СЦЕНА",
	"05   TRAINING": "05   ТРЕНИРОВКИ",
	"06   FACEIT LADDER": "06   РЕЙТИНГ",
	"07   STATISTICS": "07   СТАТИСТИКА",
	"08   TRANSFERS": "08   ТРАНСФЕРЫ",
	"09   INBOX": "09   УВЕДОМЛЕНИЯ",
	"10   MENU & SETTINGS": "10   МЕНЮ И НАСТРОЙКИ",
	"YOUR CAREER": "ВАША КАРЬЕРА",
	"PLAYER STATUS": "СТАТУС ИГРОКА",
	"CAREER HUB": "ЦЕНТР КАРЬЕРЫ",
	"FACEIT MATCHMAKING": "ПОИСК МАТЧА FACEIT",
	"FACEIT LADDER": "РЕЙТИНГ FACEIT",
	"CAREER ANALYTICS": "АНАЛИТИКА КАРЬЕРЫ",
	"CAREER & TRANSFERS": "КАРЬЕРА И ТРАНСФЕРЫ",
	"YOUR SQUAD": "ВАШ СОСТАВ",
	"THE PROFESSIONAL SCENE": "ПРОФЕССИОНАЛЬНАЯ СЦЕНА",
	"PLAYER DEVELOPMENT": "РАЗВИТИЕ ИГРОКА",
	"Your name starts here.": "Здесь начинается ваша карьера.",
	"One player. One goal. Build a reputation, climb the ladder and earn a place on the pro stage.": "Развивайтесь, поднимайтесь в рейтинге и заслужите место на профессиональной сцене.",
	"FROM PUBLIC LOBBIES\nTO THE BIG STAGE": "ОТ ПУБЛИЧНЫХ МАТЧЕЙ\nДО БОЛЬШОЙ СЦЕНЫ",
	"Build your career through FACEIT, team trials and professional contracts.": "Стройте карьеру через FACEIT, просмотры и контракты.",
	"ENTER FACEIT HUB   →": "ПЕРЕЙТИ В FACEIT   →",
	"CAREER & TRANSFERS   →": "КАРЬЕРА И ТРАНСФЕРЫ   →",
	"NEXT MILESTONE": "СЛЕДУЮЩАЯ ЦЕЛЬ",
	"YOUR FIRST PROFESSIONAL GATE": "ПУТЬ В ПРОФЕССИОНАЛЫ",
	"CURRENT ELO": "ТЕКУЩИЙ ELO",
	"MATCH RECORD": "РЕЗУЛЬТАТЫ",
	"WIN RATE": "ПРОЦЕНТ ПОБЕД",
	"PLAYER SKILL": "НАВЫК ИГРОКА",
	"Starting rating: 650": "Стартовый рейтинг: 650",
	"Build consistency": "Развивайте стабильность",
	"Individual development": "Личное развитие",
	"RECENT FORM": "ТЕКУЩАЯ ФОРМА",
	"LAST MATCHES": "ПОСЛЕДНИЕ МАТЧИ",
	"NO MATCHES YET": "МАТЧЕЙ ПОКА НЕТ",
	"Every match moves your career forward.": "Каждый матч развивает вашу карьеру.",
	"THE PRO SCENE": "ПРО-СЦЕНА",
	"THREE LEVELS. ONE DESTINATION.": "ТРИ УРОВНЯ. ОДНА ЦЕЛЬ.",
	"UNLOCKED": "ОТКРЫТО",
	"LOCKED": "ЗАКРЫТО",
	"ACCESS GRANTED": "ДОСТУП ОТКРЫТ",
	"Prove it in the server.": "Докажите свой уровень.",
	"Queue solo or with up to two squadmates. Matchmaking uses the current career ladder.": "Играйте в одиночку или с двумя друзьями. Поиск учитывает текущий рейтинг.",
	"MATCHMAKING": "ПОИСК МАТЧА",
	"STANDARD 5V5  ·  SOLO / PARTY": "5 НА 5 · СОЛО / ГРУППА",
	"FIRST TO 13": "ДО 13 РАУНДОВ",
	"MR12 regulation · side switch · overtime at 12:12": "MR12 · смена сторон · овертайм при 12:12",
	"SELECT MAP": "ВЫБОР КАРТЫ",
	"MAP POOL  /  5 MAPS": "ПУЛ ИЗ 5 КАРТ",
	"FIND MATCH   →": "НАЙТИ МАТЧ   →",
	"SEARCHING...": "ПОИСК...",
	"Ready to queue · 1,000 simulated competitors.": "Поиск доступен · 1000 виртуальных соперников.",
	"YOUR LADDER": "ВАШ РЕЙТИНГ",
	"PERSONAL RATING": "ЛИЧНЫЙ РЕЙТИНГ",
	"VIEW LIVE LADDER": "ТАБЛИЦА РЕЙТИНГА",
	"MATCH REPORT": "ОТЧЁТ О МАТЧЕ",
	"LATEST RESULT": "ПОСЛЕДНИЙ РЕЗУЛЬТАТ",
	"No matches played yet.": "Матчей пока нет.",
	"Start your first 5v5 to generate a live scoreline, round timeline and match rating.": "Сыграйте первый матч, чтобы увидеть счёт, раунды и рейтинг.",
	"OPEN MATCH ROOM": "ОТКРЫТЬ МАТЧ",
	"VICTORY": "ПОБЕДА",
	"DEFEAT": "ПОРАЖЕНИЕ",
	"ROUND TIMELINE": "ХРОНОЛОГИЯ РАУНДОВ",
	"BACK TO MATCHMAKING": "ВЕРНУТЬСЯ К ПОИСКУ",
	"YOUR TEAM": "ВАША КОМАНДА",
	"OPPONENTS": "СОПЕРНИКИ",
	"MATCH FOUND": "МАТЧ НАЙДЕН",
	"ACCEPT": "ПРИНЯТЬ",
	"DECLINE": "ОТКЛОНИТЬ",
	"FACEIT · MATCH FOUND": "FACEIT · МАТЧ НАЙДЕН",
	"Five players. One shared goal.": "Пять игроков. Одна цель.",
	"ROOKIE MIX": "КОМАНДА НОВИЧКОВ",
	"CURRENT 5-PLAYER LINEUP": "ТЕКУЩАЯ ПЯТЁРКА",
	"SCOUTING REPORT": "ОТЧЁТ СКАУТА",
	"WHAT GETS YOU NOTICED": "КАК ПРИВЛЕЧЬ ВНИМАНИЕ",
	"VIEW PRO SCENE   →": "ПРО-СЦЕНА   →",
	"The stage is waiting.": "Сцена ждёт.",
	"Turn practice into progress.": "Тренировки превращаются в прогресс.",
	"INDIVIDUAL SKILL": "ИНДИВИДУАЛЬНЫЙ НАВЫК",
	"CURRENT PLAYER DEVELOPMENT": "РАЗВИТИЕ ИГРОКА",
	"Training does not directly award ELO. It improves your performance in future matches.": "Тренировки не дают Elo напрямую, но улучшают игру в матчах.",
	"AIM LAB": "ТРЕНИРОВКА AIM",
	"UTILITY ROOM": "ТРЕНИРОВКА ГРАНАТ",
	"DEMO REVIEW": "РАЗБОР ДЕМО",
	"FOCUS SESSION": "ТРЕНИРОВКА",
	"START SESSION": "НАЧАТЬ",
	"The ladder never stands still.": "Рейтинг постоянно меняется.",
	"GLOBAL RANK": "МИРОВОЕ МЕСТО",
	"YOUR ELO": "ВАШ ELO",
	"LEADER ELO": "ELO ЛИДЕРА",
	"PLAYER RANKINGS": "РЕЙТИНГ ИГРОКОВ",
	"GLOBAL ELO POSITION IS RETAINED WHEN FILTERING": "ПРИ ФИЛЬТРАЦИИ МЕСТО В РЕЙТИНГЕ СОХРАНЯЕТСЯ",
	"SEARCH": "ПОИСК",
	"RESET": "СБРОС",
	"RANK": "МЕСТО",
	"PLAYER": "ИГРОК",
	"REGION": "РЕГИОН",
	"TIER": "ТИР",
	"PLAYED": "МАТЧИ",
	"AVG K": "СР. K",
	"PREVIOUS": "НАЗАД",
	"NEXT": "ДАЛЕЕ",
	"MY POSITION": "МОЁ МЕСТО",
	"No matching players.": "Игроки не найдены.",
	"ALL": "ВСЕ",
	"MATCHES": "МАТЧИ",
	"AVG KILLS": "СР. УБИЙСТВА",
	"Find player or country": "Поиск игрока или страны",
	"Know your game.": "Знайте свою игру.",
	"ELO HISTORY": "ИСТОРИЯ ELO",
	"LAST 50 TRACKED MATCHES": "ПОСЛЕДНИЕ 50 МАТЧЕЙ",
	"PEAK ELO": "ПИК ELO",
	"HEADSHOTS": "ХЕДШОТЫ",
	"KILLS": "УБИЙСТВА",
	"DEATHS": "СМЕРТИ",
	"ASSISTS": "ПОМОЩЬ",
	"MAP PERFORMANCE": "СТАТИСТИКА КАРТ",
	"TRACKED MATCHES BY MAP": "МАТЧИ ПО КАРТАМ",
	"MATCH ARCHIVE": "АРХИВ МАТЧЕЙ",
	"MATCH SCOREBOARD": "ТАБЛИЦА МАТЧА",
	"CURRENT STREAK": "ТЕКУЩАЯ СЕРИЯ",
	"BEST RATING": "ЛУЧШИЙ РЕЙТИНГ",
	"BEST KILLS": "РЕКОРД УБИЙСТВ",
	"OVERTIMES": "ОВЕРТАЙМЫ",
	"MVP AWARDS": "НАГРАДЫ MVP",
	"RESULT": "РЕЗУЛЬТАТ",
	"SCORE": "СЧЁТ",
	"CHANGE": "ИЗМЕНЕНИЕ",
	"WIN": "ПОБЕДА",
	"LOSS": "ПОРАЖЕНИЕ",
	"Your professional journey": "Профессиональная карьера",
	"CAREER STATUS": "СТАТУС КАРЬЕРЫ",
	"CURRENT CONTRACT": "ТЕКУЩИЙ КОНТРАКТ",
	"TEAM / ROLE / COACH TRUST": "КОМАНДА / РОЛЬ / ДОВЕРИЕ",
	"TRANSFER INBOX": "ТРАНСФЕРНЫЕ ПРЕДЛОЖЕНИЯ",
	"INVITATIONS / TRIALS / OFFERS": "ПРИГЛАШЕНИЯ / ПРОСМОТРЫ / ОФФЕРЫ",
	"ROAD TO T1": "ПУТЬ К T1",
	"SCOUT REQUIREMENTS": "ТРЕБОВАНИЯ СКАУТОВ",
	"RECENT TEAM RESULTS": "РЕЗУЛЬТАТЫ КОМАНДЫ",
	"CAREER TIMELINE": "ХРОНОЛОГИЯ КАРЬЕРЫ",
	"LATEST MESSAGES": "ПОСЛЕДНИЕ СООБЩЕНИЯ",
	"No messages yet.": "Пока нет сообщений.",
	"No team matches yet.": "Командных матчей пока нет.",
	"GO TO TRAINING": "НА ТРЕНИРОВКУ",
	"PLAY OFFICIAL TEAM MAP": "ИГРАТЬ ОФИЦИАЛЬНЫЙ МАТЧ",
	"RENEW CONTRACT": "ПРОДЛИТЬ КОНТРАКТ",
	"ACCEPT CONTRACT": "ПРИНЯТЬ КОНТРАКТ",
	"PLAY TRIAL MAP": "СЫГРАТЬ КАРТУ НА ПРОСМОТРЕ",
	"DECLINE / WITHDRAW": "ОТКЛОНИТЬ",
	"DECLINE ALL INVITATIONS": "ОТКЛОНИТЬ ВСЕ ПРИГЛАШЕНИЯ",
	"MENU & SETTINGS": "МЕНЮ И НАСТРОЙКИ",
	"NOTIFICATIONS": "УВЕДОМЛЕНИЯ",
	"Career inbox": "Уведомления карьеры",
	"Recent match results and club messages.": "Последние результаты и сообщения клубов.",
	"CLUB INBOX": "СООБЩЕНИЯ КЛУБОВ",
	"RECENT RESULTS": "ПОСЛЕДНИЕ РЕЗУЛЬТАТЫ",
	"No recent results.": "Результатов пока нет.",
	"OPEN TRANSFERS": "ОТКРЫТЬ ТРАНСФЕРЫ",
	"OPEN STATISTICS": "ОТКРЫТЬ СТАТИСТИКУ",
	"Continue your career": "Продолжить карьеру",
	"Display and language preferences are stored separately from your career.": "Настройки экрана и языка хранятся отдельно от карьеры.",
	"CONTINUE CAREER": "ПРОДОЛЖИТЬ КАРЬЕРУ",
	"DISPLAY & LANGUAGE": "ЭКРАН И ЯЗЫК",
	"LANGUAGE": "ЯЗЫК",
	"UI SCALE": "МАСШТАБ ИНТЕРФЕЙСА",
	"PAGE ANIMATIONS": "АНИМАЦИИ СТРАНИЦ",
	"QUIT GAME": "ВЫЙТИ ИЗ ИГРЫ",
	"PROFILE": "ПРОФИЛЬ",
	"CLOSE": "ЗАКРЫТЬ",
	"ELO PROGRESSION": "ДИНАМИКА ELO",
	"PLAYER PROFILE": "ПРОФИЛЬ ИГРОКА",
	"MAP CARDS": "КАРТОЧКИ КАРТ",
	"Choose your next battlefield.": "Выберите следующую карту.",
	"SELECTED": "ВЫБРАНО",
	"MAP": "КАРТА",
	"DAY": "ДЕНЬ",
	"Unknown player": "Игрок не найден",
	"Quit From FACEIT to Legend?": "Выйти из From FACEIT to Legend?",
	"Cancel": "Отмена",
	"MAIN MENU": "ГЛАВНОЕ МЕНЮ",
	"09   SOCIAL": "09   ДРУЗЬЯ",
	"10   INBOX": "10   УВЕДОМЛЕНИЯ",
	"11   INTERFACE": "11   ИНТЕРФЕЙС",
	"INTERFACE SETTINGS": "НАСТРОЙКИ ИНТЕРФЕЙСА",
	"FACEIT PROFILE": "ПРОФИЛЬ FACEIT",
	"FACEIT SOCIAL": "ДРУЗЬЯ FACEIT",
	"CANCEL SEARCH": "ОТМЕНИТЬ ПОИСК",
	"AWAITING ACCEPTANCE": "ОЖИДАНИЕ ПРИНЯТИЯ",
	"VOTE & ACCEPT": "ГОЛОСОВАТЬ И ПРИНЯТЬ",
	"PREFERRED MAP / VOTED BEFORE ACCEPTANCE": "ПРЕДПОЧТИТЕЛЬНАЯ КАРТА / ГОЛОСОВАНИЕ",
	"Queue solo or in a five-player party. Matchmaking expands its ELO range over time.": "Играйте в одиночку или в группе до пяти человек. Диапазон Elo поиска постепенно расширяется.",
	"MATCH HISTORY": "ИСТОРИЯ МАТЧЕЙ",
	"BACK": "НАЗАД",
	"BACK TO FACEIT": "ВЕРНУТЬСЯ В FACEIT",
	"FIND PLAYERS": "НАЙТИ ИГРОКОВ",
	"FRIENDS": "ДРУЗЬЯ",
	"YOUR REGION": "ВАШ РЕГИОН",
	"INCOMING PARTY INVITES": "ПРИГЛАШЕНИЯ В ГРУППУ",
	"ADD FRIEND": "ДОБАВИТЬ В ДРУЗЬЯ",
	"REMOVE FRIEND": "УДАЛИТЬ ИЗ ДРУЗЕЙ",
	"INVITE TO PARTY": "ПРИГЛАСИТЬ В ГРУППУ",
	"REMOVE FROM PARTY": "УБРАТЬ ИЗ ГРУППЫ",
	"UNFRIEND": "УДАЛИТЬ ИЗ ДРУЗЕЙ",
	"PLAYER DETAILS": "ДАННЫЕ ИГРОКА",
	"RECENT MATCHES": "ПОСЛЕДНИЕ МАТЧИ",
	"SEASON ARCHIVE": "АРХИВ СЕЗОНОВ",
	"FRIENDS & INVITATIONS": "ДРУЗЬЯ И ПРИГЛАШЕНИЯ",
	"POST MATCH": "ПОСЛЕ МАТЧА",
	"REMATCH SAME TEN PLAYERS": "РЕВАНШ С ТЕМИ ЖЕ ИГРОКАМИ",
	"SORT BY": "СОРТИРОВКА",
	"ASCENDING": "ПО ВОЗРАСТАНИЮ",
	"DESCENDING": "ПО УБЫВАНИЮ",
	"RATING": "РЕЙТИНГ",
	"SKILL": "НАВЫК",
	"ROLE": "РОЛЬ",
	"01   HOME": "01   ГЛАВНАЯ",
	"02   CAREERS": "02   КАРЬЕРЫ",
	"03   SETTINGS": "03   НАСТРОЙКИ",
	"04   ABOUT": "04   ОБ ИГРЕ",
	"CAREER SIMULATOR    /    SEASON 01": "СИМУЛЯТОР КАРЬЕРЫ / СЕЗОН 01",
	"OFFLINE CAREER": "ОФЛАЙН-КАРЬЕРА",
	"Progress saved locally": "Прогресс сохраняется локально",
	"EXIT GAME": "ВЫЙТИ ИЗ ИГРЫ",
	"YOUR ROAD TO LEGEND.": "ВАШ ПУТЬ К ЛЕГЕНДЕ.",
	"THE CAREER": "КАРЬЕРА",
	"MAKE IT TO THE TOP.": "ДОБЕРИТЕСЬ ДО ВЕРШИНЫ.",
	"From anonymous rookie to the professional stage. Build a name that means something.": "От новичка до профессиональной сцены. Создайте себе имя.",
	"Train. Queue FACEIT. Earn contracts. Compete against a living ladder of 1,000 players.": "Тренируйтесь, играйте FACEIT и подписывайте контракты. Соревнуйтесь с 1000 игроков.",
	"CONTINUE CAREER   →": "ПРОДОЛЖИТЬ КАРЬЕРУ   →",
	"NEW CAREER / LOAD GAME": "НОВАЯ КАРЬЕРА / ЗАГРУЗКА",
	"FACEIT COMPETITORS": "ИГРОКИ FACEIT",
	"CAREER SLOTS": "СЛОТЫ КАРЬЕРЫ",
	"PROGRESSION": "ПРОГРЕССИЯ",
	"Choose your career.": "Выберите карьеру.",
	"Three independent careers. Each slot contains its own progress, statistics and FACEIT world.": "Три независимые карьеры с собственным прогрессом, статистикой и миром FACEIT.",
	"No career yet. Choose a slot to get started.": "Карьеры пока нет. Выберите слот.",
	"SAVE UNREADABLE": "СОХРАНЕНИЕ ПОВРЕЖДЕНО",
	"EMPTY SLOT": "ПУСТОЙ СЛОТ",
	"Start a new career at 650 Elo.": "Начните карьеру с 650 Elo.",
	"LOAD   →": "ЗАГРУЗИТЬ   →",
	"DELETE": "УДАЛИТЬ",
	"CREATE   +": "СОЗДАТЬ   +",
	"Create your player.": "Создайте игрока.",
	"PLAYER NICKNAME": "НИКНЕЙМ ИГРОКА",
	"START CAREER   →": "НАЧАТЬ КАРЬЕРУ   →",
	"BACK TO SLOTS": "К СПИСКУ СЛОТОВ",
	"CONFIRM": "ПОДТВЕРДИТЬ",
	"CANCEL": "ОТМЕНА",
	"DELETE CAREER?": "УДАЛИТЬ КАРЬЕРУ?",
	"EXIT From FACEIT to Legend?": "ВЫЙТИ ИЗ From FACEIT to Legend?",
	"Quit the game? Career progress is saved locally.": "Выйти из игры? Прогресс сохраняется локально.",
	"Your setup.": "Ваши настройки.",
	"DISPLAY": "ЭКРАН",
	"Window mode": "Режим окна",
	"Windowed": "Оконный",
	"Maximized": "Развёрнутый",
	"Fullscreen": "Полноэкранный",
	"Windowed resolution": "Разрешение окна",
	"PERFORMANCE / AUDIO": "ПРОИЗВОДИТЕЛЬНОСТЬ / ЗВУК",
	"FPS limit": "Ограничение FPS",
	"Unlimited": "Без ограничений",
	"Vertical sync": "Вертикальная синхронизация",
	"APPLY & SAVE": "ПРИМЕНИТЬ И СОХРАНИТЬ",
	"RESTORE DEFAULTS": "СБРОСИТЬ НАСТРОЙКИ",
	"Settings saved.": "Настройки сохранены.",
	"Settings could not be saved.": "Не удалось сохранить настройки.",
	"The road to pro.": "Путь в профессионалы.",
	"CAREER LOOP": "ИГРОВОЙ ЦИКЛ",
	"A single-player esports career-management simulator.": "Одиночный симулятор карьеры киберспортсмена.",
	"%s — your career.": "%s — ваша карьера.",
	"FACEIT / PLAYER PROFILE": "FACEIT / ПРОФИЛЬ ИГРОКА",
	"FACEIT / SOCIAL": "FACEIT / ДРУЗЬЯ",
	"Your competitive circle.": "Ваш круг общения.",
	"MATCH IN PROGRESS": "МАТЧ ИДЁТ",
	"SAVE FAILED": "ОШИБКА СОХРАНЕНИЯ",
	"OPEN SOCIAL": "ОТКРЫТЬ ДРУЗЕЙ",
	"SOCIAL INVITES": "ПРИГЛАШЕНИЯ ДРУЗЕЙ",
	"CALENDAR": "КАЛЕНДАРЬ",
	"LIVE MATCHES": "ТЕКУЩИЕ МАТЧИ",
	"WATCH": "СМОТРЕТЬ",
	"BACK TO LIVE MATCHES": "К ТЕКУЩИМ МАТЧАМ",
	"HIGHEST-ELO LOBBIES": "МАТЧИ С МАКСИМАЛЬНЫМ ELO",
	"Watch five high-rated NPC lobbies. Three game minutes per round; no personal ELO changes.": "Пять рейтинговых лобби NPC. Раунд за три игровые минуты; ваш ELO не меняется.",
	"ROUND LOG": "ЖУРНАЛ РАУНДОВ",
	"LATEST ROUNDS": "ПОСЛЕДНИЕ РАУНДЫ",
	"FINAL": "ЗАВЕРШЁН",
	"A party member is in a live match. Advance time or watch them finish.": "Участник лобби сейчас играет. Продвиньте время или дождитесь конца матча.",
	"CAREER / CALENDAR": "КАРЬЕРА / КАЛЕНДАРЬ",
	"Your schedule": "Ваше расписание",
	"One activity at a time. Training, matches and rest use game time. Club fixtures run at 18:00.": "Одно занятие за раз. Тренировки, матчи и отдых занимают игровое время. Клубные матчи проходят в 18:00.",
	"DAILY PLAN": "ПЛАН НА ДЕНЬ",
	"ENERGY": "ЭНЕРГИЯ",
	"OPEN CALENDAR": "ОТКРЫТЬ КАЛЕНДАРЬ",
	"TODAY": "СЕГОДНЯ",
	"TIME RUNNING": "ВРЕМЯ ИДЁТ",
	"TIME PAUSED": "ВРЕМЯ НА ПАУЗЕ",
	"PAUSE TIME": "ПАУЗА ВРЕМЕНИ",
	"CONTINUE TIME": "ПРОДОЛЖИТЬ ВРЕМЯ",
	"REST 60 MIN": "ОТДЫХ 60 МИН",
	"REST": "ОТДЫХ",
	"END DAY / SLEEP": "ЗАВЕРШИТЬ ДЕНЬ / СОН",
	"SLEEP": "СОН",
	"TRAINING": "ТРЕНИРОВКА",
	"OFFICIAL": "ОФИЦИАЛЬНЫЙ МАТЧ",
	"TRIAL": "ПРОСМОТР",
	"WEEKLY CALENDAR": "КАЛЕНДАРЬ НЕДЕЛИ",
	"MON": "ПН",
	"TUE": "ВТ",
	"WED": "СР",
	"THU": "ЧТ",
	"FRI": "ПТ",
	"SAT": "СБ",
	"SUN": "ВС",
	"CUP": "КУБОК",
	"CONTRACT END": "КОНЕЦ КОНТРАКТА",
	"TRIAL DEADLINE": "КОНЕЦ ПРОСМОТРА",
	"INVITE DEADLINE": "СРОК ПРИГЛАШЕНИЯ",
	"SEASON END": "КОНЕЦ СЕЗОНА",
	"ACTIVITIES": "ЗАНЯТИЙ",
	"ACTIVITY HISTORY": "ИСТОРИЯ ЗАНЯТИЙ",
	"No activities yet.": "Занятий пока нет.",
	"Not enough time today. Rest or advance to morning.": "Сегодня не хватает времени. Отдохните или перейдите к утру.",
	"Not enough energy. Take a break or sleep.": "Не хватает энергии. Отдохни или заверши день.",
	"Daily training limit reached.": "Дневной лимит тренировок исчерпан.",
	"Daily match limit reached.": "Дневной лимит матчей исчерпан.",
	"Club match scheduled at 18:00. Leave time for it.": "Клубный матч в 18:00. Оставь время на него.",
	"CLUB TOURNAMENT": "КЛУБНЫЙ ТУРНИР",
	"MISSED CLUB MATCH": "ПРОПУЩЕН КЛУБНЫЙ МАТЧ",
	"SIMULATE REMAINING": "СИМУЛИРОВАТЬ ОСТАВШЕЕСЯ",
	"90 min  ·  28 energy": "90 мин · 28 энергии",
	"AGE": "ВОЗРАСТ",
	"PROJECTED PEAK AGE": "ПРОГНОЗ ПИКА, ЛЕТ",
	"AGE CEILING": "ТЕКУЩИЙ ПОТОЛОК OVR",
	"CAREER PEAK OVR": "ЛУЧШИЙ OVR",
	"TRAINING SESSIONS": "ТРЕНИРОВОК",
	"SESSIONS PER DAY": "НАГРУЗКА В ДЕНЬ",
	"BIRTHDAY": "ДЕНЬ РОЖДЕНИЯ",
	"AWARDS": "НАГРАДЫ",
	"PRO SCENE / AWARDS": "ПРО-СЦЕНА / НАГРАДЫ",
	"Awards & Hall of Fame": "Награды и зал славы",
	"Annual rankings are earned in completed official tournaments. T1 results matter most.": "Годовой рейтинг учитывает завершённые официальные турниры. Результаты T1 наиболее важны.",
	"AWARD YEAR": "ГОД НАГРАД",
	"LIVE RACE": "ТЕКУЩАЯ ГОНКА",
	"FINAL RESULTS": "ИТОГИ ГОДА",
	"TOP 20 PLAYERS OF THE YEAR": "ТОП-20 ИГРОКОВ ГОДА",
	"12 MAPS / 3 CUPS REQUIRED": "ОТ 12 КАРТ И 3 КУБКОВ",
	"Not enough completed tournament maps yet.": "Пока недостаточно сыгранных турнирных карт.",
	"PLAYER OF THE YEAR": "ИГРОК ГОДА",
	"CURRENT LEADER": "ТЕКУЩИЙ ЛИДЕР",
	"ANNUAL HONORS": "ЕЖЕГОДНЫЕ НАГРАДЫ",
	"Annual awards are finalized on January 1.": "Итоги года подводятся 1 января.",
	"BEST YOUNG PLAYER": "ЛУЧШИЙ МОЛОДОЙ ИГРОК",
	"TEAM OF THE YEAR": "КОМАНДА ГОДА",
	"TOURNAMENT MVP": "MVP ТУРНИРА",
	"MOST RECENT 20": "ПОСЛЕДНИЕ 20",
	"No tracked tournament awards yet.": "Пока нет зафиксированных турнирных наград.",
	"HALL OF FAME": "ЗАЛ СЛАВЫ",
	"Legends: two #1 awards; or five Top 20 years with two Top 5s; or three Top 20 years, six T1 MVPs and three T1 titles.": "Легенды: два первых места года; или пять попаданий в топ-20, из них два в топ-5; или три топ-20, шесть MVP T1 и три титула T1.",
	"No legends inducted yet.": "В зал славы пока никто не вошёл.",
	"YOUR CAREER HONORS": "ВАШИ НАГРАДЫ",
	"CAREER HONORS": "НАГРАДЫ КАРЬЕРЫ",
	"TITLES": "ТИТУЛОВ",
	"FACEIT / SEASON AWARDS": "FACEIT / СЕЗОННЫЕ НАГРАДЫ",
	"FACEIT Season Top 20": "Топ-20 FACEIT за сезон",
	"FACEIT SEASON TOP 20": "ТОП-20 FACEIT ЗА СЕЗОН",
	"Final Elo before reset decides the ranking. At least 10 season matches are required. Separate from professional awards.": "Рейтинг по итоговому Elo до сброса. Минимум 10 матчей за сезон. Отдельно от профессиональных наград.",
	"FACEIT SEASON": "СЕЗОН FACEIT",
	"Partial season: NPC activity tracked from this update; no historic medals.": "Неполный сезон: активность NPC учитывается с обновления; исторические медали не начисляются.",
	"No eligible accounts yet.": "Пока нет аккаунтов, выполнивших условия.",
	"FACEIT SEASON WINNER": "ПОБЕДИТЕЛЬ СЕЗОНА FACEIT",
	"YOUR ACCOUNT": "ВАШ АККАУНТ",
	"YOUR SEASON RESULT": "ВАШ ИТОГ СЕЗОНА",
	"Not eligible or not tracked in this season.": "Условия не выполнены или нет данных за этот сезон.",
	"SEASON WINS": "ПОБЕД В СЕЗОНАХ",
	"BEST RANK": "ЛУЧШЕЕ МЕСТО",
	"Friends": "Друзья",
	"09   FRIENDS": "09   ДРУЗЬЯ",
	"INVITATIONS": "ПРИГЛАШЕНИЯ",
	"MESSAGES": "СООБЩЕНИЯ",
	"COMMUNITIES": "СООБЩЕСТВА",
	"FILTERS": "ФИЛЬТРЫ",
	"CONTACTS": "КОНТАКТЫ",
	"ALL FRIENDS": "ВСЕ ДРУЗЬЯ",
	"AVAILABLE NOW": "ДОСТУПНЫ СЕЙЧАС",
	"PINNED FRIENDS": "ЗАКРЕПЛЁННЫЕ",
	"No matching friends.": "Нет подходящих друзей.",
	"Choose a friend to see details.": "Выберите друга, чтобы открыть его данные.",
	"OPEN PROFILE": "ОТКРЫТЬ ПРОФИЛЬ",
	"MORE": "ЕЩЁ",
	"Remove this friend?": "Удалить этого друга?",
	"RECENT MESSAGES": "ПОСЛЕДНИЕ СООБЩЕНИЯ",
	"SEND": "ОТПРАВИТЬ",
	"No restricted players.": "Нет игроков с ограничениями.",
	"PERSONAL SEASON ARCHIVE": "ЛИЧНЫЙ АРХИВ СЕЗОНОВ",
	"No completed seasons yet.": "Пока нет завершённых сезонов.",
	"PARTY": "ГРУППА",
	"FATIGUE": "УСТАЛОСТЬ",
	"EXHAUSTED": "ИСТОЩЕНИЕ",
	"TIRED": "УСТАЛ",
	"MODERATE FATIGUE": "УМЕРЕННАЯ УСТАЛОСТЬ",
	"FRESH": "ОТДОХНУВШИЙ",
	"MATCHES WITHOUT BREAK": "МАТЧИ БЕЗ ПЕРЕРЫВА",
	"LAST SLEEP": "ПОСЛЕДНИЙ СОН",
	"Too tired to play or train. Rest or sleep.": "Слишком высокая усталость. Отдохните или поспите.",
	"Three matches without a break. Rest for 60 minutes.": "Три матча без перерыва. Отдохните 60 минут.",
	"WEEKLY FACEIT LIMIT": "НЕДЕЛЬНЫЙ ЛИМИТ FACEIT",
	"DEATHMATCH": "ДЕЗМАТЧ",
	"BUSY FRIENDS": "ЗАНЯТЫЕ ДРУЗЬЯ",
	"SEMI_PRO": "ПОЛУПРОФЕССИОНАЛ",
	"STUDENT": "УЧАЩИЙСЯ",
	"IN TOURNAMENT": "НА ТУРНИРЕ",
	"PREPARING FOR TOURNAMENT": "ГОТОВИТСЯ К ТУРНИРУ",
	"TEAM MATCH DAY": "КОМАНДНЫЙ МАТЧ",
	"TEAM PRACTICE": "ТРЕНИРОВКА С КОМАНДОЙ",
	"AT SCHOOL": "НА УЧЁБЕ",
	"ATHLETE": "СПОРТСМЕН",
	"FOOTBALL": "ФУТБОЛ",
	"BASKETBALL": "БАСКЕТБОЛ",
	"SPORT MATCH": "СПОРТИВНЫЙ МАТЧ",
	"SPORT TRAINING": "СПОРТИВНАЯ ТРЕНИРОВКА",
	"SPORT TRAVEL": "ВЫЕЗД / ПЕРЕЛЁТ",
	"SPORT RECOVERY": "ВОССТАНОВЛЕНИЕ",
	"SPORT MEDIA": "МЕДИА / ИНТЕРВЬЮ",
	"SPORT PERSONAL": "ЛИЧНОЕ ВРЕМЯ",
	"AT WORK": "НА РАБОТЕ",
	"STREAMING": "СТРИМИТ",
	"SLEEPING": "СПИТ",
	"DAY OFF": "ВЫХОДНОЙ",
	"FACEIT LIMIT REACHED": "ЛИМИТ FACEIT",
	"ON BREAK": "НА ПЕРЕРЫВЕ",
	"PLAYER BUSY": "ИГРОК ЗАНЯТ",
	"Matches and training build fatigue. Rest removes 8 points; eight hours of sleep removes 48. At 60 fatigue, play and training are blocked.": "Матчи и тренировки повышают усталость. Час отдыха: −8 усталости и −1,6 переутомления; 8 часов сна: −48 и −12. При усталости 60 матчи и тренировки недоступны.",
	"Training & development": "Тренировки и развитие",
	"Every completed match teaches you. Focus sessions develop specific skills; recovery keeps learning efficient.": "Каждый сыгранный матч развивает навыки. Тренировки развивают отдельные характеристики, отдых повышает эффективность.",
	"DAILY PRACTICE LOAD": "НАГРУЗКА ЗА ДЕНЬ",
	"LEARNING EFFICIENCY": "ЭФФЕКТИВНОСТЬ ОБУЧЕНИЯ",
	"LAST DEVELOPMENT": "ПОСЛЕДНИЙ ПРИРОСТ",
	"ESTIMATED GAIN": "ОЖИДАЕМЫЙ ПРИРОСТ",
	"PRACTICE XP PER DAY": "ОПЫТ В ДЕНЬ",
	"CLUTCH LAB": "ТРЕНИРОВКА КЛАТЧЕЙ",
	"TEAM PLAY LAB": "КОМАНДНАЯ ТРЕНИРОВКА",
	"TEAM PLAY": "КОМАНДНАЯ ИГРА",
	"Retakes, duels and late-round decisions.": "Ретейки, дуэли и решения в концовке раунда.",
	"Trading, communication, spacing and coordinated utility.": "Размены, коммуникация, дистанция и совместная раскидка.",
	"FOCUS": "ТРЕНИРОВКИ",
	"TEAM": "КОМАНДА",
	"TOURNAMENT": "ТУРНИР",
	"AMATEUR": "ЛЮБИТЕЛИ",
	"TRAIN ROLE": "ТРЕНИРОВАТЬ РОЛЬ",
	"Daily learning budget exhausted.": "Дневной лимит опыта исчерпан.",
	"Watch ongoing NPC matches. The feed follows game time and player availability.": "Наблюдайте за текущими матчами NPC. Лента зависит от игрового времени и доступности игроков.",
	"No active matches. Continue time to see new games.": "Нет активных матчей. Продолжите время, чтобы появились новые.",
	"A party member is resting or unavailable. Advance time or change the party.": "Участник группы отдыхает или недоступен. Продолжите время или измените состав.",
	"REMATCH UNAVAILABLE — players may be resting or unavailable.": "РЕВАНШ НЕДОСТУПЕН — игроки могут отдыхать или быть заняты.",
	"No matching matches. Continue time or choose another filter.": "Нет подходящих матчей. Продолжите время или смените фильтр.",
	"PROFESSIONALS": "ПРОФЕССИОНАЛЫ",
	"TOP ELO": "ТОП ELO",
	"RECENT": "НЕДАВНИЕ",
	"FOLLOWING": "ПОДПИСКИ",
	"FOLLOW LIVE": "СЛЕДИТЬ ЗА МАТЧАМИ",
	"UNFOLLOW LIVE": "НЕ СЛЕДИТЬ",
	"LIVE NOTIFICATIONS": "УВЕДОМЛЕНИЯ LIVE",
	"FACEIT ACTIVITY": "АКТИВНОСТЬ FACEIT",
	"THIS WEEK": "ЭТА НЕДЕЛЯ",
	"GRINDER": "ГРИНДЕР",
	"CASUAL": "ОБЫЧНЫЙ ИГРОК",
	"VETERAN": "ВЕТЕРАН",
	"STREAMER": "СТРИМЕР",
	"DAY LEAVE": "ОТГУЛ",
	"MARATHON": "МАРАФОН FACEIT",
	"LATE NIGHT": "НОЧНАЯ СЕССИЯ",
	"FLEX DAY": "НЕОБЫЧНЫЙ ГРАФИК",
	"QUEUE WINDOW": "ВРЕМЯ ДЛЯ FACEIT",
	"UNVERIFIED AGE": "ВОЗРАСТ НЕ ПОДТВЕРЖДЁН",
	"ESTIMATED AGE": "ПРИБЛИЗИТЕЛЬНЫЙ ВОЗРАСТ",
	"PUBLIC BIRTH DATE": "ПУБЛИЧНАЯ ДАТА РОЖДЕНИЯ"
}

static func translate(value: String, _language: String = "ru") -> String:
	if value == "INJURED": return "ТРАВМИРОВАН"
	if value == "Injured. Rest or advance time to recover.": return "Травма. Отдохни или перемотай время для восстановления."
	return str(RU.get(value, value))

static func load_preferences(path: String = PREFS_PATH) -> Dictionary:
	var config := ConfigFile.new()
	config.load(path)
	var language := "ru"
	# Old 0.75 preferences are interpreted as the new 1.0; preserve animations.
	# The next settings save writes the canonical density version and scale.
	return {"language": language, "scale": SCALE_DEFAULT, "animations": bool(config.get_value("interface", "animations", true))}

# Use the allocated scroll area after the browser chrome and time toolbar.
# Reserve the page margins (28 x 20) and scrollbar gutter, not a second UI scale.
static func workspace_size(ui,fallback_inset: Vector2=Vector2(225,150)) -> Vector2:
	var available: Vector2=ui.get_viewport_rect().size-fallback_inset
	if is_instance_valid(ui.page_scroll):
		if ui.page_scroll.size.x>100.0:
			available.x=ui.page_scroll.size.x-40.0
		if ui.page_scroll.size.y>100.0:
			available.y=ui.page_scroll.size.y-24.0
	return Vector2(maxf(320.0,available.x),maxf(240.0,available.y))

static func scale_index(_scale: float) -> int:
	return 0

static func scale_at(_index: int) -> float:
	return SCALE_DEFAULT

static func compact_font(requested: int) -> int:
	# Typography is independent of panel density and the saved interface scale.
	return TextReadability.label_size(requested)

static func compact_card_height(requested: float) -> float:
	return roundf(requested * 0.72)

static func save_preferences(_language: String, _scale: float, animations: bool, path: String = PREFS_PATH) -> Error:
	var config := ConfigFile.new()
	var language := "ru"
	config.set_value("interface", "language", language)
	config.set_value("interface", "scale", SCALE_DEFAULT)
	config.set_value("interface", "density_version", DENSITY_VERSION)
	config.set_value("interface", "animations", animations)
	return config.save(path)

# Convert legacy dark grey surfaces only. Leave semantic/team colors alone.
const NeutralPalette = preload("res://scripts/ui_neutral_palette.gd")

static func surface_tint(value: Color) -> Color:
	return NeutralPalette.surface(value)

static func surface(fill: Color, outline: Color, radius: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = surface_tint(fill)
	style.border_color = surface_tint(outline)
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style

# Shared native controls for all three workspaces; preserve their brand accents.
static func apply_control_skin(theme: Theme, bg: Color, raised: Color, edge: Color, accent: Color, text: Color, muted: Color) -> void:
	bg=surface_tint(bg)
	raised=surface_tint(raised)
	edge=surface_tint(edge)
	for kind in ["LineEdit", "TextEdit", "ItemList", "Tree", "PopupMenu"]:
		theme.set_color("font_color", kind, text)
		theme.set_color("font_selected_color", kind, text)
		theme.set_color("font_hovered_color", kind, text)
		theme.set_color("font_disabled_color", kind, muted)
	for kind in ["LineEdit", "TextEdit"]:
		theme.set_color("font_placeholder_color", kind, muted)
		theme.set_color("caret_color", kind, accent)
		theme.set_color("selection_color", kind, accent.darkened(0.55))
		theme.set_stylebox("normal", kind, surface(bg, edge, 2))
		theme.set_stylebox("focus", kind, surface(Color.TRANSPARENT, accent, 2))
	for kind in ["ItemList", "Tree"]:
		theme.set_stylebox("panel", kind, surface(bg, edge, 2))
		theme.set_stylebox("selected", kind, surface(raised, accent.darkened(0.35), 2))
		theme.set_stylebox("selected_focus", kind, surface(raised, accent, 2))
		theme.set_constant("v_separation", kind, 6)
	for kind in ["VScrollBar", "HScrollBar"]:
		var track := surface(bg, bg, 2)
		track.content_margin_left = 4
		track.content_margin_right = 4
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		theme.set_stylebox("scroll", kind, track)
		theme.set_stylebox("grabber", kind, surface(edge.lightened(0.12), edge.lightened(0.12), 2))
		theme.set_stylebox("grabber_highlight", kind, surface(muted, muted, 2))
		theme.set_stylebox("grabber_pressed", kind, surface(accent, accent, 2))
	var focus := surface(Color.TRANSPARENT, accent, 2)
	focus.set_border_width_all(2)
	for kind in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		theme.set_stylebox("focus", kind, focus)
	theme.set_stylebox("panel", "PopupMenu", surface(raised, edge, 2))
	theme.set_stylebox("hover", "PopupMenu", surface(edge, edge, 2))
	theme.set_constant("v_separation", "PopupMenu", 8)
	# Use the workspace accent for native tabs, dialogs and tooltips too.
	# Keep compact margins so internal pages remain usable at 720p.
	for kind in ["TabBar", "TabContainer"]:
		var selected := surface(raised, accent, 3)
		selected.content_margin_left = 10
		selected.content_margin_right = 10
		selected.content_margin_top = 5
		selected.content_margin_bottom = 5
		selected.set_border_width_all(0)
		selected.border_width_bottom = 2
		theme.set_stylebox("tab_selected", kind, selected)
		var inactive := selected.duplicate() as StyleBoxFlat
		inactive.bg_color = bg
		inactive.border_color = edge
		inactive.border_width_bottom = 1
		var hovered := inactive.duplicate() as StyleBoxFlat
		hovered.bg_color = raised.lightened(0.08)
		var disabled := inactive.duplicate() as StyleBoxFlat
		disabled.border_color = edge.darkened(0.25)
		theme.set_stylebox("tab_unselected", kind, inactive)
		theme.set_stylebox("tab_hovered", kind, hovered)
		theme.set_stylebox("tab_disabled", kind, disabled)
		theme.set_color("font_selected_color", kind, text)
		theme.set_color("font_unselected_color", kind, muted)
		theme.set_color("font_hovered_color", kind, text)
		theme.set_color("font_disabled_color", kind, muted.darkened(0.3))
	theme.set_stylebox("panel", "TabContainer", surface(bg, edge, 2))
	for kind in ["AcceptDialog","ConfirmationDialog","PopupPanel"]:
		theme.set_stylebox("panel",kind,surface(bg,edge,6))
	for kind in ["Window","AcceptDialog","ConfirmationDialog","FileDialog","PopupPanel"]:
		for item in ["embedded_border","embedded_unfocused_border"]:
			var original: StyleBox=ThemeDB.get_default_theme().get_stylebox(item,"Window")
			var frame := original.duplicate() as StyleBoxFlat if original is StyleBoxFlat else surface(raised,edge,6)
			if not original is StyleBoxFlat:
				frame.expand_margin_top=float(ThemeDB.get_default_theme().get_constant("title_height","Window"))
				frame.expand_margin_left=4
				frame.expand_margin_right=4
				frame.expand_margin_bottom=4
			frame.bg_color=raised
			frame.border_color=edge if item=="embedded_unfocused_border" else accent.darkened(0.35)
			theme.set_stylebox(item,kind,frame)
		theme.set_color("title_color",kind,text)
	theme.set_stylebox("panel","TooltipPanel",surface(raised,edge,5))
	theme.set_color("font_color","TooltipLabel",text)
	ControlFinish.polish(theme,bg,raised,edge,accent,text,muted)
	SurfaceDetails.polish(theme,bg,raised,edge,accent,text,muted)
	NeutralPalette.finish_theme(theme)
	TextReadability.apply_theme(theme)


static var _shared_theme: Theme
static var _strong_fonts: Dictionary = {}

# Reuse one weighted variation per base font; no per-label font resources.
static func strong_font(base: Font) -> Font:
	if base == null: base = ThemeDB.fallback_font
	var key := base.get_instance_id()
	if not _strong_fonts.has(key):
		var variant := FontVariation.new()
		variant.base_font = base
		variant.variation_embolden = 0.35
		_strong_fonts[key] = variant
	return _strong_fonts[key]

static func make_theme() -> Theme:
	if _shared_theme != null:
		return _shared_theme
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "DejaVu Sans"])
	if font.has_char(0x0416) and font.has_char(0x0449):
		theme.default_font = font
	theme.default_font_size = FONT_BODY
	for type in ["HBoxContainer", "VBoxContainer"]:
		theme.set_constant("separation", type, 6)
	for type in ["GridContainer", "HFlowContainer", "VFlowContainer"]:
		theme.set_constant("h_separation", type, 6)
		theme.set_constant("v_separation", type, 5)
	for type in ["Button", "OptionButton", "LineEdit", "CheckButton", "Label", "PopupMenu"]:
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, ACCENT)
		theme.set_color("font_pressed_color", type, ACCENT)
		theme.set_color("font_disabled_color", type, FAINT)
	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, surface(PANEL_ALT, LINE))
		theme.set_stylebox("hover", type, surface(PANEL_ALT.lightened(0.08), ACCENT))
		theme.set_stylebox("pressed", type, surface(ACCENT_DARK, ACCENT))
		theme.set_stylebox("disabled", type, surface(PANEL, LINE))
		var focus := surface(Color.TRANSPARENT, ACCENT)
		focus.set_border_width_all(2)
		theme.set_stylebox("focus", type, focus)
	theme.set_stylebox("normal", "LineEdit", surface(BG, LINE))
	theme.set_stylebox("focus", "LineEdit", surface(BG, ACCENT))
	theme.set_stylebox("panel", "PopupMenu", surface(PANEL, LINE))
	theme.set_stylebox("hover", "PopupMenu", surface(ACCENT_DARK, LINE))
	apply_control_skin(theme, BG, PANEL_ALT, LINE, ACCENT, TEXT, MUTED)
	_shared_theme = theme
	return theme

static func nav_style(selected: bool, hover: bool) -> StyleBoxFlat:
	var fill := Color("#223b2a") if selected else (Color("#1c3046") if hover else Color("#142236"))
	var outline := ACCENT if selected else Color("#304b65") if hover else Color("#20364b")
	var style := surface(fill, outline, 7)
	style.content_margin_left = 9
	style.content_margin_right = 7
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	if selected:
		style.border_width_left = 3
		style.shadow_color = Color(0.55,0.8,0.14,0.12)
		style.shadow_size = 3
	return style

static func card_style() -> StyleBoxFlat:
	var style := surface(PANEL, LINE, 10)
	style.border_color = Color("#29425a")
	style.shadow_color = Color(0.02,0.035,0.06,0.24)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0,2)
	return style


# Runtime localization is presentation-only: never rewrite player IDs, saved history or simulation enums.
const EVENT_PATTERNS := [["^Searching · ELO ±(\\d+) · (\\d+)s$","Поиск · ELO ±$1 · $2 с"],["^Searching · open range · (\\d+)s$","Поиск · любой ELO · $1 с"],["^(.*) defused · ([AB]) site$","$1 обезвредил бомбу · плент $2"],["^Bomb exploded · ([AB]) site$","Бомба взорвалась · плент $1"],["^(.*) planted · ([AB]) site$","$1 установил бомбу · плент $2"],["^(.*) saved (.*)$","$1 сохранил $2"],["^(.*) · flash assist on (.*)$","$1 · помощь флешкой против $2"],["^(.*) · utility damage on (.*)$","$1 · урон гранатой по $2"],["^(.*) · damage assist on (.*)$","$1 · помощь уроном по $2"],["^(.*) converted a clutch$","$1 выиграл клатч"],["^(.*) disbanded\\.$","$1: состав распущен."],["^(.*) formed (.*)\\.$","$1 создал команду $2."],["^(.*) switched role to (.*)\\.$","$1 сменил роль: $2."],["^Direct contract offer from (.*)\\.$","Прямое предложение контракта от $1."],["^Trial invitation from (.*)\\.$","Приглашение на просмотр от $1."],["^(.*) accepted your counteroffer\\.$","$1 принял встречное предложение."],["^(.*) rejected your counteroffer\\. Original terms remain\\.$","$1 отклонил встречное предложение. Условия прежние."],["^Loan to (.*) until day (\\d+)\\.$","Аренда в $1 до дня $2."],["^Founded amateur team (.*)$","Создана любительская команда $1"],["^Amateur cup map (\\d+):(\\d+)\\.$","Карта любительского кубка $1:$2."],["^Loan ended; returned to (.*)$","Аренда завершена; возврат в $1"],["^Trial / offer expired: (.*)\\.$","Срок просмотра / предложения истёк: $1."],["^Lost (.*) starting spot to (.*)\\.$","Потеряно место в основе ($1) в пользу $2."],["^Won back the starting spot in (.*)$","Возвращено место в основе: $1"],["^Started a three-map trial at (.*)\\.$","Начат просмотр из трёх карт в $1."],["^Transfer (.*) → (.*); acquiring club pays \\$(\\d+)\\.$","Трансфер $1 → $2; новый клуб платит $3 долл."],["^Signed first-team contract with (.*)\\.$","Подписан контракт основы с $1."],["^Contract extended with (.*)\\.$","Контракт с $1 продлён."],["^(.*) offered you a contract\\.$","$1 предложил контракт."],["^(.*) declined after the trial\\.$","$1 отказал после просмотра."],["^Searching · ELO ±(\\d+)$","Поиск · ELO ±$1"],["^WARMUP · (\\d+)s$","РАЗМИНКА · $1 с"],["^Match complete: (\\d+) - (\\d+)  \\|  ([+-]?\\d+) ELO$","Матч завершён: $1 — $2 | $3 ELO"]]
const ROLE_LINES_RU := {"Can I have my main role?":"Можно мне мою основную роль?","I practice this role every day.":"Я каждый день тренирую эту роль.","Why do I always have to fill?":"Почему я всегда должен закрывать чужую роль?","I am better on my main role.":"На своей роли я играю лучше.","I queued to play my main role.":"Я пошёл в поиск ради своей роли.","Fine. But I wanted my main role.":"Ладно. Но я хотел свою роль.","I can call the setup.":"Могу дать колл.","Let's organize the opening.":"Давайте организуем начало.","I'll coordinate rotations.":"Буду координировать перетяжки.","Works for me. I'll help.":"Подходит. Помогу.","Good plan. I'll cover you.":"Хороший план. Прикрою.","Let's make this work.":"Давайте сделаем это.","Fine by me.":"Меня устраивает.","Okay, locked.":"Хорошо, договорились.","Ready.":"Готов.","Can we review the setup?":"Можем обсудить расстановку?","Let's agree on the trade.":"Давайте договоримся о разменах.","Can we swap later if needed?":"Сможем потом поменяться?","Not my best spot, but okay.":"Не лучшая моя позиция, но ладно.","I would prefer something else.":"Я бы предпочёл другое.","I'll try to fill.":"Попробую закрыть позицию.","I'm not comfortable here.":"Мне здесь неудобно.","This isn't the setup I wanted.":"Это не та расстановка, которую я хотел.","We need a better plan.":"Нужен план получше.","I disagree with that call.":"Я не согласен с этим коллом.","Why are we forcing this setup?":"Зачем навязывать эту расстановку?","We should rethink these roles.":"Надо пересмотреть роли.","I'll play, but don't expect calls.":"Сыграю, но коллов не ждите.","I'm staying out of the discussion.":"Больше не участвую в споре.","Just start the match.":"Просто начинайте матч."}
static var _event_regex: Array[RegEx] = []

static func event_text(value: String, _language: String = "ru") -> String:
	value=ClubNames.display_club_event(value)
	var language := "ru"
	if value.is_empty():
		return value
	if RU.has(value):
		return str(RU[value])
	if value.contains(" · GRIEFING → "): return value.replace(" · GRIEFING → "," · НАМЕРЕННО РУИНИТ → ")
	if value.begins_with("DAY "):
		var divider := value.find("  ·  ")
		if divider > 4 and value.substr(4, divider-4).is_valid_int():
			return "ДЕНЬ " + value.substr(4,divider-4) + " · " + event_text(value.substr(divider+5),language)
	for prefix in ["ECO UPSET","CLUTCH"]:
		if value.begins_with(prefix+" · "):
			return translate(prefix,language)+" · "+event_text(value.substr(prefix.length()+3),language)
	for side in ["CT","T"]:
		var side_prefix: String = str(side)+" win · "
		if value.begins_with(side_prefix):
			return ("ЗАЩИТА" if side=="CT" else "АТАКА")+" ПОБЕДИЛА · "+event_text(value.substr(side_prefix.length()),language)
	var separator := value.find(": ")
	if separator >= 0:
		var body := value.substr(separator+2)
		if body.begins_with("I wanted ") and body.ends_with(".") and body.trim_prefix("I wanted ").trim_suffix(".") in ["ENTRY","AWP","SUPPORT","RIFLER","IGL"]:
			return value.substr(0,separator+2)+"Я хотел "+translate(body.trim_prefix("I wanted ").trim_suffix("."),language)+"."
		for phrase in ROLE_LINES_RU:
			if body.begins_with(str(phrase)+" "):
				var assignment := body.substr(str(phrase).length()+1).split(" / CT ",false)
				if assignment.size()==2:
					return value.substr(0,separator+2)+str(ROLE_LINES_RU[phrase])+" "+translate(assignment[0],language)+" / защита "+translate(assignment[1].trim_suffix("."),language)+"."
	if value.begins_with("BUY · "):
		var parts := value.split(" · ",false)
		if parts.size()==3:
			var banks := parts[1].split(" vs ",false)
			if banks.size()==2:
				for i in range(2):
					var bank: PackedStringArray = banks[i].split(" $",false)
					if bank.size()==2:
						banks[i]=translate(bank[0],language)+" $"+bank[1]
				return "ЗАКУП · "+banks[0]+" против "+banks[1]+" · "+translate(parts[2],language)
	if _event_regex.is_empty():
		for pair in EVENT_PATTERNS:
			var re := RegEx.new()
			re.compile(str(pair[0]))
			_event_regex.append(re)
	for i in range(_event_regex.size()):
		if _event_regex[i].search(value) != null:
			return _event_regex[i].sub(value,str(EVENT_PATTERNS[i][1]))
	return value


static func career_status(value: String, _language: String = "ru") -> String:
	var language := "ru"
	var divider := value.rfind(" / ")
	if divider >= 0:
		var suffix := value.substr(divider+3)
		if suffix in ["STARTER","BENCHED"]:
			return ClubNames.club_display_name(value.substr(0,divider))+" / "+("ОСНОВА" if suffix=="STARTER" else "ЗАПАС")
	return translate(value,language)


# Small labels must retain their natural width. Wrapping a number or a
# short title gives Label a near-zero minimum width in Godot containers.
# Measure in the actual inherited font, including Cyrillic and UI scaling.
static func readable_label(label: Label) -> void:
	if label.text.is_empty() or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
		return
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var natural: float = widest_line(label.text,font,font_size)
	if not label.text.contains("\n") and natural <= 136.0:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		return
	# Long descriptions still wrap, but never into a one-letter column.
	var floor_width: float = minf(116.0,natural)
	label.custom_minimum_size.x = maxf(label.custom_minimum_size.x,ceilf(floor_width))

static func widest_line(value: String, font: Font, font_size: int) -> float:
	var width: float = 0.0
	for line in value.split("\n"):
		width = maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x)
	return width

static func fit_flow_button(button: Button) -> void:
	if button.text.is_empty() or button.icon != null:
		return
	var font: Font = button.get_theme_font("font")
	var font_size: int = button.get_theme_font_size("font_size")
	var width: float = font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var padding: float = button.get_theme_stylebox("normal").get_minimum_size().x
	button.custom_minimum_size.x = maxf(button.custom_minimum_size.x,ceilf(minf(260.0,width+padding+8.0)))
	if width+padding>260.0:
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if button.tooltip_text.is_empty():
			button.tooltip_text = button.text

# Godot Button is not a Container: manually anchored content does not
# contribute to its minimum size. A retained driver owns the signal callbacks;
# no stack-local lambdas survive the call that creates a composite tile.
static func fit_anchored_button(button: Button,content: Control,padding: Vector2=Vector2.ZERO,fit_width: bool=false) -> void:
	if not is_instance_valid(button) or not is_instance_valid(content): return
	var driver: Variant = null
	if button.has_meta(ANCHORED_FIT_META):
		driver = button.get_meta(ANCHORED_FIT_META)
	if not driver is AnchoredButtonFit:
		driver = AnchoredButtonFit.new()
		button.set_meta(ANCHORED_FIT_META,driver)
	driver.attach(button,content,padding,fit_width)

static func set_button_hint(button: Button, reason: String, normal: String = "") -> void:
	var caption := normal if not normal.is_empty() else button.text
	if button.disabled and not reason.is_empty():
		caption += ("\n" if not caption.is_empty() else "") + reason
	# Assign the final tooltip only when it actually changes. Clock-driven
	# controls otherwise rewrite a disabled hint twice every refresh.
	if button.tooltip_text!=caption: button.tooltip_text=caption

static func ensure_button_caption(button: Button) -> void:
	if not button.text.is_empty() and button.tooltip_text.is_empty() and (button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
		button.tooltip_text = button.text

static func stabilize_layout(node: Node) -> void:
	TextReadability.polish(node)
	if node is Label:
		readable_label(node)
	elif node is Button:
		if node.get_parent() is FlowContainer:
			fit_flow_button(node)
		ensure_button_caption(node)
	for child in node.get_children():
		stabilize_layout(child)

# Regression check detects the actual symptom, not just horizontal scrollbar.
static func layout_defects(node: Node) -> PackedStringArray:
	var defects := PackedStringArray()
	if node is Control and not node.is_visible_in_tree():
		return defects
	if node is Label:
		var label: Label = node
		if not label.text.is_empty() and not label.clip_text and label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
			var font: Font = label.get_theme_font("font")
			var font_size: int = label.get_theme_font_size("font_size")
			var natural: float = widest_line(label.text,font,font_size)
			var required: float = natural if label.autowrap_mode == TextServer.AUTOWRAP_OFF else minf(natural,44.0)
			if label.size.x+2.0 < required:
				defects.append("%s: %.1f px for %s" % [str(label.get_path()),label.size.x,label.text.left(60)])
	if node is Button and not node is OptionButton and not node is CheckButton and not node is CheckBox:
		var button: Button = node
		if button.icon == null and not button.text.is_empty() and button.tooltip_text.is_empty() and (button.clip_text or button.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			var font: Font = button.get_theme_font("font")
			var font_size: int = button.get_theme_font_size("font_size")
			var padding: float = button.get_theme_stylebox("normal").get_minimum_size().x
			if button.size.x + 2.0 < widest_line(button.text,font,font_size) + padding:
				defects.append("%s: clipped button without tooltip: %s" % [str(button.get_path()),button.text.left(60)])
	for child in node.get_children():
		defects.append_array(layout_defects(child))
	return defects


# For dense data tables, preserve every column and scroll only the table.
# Do not let a wide table increase the minimum width of the whole page.
# Bounded data panes keep page navigation and primary actions stationary.
# Only the data list scrolls, never the surrounding headers or buttons.
static func bounded_list(parent: Control, height: float, key: String = "", start_latest: bool = false) -> VBoxContainer:
	var pager := ListPager.new()
	if not key.is_empty(): pager.name = key
	var body := pager.setup(height,start_latest)
	parent.add_child(pager)
	return body


static func workspace_tabs(ui,parent: Control,key: String,captions: Array) -> Array[VBoxContainer]:
	var tabs := TabContainer.new()
	tabs.name = key+"Tabs"
	tabs.use_hidden_tabs_for_min_size = false
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(tabs)
	var pages: Array[VBoxContainer] = []
	for i in range(captions.size()):
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation",6)
		tabs.add_child(page)
		tabs.set_tab_title(i,str(captions[i]))
		pages.append(page)
	tabs.current_tab = clampi(int(ui.get_meta(key,0)),0,pages.size()-1)
	tabs.tab_changed.connect(func(index: int): ui.set_meta(key,index))
	return pages

static func table_view(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "WideDataTable"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	return scroll
