extends RefCounted

const Lore = preload("res://scripts/player_lore_catalog.gd")
const Expansion = preload("res://scripts/roster_expansion.gd")
const VERIFIED = {
  "npc_0030": {
    "name": "donk",
    "ru": "Данил Крышковец вырос из академии Spirit в звезду основного состава. В 2024 году выиграл Shanghai Major и его MVP, стал первым в рейтинге HLTV, а в 2025-м занял второе место.",
    "en": "Danil Kryshkovets progressed from Spirit Academy to the main roster. In 2024 he won the Shanghai Major and its MVP, finished first in HLTV's ranking, then placed second in 2025.",
    "source": "https://www.hltv.org/news/43609/top-20-players-of-2025-donk-2"
  },
  "npc_0031": {
    "name": "m0NESY",
    "ru": "Илья Осипов закрепился среди сильнейших снайперов мира в G2. В 2024 году получил три награды MVP и стал вторым в рейтинге HLTV; в 2025-м занял четвёртое место.",
    "en": "Ilya Osipov established himself among elite AWPers with G2. He earned three MVP medals and placed second in HLTV's 2024 ranking, then fourth in 2025.",
    "source": "https://www.hltv.org/news/43585/top-20-players-of-2025-m0nesy-4"
  },
  "npc_0035": {
    "name": "ZywOo",
    "ru": "Матьё Эрбо — французский снайпер Vitality, выступающий на высшем уровне с 2019 года. В 2019, 2020, 2023 и 2025 годах становился первым в рейтинге HLTV.",
    "en": "Mathieu Herbaut is a French Vitality AWPer who has played at the elite level since 2019. He topped HLTV's annual ranking in 2019, 2020, 2023 and 2025.",
    "source": "https://www.hltv.org/news/43610/top-20-players-of-2025-zywoo-1"
  },
  "npc_0039": {
    "name": "NiKo",
    "ru": "Никола Ковач заявил о себе в MOUZ, впервые попав в топ-20 HLTV в 2016 году. После перехода в FaZe продолжил карьеру на высшем уровне, а в 2023-м выиграл MVP IEM Cologne с G2. В 2025-м занял 18-е место в годовом рейтинге.",
    "en": "Nikola Kovač made his breakthrough with MOUZ and first appeared in HLTV's top 20 in 2016. After joining FaZe he remained at the elite level and won the IEM Cologne 2023 MVP with G2. He placed eighteenth in the 2025 ranking.",
    "source": "https://www.hltv.org/news/43505/top-20-players-of-2025-niko-18"
  },
  "npc_0043": {
    "name": "s1mple",
    "ru": "Александр Костылев — украинский снайпер, трижды возглавлявший годовой рейтинг HLTV. В 2021 году вместе с NAVI выиграл PGL Major Stockholm без единой проигранной карты и получил MVP турнира.",
    "en": "Oleksandr Kostyliev is a Ukrainian AWPer who topped HLTV's annual player ranking three times. In 2021 he won PGL Major Stockholm with NAVI without dropping a map and received the tournament MVP award.",
    "source": "https://www.hltv.org/news/32762/s1mple-adds-major-mvp-to-collection"
  },
  "npc_0017": {
    "name": "sh1ro",
    "ru": "Дмитрий Соколов — снайпер, ставший одним из лидеров Team Spirit. В 2025 году пятый раз подряд вошёл в годовой топ-20 HLTV: занял пятое место с рейтингом 1.20 и шестью наградами EVP.",
    "en": "Dmitry Sokolov became one of Team Spirit's leading AWPers. In 2025 he made HLTV's annual top 20 for the fifth consecutive year, placing fifth with a 1.20 rating and six EVP awards.",
    "source": "https://www.hltv.org/news/43588/top-20-players-of-2025-sh1ro-5"
  },
  "npc_0032": {
    "name": "flameZ",
    "ru": "Шахар Шушан — израильский рифлер Vitality, ориентированный на первые контакты. Вместе с командой выиграл два Major и девять турниров в 2025 году; второй год подряд занял седьмое место в рейтинге HLTV.",
    "en": "Shahar Shushan is an Israeli Vitality rifler focused on opening engagements. He won two Majors and nine events with the team in 2025 and finished seventh in HLTV's ranking for the second consecutive year.",
    "source": "https://www.hltv.org/news/43573/top-20-players-of-2025-flamez-7"
  },
  "npc_0040": {
    "name": "ropz",
    "ru": "Робин Коол прошёл путь от FACEIT Pro League до мировой профессиональной сцены. В 2025 году эстонский рифлер перешёл из FaZe в Vitality и повторил свой результат 2023 года — третье место в рейтинге HLTV.",
    "en": "Robin Kool progressed from FACEIT Pro League to elite Counter-Strike. In 2025 the Estonian rifler moved from FaZe to Vitality and matched his 2023 achievement of third place in HLTV's ranking.",
    "source": "https://www.hltv.org/news/43608/top-20-players-of-2025-ropz-3"
  },
  "npc_0018": {
    "name": "molodoy",
    "ru": "Данил Голубенко начинал в казахстанских ALLINNERS, затем выступал за DMS и AMKAL. Весной 2025 года перешёл в FURIA, выиграл четыре турнира, получил два MVP и стал шестым игроком года по HLTV.",
    "en": "Danil Golubenko began with Kazakhstan's ALLINNERS before joining DMS and AMKAL. In spring 2025 he moved to FURIA, won four events, claimed two MVPs and placed sixth in HLTV's ranking.",
    "source": "https://www.hltv.org/news/43576/top-20-players-of-2025-molodoy-6"
  },
  "npc_0033": {
    "name": "frozen",
    "ru": "Давид Чернянский — словацкий рифлер, который стал одним из лидеров FaZe. В 2025 году в четвёртый раз подряд попал в годовой топ-20 HLTV и занял восьмое место — на тот момент лучший результат его карьеры.",
    "en": "David Čerňanský is a Slovak rifler who emerged as a leading performer for FaZe. In 2025 he made HLTV's annual top 20 for the fourth consecutive time, achieving a career-best eighth place at that point.",
    "source": "https://www.hltv.org/news/43558/top-20-players-of-2025-frozen-8"
  },
  "npc_0025": {
    "name": "KSCERATO",
    "ru": "Кайке Серато впервые попал в топ-20 HLTV в 2020 году благодаря выступлениям за FURIA. В 2025-м стал одним из ключевых игроков в каждой из четырёх турнирных побед команды, завершив сезон с рейтингом 1.20 и девятым местом.",
    "en": "Kaike Cerato first entered HLTV's annual top 20 in 2020 with FURIA. He was among the team's leading performers in all four title wins of 2025, finishing ninth in the annual ranking with a 1.20 rating.",
    "source": "https://www.hltv.org/news/43559/top-20-players-of-2025-kscerato-9"
  },
  "npc_0034": {
    "name": "Spinx",
    "ru": "Лотан Гилади выиграл Paris Major 2023 с Vitality и в том же году занял пятое место в рейтинге HLTV. В начале 2025 года перешёл в MOUZ, продолжив карьеру после периода, за который завоевал семь крупных трофеев с французским клубом.",
    "en": "Lotan Giladi won the Paris Major 2023 with Vitality and finished fifth in HLTV's annual ranking that year. He joined MOUZ at the start of 2025 after collecting seven notable trophies with the French organization.",
    "source": "https://www.hltv.org/news/40821/mouz-confirm-spinx-signing"
  },
  "npc_0038": {
    "name": "Twistzz",
    "ru": "Рассел Ван Далкен — канадский рифлер, который дважды выигрывал Intel Grand Slam. После почти трёх лет в FaZe вернулся в Liquid в конце 2023 года, а в 2025-м шестой раз вошёл в годовой топ-20 HLTV.",
    "en": "Russel Van Dulken is a Canadian rifler and two-time Intel Grand Slam winner. After almost three years with FaZe he returned to Liquid in late 2023 and made his sixth annual HLTV top-20 appearance in 2025.",
    "source": "https://www.hltv.org/news/43533/top-20-players-of-2025-twistzz-11"
  },
  "npc_0028": {
    "name": "mezii",
    "ru": "Уильям Мерриман стал одним из ключевых игроков обороны Vitality в исторически успешном сезоне 2025 года. Получил награду Anchor of the Year и впервые вошёл в годовой топ-20 HLTV, заняв двенадцатое место.",
    "en": "William Merriman became a key defensive player in Vitality's historic 2025 season. He was named Anchor of the Year and made his debut in HLTV's annual top 20 at twelfth place.",
    "source": "https://www.hltv.org/news/43604/hltv-reveals-all-star-team-of-the-year"
  },
  "npc_0297": {
    "name": "Senzu",
    "ru": "Азбаяр Мунхболд перешёл из NKT в The MongolZ в 2023 году. С молодым монгольским составом дошёл до финала Austin Major 2025 и стал 13-м игроком года по HLTV.",
    "en": "Azbayar Munkhbold moved from NKT to The MongolZ in 2023. He reached the Austin Major 2025 final and finished thirteenth in HLTV's annual ranking.",
    "source": "https://www.hltv.org/news/43528/top-20-players-of-2025-senzu-13"
  },
  "npc_0024": {
    "name": "XANTARES",
    "ru": "Исмаилджан Дёрткардеш — турецкий рифлер, выступавший за Eternal Fire. В 2024 году сыграл в финале CCT Global Finals против Liquid; в 2025-м занял 14-е место в рейтинге HLTV.",
    "en": "Ismailcan Dörtkardeş is a Turkish rifler who represented Eternal Fire in the 2024 CCT Global Finals decider against Liquid. He placed fourteenth in HLTV's 2025 ranking.",
    "source": "https://www.hltv.org/matches/2372096/liquid-vs-eternal-fire-cct-global-finals-2024"
  },
  "npc_0026": {
    "name": "YEKINDAR",
    "ru": "Марекс Галинскис вернулся в топ-20 HLTV в 2025 году после двух сезонов вне списка. В составе FURIA выиграл первые трофеи на высшем уровне и помог команде подняться на первое место мирового рейтинга к концу сезона.",
    "en": "Mareks Gaļinskis returned to HLTV's top 20 in 2025 after two seasons outside the list. With FURIA he won his first elite trophies and helped the team rise to first in the world ranking late in the season.",
    "source": "https://www.hltv.org/news/43518/top-20-players-of-2025-yekindar-15"
  },
  "npc_0027": {
    "name": "xertioN",
    "ru": "Дориан Берман — израильский рифлер MOUZ. В 2024 году помог команде выиграть ESL Pro League Season 19; в 2025-м занял 16-е место в рейтинге HLTV.",
    "en": "Dorian Berman is an Israeli MOUZ rifler. He helped win ESL Pro League Season 19 in 2024 and finished sixteenth in HLTV's 2025 ranking.",
    "source": "https://www.hltv.org/news/38969/mouz-smother-vitality-to-win-esl-pro-league-s19"
  },
  "npc_0044": {
    "name": "torzsi",
    "ru": "Адам Торжаш — венгерский снайпер MOUZ. Вместе с командой выиграл ESL Pro League Season 19 в 2024 году; в 2025-м занял 17-е место в рейтинге HLTV.",
    "en": "Ádám Torzsás is a Hungarian AWPer who won ESL Pro League Season 19 with MOUZ in 2024 and placed seventeenth in HLTV's 2025 ranking.",
    "source": "https://www.hltv.org/news/38969/mouz-smother-vitality-to-win-esl-pro-league-s19"
  },
  "npc_0021": {
    "name": "iM",
    "ru": "Михай Иван — румынский рифлер, который вместе с NAVI выиграл PGL Major Copenhagen 2024. Эта победа сделала его первым представителем Румынии, ставшим чемпионом Major.",
    "en": "Mihai Ivan is a Romanian rifler who won PGL Major Copenhagen 2024 with NAVI. He became the first Romanian to win a Major.",
    "source": "https://navi.gg/en/publications/navi-player-statistics-pgl-major-copenhagen"
  },
  "npc_0019": {
    "name": "b1t",
    "ru": "Валерий Ваховский — украинский рифлер NAVI. Выиграл Major в 2021 и 2024 годах, став двукратным чемпионом и получив чемпионские стикеры на обоих турнирах.",
    "en": "Valeriy Vakhovskiy is a Ukrainian NAVI rifler. He won Majors in 2021 and 2024, receiving champion stickers for both victories.",
    "source": "https://navi.gg/en/publications/navi-player-statistics-pgl-major-copenhagen"
  },
  "npc_0007": {
    "name": "Jame",
    "ru": "Джами Али — снайпер и капитан Outsiders на IEM Rio Major 2022. Привёл команду к победе и получил MVP с рейтингом 1.30 на основной стадии турнира.",
    "en": "Dzhami Ali captained Outsiders as their AWPer at IEM Rio Major 2022. He led the team to victory and won the MVP with a 1.30 rating in the main stage.",
    "source": "https://www.hltv.org/news/35071/jame-claims-iem-rio-major-mvp-award"
  },
  "npc_0015": {
    "name": "Aleksib",
    "ru": "Алекси Виролайнен — финский капитан, ранее выступавший за ENCE. В 2024 году привёл NAVI к победе на первом Major по CS2 и стал первым финским чемпионом Major.",
    "en": "Aleksi Virolainen is a Finnish in-game leader formerly of ENCE. In 2024 he led NAVI to the first CS2 Major title, becoming Finland's first Major champion.",
    "source": "https://navi.gg/en/publications/navi-player-statistics-pgl-major-copenhagen"
  },
  "npc_0041": {
    "name": "device",
    "ru": "Николай Ридтц — четырёхкратный чемпион Major в составе Astralis. После периода в NiP вернулся в датский клуб в конце 2022 года, а в 2023-м вновь вошёл в годовой топ-20 HLTV, заняв одиннадцатое место.",
    "en": "Nicolai Reedtz won four Majors with Astralis. Following a spell with NiP he returned to the Danish organization in late 2022 and re-entered HLTV's annual top 20 in eleventh place in 2023.",
    "source": "https://www.hltv.org/news/37900/top-20-players-of-2023-device-11"
  },
  "npc_0023": {
    "name": "broky",
    "ru": "Хелвийс Саукантс — латвийский снайпер FaZe. В 2022 году получил MVP IEM Katowice и BLAST Fall Final, а в 2024-м завоевал третью индивидуальную медаль, приведя команду к победе на IEM Chengdu.",
    "en": "Helvijs Saukants is a Latvian FaZe AWPer. He earned MVP awards at IEM Katowice and BLAST Fall Final in 2022, then collected his third medal at IEM Chengdu in 2024 as FaZe won the event.",
    "source": "https://www.hltv.org/news/38774/broky-named-iem-chengdu-mvp"
  },
  "npc_0020": {
    "name": "w0nderful",
    "ru": "Игорь Жданов — украинский снайпер NAVI. На PGL Major Copenhagen 2024 помог команде выиграть первый Major по CS2 и закончил турнир с рейтингом 1.11.",
    "en": "Ihor Zhdanov is a Ukrainian NAVI AWPer. He helped the team win the first CS2 Major in Copenhagen in 2024, finishing with a 1.11 rating.",
    "source": "https://navi.gg/en/publications/navi-player-statistics-pgl-major-copenhagen"
  },
  "npc_0029": {
    "name": "malbsMd",
    "ru": "Марио Самайоа из Гватемалы начал международный путь через TeamOne и M80. После перехода на CS2 держал рейтинг 1.26 в M80, а летом 2024 года получил контракт с европейским составом G2.",
    "en": "Mario Samayoa from Guatemala built his international career through TeamOne and M80. After the switch to CS2 he averaged a 1.26 rating with M80 before signing for G2's European roster in summer 2024.",
    "source": "https://www.hltv.org/news/39318/official-malbsmd-joins-g2"
  },
  "npc_0022": {
    "name": "Jimpphat",
    "ru": "Йими Сало — финский рифлер, выступавший за молодой состав MOUZ. В 2024 году выиграл ESL Pro League Season 19 и занял 17-е место в годовом рейтинге HLTV.",
    "en": "Jimi Salo is a Finnish rifler who played in MOUZ's young roster. He won ESL Pro League Season 19 in 2024 and finished seventeenth in HLTV's annual ranking.",
    "source": "https://www.hltv.org/news/38969/mouz-smother-vitality-to-win-esl-pro-league-s19"
  },
  "npc_0042": {
    "name": "EliGE",
    "ru": "Джонатан Яблоновски — американский рифлер, ставший одним из лидеров Team Liquid. В 2019 году выиграл Intel Grand Slam Season 2, а в 2024-м занял 19-е место в годовом топ-20 HLTV.",
    "en": "Jonathan Jablonowski is an American rifler who became a leading player for Team Liquid. He won Intel Grand Slam Season 2 in 2019 and finished nineteenth in HLTV's 2024 ranking.",
    "source": "https://www.hltv.org/news/33046/nitr0-makes-csgo-return-with-liquid"
  },
  "npc_0037": {
    "name": "Magisk",
    "ru": "Эмиль Рейф выиграл три Major с Astralis в 2018–2019 годах и четвёртый с Vitality в 2023-м. После периода в Falcons и возвращения в Astralis летом 2026 года стал капитаном BC.Game.",
    "en": "Emil Reif won three Majors with Astralis in 2018–2019 and a fourth with Vitality in 2023. After a spell with Falcons and a return to Astralis, he joined BC.Game as in-game leader in summer 2026.",
    "source": "https://www.hltv.org/news/45031/bcgame-sign-magisk-as-in-game-leader"
  },
  "npc_0011": {
    "name": "neo",
    "ru": "Филип Кубский — польский ветеран Counter-Strike. В составе Virtus.pro выиграл EMS One Katowice 2014, а в 2020 году вместе с TaZ создал команду HONORIS. В ESPORTS CAREER SIMULATOR тренирует FaZe.",
    "en": "Filip Kubski is a Polish Counter-Strike veteran. He won EMS One Katowice 2014 with Virtus.pro and co-founded HONORIS with TaZ in 2020.",
    "source": "https://www.hltv.org/news/29658/neo-taz-reunite-in-honoris"
  },
  "npc_0036": {
    "name": "apEX",
    "ru": "Дан Мадесклер выиграл свой первый Major в 2015 году с EnVyUs, ещё до перехода на капитанскую роль. В январе 2020-го возглавил Vitality, с которой победил на Major в Париже, Остине и Будапеште, доведя число чемпионств до четырёх к концу 2025 года.",
    "en": "Dan Madesclaire won his first Major with EnVyUs in 2015 before becoming an in-game leader. He took charge of Vitality in January 2020 and won the Paris, Austin and Budapest Majors, bringing his total to four by the end of 2025.",
    "source": "https://www.hltv.org/news/43476/after-winning-his-fourth-major-apex-sets-new-targets"
  },
  "npc_0342": {
    "name": "rain",
    "ru": "Ховард Нюгор пришёл в FaZe в январе 2016 года вместе с бывшим составом G2. За почти десять лет в клубе выиграл Major и Intel Grand Slam; в Антверпене в 2022 году получил MVP. Трижды входил в годовой топ-20 HLTV.",
    "en": "Håvard Nygaard joined FaZe in January 2016 with the former G2 roster. During nearly a decade with the club he won a Major and Intel Grand Slam, earning the Antwerp 2022 MVP. He made HLTV's annual top 20 three times.",
    "source": "https://www.hltv.org/news/42809/faze-announce-rain-benching"
  },
  "npc_0012": {
    "name": "TaZ",
    "ru": "Виктор Войтас начал профессиональный путь в начале 2000-х и добился успеха в CS 1.6 и CS:GO. Выиграл домашний Major в Катовице с Virtus.pro в 2014 году; в марте 2023-го объявил о завершении игровой карьеры.",
    "en": "Wiktor Wojtas began competing in the early 2000s and achieved success in both CS 1.6 and CS:GO. He won his home Major in Katowice with Virtus.pro in 2014 and announced his retirement from playing in March 2023.",
    "source": "https://www.hltv.org/news/35890/taz-announces-retirement-from-competitive-counter-strike"
  },
  "npc_0331": {
    "name": "Tarik",
    "ru": "Тарик Челик выиграл ELEAGUE Major Boston 2018 в составе Cloud9 и получил MVP. Летом того же года присоединился к бразильскому ядру MIBR, вновь оказавшись в одной команде с бывшим партнёром Stewie2K.",
    "en": "Tarik Celik won ELEAGUE Major Boston 2018 with Cloud9 and earned the MVP medal. That summer he joined MIBR's Brazilian core, reuniting with former teammate Stewie2K.",
    "source": "https://www.hltv.org/news/24266/mibr-confirm-tarik-signing"
  },
  "npc_0008": {
    "name": "FL1T",
    "ru": "Евгений Лебедев присоединился к составу Virtus.pro незадолго до Stockholm Major 2021. В следующем сезоне выиграл IEM Rio Major под тегом Outsiders и претендовал на MVP.",
    "en": "Evgenii Lebedev joined the Virtus.pro roster shortly before the Stockholm Major in 2021. The next season he won IEM Rio Major under the Outsiders name and was an MVP contender.",
    "source": "https://www.hltv.org/news/35071/jame-claims-iem-rio-major-mvp-award"
  },
  "npc_0009": {
    "name": "n0rb3r7",
    "ru": "Давид Данилян выступал за K23, а в мае 2022 года вошёл в обновлённый состав Virtus.pro. Через несколько месяцев стал чемпионом IEM Rio Major вместе с Outsiders.",
    "en": "David Danielyan played for K23 before joining Virtus.pro in May 2022. A few months later he became an IEM Rio Major champion with Outsiders.",
    "source": "https://www.hltv.org/news/35349/kair0n-replaces-n0rb3r7-on-outsiders"
  },
  "npc_0010": {
    "name": "fame",
    "ru": "Пётр Болышев перешёл из K23 в Virtus.pro вместе с n0rb3r7 весной 2022 года. Уже в первый сезон в новом составе выиграл IEM Rio Major под тегом Outsiders.",
    "en": "Petr Bolyshev moved from K23 to Virtus.pro alongside n0rb3r7 in spring 2022. In his first season with the new roster he won IEM Rio Major under the Outsiders name.",
    "source": "https://www.hltv.org/news/35349/kair0n-replaces-n0rb3r7-on-outsiders"
  },
  "npc_0004": {
    "name": "sdy",
    "ru": "Виктор Оруджев — украинский игрок, ранее выступавший за NAVI. В январе 2023 года присоединился к Monte, разделял капитанские обязанности и помог команде выйти в плей-офф Paris Major.",
    "en": "Viktor Orudzhev is a Ukrainian player formerly of NAVI. He joined Monte in January 2023, shared in-game leadership duties and helped the team reach the Paris Major playoffs.",
    "source": "https://www.hltv.org/news/38348/sdy-departs-monte-by-mutual-agreement"
  },
  "npc_0005": {
    "name": "biguzera",
    "ru": "Родриго Биттенкурт — бразильский игрок paiN. В 2025 году вместе с командой победил FURIA в четвертьфинале Austin Major и дошёл до полуфинала турнира.",
    "en": "Rodrigo Bittencourt is a Brazilian paiN player. In 2025 he helped the team beat FURIA in the Austin Major quarterfinals and reach the semifinals.",
    "source": "https://www.hltv.org/news/42014/pain-grind-out-inferno-overtime-decider-to-win-brazilian-derby"
  },
  "npc_0006": {
    "name": "Krimbo",
    "ru": "Карим Мусса прошёл академию BIG и выступал за ALTERNATE aTTaX и cowana. В марте 2022 года стал первым игроком академии BIG, которого на постоянной основе перевели в основной состав.",
    "en": "Karim Moussa came through BIG Academy and played for ALTERNATE aTTaX and cowana. In March 2022 he became the first BIG Academy player permanently promoted to the main roster.",
    "source": "https://www.hltv.org/news/33403/big-promote-krimbo-to-main-squad"
  },
  "npc_0013": {
    "name": "tN1R",
    "ru": "Андрей Татаринович прошёл через FORZE, а в январе 2025 года присоединился к HEROIC. После сезона в международном составе 8 сентября 2025 года подписал контракт с Team Spirit, заняв место zont1x.",
    "en": "Andrey Tatarinovich played for FORZE before joining HEROIC in January 2025. Following a spell with the international roster, he signed for Team Spirit on September 8, 2025, replacing zont1x.",
    "source": "https://www.hltv.org/news/42432/official-spirit-sign-tn1r-to-replace-zont1x"
  },
  "npc_0066": {
    "name": "huNter-",
    "ru": "Неманья Ковач — рифлер, выступавший в международном составе G2 вместе с NiKo и m0NESY. В 2023 году выиграл IEM Cologne, где G2 победила ENCE в финале.",
    "en": "Nemanja Kovač is a rifler who played on G2's international roster alongside NiKo and m0NESY. In 2023 he won IEM Cologne as G2 defeated ENCE in the final.",
    "source": "https://www.hltv.org/news/36832/g2-triumph-over-ence-to-take-iem-cologne-trophy"
  },
  "npc_0078": {
    "name": "HooXi",
    "ru": "Расмус Нильсен — датский капитан, возглавлявший международный состав G2 в 2023 году. Вместе с командой выиграл IEM Cologne, завершив финал против ENCE победой 3:1.",
    "en": "Rasmus Nielsen is a Danish in-game leader who captained G2's international roster in 2023. He won IEM Cologne with the team after a 3–1 final against ENCE.",
    "source": "https://www.hltv.org/news/36832/g2-triumph-over-ence-to-take-iem-cologne-trophy"
  },
  "npc_0068": {
    "name": "SunPayus",
    "ru": "Альваро Гарсия — испанский снайпер, перешедший в ENCE в середине 2022 года. В 2023-м выиграл IEM Dallas, получил MVP турнира и занял шестое место в рейтинге HLTV.",
    "en": "Álvaro García is a Spanish AWPer who joined ENCE in mid-2022. In 2023 he won IEM Dallas, earned its MVP and placed sixth in HLTV's ranking.",
    "source": "https://www.hltv.org/news/37927/top-20-players-of-2023-sunpayus-6"
  },
  "npc_0097": {
    "name": "Maden",
    "ru": "Павле Бошкович присоединился к ENCE в январе 2022 года. Вместе с командой дошёл до полуфинала Antwerp Major и финалов ESL Pro League 15 и IEM Dallas 2022; в 2023-м выиграл IEM Dallas, после чего в декабре покинул клуб.",
    "en": "Pavle Bošković joined ENCE in January 2022. He reached the Antwerp Major semifinals and the ESL Pro League 15 and IEM Dallas 2022 finals, won IEM Dallas 2023 and departed the club that December.",
    "source": "https://www.hltv.org/news/37797/ence-announce-departure-of-sunpayus-maden"
  },
  "npc_0070": {
    "name": "NertZ",
    "ru": "Гай Илуз подписал контракт с Endpoint в конце 2021 года, а в 2023-м получил шанс в ENCE. Помог международному составу выиграть IEM Dallas и впервые вошёл в годовой топ-20 HLTV, заняв четырнадцатое место.",
    "en": "Guy Iluz signed with Endpoint in late 2021 before earning an opportunity with ENCE in 2023. He helped the international roster win IEM Dallas and made his annual HLTV top-20 debut in fourteenth place.",
    "source": "https://www.hltv.org/news/37882/top-20-players-of-2023-nertz-14"
  },
  "npc_0100": {
    "name": "Snappi",
    "ru": "Марко Пфайффер — датский капитан, руководивший международным составом ENCE. В 2023 году выиграл IEM Dallas, где команда победила MOUZ в финале.",
    "en": "Marco Pfeiffer is a Danish in-game leader who captained ENCE's international roster. In 2023 he won IEM Dallas after the team defeated MOUZ in the final.",
    "source": "https://www.hltv.org/news/36418/sunpayus-shines-bright-as-ence-romp-to-iem-dallas-title-over-mouz"
  },
  "npc_0071": {
    "name": "siuhy",
    "ru": "Камиль Шкарадек — польский капитан, руководивший молодым составом MOUZ. В 2024 году привёл его к победе в ESL Pro League Season 19, обыграв Vitality в финале 3:0.",
    "en": "Kamil Szkaradek is a Polish in-game leader who led the young MOUZ roster. In 2024 he won ESL Pro League Season 19 after sweeping Vitality 3–0.",
    "source": "https://www.hltv.org/news/38969/mouz-smother-vitality-to-win-esl-pro-league-s19"
  },
  "npc_0047": {
    "name": "bLitz",
    "ru": "Гаридмагнай Бямбасурэн выступал на Major в Антверпене, Рио и Париже. После перестройки команды в 2023 году привёл The MongolZ к финалу Austin Major 2025.",
    "en": "Garidmagnai Byambasuren competed at the Antwerp, Rio and Paris Majors. After rebuilding the roster in 2023, he led The MongolZ to the Austin Major 2025 final.",
    "source": "https://www.hltv.org/news/43528/top-20-players-of-2025-senzu-13"
  },
  "npc_0050": {
    "name": "Techno",
    "ru": "Содбаяр Мунхболд прошёл с монгольским составом несколько Major и в 2025 году дошёл до финала в Остине. В августе вместе с The MongolZ выиграл Esports World Cup и получил свою первую медаль MVP HLTV, завершив турнир с рейтингом 1,39.",
    "en": "Sodbayar Munkhbold competed at several Majors with the Mongolian roster and reached the Austin final in 2025. That August he won the Esports World Cup with The MongolZ and earned his first HLTV MVP medal with a 1.39 event rating.",
    "source": "https://www.hltv.org/news/42532/techno-earns-career-first-mvp-at-ewc-2025"
  },
  "npc_0046": {
    "name": "910",
    "ru": "Усухбаяр Банзрагч присоединился к обновлённому монгольскому составу в 2023 году. В 2025 году вместе с The MongolZ дошёл до финала Austin Major.",
    "en": "Usukhbayar Banzragch joined the rebuilt Mongolian roster in 2023. In 2025 he reached the Austin Major final with The MongolZ.",
    "source": "https://www.hltv.org/news/43528/top-20-players-of-2025-senzu-13"
  },
  "npc_0049": {
    "name": "mzinho",
    "ru": "Аюш Батболд вошёл в молодой состав The MongolZ в 2023 году. В 2025-м вместе с командой сыграл в финале Austin Major, одном из главных достижений монгольской сцены.",
    "en": "Ayush Batbold joined The MongolZ's young roster in 2023. In 2025 he played in the Austin Major final, a landmark achievement for Mongolian Counter-Strike.",
    "source": "https://www.hltv.org/news/43528/top-20-players-of-2025-senzu-13"
  },
  "npc_0048": {
    "name": "controlez",
    "ru": "Монгольский игрок, которого The MongolZ привлекла к составу на Budapest Major 2025. Это произошло после сезона, в котором команда дошла до финала Austin Major и выиграла Esports World Cup.",
    "en": "A Mongolian player who was brought into The MongolZ for the Budapest Major 2025. The call-up followed a season in which the team reached the Austin Major final and won the Esports World Cup.",
    "source": "https://www.hltv.org/news/43072/the-mongolz-to-play-budapest-major-with-controlez"
  },
  "npc_0052": {
    "name": "MAJ3R",
    "ru": "Энгин Кюпели — капитан турецкого Counter-Strike, выступавший за Eternal Fire. В 2024 году сыграл в финале CCT Global Finals против Liquid вместе с XANTARES, woxic и Wicadia.",
    "en": "Engin Küpeli is a Turkish Counter-Strike captain who represented Eternal Fire. In 2024 he played the CCT Global Finals decider against Liquid alongside XANTARES, woxic and Wicadia.",
    "source": "https://www.hltv.org/matches/2372096/liquid-vs-eternal-fire-cct-global-finals-2024"
  },
  "npc_0054": {
    "name": "woxic",
    "ru": "Озгюр Экэр — турецкий снайпер, выступавший за Eternal Fire. В 2024 году играл в финале CCT Global Finals против Liquid в составе турецкой пятёрки.",
    "en": "Özgür Eker is a Turkish AWPer who represented Eternal Fire. In 2024 he played the CCT Global Finals decider against Liquid with the Turkish roster.",
    "source": "https://www.hltv.org/matches/2372096/liquid-vs-eternal-fire-cct-global-finals-2024"
  },
  "npc_0053": {
    "name": "Wicadia",
    "ru": "Али Хайдар Ялчын — молодой турецкий рифлер Eternal Fire. В 2024 году сыграл в финале CCT Global Finals против Liquid вместе с опытными соотечественниками.",
    "en": "Ali Haydar Yalçın is a young Turkish rifler who represented Eternal Fire. In 2024 he played the CCT Global Finals decider against Liquid alongside experienced compatriots.",
    "source": "https://www.hltv.org/matches/2372096/liquid-vs-eternal-fire-cct-global-finals-2024"
  },
  "npc_0335": {
    "name": "HObbit",
    "ru": "Абай Хасенов — казахстанский рифлер, который перешёл из Tengri в Gambit на правах аренды в 2016 году. С Gambit выиграл PGL Major Krakow 2017, после чего клуб выкупил его контракт.",
    "en": "Abay Khassenov is a Kazakh rifler who joined Gambit on loan from Tengri in 2016. He won PGL Major Krakow 2017 with Gambit before the club bought out his contract.",
    "source": "https://www.hltv.org/news/21183/gambit-buy-out-hobbit-for-100000"
  },
  "npc_0310": {
    "name": "FalleN",
    "ru": "Габриэл Толедо — бразильский снайпер и капитан, ставший одним из лидеров возвращения Бразилии на вершину CS:GO. В 2016 году выиграл два Major подряд под тегами Luminosity и SK Gaming.",
    "en": "Gabriel Toledo is a Brazilian AWPer and captain who helped bring Brazil back to the top of CS:GO. In 2016 he won consecutive Majors with Luminosity and SK Gaming.",
    "source": "https://www.hltv.org/news/19655/top-20-players-of-2016-fallen-2"
  },
  "npc_0449": {
    "name": "electroNic",
    "ru": "Денис Шарипов — профессиональный рифлер, проявивший себя в составе NAVI. В 2021 году получил девять наград EVP и занял седьмое место в рейтинге HLTV, отличившись на Major и IEM Cologne.",
    "en": "Denis Sharipov is a professional rifler who made his mark with NAVI. In 2021 he earned nine EVP awards and finished seventh in HLTV's ranking, with strong performances at the Major and IEM Cologne.",
    "source": "https://www.hltv.org/news/33121/top-20-players-of-2021-electronic-7"
  },
  "npc_900014": {
    "name": "OverDrive",
    "ru": "Алексей Бирюков — скаут и автор материалов о Counter-Strike. Участвовал в подборе игроков для академии Spirit и в интервью HLTV рассказывал о поиске талантов и работе с молодыми игроками.",
    "en": "Aleksei Birukov is a Counter-Strike scout and commentator on the scene. He helped select players for Spirit's academy and discussed talent scouting and youth development in an HLTV interview.",
    "source": "https://www.hltv.org/news/41043/overdrive-interview-scouting-leaks-donk-and-kyousuke"
  },
  "npc_0069": {
    "name": "NAF",
    "ru": "Кит Маркович вернулся из Renegades в Team Liquid после Boston Major 2018. Уже в 2018 году занял шестое место в рейтинге HLTV, а в 2019-м выиграл Intel Grand Slam и завершил сезон седьмым.",
    "en": "Keith Markovic returned to Team Liquid from Renegades after the Boston Major 2018. He placed sixth in HLTV's annual ranking that year, won the Intel Grand Slam in 2019 and finished that season seventh.",
    "source": "https://www.hltv.org/news/28837/top-20-players-of-2019-naf-7"
  },
  "npc_0148": {
    "name": "nitr0",
    "ru": "Николас Каннелла выступал за Team Liquid и выиграл с ней Intel Grand Slam Season 2 в 2019 году. После перерыва в CS:GO вернулся в состав Liquid в 2022-м.",
    "en": "Nicholas Cannella played for Team Liquid and won Intel Grand Slam Season 2 in 2019. After a break from CS:GO he returned to Liquid in 2022.",
    "source": "https://www.hltv.org/news/33046/nitr0-makes-csgo-return-with-liquid"
  },
  "npc_0247": {
    "name": "Qikert",
    "ru": "Алексей Голубев был одним из опытных игроков состава Outsiders перед IEM Rio Major 2022. В ноябре того года выиграл Major вместе с Jame, FL1T, fame и n0rb3r7.",
    "en": "Aleksei Golubev was an experienced member of Outsiders heading into IEM Rio Major 2022. In November he won the Major alongside Jame, FL1T, fame and n0rb3r7.",
    "source": "https://www.hltv.org/news/35084/valve-release-iem-rio-major-champions-stickers-announce-new-rmr-invite-system"
  },
  "npc_0302": {
    "name": "f0rest",
    "ru": "Патрик Линдберг выступал за fnatic и SK Gaming в CS 1.6, а в CS:GO стал частью знаменитого состава Ninjas in Pyjamas с серией 87 побед на картах подряд. В 2014 году выиграл Major в Кёльне; позднее вошёл в первый класс Зала славы HLTV.",
    "en": "Patrik Lindberg played for fnatic and SK Gaming in CS 1.6 before joining the legendary Ninjas in Pyjamas roster that won 87 consecutive maps in CS:GO. He won the 2014 Cologne Major and was later selected for HLTV's inaugural Hall of Fame class.",
    "source": "https://www.hltv.org/news/40458/f0rest-get-right-heaton-and-potti-to-be-inducted-into-hall-of-fame"
  },
  "npc_0303": {
    "name": "GeT_RiGhT",
    "ru": "Кристофер Олесунд прошёл путь от шведской сцены CS 1.6 до доминирования в CS:GO вместе с NiP. Выиграл Major в Кёльне в 2014 году, десять медалей MVP HLTV за карьеру и дважды становился лучшим игроком года — в 2013 и 2014 годах.",
    "en": "Christopher Alesund went from Sweden's CS 1.6 scene to dominating CS:GO with NiP. He won the 2014 Cologne Major, earned ten career HLTV MVP medals and topped the annual player ranking in 2013 and 2014.",
    "source": "https://www.hltv.org/news/40458/f0rest-get-right-heaton-and-potti-to-be-inducted-into-hall-of-fame"
  },
  "npc_0304": {
    "name": "HeatoN",
    "ru": "Эмиль Кристенсен — один из первых мировых звёзд Counter-Strike. Выступая за NiP и SK Gaming в начале 2000-х, выиграл девять турниров CPL и золото WCG; завершил игровую карьеру в 2007 году.",
    "en": "Emil Christensen was one of Counter-Strike's earliest international stars. Playing for NiP and SK Gaming in the early 2000s, he won nine CPL titles and WCG gold before retiring from competition in 2007.",
    "source": "https://www.hltv.org/news/40458/f0rest-get-right-heaton-and-potti-to-be-inducted-into-hall-of-fame"
  },
  "npc_0306": {
    "name": "Potti",
    "ru": "Томми Ингемарссон основал Ninjas in Pyjamas в 2001 году и вместе с HeatoN помог шведскому Counter-Strike стать мировой силой. За карьеру выиграл девять титулов CPL и золото WCG, завершив выступления в 2006 году.",
    "en": "Tommy Ingemarsson founded Ninjas in Pyjamas in 2001 and helped establish Sweden as a Counter-Strike powerhouse alongside HeatoN. He won nine CPL titles and WCG gold before retiring in 2006.",
    "source": "https://www.hltv.org/news/40458/f0rest-get-right-heaton-and-potti-to-be-inducted-into-hall-of-fame"
  },
  "npc_0305": {
    "name": "SpawN",
    "ru": "Шведский ветеран CS 1.6, известный индивидуальной механикой и выступлениями за SK Gaming и Ninjas in Pyjamas. В начале 2000-х играл вместе с HeatoN и Potti; в 2026 году был номинирован в Зал славы HLTV.",
    "en": "A Swedish CS 1.6 veteran renowned for his mechanics and spells with SK Gaming and Ninjas in Pyjamas. He played alongside HeatoN and Potti in the early 2000s and was nominated for HLTV's Hall of Fame in 2026.",
    "source": "https://www.hltv.org/news/45912/hall-of-fame-unveiling-the-10-nominees-of-2026"
  },
  "npc_0307": {
    "name": "markeloff",
    "ru": "Егор Маркелов — снайпер золотого состава NAVI эпохи CS 1.6. В 2010 году выиграл IEM IV World Championship, ESWC и WCG; по итогам того сезона HLTV поставил его на первое место мирового рейтинга.",
    "en": "Yegor Markelov was the AWPer of NAVI's golden CS 1.6 roster. He won the IEM IV World Championship, ESWC and WCG in 2010 and was ranked the best player of that year by HLTV.",
    "source": "https://www.hltv.org/news/6001/top-20-players-of-2010-markeloff-1"
  },
  "npc_0308": {
    "name": "Edward",
    "ru": "Иоанн Сухарев входил в состав NAVI, который в 2010 году одержал семь турнирных побед, в том числе на IEM IV World Championship, ESWC и WCG. В индивидуальном рейтинге HLTV за этот сезон занял пятое место.",
    "en": "Ioann Sukhariev was part of the NAVI roster that won seven events in 2010, including the IEM IV World Championship, ESWC and WCG. He finished fifth in HLTV's individual ranking that season.",
    "source": "https://www.hltv.org/news/5961/top-20-players-of-2010-edward-5"
  },
  "npc_0309": {
    "name": "Zeus",
    "ru": "Даниил Тесленко — украинский капитан, добившийся успеха в двух поколениях Counter-Strike. После перехода из NAVI в Gambit выиграл PGL Major Krakow 2017, а в августе того же года вернулся в NAVI.",
    "en": "Danylo Teslenko is a Ukrainian captain who succeeded across two generations of Counter-Strike. After moving from NAVI to Gambit, he won PGL Major Krakow 2017 and returned to NAVI that August.",
    "source": "https://www.hltv.org/news/21208/natus-vincere-bring-in-zeus-and-kane-seized-returns"
  },
  "npc_0311": {
    "name": "Dosia",
    "ru": "Михаил Столяров выступал на международной сцене CS:GO, в том числе в составе Astana Dragons. Главный титул его карьеры — победа с Gambit на PGL Major Krakow 2017.",
    "en": "Mihail Stolyarov competed internationally in CS:GO, including with Astana Dragons. His career-defining title came with Gambit at PGL Major Krakow 2017.",
    "source": "https://www.hltv.org/player/735/dosia"
  },
  "npc_0312": {
    "name": "GuardiaN",
    "ru": "Ладислав Ковач — словацкий снайпер, проведший на соревновательной сцене почти двадцать лет. Шесть раз попадал в годовой топ-20 HLTV, достиг второго места в 2015 году и объявил о завершении карьеры в 2025-м.",
    "en": "Ladislav Kovács is a Slovak AWPer whose competitive career spanned nearly twenty years. He made HLTV's annual top 20 six times, peaked at second in 2015 and announced his retirement in 2025.",
    "source": "https://www.hltv.org/news/41120/guardian-announces-retirement-it-was-time-to-focus-on-something-else-in-life"
  },
  "npc_0313": {
    "name": "kennyS",
    "ru": "Кенни Шраб — французский снайпер, ставший чемпионом и MVP DreamHack Open Cluj-Napoca 2015 в составе EnVyUs. В 2017 году вошёл в звёздный состав G2, а в 2023-м объявил о завершении выступлений.",
    "en": "Kenny Schrub is a French AWPer who won DreamHack Open Cluj-Napoca 2015 and its MVP with EnVyUs. He joined G2's French superteam in 2017 and announced his competitive retirement in 2023.",
    "source": "https://www.hltv.org/news/36334/kennys-announces-retirement-from-competition"
  },
  "npc_0314": {
    "name": "shox",
    "ru": "Ришар Папийон выступал за ведущие французские составы, включая Titan и LDLC. В 2014 году выиграл DreamHack Winter Major с LDLC, а в 2016-м занял шестое место в рейтинге HLTV.",
    "en": "Richard Papillon played for leading French rosters including Titan and LDLC. He won the 2014 DreamHack Winter Major with LDLC and finished sixth in HLTV's 2016 ranking.",
    "source": "https://www.hltv.org/news/19636/top-20-players-of-2016-shox-6"
  },
  "npc_0315": {
    "name": "flusha",
    "ru": "Робин Рённквист выиграл первый Major по CS:GO — DreamHack Winter 2013 — в составе fnatic, а затем ещё два Major в 2015 году. За карьеру завоевал 22 LAN-трофея и завершил профессиональные выступления в 2023-м.",
    "en": "Robin Rönnquist won CS:GO's inaugural Major at DreamHack Winter 2013 with fnatic, followed by two more Majors in 2015. He collected 22 LAN titles before retiring from professional competition in 2023.",
    "source": "https://www.hltv.org/news/36876/flusha-retires-from-competitive-counter-strike"
  },
  "npc_0316": {
    "name": "olofmeister",
    "ru": "Улоф Кайбьер пришёл во fnatic из LGB в 2014 году. Вместе с командой выиграл Major в Катовице и Кёльне в 2015-м; в том же году HLTV признал его лучшим игроком мира.",
    "en": "Olof Kajbjer joined fnatic from LGB in 2014. He won the Katowice and Cologne Majors in 2015 with the team and was named HLTV's best player of that year.",
    "source": "https://www.hltv.org/news/34394/csgo10-the-year-of-black-and-orange-domination-2015"
  },
  "npc_0317": {
    "name": "Xyp9x",
    "ru": "Андреас Хёйслет был частью ядра Astralis с момента основания клуба. Выиграл четыре Major и множество других LAN-турниров, а в 2024 году покинул организацию после восьми лет сотрудничества.",
    "en": "Andreas Højsleth was part of Astralis' core from the organization's founding. He won four Majors and numerous other LAN tournaments, departing in 2024 after eight years with the club.",
    "source": "https://www.hltv.org/news/38465/xyp9x-departs-astralis"
  },
  "npc_0318": {
    "name": "pashaBiceps",
    "ru": "Ярослав Яжомбковский — участник легендарного польского состава Virtus.pro, выигравшего EMS One Katowice 2014. В том же сезоне занял третье место в индивидуальном рейтинге HLTV.",
    "en": "Jarosław Jarząbkowski was a member of the legendary Polish Virtus.pro roster that won EMS One Katowice 2014. He finished third in HLTV's individual ranking that season.",
    "source": "https://www.hltv.org/news/14001/top-20-players-of-2014-pasha-3"
  },
  "npc_0319": {
    "name": "ScreaM",
    "ru": "Адиль «ScreaM» Бенрильтом — бельгийский рифлер, известный исключительной точностью стрельбы и фирменными хедшотами. В 2013 году занял 7-е место, а в 2016-м — 9-е место в рейтинге HLTV Top 20. Стал MVP ECS Season 1 Finals 2016; на турнире показал рейтинг 1.34, а за весь 2016 год делал 0.50 хедшота за раунд и завершал хедшотом 65% убийств. В ESPORTS CAREER SIMULATOR его альтернативная игровая версия возвращается молодым игроком в прайме.",
    "en": "Adil “ScreaM” Benrlitom is a Belgian rifler renowned for exceptional precision and signature headshots. He placed 7th in the 2013 and 9th in the 2016 HLTV Top 20. He was MVP of ECS Season 1 Finals 2016 with a 1.35 rating and 69.8% headshots at the event. ESPORTS CAREER SIMULATOR presents an alternate, young prime-era version of the player.",
    "source": "https://www.hltv.org/news/19610/top-20-players-of-2016-scream-9"
  },
  "npc_0320": {
    "name": "dupreeh",
    "ru": "Петер Расмуссен — датский рифлер, выигравший четыре Major с Astralis и пятый с Vitality. В 2018 году стал пятым игроком мира по HLTV, а в 2025-м объявил об уходе из профессиональной игры, имея 32 турнирных титула.",
    "en": "Peter Rasmussen is a Danish rifler who won four Majors with Astralis and a fifth with Vitality. He placed fifth in HLTV's 2018 ranking and announced his retirement in 2025 with 32 tournament titles.",
    "source": "https://www.hltv.org/news/42034/dupreeh-announces-retirement-from-competition"
  },
  "npc_0321": {
    "name": "Hiko",
    "ru": "Спенсер Мартин выступал за Cloud9 и Team Liquid. С Liquid дошёл до полуфинала MLG Columbus Major и финала ESL One Cologne 2016; в 2020 году завершил карьеру в Counter-Strike.",
    "en": "Spencer Martin played for Cloud9 and Team Liquid. With Liquid he reached the MLG Columbus Major semifinals and the ESL One Cologne 2016 final, retiring from Counter-Strike in 2020.",
    "source": "https://www.hltv.org/news/29757/hiko-announces-retirement-from-counter-strike"
  },
  "npc_0328": {
    "name": "n0thing",
    "ru": "Джордан Гилберт — американский ветеран Counter-Strike, выступавший за Cloud9 в эпоху CS:GO. В 2016 году помог команде выиграть финалы ESL Pro League Season 4, победив SK Gaming.",
    "en": "Jordan Gilbert is an American Counter-Strike veteran who represented Cloud9 in CS:GO. In 2016 he helped the team win the ESL Pro League Season 4 Finals against SK Gaming.",
    "source": "https://www.hltv.org/player/203/n0thing"
  },
  "npc_0329": {
    "name": "stewie2k",
    "ru": "Джейк Ип — американский игрок, выигравший ELEAGUE Major Boston 2018 с Cloud9. Позже завоевал Intel Grand Slam с Liquid; к моменту ухода из соревновательного CS в 2022 году имел 12 LAN-титулов и два MVP.",
    "en": "Jake Yip is an American player who won ELEAGUE Major Boston 2018 with Cloud9. He later won the Intel Grand Slam with Liquid; by his competitive departure in 2022, he had twelve LAN titles and two MVP medals.",
    "source": "https://www.hltv.org/news/34312/stewie2k-leaving-competitive-cs"
  },
  "npc_0147": {
    "name": "JW",
    "ru": "Йеспер Векселль — шведский снайпер, выигравший первый Major по CS:GO с fnatic в 2013 году. В 2015 году вместе с командой победил ещё на двух Major — в Катовице и Кёльне.",
    "en": "Jesper Wecksell is a Swedish AWPer who won CS:GO's first Major with fnatic in 2013. In 2015 he won two more Majors with the team, at Katowice and Cologne.",
    "source": "https://www.hltv.org/news/37163/all-csgo-major-winners-in-photographs"
  },
  "npc_0925": {
    "name": "KRIMZ",
    "ru": "Фредди Юханссон пришёл во fnatic из LGB в 2014 году. В паре с olofmeister стал частью команды, выигравшей два Major подряд в 2015-м, а в 2019 году вновь вошёл в топ-20 HLTV.",
    "en": "Freddy Johansson moved from LGB to fnatic in 2014. Alongside olofmeister he formed part of the roster that won consecutive Majors in 2015, and returned to HLTV's top 20 in 2019.",
    "source": "https://www.hltv.org/news/28764/top-20-players-of-2019-krimz-17"
  },
  "npc_0779": {
    "name": "coldzera",
    "ru": "Марсело Давид — бразильский рифлер, ставший двукратным чемпионом Major в 2016 году. Получил MVP обоих турниров и возглавлял рейтинг HLTV два сезона подряд, в 2016 и 2017 годах.",
    "en": "Marcelo David is a Brazilian rifler who won two Majors in 2016 and earned the MVP at both events. He topped HLTV's annual ranking in consecutive seasons, 2016 and 2017.",
    "source": "https://www.hltv.org/news/22516/top-20-players-of-2017-coldzera-1"
  },
  "npc_0817": {
    "name": "karrigan",
    "ru": "Финн Андерсен — датский капитан, долго добивавшийся первого Major. В 2022 году привёл международный состав FaZe к победе над NAVI в финале PGL Major Antwerp, впервые завоевав главный титул Valve.",
    "en": "Finn Andersen is a Danish captain who pursued a Major title for years. In 2022 he led FaZe's international roster to victory over NAVI in the PGL Major Antwerp final, claiming his first Valve Major.",
    "source": "https://www.hltv.org/news/33882/faze-defeat-navi-2-0-to-win-pgl-major-antwerp"
  },
  "npc_0961": {
    "name": "Snax",
    "ru": "Януш Погожельский начал путь в польских командах ещё в 2010 году. В 2014-м выиграл домашний Major в Катовице с Virtus.pro и два сезона подряд, в 2014 и 2015 годах, занимал четвёртое место в рейтинге HLTV.",
    "en": "Janusz Pogorzelski began competing in Polish rosters in 2010. He won the 2014 Katowice Major with Virtus.pro and finished fourth in HLTV's annual ranking in both 2014 and 2015.",
    "source": "https://www.hltv.org/news/16833/top-20-players-of-2015-snax-4"
  },
  "npc_0152": {
    "name": "jks",
    "ru": "Джастин Сэвидж — австралийский рифлер, выигравший IEM Katowice 2022 в качестве замены в FaZe. Через год повторил успех уже в составе G2, став первым игроком, победившим на этом турнире два года подряд с разными командами.",
    "en": "Justin Savage is an Australian rifler who won IEM Katowice 2022 as a FaZe stand-in. He repeated the achievement with G2 in 2023, becoming the first player to win consecutive editions of the event with different teams.",
    "source": "https://www.hltv.org/news/35593/g2-lift-iem-katowice-trophy-undefeated"
  },
  "npc_0141": {
    "name": "blameF",
    "ru": "Беньямин Бремер выступал за Complexity, с которой выиграл BLAST Spring Finals 2020. Высокая индивидуальная стабильность принесла ему шестое место в рейтинге HLTV за 2020 год и тринадцатое за 2021-й.",
    "en": "Benjamin Bremer represented Complexity, winning the BLAST Spring Finals in 2020. His individual consistency earned him sixth place in HLTV's 2020 ranking and thirteenth in 2021.",
    "source": "https://www.hltv.org/news/33088/top-20-players-of-2021-blamef-13"
  },
  "npc_0673": {
    "name": "Ax1Le",
    "ru": "Сергей Рыхторов стал заметен в молодом составе Gambit, с которым дошёл до полуфинала Stockholm Major 2021. В 2022 году выиграл IEM Dallas с Cloud9, получил MVP турнира и занял четвёртое место в рейтинге HLTV.",
    "en": "Sergey Rykhtorov rose to prominence with Gambit's young roster, reaching the Stockholm Major semifinals in 2021. In 2022 he won IEM Dallas with Cloud9, earned its MVP and finished fourth in HLTV's ranking.",
    "source": "https://www.hltv.org/news/35371/top-20-players-of-2022-ax1le-4"
  },
  "npc_0057": {
    "name": "headtr1ck",
    "ru": "Даниил Валитов развивался в системе NAVI Junior. В январе 2023 года перешёл из украинской академии в основной состав шведского клуба Ninjas in Pyjamas, получив возможность выступать на международных турнирах.",
    "en": "Daniil Valitov developed in the NAVI Junior system. In January 2023 he moved from the Ukrainian academy to the main roster of Sweden's Ninjas in Pyjamas, gaining an opportunity to compete internationally.",
    "source": "https://www.hltv.org/news/35352/official-headtr1ck-joins-nip"
  },
  "npc_0125": {
    "name": "Boombl4",
    "ru": "Кирилл Михайлов провёл почти три года в NAVI, где выполнял капитанские обязанности. В 2021 году вместе с командой выиграл PGL Major Stockholm и третий сезон Intel Grand Slam; в мае 2022 года был выведен из основного состава.",
    "en": "Kirill Mikhailov spent almost three years with NAVI as its in-game leader. In 2021 he won PGL Major Stockholm and the third Intel Grand Slam with the team, leaving the active roster in May 2022.",
    "source": "https://www.hltv.org/news/33916/navi-remove-boombl4-from-active-roster"
  },
  "npc_0996": {
    "name": "chopper",
    "ru": "Леонид Вишняков присоединился к Spirit в 2019 году и стал капитаном состава, выигравшего IEM Katowice и Shanghai Major в 2024-м, а также IEM Cologne 2025. В 2026 году объявил о завершении игровой карьеры.",
    "en": "Leonid Vishnyakov joined Spirit in 2019 and captained the roster that won IEM Katowice and the Shanghai Major in 2024, as well as IEM Cologne 2025. He announced his retirement from playing in 2026.",
    "source": "https://www.hltv.org/news/45925/chopper-announces-retirement"
  },
  "npc_0014": {
    "name": "zweih",
    "ru": "Иван Гогин проявил себя в составе Nemiga, где провёл около года и стал одним из перспективных игроков русскоязычной сцены. Летом 2025 года перешёл в Team Spirit.",
    "en": "Ivan Gogin made his name with Nemiga, spending about a year there and emerging as a promising player on the Russian-speaking scene. He joined Team Spirit in summer 2025.",
    "source": "https://www.hltv.org/news/42123/official-spirit-sign-zweih"
  },
  "npc_0016": {
    "name": "makazze",
    "ru": "Прошёл международную академию NAVI Junior: после перестройки состава в 2024 году некоторое время находился в запасе, затем вернулся в основу. В 2025-м дебютировал за NAVI на IEM Cologne.",
    "en": "He came through the international NAVI Junior academy, spending time as a substitute after the 2024 roster overhaul before reclaiming a starting spot. In 2025 he made his NAVI debut at IEM Cologne.",
    "source": "https://www.hltv.org/news/42151/who-is-makazze-navis-new-rising-star"
  },
  "npc_0998": {
    "name": "kyousuke",
    "ru": "Молодой игрок, который привлёк внимание профессиональной сцены выступлениями за Spirit Academy. После примерно года в академии летом 2025 года подписал контракт с Falcons.",
    "en": "A young player who attracted professional attention with his performances for Spirit Academy. After roughly a year in the academy, he signed with Falcons in summer 2025.",
    "source": "https://www.hltv.org/news/42042/falcons-sign-kyousuke"
  },
  "npc_0534": {
    "name": "REZ",
    "ru": "Фредрик Стернер перешёл в Ninjas in Pyjamas в 2017 году и уже в дебютном сезоне получил MVP победного IEM Oakland. После длительного периода в NiP в январе 2025 года продолжил карьеру в GamerLegion.",
    "en": "Fredrik Sterner joined Ninjas in Pyjamas in 2017 and earned the MVP of its IEM Oakland victory that year. After a long spell with NiP, he continued his career with GamerLegion in January 2025.",
    "source": "https://www.hltv.org/news/40716/rez-joins-gamerlegion"
  },
  "npc_0045": {
    "name": "jcobbb",
    "ru": "Якуб Петрушевский начал появляться на HLTV в 2022 году в составе yologang420, а в 2023-м перешёл в 9INE. В августе 2025 года подписал контракт с FaZe после выступлений за Betclic.",
    "en": "Jakub Pietruszewski first appeared on HLTV in 2022 with yologang420 and joined 9INE in 2023. In August 2025 he signed with FaZe after playing for Betclic.",
    "source": "https://www.hltv.org/news/42512/faze-sign-jcobbb"
  },
  "npc_0051": {
    "name": "jottAAA",
    "ru": "Самет Кёклю развивался в Eternal Fire Academy, затем провёл сезон в аренде в Sangal, где помог команде выиграть два титула ESL Challenger. В начале 2025 года дебютировал за основной состав Eternal Fire.",
    "en": "Samet Köklü developed in Eternal Fire Academy before spending a season on loan at Sangal, helping the team win two ESL Challenger titles. He made his senior Eternal Fire debut in early 2025.",
    "source": "https://www.hltv.org/news/40832/jottaaa-xantares-is-killing-everyone-brother"
  },
  "npc_0055": {
    "name": "alex666",
    "ru": "Алексей Ярмощук выступал в украинском составе B8 в отборочном цикле Austin Major 2025. Вместе с npl и молодыми партнёрами помог команде впервые пробиться на главную сцену Counter-Strike.",
    "en": "Alexey Yarmoshchuk played for the Ukrainian B8 roster during the Austin Major 2025 qualifying cycle. Alongside npl and his young teammates, he helped the team reach its first Major.",
    "source": "https://www.hltv.org/news/41825/headtr1ck-on-npl-i-feel-that-he-became-a-better-leader-and-hes-also-playing-better-individually"
  },
  "npc_0056": {
    "name": "esenthial",
    "ru": "Дмитрий Цвир выступал за B8 вместе с npl и headtr1ck. В апреле 2025 года сыграл в европейской квалификации Austin Major, по итогам которой украинский клуб получил возможность дебютировать на Major.",
    "en": "Dmytro Tsvir played for B8 alongside npl and headtr1ck. In April 2025 he competed in the European Austin Major qualifier, which gave the Ukrainian club its opportunity to debut at a Major.",
    "source": "https://www.hltv.org/matches/2381598/9-pandas-vs-b8-blasttv-austin-major-2025-europe-regional-qualifier"
  },
  "npc_0058": {
    "name": "kensizor",
    "ru": "Артём Капран вошёл в состав B8 в конце 2024 года. В 2025-м участвовал в европейской квалификации к Austin Major вместе с npl, headtr1ck и esenthial.",
    "en": "Artem Kapran joined B8 at the end of 2024. In 2025 he played in the European Austin Major qualifier alongside npl, headtr1ck and esenthial.",
    "source": "https://www.hltv.org/news/41825/headtr1ck-on-npl-i-feel-that-he-became-a-better-leader-and-hes-also-playing-better-individually"
  },
  "npc_0059": {
    "name": "npl",
    "ru": "Андрей Кухарский начал выступать за основной состав NAVI в 2023 году, а летом перешёл в B8 на правах аренды. Став капитаном, помог команде войти в мировой топ-20 к концу 2024 года; в 2025-м трансфер стал постоянным.",
    "en": "Andrii Kukharskyi earned a starting spot with NAVI in 2023 before joining B8 on loan that summer. As captain he helped B8 reach the world top 20 by the end of 2024; his transfer became permanent in 2025.",
    "source": "https://www.hltv.org/news/42388/npls-transfer-to-b8-becomes-permanent"
  },
  "npc_0060": {
    "name": "dumau",
    "ru": "Эдуардо Волкмер выступал в бразильском составе Legacy, который осенью 2025 года выиграл первый международный LAN-трофей клуба. В решающей серии CS Asia Championships против 3DMAX вместе с latto отличился на пятой карте Ancient.",
    "en": "Eduardo Wolkmer represented Legacy's Brazilian roster when it won its first international LAN trophy in autumn 2025. Alongside latto he stood out on the deciding Ancient map against 3DMAX at the CS Asia Championships.",
    "source": "https://www.hltv.org/news/42980/legacy-claim-first-international-trophy-at-cac"
  },
  "npc_0061": {
    "name": "latto",
    "ru": "Бруно Ребелатто добился первого индивидуального MVP на CS Asia Championships 2025. Его команда Legacy победила 3DMAX в пяти картах финала в Шанхае, завоевав первый международный LAN-титул организации.",
    "en": "Bruno Rebelatto earned his first career MVP at the CS Asia Championships 2025. Legacy defeated 3DMAX in a five-map final in Shanghai to secure the organization's first international LAN title.",
    "source": "https://www.hltv.org/news/42981/latto-earns-career-first-mvp-at-cac-2025"
  },
  "npc_0062": {
    "name": "lux",
    "ru": "Лукас Менегини ранее выступал за paiN, а затем стал капитаном Legacy. Осенью 2025 года привёл бразильский состав к победе на CS Asia Championships, где команда впервые в истории клуба выиграла международный LAN-турнир.",
    "en": "Lucas Meneghini previously played for paiN before captaining Legacy. In autumn 2025 he led the Brazilian roster to the CS Asia Championships title, the organization's first international LAN victory.",
    "source": "https://www.hltv.org/news/42980/legacy-claim-first-international-trophy-at-cac"
  },
  "npc_0063": {
    "name": "n1ssim",
    "ru": "Винисиус Перейра выступал за paiN, затем продолжил карьеру в Legacy. В 2025 году вместе с новой командой выиграл CS Asia Championships и вошёл в число заметных игроков турнира с рейтингом 1.12.",
    "en": "Vinicius Pereira played for paiN before continuing his career with Legacy. In 2025 he won the CS Asia Championships with his new team, recording a 1.12 event rating.",
    "source": "https://www.hltv.org/events/8027/cs-asia-championships-2025"
  },
  "npc_0064": {
    "name": "saadzin",
    "ru": "Гильерме Пашеку представлял Legacy на CS Asia Championships 2025. Помог бразильской команде пройти HEROIC в полуфинале, где показал рейтинг 1.50 на карте, а затем завоевать титул турнира.",
    "en": "Guilherme Pacheco represented Legacy at the CS Asia Championships 2025. He helped the Brazilian team overcome HEROIC in the semifinal, posting a 1.50 map rating, before winning the tournament.",
    "source": "https://www.hltv.org/matches/2386846/heroic-vs-legacy-cs-asia-championships-2025"
  },
  "npc_0065": {
    "name": "HeavyGod",
    "ru": "Никита Мартыненко перешёл из Cloud9 в G2 в начале 2025 года, заняв место ушедшего NiKo. Осенью того же года выиграл BLAST Open London и получил MVP после победы над Vitality в финале.",
    "en": "Nikita Martynenko moved from Cloud9 to G2 at the beginning of 2025, filling the spot vacated by NiKo. That autumn he won BLAST Open London and earned its MVP after defeating Vitality in the final.",
    "source": "https://www.hltv.org/news/44774/heavygod-signs-multi-year-extension-with-g2"
  },
  "npc_0067": {
    "name": "MATYS",
    "ru": "Словацкий рифлер вошёл в международный состав G2 летом 2025 года в ходе перестройки команды. Вместе с ним клуб объявил о подписании снайпера SunPayus и тренера sAw.",
    "en": "The Slovak rifler joined G2's international roster in summer 2025 during a team rebuild. The club announced his arrival alongside AWPer SunPayus and coach sAw.",
    "source": "https://www.hltv.org/news/42225/official-g2-announce-addition-of-matys-sunpayus-saw"
  },
  "npc_0072": {
    "name": "ultimate",
    "ru": "Роланд Томковяк выступал за польскую Illuminar, откуда в июле 2024 года перешёл в Team Liquid на роль снайпера. На международной сцене привлёк внимание агрессивной манерой игры с AWP.",
    "en": "Roland Tomkowiak played for Poland's Illuminar before joining Team Liquid as its AWPer in July 2024. His aggressive AWPing style initially drew attention on the international stage.",
    "source": "https://www.hltv.org/news/45273/betclic-announce-ultimate-signing"
  },
  "npc_0073": {
    "name": "bodyy",
    "ru": "Александр Пианаро после выступлений за fnatic вернулся на французскую сцену, подписав контракт с 3DMAX в феврале 2025 года. Воссоединился с бывшими партнёрами по DBL PONEY и стал дополнительным голосом в системе капитана Maka.",
    "en": "Alexandre Pianaro returned to the French scene after playing for fnatic, signing with 3DMAX in February 2025. He reunited with former DBL PONEY teammates and took on secondary calling duties under Maka.",
    "source": "https://www.hltv.org/news/40962/3dmax-confirm-bodyy-addition"
  },
  "npc_0074": {
    "name": "Ex3rcice",
    "ru": "Пьер Бюленж помог 3DMAX выиграть Skyesports Championship 2024 в Мумбаи. В финале против The MongolZ выиграл важный клатч один против троих на Anubis, после чего французская команда уверенно закрыла серию.",
    "en": "Pierre Bulinge helped 3DMAX win Skyesports Championship 2024 in Mumbai. He won an important one-versus-three clutch on Anubis in the final against The MongolZ, as the French team sealed the series convincingly.",
    "source": "https://www.hltv.org/news/39465/3dmax-trounce-the-mongolz-to-win-skyesports-championship"
  },
  "npc_0075": {
    "name": "Graviti",
    "ru": "Французский игрок входил в состав 3DMAX на Skyesports Championship 2024. Вместе с Maka, Lucky и Ex3rcice выиграл международный LAN-турнир, победив The MongolZ в финале.",
    "en": "The French player was part of 3DMAX's roster at Skyesports Championship 2024. Alongside Maka, Lucky and Ex3rcice, he won the international LAN event by defeating The MongolZ in the final.",
    "source": "https://www.hltv.org/matches/2373615/the-mongolz-vs-3dmax-skyesports-championship-2024"
  },
  "npc_0076": {
    "name": "Lucky",
    "ru": "Люка Шастан — французский игрок, которого не следует путать с одноимённым датским снайпером. В 2024 году помог 3DMAX отобраться на Skyesports Championship, показав рейтинг 1.35 в решающей серии квалификации.",
    "en": "Lucas Chastang is a French player, distinct from the Danish AWPer with the same nickname. In 2024 he helped 3DMAX qualify for the Skyesports Championship, averaging a 1.35 rating in the qualifying final.",
    "source": "https://www.hltv.org/news/39262/3dmax-qualify-for-skyesports-championship"
  },
  "npc_0077": {
    "name": "Maka",
    "ru": "Брайан Канда возглавлял французский состав 3DMAX. Летом 2024 года привёл команду к победе на Skyesports Championship в Мумбаи, выиграв финал у The MongolZ на двух картах.",
    "en": "Bryan Canda led the French 3DMAX roster. In summer 2024 he captained the team to victory at the Skyesports Championship in Mumbai, beating The MongolZ in a two-map final.",
    "source": "https://www.hltv.org/news/39465/3dmax-trounce-the-mongolz-to-win-skyesports-championship"
  },
  "npc_0079": {
    "name": "Staehr",
    "ru": "Виктор Стэр проявил себя в Sprout и привлёк внимание Astralis. Летом 2023 года датский клуб выкупил его контракт и включил в состав в рамках масштабной перестройки команды.",
    "en": "Victor Staehr impressed with Sprout and attracted Astralis' attention. In summer 2023 the Danish club bought out his contract and added him during a major roster rebuild.",
    "source": "https://www.hltv.org/news/36721/astralis-have-got-their-man-but-can-staehr-ignite-their-rebuild"
  },
  "npc_0089": {
    "name": "dav1deuS",
    "ru": "Выступал за paiN в 2025 году и стал частью состава, дошедшего до полуфинала Austin Major. После второй половины сезона, в которой команда не повторила этот успех, в декабре клуб вывел его из основы.",
    "en": "He represented paiN in 2025 and was part of the roster that reached the Austin Major semifinals. After the team failed to repeat that success in the second half of the season, he was removed from the lineup in December.",
    "source": "https://www.hltv.org/news/43413/official-pain-remove-dgt-and-dav1deus"
  },
  "npc_0090": {
    "name": "dgt",
    "ru": "Игрок южноамериканской сцены выступал за paiN на Austin Major 2025, где состав добился исторического выхода в полуфинал. В декабре 2025 года покинул активную пятёрку в рамках перестройки команды.",
    "en": "The South American player represented paiN at the Austin Major 2025, where the roster achieved a landmark semifinal finish. In December 2025 he left the active lineup during a team rebuild.",
    "source": "https://www.hltv.org/news/43413/official-pain-remove-dgt-and-dav1deus"
  },
  "npc_0091": {
    "name": "nqz",
    "ru": "Бразильский игрок выступал в составе paiN на Austin Major 2025 вместе с biguzera и snow. Команда прошла в полуфинал турнира, показав один из важнейших результатов в истории клуба.",
    "en": "The Brazilian player competed with paiN at the Austin Major 2025 alongside biguzera and snow. The roster advanced to the semifinals, achieving one of the club's most significant results.",
    "source": "https://www.hltv.org/matches/2382595/g2-vs-pain-blasttv-austin-major-2025"
  },
  "npc_0098": {
    "name": "r1nkle",
    "ru": "Украинский снайпер проявил себя в B8, откуда весной 2024 года перешёл в Ninjas in Pyjamas. Через год шведская организация продлила его контракт, подтвердив доверие к молодому игроку.",
    "en": "The Ukrainian AWPer made his name with B8 before joining Ninjas in Pyjamas in spring 2024. A year later the Swedish organization extended his contract, showing confidence in the young player.",
    "source": "https://www.hltv.org/news/41683/r1nkle-signs-contract-extension-with-nip"
  },
  "npc_0110": {
    "name": "MUTiRiS",
    "ru": "Кристофер Фернандеш — капитан португальской SAW. В четвертьфинале IEM Cologne 2024 выиграл ключевой клатч один против четверых на Nuke и помог команде победить FaZe, обеспечив исторический выход в полуфинал.",
    "en": "Christopher Fernandes captained Portugal's SAW. In the IEM Cologne 2024 quarterfinal he won a pivotal one-versus-four clutch on Nuke and helped defeat FaZe, securing a historic semifinal appearance.",
    "source": "https://www.hltv.org/news/39633/saw-fairytale-continues-by-eliminating-faze-in-lanxess-thriller"
  },
  "npc_0111": {
    "name": "story",
    "ru": "Жуан Виейра выступал за SAW в исторической кампании IEM Cologne 2024. Вместе с португальской пятёркой победил FaZe в четвертьфинале и вышел в полуфинал одного из главных турниров года.",
    "en": "João Vieira represented SAW during its historic IEM Cologne 2024 campaign. The Portuguese roster defeated FaZe in the quarterfinal and advanced to the semifinals of one of the year's biggest tournaments.",
    "source": "https://www.hltv.org/news/39633/saw-fairytale-continues-by-eliminating-faze-in-lanxess-thriller"
  },
  "npc_0124": {
    "name": "ArtFr0st",
    "ru": "Артём Харитонов вырос в академии Spirit и в 2023 году выступал за основной состав, с которым выиграл PARI Dunav Party и BetBoom Dacha. В начале 2024-го продолжил карьеру в PARIVISION.",
    "en": "Artem Kharitonov developed in Spirit Academy and played for its main roster in 2023, winning PARI Dunav Party and BetBoom Dacha. He continued his career with PARIVISION at the start of 2024.",
    "source": "https://www.hltv.org/news/37908/parivision-sign-patsi-artfr0st-qikert"
  },
  "npc_0127": {
    "name": "Magnojez",
    "ru": "Кирилл Роднов выступал в Spirit Academy и весной 2024 года получил шанс в основном составе BETBOOM. Пришёл на место danistzz, став частью перестройки команды.",
    "en": "Kirill Rodnov played for Spirit Academy before earning an opportunity with BETBOOM's main roster in spring 2024. He replaced danistzz during the team's rebuild.",
    "source": "https://www.hltv.org/news/38559/betboom-bring-in-magnojez-for-danistzz"
  },
  "npc_0128": {
    "name": "S1ren",
    "ru": "Павел Оглоблин выступал за Team Spirit с февраля 2022 по июль 2023 года. После перестройки состава продолжил профессиональную карьеру в BETBOOM.",
    "en": "Pavel Ogloblin represented Team Spirit from February 2022 to July 2023. Following the roster rebuild he continued his professional career with BETBOOM.",
    "source": "https://www.hltv.org/player/18506/s1ren"
  },
  "npc_0142": {
    "name": "fEAR",
    "ru": "Родион Смык развивался в системе NAVI Junior, откуда вместе с m0NESY и Aunkere был выставлен на трансфер в конце 2021 года. В начале 2025-го занял место bodyy в международном составе fnatic.",
    "en": "Rodion Smyk developed in NAVI Junior and was transfer-listed alongside m0NESY and Aunkere in late 2021. In early 2025 he replaced bodyy in fnatic's international roster.",
    "source": "https://www.hltv.org/news/40962/3dmax-confirm-bodyy-addition"
  },
  "npc_0236": {
    "name": "arrozdoce",
    "ru": "Рафаэл Уинг — португальский рифлер, сыгравший важную роль в выходе SAW в полуфинал IEM Cologne 2024. В конце сезона покинул организацию и получил статус свободного агента.",
    "en": "Rafael Wing is a Portuguese rifler who played an important role in SAW's semifinal run at IEM Cologne 2024. At the end of the season he left the organization and entered free agency.",
    "source": "https://www.hltv.org/news/40588/arrozdoce-enters-free-agency"
  },
  "npc_0241": {
    "name": "Perfecto",
    "ru": "Илья Залуцкий проявил себя в NAVI, где получил награду Anchor of the Year за 2022 год. Летом 2023 года вместе с electroNic перешёл в Cloud9 и продолжил карьеру в новом составе.",
    "en": "Ilya Zalutskiy made his mark with NAVI and earned the Anchor of the Year award for 2022. In summer 2023 he moved to Cloud9 alongside electroNic, continuing his career with a new roster.",
    "source": "https://www.hltv.org/news/39289/perfecto-interview-cloud9-exit-international-offers-and-returning-to-navi-roles"
  },
  "npc_0285": {
    "name": "Patsi",
    "ru": "Роберт Исянов выступал в составе Spirit до летней перестройки 2023 года. После дальнейших выступлений на профессиональной сцене в начале 2024-го присоединился к PARIVISION вместе с ArtFr0st и Qikert.",
    "en": "Robert Isyanov played for Spirit until its summer 2023 roster overhaul. After further professional appearances he joined PARIVISION at the beginning of 2024 alongside ArtFr0st and Qikert.",
    "source": "https://www.hltv.org/news/37908/parivision-sign-patsi-artfr0st-qikert"
  },
  "npc_0554": {
    "name": "snow",
    "ru": "Молодой бразильский игрок выступал за paiN на Austin Major 2025. Вместе с опытным капитаном biguzera и партнёрами по составу дошёл до полуфинала главного турнира.",
    "en": "The young Brazilian player represented paiN at the Austin Major 2025. Alongside experienced captain biguzera and his teammates, he reached the semifinals of the premier event.",
    "source": "https://www.hltv.org/matches/2382434/spirit-vs-pain-blasttv-austin-major-2025"
  },
  "npc_900002": {
    "name": "deko",
    "ru": "Денис Жуков выступал за 1win, а в конце 2023 года перешёл в Aurora. Весной 2024-го вместе с командой выиграл Skyesports Masters; в ноябре объявил о перерыве в соревновательной карьере.",
    "en": "Denis Zhukov played for 1win before moving to Aurora in late 2023. In spring 2024 he won Skyesports Masters with the team and announced a competitive break in November.",
    "source": "https://www.hltv.org/player/20113/deko"
  },
  "npc_900004": {
    "name": "auNkeRe",
    "ru": "Евгений Карьят выступал в академии NAVI Junior вместе с m0NESY и fEAR. В декабре 2021 года организация выставила этих троих игроков на трансфер, начав новый цикл развития академии.",
    "en": "Eugene Karyat played in NAVI Junior alongside m0NESY and fEAR. In December 2021 the organization transfer-listed the three players as it began a new academy cycle.",
    "source": "https://www.hltv.org/news/32931/m0nesy-aunkere-fear-transfer-listed-in-navi-junior"
  },
  "npc_0084": {
    "name": "Alkaren",
    "ru": "Алимжан Битимбай присоединился к Spirit Academy в мае 2024 года. Выиграл два турнира LanDaLan, а в августе 2025-го получил шанс на высшем уровне, перейдя в HEROIC на правах аренды.",
    "en": "Alimzhan Bitimbay joined Spirit Academy in May 2024. After winning two LanDaLan events, he earned a chance at the highest level on loan to HEROIC in August 2025.",
    "source": "https://www.hltv.org/news/42403/heroic-bench-gr1ks-loan-alkaren-from-spirit"
  },
  "npc_0085": {
    "name": "LNZ",
    "ru": "Линус Хольтанг перешёл из Sangal в HEROIC в начале 2025 года вместе с двумя партнёрами. В новом международном составе выполнял обязанности капитана; в ноябре уступил эту роль Chr1zN.",
    "en": "Linus Holtäng moved from Sangal to HEROIC in early 2025 with two teammates. He captained the new international roster before Chr1zN took over in November.",
    "source": "https://www.hltv.org/news/43580/heroic-bench-yxngstxr"
  },
  "npc_0086": {
    "name": "nilo",
    "ru": "Линус Бергман получил место в активном составе HEROIC летом 2025 года. Шведский игрок вернулся из запаса в период перестройки команды после ухода SunPayus.",
    "en": "Linus Bergman earned an active spot in HEROIC in summer 2025. The Swedish player returned from the bench during the rebuild that followed SunPayus's departure.",
    "source": "https://www.hltv.org/news/42080/nilo-returns-to-complete-heroic-roster"
  },
  "npc_0087": {
    "name": "xfl0ud",
    "ru": "Ясин Коч перешёл из Sangal в HEROIC в начале 2025 года. В первой половине сезона помог выиграть CCT Global Finals и MESA Nomadic Masters Spring, активно вступая в первые дуэли.",
    "en": "Yasin Koç moved from Sangal to HEROIC in early 2025. He helped win CCT Global Finals and MESA Nomadic Masters Spring in the first half of the season while taking many opening duels.",
    "source": "https://www.hltv.org/news/41987/heroic-bench-xfl0ud"
  },
  "npc_0088": {
    "name": "yxngstxr",
    "ru": "Симон Бойе вместе с ядром Sangal перешёл в HEROIC в январе 2025 года. Провёл сезон в международном составе на позиции опорника, после чего в начале 2026-го клуб пригласил susp на его место.",
    "en": "Simon Boije transferred from Sangal to HEROIC with the team's core in January 2025. He played as an anchor in the international roster before the club brought in susp in early 2026.",
    "source": "https://www.hltv.org/news/43583/heroic-sign-susp"
  },
  "npc_0168": {
    "name": "gr1ks",
    "ru": "Глеб Газин получил шанс в основном составе HEROIC летом 2025 года. Молодой снайпер провёл в активной пятёрке чуть больше месяца, прежде чем клуб арендовал Alkaren у Spirit Academy.",
    "en": "Gleb Gazin received an opportunity in HEROIC's main roster in summer 2025. The young AWPer spent just over a month in the lineup before the club loaned in Alkaren from Spirit Academy.",
    "source": "https://www.hltv.org/news/42403/heroic-bench-gr1ks-loan-alkaren-from-spirit"
  },
  "npc_0237": {
    "name": "Chr1zN",
    "ru": "Кристоффер Сторгорд стал капитаном HEROIC в конце 2025 года. Датский игрок пришёл на смену LNZ в ходе перестройки международного состава клуба.",
    "en": "Christoffer Storgaard became HEROIC's in-game leader in late 2025. The Danish player replaced LNZ during a rebuild of the club's international roster.",
    "source": "https://www.hltv.org/news/43580/heroic-bench-yxngstxr"
  },
  "npc_0099": {
    "name": "sjuush",
    "ru": "Расмус Бек выступал в датской пятёрке HEROIC в 2023 году. В финале BLAST Premier Spring Final помог победить Vitality, завершив серию с положительной разницей убийств и смертей.",
    "en": "Rasmus Beck represented HEROIC's Danish roster in 2023. He helped defeat Vitality in the BLAST Premier Spring Final, finishing the series with a positive kill-to-death differential.",
    "source": "https://www.hltv.org/news/36470/heroic-secure-blast-spring-final-trophy-over-vitality"
  },
  "npc_0705": {
    "name": "TeSeS",
    "ru": "Рене Мадсен был частью датского состава HEROIC, дошедшего до финала BLAST Premier Spring Final 2023. После напряжённого полуфинала с Imperial команда выиграла титул в серии против Vitality.",
    "en": "René Madsen was part of HEROIC's Danish roster at the BLAST Premier Spring Final 2023. After a tight semifinal against Imperial, the team took the title against Vitality.",
    "source": "https://www.hltv.org/news/36470/heroic-secure-blast-spring-final-trophy-over-vitality"
  },
  "npc_0963": {
    "name": "jabbi",
    "ru": "Якоб Нюгор проявил себя в HEROIC в 2023 году. Победа над Vitality в финале BLAST Premier Spring Final принесла ему индивидуальную медаль MVP за результативность и стабильность на протяжении турнира.",
    "en": "Jakob Nygaard made his mark with HEROIC in 2023. Victory over Vitality at the BLAST Premier Spring Final earned him the event MVP for his impact and consistency.",
    "source": "https://www.hltv.org/news/36471/jabbi-named-mvp-of-blast-premier-spring-final"
  },
  "npc_0102": {
    "name": "Grim",
    "ru": "Майкл Уинс подписал контракт с Complexity в начале 2022 года. В 2024-м помог клубу прервать многолетнее ожидание LAN-трофея, выиграв ESL Challenger Jönköping.",
    "en": "Michael Wince joined Complexity in early 2022. In 2024 he helped the club end its long LAN trophy drought by winning ESL Challenger Jönköping.",
    "source": "https://www.hltv.org/news/39270/complexity-end-14-year-lan-trophy-drought-with-esl-challenger-jnkping-title"
  },
  "npc_0103": {
    "name": "hallzerk",
    "ru": "Хокон Фьэрли перешёл из Dignitas в североамериканскую Complexity летом 2022 года. Норвежскому снайперу пришлось адаптироваться к новой коммуникации; уже на BLAST Fall Groups состав показал заметный прогресс.",
    "en": "Håkon Fjærli moved from Dignitas to North America's Complexity in summer 2022. The Norwegian AWPer adapted to a new style of communication as the roster showed progress at BLAST Fall Groups.",
    "source": "https://www.hltv.org/news/34437/hallzerk-when-i-heard-complexity-was-looking-at-me-there-was-no-doubt-in-my-mind"
  },
  "npc_0104": {
    "name": "JT",
    "ru": "Джонни Теодосиу — южноафриканский капитан, выступавший за Complexity с начала 2022 года. В начале 2024-го продлил контракт вместе с Grim, floppy и тренером T.c, сохранив ядро состава.",
    "en": "Johnny Theodosiou is a South African in-game leader who joined Complexity in early 2022. He renewed his contract in early 2024 alongside Grim, floppy and coach T.c, preserving the roster's core.",
    "source": "https://www.hltv.org/news/37893/complexity-quartet-extends-contracts"
  },
  "npc_0409": {
    "name": "junior",
    "ru": "Пэйтин Джонсон перешёл в Complexity вместе с ядром Extra Salt в начале 2022 года. В 2025-м вновь получил возможность сыграть за клуб, заменив hallzerk на Austin Major.",
    "en": "Paytyn Johnson joined Complexity with the Extra Salt core in early 2022. In 2025 he had another opportunity to represent the club, standing in for hallzerk at the Austin Major.",
    "source": "https://www.hltv.org/news/41824/junior-confirmed-as-stand-in-for-hallzerk-at-blasttv-austin-major"
  },
  "npc_0114": {
    "name": "oSee",
    "ru": "Джош Ом перешёл из Extra Salt в Team Liquid в декабре 2021 года. После почти двух сезонов в Liquid в ноябре 2023-го стал снайпером нового состава NRG, вернувшегося в Counter-Strike.",
    "en": "Josh Ohm moved from Extra Salt to Team Liquid in December 2021. After nearly two seasons with Liquid, he joined NRG's returning Counter-Strike roster as its AWPer in November 2023.",
    "source": "https://www.hltv.org/news/42129/official-nrg-bench-osee"
  },
  "npc_0151": {
    "name": "INS",
    "ru": "Джошуа Поттер принял капитанские обязанности во FlyQuest весной 2025 года. На первом LAN после перестройки, IEM Melbourne, обновлённый океанийский состав выбил Virtus.pro.",
    "en": "Joshua Potter took over FlyQuest's in-game leadership duties in spring 2025. At the rebuilt Oceanic roster's first LAN, IEM Melbourne, the team eliminated Virtus.pro.",
    "source": "https://www.hltv.org/news/41505/regali-stars-as-flyquest-send-vp-home"
  },
  "npc_0153": {
    "name": "nettik",
    "ru": "Кори Браун присоединился к FlyQuest в марте 2025 года. Новозеландский игрок помог команде пройти Fluxo на Budapest Major, отличившись важными раундами на Inferno.",
    "en": "Corey Browne joined FlyQuest in March 2025. The New Zealand player helped the team defeat Fluxo at the Budapest Major with important rounds on Inferno.",
    "source": "https://www.hltv.org/news/43272/flyquest-cruise-past-fluxo-into-stage-2"
  },
  "npc_0154": {
    "name": "regali",
    "ru": "Юлиан Хэржэу — румынский снайпер, выступавший в международном составе FlyQuest в 2025 году. На IEM Melbourne стал одним из главных героев победы команды над Virtus.pro.",
    "en": "Iulian Harjău is a Romanian AWPer who represented FlyQuest's international roster in 2025. At IEM Melbourne he was a leading performer in the team's win against Virtus.pro.",
    "source": "https://www.hltv.org/news/41505/regali-stars-as-flyquest-send-vp-home"
  },
  "npc_0155": {
    "name": "Vexite",
    "ru": "Деклан Портелли представлял австралийскую сцену в составе FlyQuest. На Budapest Major 2025 помог команде пройти во вторую стадию, сыграв ключевую роль в победе над Fluxo на Inferno.",
    "en": "Declan Portelli represented Australian Counter-Strike with FlyQuest. At the Budapest Major 2025 he helped the team reach Stage 2, playing a key role in the win over Fluxo on Inferno.",
    "source": "https://www.hltv.org/news/43272/flyquest-cruise-past-fluxo-into-stage-2"
  },
  "npc_0263": {
    "name": "Attacker",
    "ru": "Шэн Юаньчжан — опытный игрок китайской сцены, выступавший за TYLOO. В 2025 году помог составу выиграть FISSURE Playground 1, в финале против Astralis отметившись важными клатчами.",
    "en": "YuanZhang Sheng is an experienced Chinese player who represented TYLOO. In 2025 he helped win FISSURE Playground 1 and contributed important clutches in the final against Astralis.",
    "source": "https://www.hltv.org/news/42243/jamyoung-powers-tyloo-to-fissure-playground-1-victory"
  },
  "npc_0264": {
    "name": "JamYoung",
    "ru": "Ян И стал первым китайским игроком, получившим медаль MVP HLTV. Этого добился в июле 2025 года, когда TYLOO выиграла FISSURE Playground 1, победив Astralis в финале.",
    "en": "Yi Yang became the first Chinese player to earn an HLTV MVP medal. He achieved this in July 2025 as TYLOO won FISSURE Playground 1 against Astralis.",
    "source": "https://www.hltv.org/news/42245/jamyoung-secures-fissure-playground-1-mvp"
  },
  "npc_0265": {
    "name": "Jee",
    "ru": "Цзи Дункай выступал за TYLOO в 2025 году. Пропустил начало FISSURE Playground 1 из-за задержки с визой, затем вернулся к решающим матчам и помог команде завоевать титул.",
    "en": "Dongkai Ji represented TYLOO in 2025. A visa delay kept him out of the opening matches of FISSURE Playground 1, but he returned for the decisive games and helped secure the title.",
    "source": "https://www.hltv.org/news/42243/jamyoung-powers-tyloo-to-fissure-playground-1-victory"
  },
  "npc_0266": {
    "name": "Mercury",
    "ru": "Ван Цзинсян играл в составе TYLOO, вышедшем во вторую стадию Austin Major 2025. В решающей серии против FlyQuest помог создать преимущество на Mirage результативными первыми дуэлями.",
    "en": "Jingxiang Wang played for TYLOO when it reached Stage 2 of the Austin Major 2025. In the deciding series against FlyQuest his opening duels helped establish a lead on Mirage.",
    "source": "https://www.hltv.org/news/41880/jamyoung-gets-highlight-of-the-year-contender-as-tyloo-storm-past-flyquest-for-final-stage-2-spot"
  },
  "npc_0267": {
    "name": "Moseyuh",
    "ru": "Чэнь Цяньхао оказался в TYLOO после подписания состава 5yclone в ноябре 2023 года. В 2025-м помог китайской команде выиграть FISSURE Playground 1, а в ноябре 2026-го был переведён в запас.",
    "en": "Qianhao Chen joined TYLOO when it signed the 5yclone roster in November 2023. He helped the Chinese team win FISSURE Playground 1 in 2025 and was moved to the bench in November 2026.",
    "source": "https://www.hltv.org/news/46047/tyloo-bench-moseyuh"
  },
  "npc_0215": {
    "name": "C4LLM3SU3",
    "ru": "Су Цихао представлял Lynn Vision на Austin Major 2025. В матче против B8 помог закрыть первую карту, сорвав попытку клатча соперника, и вместе с командой прошёл в третью стадию.",
    "en": "Qihao Su represented Lynn Vision at the Austin Major 2025. Against B8 he helped close out the first map by denying an opposing clutch attempt, and his team advanced to Stage 3.",
    "source": "https://www.hltv.org/matches/2382586/b8-vs-lynn-vision-blasttv-austin-major-2025-stage-2"
  },
  "npc_0216": {
    "name": "EmiliaQAQ",
    "ru": "Тан Цзюньцзе выступал в китайской пятёрке Lynn Vision на Austin Major 2025. Вместе с командой преодолел вторую стадию, победив B8 в решающей серии.",
    "en": "Junjie Tang played for the Chinese Lynn Vision roster at the Austin Major 2025. His team cleared Stage 2 by defeating B8 in the deciding series.",
    "source": "https://www.hltv.org/news/41922/lynn-vision-to-austin-major-stage-3-over-b8"
  },
  "npc_0217": {
    "name": "Starry",
    "ru": "Е Личжи проявил себя в Lynn Vision в 2021–2024 годах, набрав средний рейтинг 1.14 за этот период. В декабре 2024-го вернулся в клуб, с которым ранее достиг 23-го места мирового рейтинга.",
    "en": "Lizhi Ye made his mark with Lynn Vision from 2021 to 2024, averaging a 1.14 rating during that spell. He returned in December 2024 after previously helping the club reach 23rd in the world ranking.",
    "source": "https://www.hltv.org/news/40615/starry-returns-to-lynn-vision"
  },
  "npc_0218": {
    "name": "Westmelon",
    "ru": "Ню Чжэ выступал за Lynn Vision в 2025 году. Китайский состав вышел в третью стадию Austin Major, а следующим летом продолжил международные выступления, пробившись в плей-офф FISSURE Playground 1.",
    "en": "Zhe Niu represented Lynn Vision in 2025. The Chinese roster reached Stage 3 of the Austin Major and continued its international campaign by qualifying for the FISSURE Playground 1 playoffs that July.",
    "source": "https://www.hltv.org/news/42204/z4kr-1v5s-pain-as-lynn-vision-secure-fpg-playoffs"
  },
  "npc_0219": {
    "name": "z4kr",
    "ru": "Чжан Сыкэ помог Lynn Vision отобраться на Austin Major 2025, показав рейтинг 1.21 в серии против TYLOO. В июле выиграл яркий клатч один против пятерых в матче с paiN, обеспечившем выход в плей-офф FISSURE Playground.",
    "en": "Sike Zhang helped Lynn Vision qualify for the Austin Major 2025 with a 1.21 rating against TYLOO. In July he won a remarkable one-versus-five clutch against paiN as his team secured a FISSURE Playground playoff spot.",
    "source": "https://www.hltv.org/news/42204/z4kr-1v5s-pain-as-lynn-vision-secure-fpg-playoffs"
  },
  "npc_0243": {
    "name": "brnz4n",
    "ru": "Брено Полетто вырос в академии MIBR и в мае 2022 года был переведён в основной состав. После периода в запасе вернулся в активную пятёрку в феврале 2025-го.",
    "en": "Breno Poletto came through MIBR Academy and was promoted to the main roster in May 2022. After a spell on the bench, he returned to the starting five in February 2025.",
    "source": "https://www.hltv.org/news/41045/brnz4n-returns-to-mibrs-starting-lineup"
  },
  "npc_0244": {
    "name": "exit",
    "ru": "Рафаэл Ласерда выполнял обязанности капитана MIBR с января 2023-го по август 2024 года. После перестановок в составе в 2025-м вновь взял на себя руководство командой.",
    "en": "Raphael Lacerda captained MIBR from January 2023 to August 2024. Following roster changes in 2025 he took over the team's in-game leadership again.",
    "source": "https://www.hltv.org/news/41045/brnz4n-returns-to-mibrs-starting-lineup"
  },
  "npc_0245": {
    "name": "insani",
    "ru": "Фелипе Юдзи стал одним из наиболее заметных игроков MIBR. Весной 2024 года помог команде пройти южноамериканскую квалификацию BetBoom Dacha Belgrade, отличившись в серии против RED Canids.",
    "en": "Felipe Yuji became one of MIBR's standout players. In spring 2024 he helped the team qualify for BetBoom Dacha Belgrade from South America, shining in the series against RED Canids.",
    "source": "https://www.hltv.org/news/38756/mibr-qualify-for-betboom-dacha-belgrade"
  },
  "npc_0184": {
    "name": "Lucaozy",
    "ru": "Лукас Невес перешёл в MIBR в сентябре 2024 года, заменив brnz4n. Подписание стало частью перестройки бразильской команды под руководством нового капитана drop.",
    "en": "Lucas Neves joined MIBR in September 2024, replacing brnz4n. The signing was part of the Brazilian team's rebuild under its new in-game leader, drop.",
    "source": "https://www.hltv.org/news/39918/lucaozy-replaces-brnz4n-on-mibr"
  },
  "npc_0116": {
    "name": "hypex",
    "ru": "Получил место в международном составе GamerLegion в сентябре 2025 года. Его подписание стало частью перестановки на позиции снайпера, после которой Kursy должен был перейти в запас.",
    "en": "He earned a place in GamerLegion's international roster in September 2025. His signing was part of an AWP role change that moved Kursy toward the bench.",
    "source": "https://www.hltv.org/news/42671/gamerlegion-sign-hypex-kursy-to-be-benched-after-fissure-playground-2"
  },
  "npc_0117": {
    "name": "Tauson",
    "ru": "Себастьян Таусон Линделоф присоединился к GamerLegion в сентябре 2024 года. Уже в ноябре помог команде отобраться на Shanghai Major после неудачного старта европейского RMR.",
    "en": "Sebastian Tauson Lindelof joined GamerLegion in September 2024. In November he helped the team qualify for the Shanghai Major after a difficult start to its European RMR campaign.",
    "source": "https://www.hltv.org/player/20301/tauson"
  },
  "npc_0118": {
    "name": "ztr",
    "ru": "Эрик Густафссон перешёл из Metizport в GamerLegion летом 2024 года, чтобы заменить Snax на позиции капитана. В июне 2025-го под его руководством команда поднялась до девятого места рейтинга HLTV.",
    "en": "Erik Gustafsson joined GamerLegion from Metizport in summer 2024 to replace Snax as captain. Under his leadership the team reached ninth in HLTV's ranking in June 2025.",
    "source": "https://www.hltv.org/news/43431/gamerlegion-bench-ztr"
  },
  "npc_0120": {
    "name": "noway",
    "ru": "Кайки Сантос получил шанс в молодом составе Imperial. В 2024 году помог бразильской команде пройти отбор на Major в Копенгагене без поражений, заслужив похвалу капитана VINI.",
    "en": "Kaiky Santos earned his opportunity with Imperial's young roster. In 2024 he helped the Brazilian team qualify for the Copenhagen Major undefeated and earned praise from captain VINI.",
    "source": "https://www.hltv.org/news/38410/vini-we-made-the-right-call-picking-up-noway-and-decenty-they-are-incredible"
  },
  "npc_0181": {
    "name": "decenty",
    "ru": "Лукас Баселар стал частью обновлённого состава Imperial вместе с noway. В начале 2024 года молодая бразильская пятёрка завершила отбор на Copenhagen Major со счётом 3:0.",
    "en": "Lucas Bacelar joined the rebuilt Imperial roster alongside noway. In early 2024 the young Brazilian lineup completed its Copenhagen Major qualifier with a 3–0 record.",
    "source": "https://www.hltv.org/news/38410/vini-we-made-the-right-call-picking-up-noway-and-decenty-they-are-incredible"
  },
  "npc_0123": {
    "name": "VINI",
    "ru": "Винисиус Фигейреду прежде выступал за FURIA, затем взял на себя капитанскую роль в Imperial. В 2024 году привёл состав с молодыми noway и decenty к безупречной квалификации на Copenhagen Major.",
    "en": "Vinicius Figueiredo formerly played for FURIA before taking on leadership duties with Imperial. In 2024 he led a roster featuring young players noway and decenty through a flawless Copenhagen Major qualifier.",
    "source": "https://www.hltv.org/news/38410/vini-we-made-the-right-call-picking-up-noway-and-decenty-they-are-incredible"
  },
  "npc_0169": {
    "name": "JDC",
    "ru": "Йон де Кастро выступал за международный состав 00NATION, а в феврале 2024 года перешёл в BIG. Вместе с syrsoN помог клубу вернуться к полностью немецкоязычной пятёрке.",
    "en": "Jon de Castro played for 00NATION's international roster before joining BIG in February 2024. Alongside syrsoN he helped the club return to a German-speaking lineup.",
    "source": "https://www.hltv.org/news/38193/big-return-to-german-lineup-with-jdc-and-syrson-signings"
  },
  "npc_0170": {
    "name": "prosus",
    "ru": "Давид Хессе выступал за BIG в первой половине 2024 года, включая период возвращения клуба к немецкоязычному составу. Летом был переведён в запас в ходе очередного обновления пятёрки.",
    "en": "David Hesse played for BIG in the first half of 2024, including the club's return to a German-speaking roster. He was benched in summer during another lineup overhaul.",
    "source": "https://www.hltv.org/player/19284/prosus"
  },
  "npc_0666": {
    "name": "tabseN",
    "ru": "Йоханнес Водарц был одним из ключевых игроков BIG на протяжении многих сезонов. В феврале 2024 года вошёл в обновлённую немецкоязычную пятёрку вместе с JDC, syrsoN, Krimbo и prosus.",
    "en": "Johannes Wodarz was a central player for BIG across multiple seasons. In February 2024 he formed part of its rebuilt German-speaking lineup alongside JDC, syrsoN, Krimbo and prosus.",
    "source": "https://www.hltv.org/news/38193/big-return-to-german-lineup-with-jdc-and-syrson-signings"
  },
  "npc_0180": {
    "name": "arT",
    "ru": "Андрей Пиовезан был одним из создателей узнаваемого агрессивного стиля FURIA. Вместе с KSCERATO и yuurih представлял клуб на серии Major, включая домашний турнир в Рио в 2022 году.",
    "en": "Andrei Piovezan was one of the architects of FURIA's recognizable aggressive style. Alongside KSCERATO and yuurih he represented the club at multiple Majors, including its home event in Rio in 2022.",
    "source": "https://www.hltv.org/news/34865/iem-rio-major-profile-furia"
  },
  "npc_0999": {
    "name": "yuurih",
    "ru": "Юри Сантос стал одной из опор FURIA. В 2022 году получил три упоминания EVP за глубокие проходы на ESL Pro League, IEM Dallas и Rio Major, а по итогам года занял 19-е место в рейтинге HLTV.",
    "en": "Yuri Santos became one of FURIA's mainstays. In 2022 he earned EVP mentions for deep runs at ESL Pro League, IEM Dallas and the Rio Major, finishing nineteenth in HLTV's annual ranking.",
    "source": "https://www.hltv.org/news/35316/top-20-players-of-2022-yuurih"
  },
  "npc_0119": {
    "name": "chelo",
    "ru": "Марсело Сеспедес стал частью нового проекта FURIA летом 2023 года. Вместе с FalleN пришёл в состав, который перестраивал систему вокруг опытного ядра KSCERATO и yuurih.",
    "en": "Marcelo Cespedes joined FURIA's new project in summer 2023. Alongside FalleN he entered a roster rebuilding its system around the established core of KSCERATO and yuurih.",
    "source": "https://www.hltv.org/news/36586/stat-check-fallens-furia-project"
  },
  "npc_0106": {
    "name": "nicx",
    "ru": "Ник Ли вошёл в состав Complexity в январе 2025 года вместе с cxzi. После участия в домашнем Austin Major в августе перешёл в Passion UA вместе с ядром команды: JT, Grim и hallzerk. В декабре новый состав достиг третьей стадии Budapest Major.",
    "en": "Nick Lee joined Complexity alongside cxzi in January 2025. After competing at his home Austin Major, he transferred to Passion UA with JT, Grim and hallzerk in August. The new roster reached Stage 3 of the Budapest Major in December.",
    "source": "https://www.hltv.org/player/21620/nicx"
  },
  "npc_0618": {
    "name": "aliStair",
    "ru": "Алистер Джонстон стал одним из героев финала ESL Challenger Atlanta 2024. На решающей Dust2 помог FlyQuest победить BIG, переломив важный раунд четырьмя убийствами.",
    "en": "Alistair Johnston was one of the heroes of the ESL Challenger Atlanta 2024 final. On the deciding Dust2 he helped FlyQuest beat BIG with a pivotal four-kill round.",
    "source": "https://www.hltv.org/news/39992/flyquest-defeat-big-to-win-esl-challenger-atlanta"
  },
  "npc_0620": {
    "name": "dexter",
    "ru": "Кристофер Нонг возглавил австралийский состав FlyQuest, выигравший ESL Challenger Atlanta 2024. Эта победа прервала многолетнюю серию без международных трофеев австралийской сцены.",
    "en": "Christopher Nong captained FlyQuest to the ESL Challenger Atlanta 2024 title. The victory ended a long international trophy drought for Australian Counter-Strike.",
    "source": "https://www.hltv.org/news/39992/flyquest-defeat-big-to-win-esl-challenger-atlanta"
  },
  "npc_0621": {
    "name": "Liazz",
    "ru": "Джей Трегиллгас выступал за Kings и ORDER, привлекая внимание выступлениями на IEM Sydney 2018. Осенью 2018-го перешёл в Renegades вместе с Gratisfaction, а в 2024 году выиграл ESL Challenger Atlanta с FlyQuest.",
    "en": "Jay Tregillgas represented Kings and ORDER, drawing attention at IEM Sydney 2018. In autumn 2018 he joined Renegades alongside Gratisfaction and in 2024 won ESL Challenger Atlanta with FlyQuest.",
    "source": "https://www.hltv.org/news/24962/official-renegades-sign-liazz-and-gratisfaction"
  },
  "npc_0080": {
    "name": "AW",
    "ru": "Летом 2025 года вошёл в состав PARIVISION, где Jame вновь взял на себя обязанности капитана. Молодой игрок получил возможность развиваться в команде под руководством опытного чемпиона Major.",
    "en": "In summer 2025 AW joined PARIVISION as Jame resumed in-game leadership duties. The young player gained an opportunity to develop under an experienced Major champion.",
    "source": "https://www.hltv.org/news/42106/parivision-sign-aw-jame-returns-to-igl-role"
  },
  "npc_0081": {
    "name": "BELCHONOKK",
    "ru": "Андрей Ясинский выступал в PARIVISION вместе с Jame, nota и xiELO. В начале 2026 года выиграл с командой BLAST Bounty; летом, после снижения результатов состава, был переведён в запас.",
    "en": "Andrey Yasinskiy represented PARIVISION alongside Jame, nota and xiELO. He won BLAST Bounty with the team in early 2026 and was benched in summer after the roster's results declined.",
    "source": "https://www.hltv.org/news/44947/parivision-bench-belchonokk"
  },
  "npc_0082": {
    "name": "nota",
    "ru": "Эмиль Москвитин перешёл из AMKAL в PARIVISION в январе 2025 года. Вместе с опытным снайпером Jame стал частью обновлённого проекта, которому пришлось заново набирать очки в рейтинге Valve.",
    "en": "Emil Moskvitin transferred from AMKAL to PARIVISION in January 2025. Alongside experienced AWPer Jame, he joined a rebuilt project that had to regain its Valve ranking points.",
    "source": "https://www.hltv.org/news/41846/parivision-sign-xielo-and-bench-travis"
  },
  "npc_0083": {
    "name": "xiELO",
    "ru": "Владислав Лысов почти два года провёл в GUN5, показав рейтинг 1.13 во второй половине 2024 года. XANTARES назвал его перспективным игроком, а летом 2025-го он получил контракт с PARIVISION.",
    "en": "Vladislav Lysov spent nearly two years with GUN5, averaging a 1.13 rating in the second half of 2024. XANTARES tipped him as a prospect, and in summer 2025 he signed with PARIVISION.",
    "source": "https://www.hltv.org/news/41846/parivision-sign-xielo-and-bench-travis"
  },
  "npc_0092": {
    "name": "cmtry",
    "ru": "Никита Самолотов развивался в международном составе NAVI Junior. Весной 2025 года выступал в квалификации PGL Bucharest, а затем помог академии завоевать третий трофей сезона на CCT Europe Series 2.",
    "en": "Nikita Samolotov developed in NAVI Junior's international roster. In spring 2025 he played in the PGL Bucharest qualifier and then helped the academy secure its third trophy of the year at CCT Europe Series 2.",
    "source": "https://www.hltv.org/news/41817/navi-junior-win-cct-series-2-to-pick-up-third-trophy-in-2025"
  },
  "npc_0093": {
    "name": "dem0n",
    "ru": "Дмитрий Мирошниченко выступал за молодую международную пятёрку NAVI Junior. Уже в 17 лет стал участником победной кампании на CCT Europe Series 2 в 2025 году, где академия завоевала очередной титул.",
    "en": "Dmytro Myroshnychenko competed with NAVI Junior's young international lineup. At age 17 he took part in its successful CCT Europe Series 2 campaign in 2025.",
    "source": "https://www.hltv.org/news/41817/navi-junior-win-cct-series-2-to-pick-up-third-trophy-in-2025"
  },
  "npc_0094": {
    "name": "dziugss",
    "ru": "Джюгас Степонавичюс представлял Литву в международном составе NAVI Junior. В 2025 году участвовал в европейской квалификации PGL Bucharest и в победной серии академии на CCT.",
    "en": "Džiugas Steponavičius represented Lithuania in NAVI Junior's international roster. In 2025 he competed in the European PGL Bucharest qualifier and took part in the academy's CCT title campaign.",
    "source": "https://www.hltv.org/matches/2379884/og-vs-navi-junior-pgl-bucharest-2025-europe-closed-qualifier"
  },
  "npc_0095": {
    "name": "Krabeni",
    "ru": "Аулон Фазлия выступал за NAVI Junior вместе с makazze. Весной 2025 года помог международной академии выиграть CCT Europe Series 2 и продолжить успешный сезон.",
    "en": "Aulon Fazlija played for NAVI Junior alongside makazze. In spring 2025 he helped the international academy win CCT Europe Series 2 and continue its successful season.",
    "source": "https://www.hltv.org/news/41817/navi-junior-win-cct-series-2-to-pick-up-third-trophy-in-2025"
  },
  "npc_0101": {
    "name": "xKacpersky",
    "ru": "Кацпер Габара присоединился к ENCE осенью 2024 года в рамках обновления состава. Уже на Elisa Masters Espoo команда вышла в финал, обыграв The MongolZ в полуфинале.",
    "en": "Kacper Gabara joined ENCE in autumn 2024 during a roster overhaul. At Elisa Masters Espoo the team reached the final after beating The MongolZ in the semifinals.",
    "source": "https://www.hltv.org/news/40096/ence-stun-the-mongolz-to-reach-elisa-masters-espoo-final"
  },
  "npc_0105": {
    "name": "Kvem",
    "ru": "Владислав Король выступал за IKLA и DRILLAS, после чего в начале 2025 года подписал контракт с Passion UA. Позднее остался в обновлённом международном проекте, построенном вокруг игроков Complexity.",
    "en": "Vladyslav Korol played for IKLA and DRILLAS before joining Passion UA in early 2025. He subsequently remained part of the rebuilt international project centered on former Complexity players.",
    "source": "https://www.hltv.org/news/43321/kvem-on-playing-with-col-core-i-didnt-expect-this-i-thought-i-would-be-on-the-bench-the-whole-season"
  },
  "npc_0112": {
    "name": "br0",
    "ru": "Александр Бро присоединился к Monte после ухода BOROS летом 2023 года. Его приход помог международному составу сохранить конкурентоспособность после успешного выступления на Paris Major.",
    "en": "Alexander Bro joined Monte following BOROS's departure in summer 2023. His arrival helped the international roster remain competitive after its successful Paris Major campaign.",
    "source": "https://www.hltv.org/news/39348/monte-parts-ways-with-woro2k"
  },
  "npc_0121": {
    "name": "skullz",
    "ru": "Фелипе Медейрос получил первый международный опыт в Team Liquid, а летом 2024 года вернулся на бразильскую сцену, подписав контракт с FURIA. Позднее продолжил карьеру в Imperial.",
    "en": "Felipe Medeiros gained his first international roster experience with Team Liquid before returning to Brazil with FURIA in summer 2024. He later continued his career with Imperial.",
    "source": "https://www.hltv.org/news/43301/skullz-try-is-definitely-a-one-of-a-kind-piece"
  },
  "npc_0122": {
    "name": "try",
    "ru": "Сантино Ригаль, аргентинский снайпер, сменил HEN1 в составе Imperial летом 2024 года. Уже на IEM Cologne показал сильную игру на Dust2 против FURIA.",
    "en": "Santino Rigal, an Argentinian AWPer, replaced HEN1 in Imperial in summer 2024. At IEM Cologne he made an immediate impression on Dust2 against FURIA.",
    "source": "https://www.hltv.org/news/39550/liquid-furia-claim-victory-in-final-day-one-games"
  },
  "npc_0129": {
    "name": "dav1g",
    "ru": "Давид Гранадо Бермудо выступал за Movistar Riders с 2021 года, участвовал в первом Major клуба и выходе в полуфинал IEM Cologne 2022. После периода в запасе вернулся в основу в конце 2023 года и принял капитанские обязанности.",
    "en": "David Granado Bermudo joined Movistar Riders in 2021 and helped reach the club's first Major and the IEM Cologne 2022 semifinals. After a spell on the bench, he returned in late 2023 as captain.",
    "source": "https://www.hltv.org/news/37442/dav1g-returns-to-movistar-riders-starting-lineup"
  },
  "npc_0130": {
    "name": "MartinezSa",
    "ru": "Антонио Мартинес выступал в испанском составе Movistar Riders в 2023 году. В конце сезона покинул клуб, выбрав продолжение карьеры на южноамериканской сцене в 9z.",
    "en": "Antonio Martinez represented the Spanish Movistar Riders roster in 2023. At the end of the season he left the club to continue his career on the South American scene with 9z.",
    "source": "https://www.hltv.org/news/37777/movistar-riders-and-blade-part-ways"
  },
  "npc_0131": {
    "name": "mopoz",
    "ru": "Алехандро Фернандес-Кехо Кано представлял испанский состав Movistar Riders. На IEM Cologne 2022 показал рейтинг 1.35 в победном стартовом матче против MIBR, а позднее вместе с командой дошёл до полуфинала турнира.",
    "en": "Alejandro Fernández-Quejo Cano represented Spain's Movistar Riders roster. At IEM Cologne 2022 he posted a 1.35 rating in the opening win against MIBR before the team went on to reach the semifinals.",
    "source": "https://www.hltv.org/news/34180/movistar-riders-mount-comeback-against-mibr-vitality-hold-off-tyloo-in-cologne"
  },
  "npc_0137": {
    "name": "JBa",
    "ru": "Джош Барутт выступал за Wildcard и в декабре 2025 года получил контракт с M80. В обновлённой североамериканской пятёрке продолжил развитие вместе с Lake и Swisher.",
    "en": "Josh Barutt played for Wildcard before signing with M80 in December 2025. He continued developing alongside Lake and Swisher in the rebuilt North American lineup.",
    "source": "https://www.hltv.org/news/43464/official-m80-sign-jba"
  },
  "npc_0138": {
    "name": "s1n",
    "ru": "Элиас Штайн присоединился к M80 в марте 2024 года. Вместе с немецким снайпером slaxz- стал частью североамериканского проекта с международным составом.",
    "en": "Elias Stein joined M80 in March 2024. Alongside fellow German player slaxz-, he became part of the North American organization's international lineup.",
    "source": "https://www.hltv.org/news/38631/m80-confirm-s1n-signing"
  },
  "npc_0139": {
    "name": "slaxz-",
    "ru": "Фриц Дитрих перешёл из ALTERNATE aTTaX в M80, где к весне 2024 года показывал средний рейтинг 1.17. Позднее к нему присоединился соотечественник s1n, укрепив немецкое ядро международного состава.",
    "en": "Fritz Dietrich moved from ALTERNATE aTTaX to M80, averaging a 1.17 rating by spring 2024. Fellow German s1n then joined him in the international roster.",
    "source": "https://www.hltv.org/news/38631/m80-confirm-s1n-signing"
  },
  "npc_0140": {
    "name": "Swisher",
    "ru": "Майкл Шмид выступал за M80 в 2024 году и оставался частью команды в 2026-м. В интервью HLTV рассказывал о том, как состав помогает новичку JBa развивать самостоятельность в принятии игровых решений.",
    "en": "Michael Schmid represented M80 in 2024 and remained with the team in 2026. In an HLTV interview he discussed how the roster helped newcomer JBa develop independent in-game decision-making.",
    "source": "https://www.hltv.org/news/44792/swisher-i-feel-like-jba-was-told-what-to-do-and-not-why-on-wildcard-were-trying-to-get-him-to-be-more-independent"
  },
  "npc_0143": {
    "name": "jackasmo",
    "ru": "Никита Скиба выступал за молодой украинский состав Passion UA на Shanghai Major 2024. В матче против MIBR вместе с fEAR помог команде переломить ход игры на Mirage.",
    "en": "Nikita Skyba played for Passion UA's young Ukrainian roster at the Shanghai Major 2024. Against MIBR he helped turn the game around on Mirage alongside fEAR.",
    "source": "https://www.hltv.org/news/40431/passion-ua-dominate-mibr-big-come-back-against-vp-to-go-2-1"
  },
  "npc_0144": {
    "name": "jambo",
    "ru": "Дмитрий Семера стал снайпером Passion UA во время её прорыва на Shanghai Major 2024. В квалификации помог команде обыграть Spirit на Anubis, отличившись необычным обезвреживанием бомбы в ситуации один против троих.",
    "en": "Dmytro Semera was Passion UA's AWPer during its breakthrough at the Shanghai Major 2024. In qualifying he helped defeat Spirit on Anubis, pulling off a memorable defuse in a one-versus-three situation.",
    "source": "https://www.hltv.org/news/40341/passion-ua-stun-spirit-to-go-2-0-in-shanghai"
  },
  "npc_0166": {
    "name": "max",
    "ru": "Максимилиано Гонсалес — уругвайский игрок и один из лидеров 9z. В 2024 году вместе с давним партнёром dgt помог команде выйти в полуфинал IEM Dallas, после чего состав продолжил освоение европейской сцены.",
    "en": "Maximiliano Gonzalez is a Uruguayan player and longtime leader of 9z. In 2024 he helped the team reach the IEM Dallas semifinals alongside dgt before continuing its development in Europe.",
    "source": "https://www.hltv.org/news/39538/can-9z-surprise-again-as-they-adjust-to-life-in-europe"
  },
  "npc_0175": {
    "name": "afro",
    "ru": "Французский снайпер проявил себя агрессивной манерой игры в LDLC, после чего выступал за fnatic. В международном составе постепенно перешёл к более вспомогательной роли; в декабре 2024 года клуб отпустил игрока.",
    "en": "The French AWPer impressed with aggressive play in LDLC before joining fnatic. He gradually adopted a more supportive role in the international lineup and was released in December 2024.",
    "source": "https://www.hltv.org/news/40553/afro-released-by-fnatic"
  },
  "npc_0177": {
    "name": "Bymas",
    "ru": "Ауримас Пипирас получил шанс на высшем уровне в 2020 году, сыграв за FaZe в качестве замены. В августе присоединился к mousesports и вскоре занял место в активной пятёрке.",
    "en": "Aurimas Pipiras earned an opportunity at the elite level in 2020 as a FaZe stand-in. He joined mousesports in August and soon secured a spot in the active roster.",
    "source": "https://www.hltv.org/player/19015/bymas"
  },
  "npc_0183": {
    "name": "Lake",
    "ru": "Мейсон Сандерсон пришёл в M80 летом 2024 года после выступлений на североамериканских LAN-турнирах Fragicago и launders LAN. Подписание открыло ему путь к регулярным международным соревнованиям.",
    "en": "Mason Sanderson joined M80 in summer 2024 after appearing at North American LANs Fragicago and launders LAN. The signing opened the door to regular international competition.",
    "source": "https://www.hltv.org/news/39362/m80-sign-lake"
  },
  "npc_0186": {
    "name": "myltsi",
    "ru": "Вилле Вилкман прошёл академию ENCE. Летом 2025 года получил испытательный срок в основном составе после ухода xKacpersky, чтобы подтвердить готовность к более высокому уровню соревнований.",
    "en": "Ville Vilkman came through ENCE Academy. In summer 2025 he earned a trial with the main roster following xKacpersky's departure, giving him an opportunity to prove himself at a higher level.",
    "source": "https://www.hltv.org/news/42277/ence-sign-rigon-bench-gla1ve"
  },
  "npc_0187": {
    "name": "Neityu",
    "ru": "Райан Обри вошёл в обновлённый состав ENCE осенью 2024 года одновременно с xKacpersky. Первым заметным результатом новой пятёрки стал выход в финал Elisa Masters Espoo.",
    "en": "Ryan Aubry joined the rebuilt ENCE roster in autumn 2024 alongside xKacpersky. Its first notable result was reaching the Elisa Masters Espoo final.",
    "source": "https://www.hltv.org/news/40096/ence-stun-the-mongolz-to-reach-elisa-masters-espoo-final"
  },
  "npc_0188": {
    "name": "podi",
    "ru": "Пааво Хейсканен вырос в ENCE Academy и весной 2024 года получил повышение до основного состава на позицию снайпера. До этого его перспективы отметили NertZ и NiKo в ежегодных прогнозах HLTV.",
    "en": "Paavo Heiskanen developed in ENCE Academy and was promoted to the main roster as its AWPer in spring 2024. NertZ and NiKo had previously selected him in HLTV's annual prospect predictions.",
    "source": "https://www.hltv.org/news/39099/ence-swap-dycha-and-hades-for-sdy-and-podi"
  },
  "npc_0189": {
    "name": "rigoN",
    "ru": "Ригон Гаши выступал за Bad News Eagles, с которыми достиг стадии Legends на Major в Антверпене, Рио и Париже в 2022–2023 годах. Летом 2025-го подписал контракт с ENCE.",
    "en": "Rigon Gashi represented Bad News Eagles, reaching the Legends stage at the Antwerp, Rio and Paris Majors in 2022–2023. He signed with ENCE in summer 2025.",
    "source": "https://www.hltv.org/news/42277/ence-sign-rigon-bench-gla1ve"
  },
  "npc_0195": {
    "name": "buda",
    "ru": "Николас Крамер прошёл академию 9z и в 2022 году получил место в основном составе на позиции опорника. В 2024 году вместе с командой дошёл до полуфинала IEM Dallas; в декабре был переведён в запас.",
    "en": "Nicolás Kramer came through 9z's academy and earned a main-roster anchor spot in 2022. In 2024 he reached the IEM Dallas semifinals with the team and was benched in December.",
    "source": "https://www.hltv.org/news/39538/can-9z-surprise-again-as-they-adjust-to-life-in-europe"
  },
  "npc_0238": {
    "name": "nicoodoz",
    "ru": "Нико Тамджиди проявил себя в Copenhagen Flames и летом 2022 года вместе с roeJ перешёл во fnatic. Получил роль основного снайпера международной команды, за которую выступал до лета 2023-го.",
    "en": "Nico Tamjidi made his name with Copenhagen Flames and moved to fnatic alongside roeJ in summer 2022. He was the international roster's primary AWPer until summer 2023.",
    "source": "https://www.hltv.org/news/36587/official-fnatic-bench-nicoodoz"
  },
  "npc_0240": {
    "name": "ICY",
    "ru": "Кайсар Файзнуров — казахстанский снайпер, перешедший из Cloud9 в Virtus.pro в декабре 2024 года. Провёл около десяти месяцев в активном составе, прежде чем в октябре 2025-го клуб повысил b1st из академии.",
    "en": "Kaisar Faiznurov is a Kazakh AWPer who moved from Cloud9 to Virtus.pro in December 2024. He spent roughly ten months in the active lineup before the club promoted academy player b1st in October 2025.",
    "source": "https://www.hltv.org/news/42991/virtuspro-bench-icy-promote-b1st"
  },
  "npc_0248": {
    "name": "nawwk",
    "ru": "Шведский снайпер присоединился к Apeks в начале 2022 года. Стал одним из ключевых участников сенсационного выхода команды в полуфинал Paris Major 2023, после чего продлил контракт с клубом.",
    "en": "The Swedish AWPer joined Apeks in early 2022. He played a key role in the team's surprise semifinal run at the Paris Major 2023 and subsequently renewed his contract.",
    "source": "https://www.hltv.org/news/37653/nawwk-renews-deal-with-apeks-until-2026"
  },
  "npc_0271": {
    "name": "smooya",
    "ru": "Оуэн Баттерфилд — британский снайпер, получивший международную известность в составе BIG. В 2018 году дошёл до финала ESL One Cologne и четвертьфинала FACEIT Major, а в начале 2019-го покинул активную пятёрку.",
    "en": "Owen Butterfield is a British AWPer who gained international recognition with BIG. In 2018 he reached the ESL One Cologne final and the FACEIT Major quarterfinals, stepping down in early 2019.",
    "source": "https://www.hltv.org/news/25972/smooya-steps-down-from-big-nex-returns"
  },
  "npc_0275": {
    "name": "Luken",
    "ru": "Лука Надотти выступал за BESTIA в 2023 году, а в мае 2024-го ненадолго вернулся в 9z в качестве замены. В начале 2025 года подписал контракт с 9z спустя два с половиной года после ухода из команды.",
    "en": "Luca Nadotti played for BESTIA in 2023 and briefly returned to 9z as a stand-in in May 2024. At the start of 2025 he signed with 9z two and a half years after leaving the team.",
    "source": "https://www.hltv.org/news/40795/official-luken-completes-9z-comeback"
  },
  "npc_0229": {
    "name": "zeRRoFIX",
    "ru": "Эдуард Петровский был участником молодого состава Passion UA, который прошёл на Shanghai Major 2024. Его потенциал отметил снайпер NAVI w0nderful в ежегодных прогнозах HLTV.",
    "en": "Eduard Petrovskyi was part of Passion UA's young roster that qualified for the Shanghai Major 2024. NAVI AWPer w0nderful highlighted his potential in HLTV's annual predictions.",
    "source": "https://www.hltv.org/news/40687/kvem-joins-passion-ua"
  },
  "npc_0385": {
    "name": "isak",
    "ru": "Исак Фален выступал за GamerLegion во время её исторического похода на Paris Major 2023. Отличился в полуфинале против HEROIC и вместе с командой сыграл в финале последнего Major по CS:GO.",
    "en": "Isak Fahlén represented GamerLegion during its historic Paris Major 2023 run. He contributed to the semifinal victory over HEROIC and played in the final of the last CS:GO Major.",
    "source": "https://www.hltv.org/news/36332/gamerlegion-upset-heroic-en-route-to-paris-major-final-as-im-continues-charge-towards-mvp"
  },
  "npc_0446": {
    "name": "stanislaw",
    "ru": "Питер Яргуз возглавлял североамериканский состав NRG на Berlin Major 2019, где команда дошла до полуфинала. После перехода пятёрки в Evil Geniuses выиграл ESL One New York, победив Astralis.",
    "en": "Peter Jarguz led NRG's North American lineup to the Berlin Major 2019 semifinals. After the roster transferred to Evil Geniuses, he won ESL One New York by defeating Astralis.",
    "source": "https://www.hltv.org/news/28733/the-headlines-of-2019-an-end-of-season-recap"
  },
  "npc_0450": {
    "name": "nexa",
    "ru": "Неманья Исакович выступал за G2, с которой дошёл до финалов IEM Cologne и Stockholm Major в 2021 году. После периода в OG вернулся в G2 в конце 2023-го.",
    "en": "Nemanja Isaković represented G2, reaching the IEM Cologne and Stockholm Major finals in 2021. Following a spell with OG, he returned to G2 in late 2023.",
    "source": "https://www.hltv.org/news/37559/nexa-returns-to-g2"
  },
  "npc_0466": {
    "name": "BOROS",
    "ru": "Мохаммад Малхас ярко дебютировал на Major в Париже в 2023 году. Иорданский рифлер помог Monte выйти в четвертьфинал, показав рейтинг 1.23 к началу плей-офф.",
    "en": "Mohammad Malhas made a strong Major debut in Paris in 2023. The Jordanian rifler helped Monte reach the quarterfinals, averaging a 1.23 rating heading into the playoffs.",
    "source": "https://www.hltv.org/news/36326/day-two-of-blast-paris-major-playoffs-as-it-happened-in-live-updates"
  },
  "npc_0540": {
    "name": "alex",
    "ru": "Алехандро Масанет был капитаном Movistar Riders во время выхода испанской команды в полуфинал IEM Cologne 2022. В конце 2023 года продолжил карьеру в Ninjas in Pyjamas.",
    "en": "Alejandro Masanet captained Movistar Riders during the Spanish team's run to the IEM Cologne 2022 semifinals. He continued his career with Ninjas in Pyjamas in late 2023.",
    "source": "https://www.hltv.org/news/37442/dav1g-returns-to-movistar-riders-starting-lineup"
  },
  "npc_0579": {
    "name": "Brollan",
    "ru": "Людвиг Бролин вошёл в годовой топ-20 HLTV в 2019 и 2020 годах. В начале 2024-го перешёл из NiP в MOUZ на правах аренды, летом подписал постоянный контракт, а в 2025-м выиграл PGL Cluj-Napoca как капитан.",
    "en": "Ludvig Brolin entered HLTV's annual top 20 in 2019 and 2020. He joined MOUZ on loan from NiP in early 2024, signed permanently that summer and won PGL Cluj-Napoca as captain in 2025.",
    "source": "https://www.hltv.org/news/41069/mouz-overcome-brollan-captaincy-doubts-with-pgl-cluj-napoca-trophy"
  },
  "npc_0894": {
    "name": "acoR",
    "ru": "Фредерик Гюльдстранд присоединился к GamerLegion в 2022 году. В 2023-м помог составу обыграть HEROIC в полуфинале Paris Major и выйти в финал последнего Major по CS:GO.",
    "en": "Frederik Gyldstrand joined GamerLegion in 2022. In 2023 he helped defeat HEROIC in the Paris Major semifinals to reach the final of the last CS:GO Major.",
    "source": "https://www.hltv.org/news/36332/gamerlegion-upset-heroic-en-route-to-paris-major-final-as-im-continues-charge-towards-mvp"
  },
  "npc_0915": {
    "name": "DemQQ",
    "ru": "Сергей Демченко помог Monte пройти на Paris Major 2023 и выйти в плей-офф после победы над NAVI. Весной 2025 года перешёл в Passion UA, где шла перестройка состава.",
    "en": "Sergiy Demchenko helped Monte qualify for the Paris Major 2023 and reach the playoffs by defeating NAVI. In spring 2025 he joined Passion UA during its roster rebuild.",
    "source": "https://www.hltv.org/news/41375/passion-ua-sign-demqq"
  },
  "npc_0917": {
    "name": "Woro2k",
    "ru": "Владимир Велетнюк возглавлял состав Monte во время отбора на Paris Major 2023. На самом турнире отличился агрессивной игрой с AWP в победном матче против NAVI, который вывел команду в плей-офф.",
    "en": "Volodymyr Veletniuk led Monte during its Paris Major 2023 qualification. His aggressive AWPing stood out in the victory over NAVI that secured a playoff spot.",
    "source": "https://www.hltv.org/news/36295/monte-maul-navi-to-secure-blast-paris-major-playoff-berth"
  },
  "npc_0997": {
    "name": "kyxsan",
    "ru": "Дамьян Стоилковски — македонский игрок, дошедший до полуфинала Paris Major 2023 вместе с Apeks. В 2025 году продолжил выступать на высшем уровне и достиг четвертьфинала Budapest Major с Falcons.",
    "en": "Damjan Stoilkovski is a Macedonian player who reached the Paris Major 2023 semifinals with Apeks. In 2025 he continued competing at the top level and made the Budapest Major quarterfinals with Falcons.",
    "source": "https://www.hltv.org/player/19677/kyxsan"
  },
  "npc_0096": {
    "name": "lauNX",
    "ru": "Лауренциу Цырля выступал за Sprout и Nexus, а в августе 2025 года присоединился к FUT. В апреле 2026 года выиграл PGL Bucharest и получил награду EVP.",
    "en": "Laurențiu Țârlea played for Sprout and Nexus before joining FUT in August 2025. He won PGL Bucharest in April 2026 and earned an EVP award.",
    "source": "https://www.hltv.org/player/20761/launx"
  },
  "npc_0113": {
    "name": "Jeorge",
    "ru": "Джордж Эндикотт прошёл североамериканскую сцену, включая Nouns и Evil Geniuses. С NRG выступил на двух Major в 2025 году, в начале 2026-го уступил место Grim, но летом вернулся в состав и вновь стал его партнёром.",
    "en": "Jeorge Endicott developed on the North American scene, including Nouns and Evil Geniuses. He played two Majors with NRG in 2025, made way for Grim in early 2026 and returned that summer to play alongside him.",
    "source": "https://www.hltv.org/news/45099/nrg-sign-hallzerk-and-bring-back-jeorge"
  },
  "npc_0149": {
    "name": "maxster",
    "ru": "Макс Янссон вырос в системе Young Ninjas и весной 2024 года получил постоянное место в основном составе NIP после неудачной квалификации клуба на Copenhagen Major. Вместе с командой дошёл до финала YaLLa Compass 2024.",
    "en": "Max Jansson developed in the Young Ninjas system and earned a permanent NIP starting position in spring 2024 following the club's failed Copenhagen Major qualification. He helped the roster reach the YaLLa Compass 2024 final.",
    "source": "https://www.hltv.org/news/38606/nip-promote-maxster-to-main-team"
  },
  "npc_0277": {
    "name": "dycha",
    "ru": "Павел Дыха стал одним из лидеров ENCE, выигравшей IEM Dallas 2023 — первый трофей клуба с 2019 года. В феврале 2024-го продлил контракт, но после перестройки ролей и снижения результатов в мае был переведён в запас.",
    "en": "Paweł Dycha became one of the leading players of ENCE's IEM Dallas 2023-winning roster, which ended the club's trophy drought dating to 2019. He renewed his contract in February 2024 but was benched in May following role changes and declining results.",
    "source": "https://www.hltv.org/news/39099/ence-swap-dycha-and-hades-for-sdy-and-podi"
  },
  "npc_0278": {
    "name": "flayy",
    "ru": "Алан Крупа вместе с польской пятёркой выиграл Fragadelphia 19, после чего в сентябре 2025 года состав подписала Venom. Завершил сезон с рейтингом 1,13; при распаде команды в январе 2026 года оказался на трансфере.",
    "en": "Alan Krupa won Fragadelphia 19 with his Polish roster before it signed with Venom in September 2025. He averaged a 1.13 rating that year and was transfer-listed when the lineup split in January 2026.",
    "source": "https://www.hltv.org/news/43641/venom-transfer-list-flayy-part-ways-with-roster"
  },
  "npc_0279": {
    "name": "innocent",
    "ru": "Павел Моцек выступал в международном составе PENTA на PGL Major Krakow 2017. После перехода ядра в Sprout играл за немецкий клуб до мая 2018 года. Позднее вернулся к польским проектам, включая Venom.",
    "en": "Paweł Mocek represented PENTA's international lineup at PGL Major Krakow 2017. He followed its core to Sprout and played for the German club until May 2018, later returning to Polish projects including Venom.",
    "source": "https://www.hltv.org/news/23477/innocent-leaves-sprout"
  },
  "npc_0280": {
    "name": "Qlocuu",
    "ru": "Конрад Клоцек представлял польскую пятёрку Venom в конце 2025 года. Команда играла на международных LAN, включая Thunderpick World Championship, а в начале 2026-го дошла до четвертьфинала Fragadelphia Miami перед распадом состава.",
    "en": "Konrad Klocek represented Venom's Polish lineup in late 2025. The team attended international LANs including the Thunderpick World Championship and reached the Fragadelphia Miami quarterfinals in early 2026 before splitting up.",
    "source": "https://www.hltv.org/news/43641/venom-transfer-list-flayy-part-ways-with-roster"
  },
  "npc_0281": {
    "name": "Sobol",
    "ru": "Камиль Соболевский играл за Venom в сезоне 2025 года вместе с innocent и flayy. После серии международных LAN команда дошла до четвертьфинала Fragadelphia Miami; вскоре после турнира Sobol покинул пятёрку.",
    "en": "Kamil Sobolewski played for Venom alongside innocent and flayy in the 2025 season. Following several international LAN appearances, the team reached the Fragadelphia Miami quarterfinals; Sobol departed soon afterwards.",
    "source": "https://www.hltv.org/news/43641/venom-transfer-list-flayy-part-ways-with-roster"
  },
  "npc_0292": {
    "name": "draken",
    "ru": "Вильям Сундин прошёл через шведский Epsilon, с которым выиграл WCA Finals. В марте 2017 года получил место снайпера NiP, а в июне 2018-го перешёл во fnatic, где вновь объединился с капитаном Xizt.",
    "en": "William Sundin developed with Sweden's Epsilon, winning the WCA Finals. In March 2017 he earned the NiP AWPer position before joining fnatic in June 2018 and reuniting with captain Xizt.",
    "source": "https://www.hltv.org/news/23981/official-draken-joins-fnatic"
  },
  "npc_0293": {
    "name": "HEAP",
    "ru": "Людвиг Алонсо провёл полтора года в Dignitas рядом с ветеранами f0rest и friberg. Летом 2022 года получил испытательный срок в fnatic, а позднее продолжил карьеру на шведской сцене в Johnny Speeds.",
    "en": "Ludvig Alonso spent a year and a half with Dignitas alongside veterans f0rest and friberg. In summer 2022 he earned a trial with fnatic before later continuing his career on the Swedish scene with Johnny Speeds.",
    "source": "https://www.hltv.org/news/34094/fnatic-add-heap-on-trial"
  },
  "npc_0294": {
    "name": "jocab",
    "ru": "Якоб Нерхеден развивался в Young Ninjas, где показывал средний рейтинг 1,08 на европейской онлайн-сцене. В конце 2025 года перешёл в Johnny Speeds, а в июле 2026-го продолжил карьеру в международном составе FOKUS.",
    "en": "Jacob Nerheden developed with Young Ninjas, averaging a 1.08 rating on the European online circuit. He joined Johnny Speeds in late 2025 and continued his career with FOKUS in July 2026.",
    "source": "https://www.hltv.org/player/22759/jocab"
  },
  "npc_0295": {
    "name": "Lekr0",
    "ru": "Йонас Улофссон помог Johnny Speeds выиграть семь турниров в первой половине 2024 года. После периода в BC.Game вернулся в команду капитаном в августе 2025 года.",
    "en": "Jonas Olofsson helped Johnny Speeds win seven tournaments in the first half of 2024. After a spell with BC.Game, he returned as in-game leader in August 2025.",
    "source": "https://www.hltv.org/news/42402/johnny-speeds-make-lekr0s-return-official"
  },
  "npc_0296": {
    "name": "Sapec",
    "ru": "Антон Пальмгрен выступал за EYEBALLERS и Metizport, затем провёл около полутора лет в Johnny Speeds. В 2025 году выиграл финал Svenska Elitserien Spring и вошёл в тройку на Level Up LUND!; летом 2026-го не продлил контракт.",
    "en": "Anton Palmgren represented EYEBALLERS and Metizport before spending roughly eighteen months with Johnny Speeds. He won the Svenska Elitserien Spring 2025 Finals and placed in the top three at Level Up LUND!, then declined to renew his contract in summer 2026.",
    "source": "https://www.hltv.org/news/45030/sapec-and-johnny-speeds-part-ways"
  },
  "npc_0249": {
    "name": "h1te",
    "ru": "Владислав Хайт выступал за magic на European Pro League Series 4. В победной серии против Johnny Speeds выиграл пять снайперских дуэлей против HEAP.",
    "en": "Vladislav Khait represented magic at European Pro League Series 4. In the winning series against Johnny Speeds he recorded five AWP kills against HEAP.",
    "source": "https://www.hltv.org/stats/matches/performance/122228/johnny-speeds-vs-magic"
  },
  "npc_0250": {
    "name": "MaSvAl",
    "ru": "Святослав Маско представлял Беларусь в составе magic на European Pro League Series 4. Его команда победила Johnny Speeds со счётом 2:0.",
    "en": "Svyatoslav Masko represented Belarus in magic at European Pro League Series 4, where his team defeated Johnny Speeds 2–0.",
    "source": "https://www.hltv.org/stats/matches/performance/122228/johnny-speeds-vs-magic"
  },
  "npc_0251": {
    "name": "sFade8",
    "ru": "Виталий Марушка выступал за magic на European Pro League Series 4. В серии против Johnny Speeds выиграл первые дуэли у Sapec со счётом 3:0.",
    "en": "Vitaliy Marushka played for magic at European Pro League Series 4, recording a 3–0 opening-duel record against Sapec in their series.",
    "source": "https://www.hltv.org/stats/matches/performance/122228/johnny-speeds-vs-magic"
  },
  "npc_0253": {
    "name": "tENZY",
    "ru": "Никита Коченюк сыграл за magic в победной серии против Johnny Speeds на European Pro League Series 4. В первых дуэлях против HEAP счёт составил 2:2.",
    "en": "Nikita Kochenyuk played for magic in its winning series against Johnny Speeds at European Pro League Series 4, going 2–2 in opening duels against HEAP.",
    "source": "https://www.hltv.org/stats/matches/performance/122228/johnny-speeds-vs-magic"
  },
  "npc_0107": {
    "name": "Ag1l",
    "ru": "Андре Жил остался в SAW при переходе на международный состав весной 2025 года и возвращении к португальской пятёрке летом. Во второй половине года этот состав выиграл 60 карт.",
    "en": "André Gil remained with SAW through its international experiment in spring 2025 and return to a Portuguese five in summer. That lineup won 60 maps in the second half of the year.",
    "source": "https://www.hltv.org/stats/teams/lineups/10567/saw"
  },
  "npc_0108": {
    "name": "aragornN",
    "ru": "Антониу Барбоза познакомился с системой SAW ещё в ноябре 2023 года, когда временно заменял капитана MUTiRiS. В июне 2025-го вместе с krazy перешёл из Rhyno на постоянной основе, став частью возвращения клуба к португальской пятёрке.",
    "en": "António Barbosa first played for SAW in November 2023 as a temporary replacement for captain MUTiRiS. In June 2025 he transferred from Rhyno alongside krazy as the organization returned to a Portuguese-speaking lineup.",
    "source": "https://www.hltv.org/news/42001/saw-return-to-full-portuguese-lineup-with-rhyno-duo"
  },
  "npc_0109": {
    "name": "krazy",
    "ru": "Адониш Нобре выступал за Rhyno с сентября 2023 года. Вместе с составом дошёл до финала чемпионата мира IESF 2024 в Эр-Рияде, а в июне 2025-го получил контракт с SAW в ходе возвращения клуба к национальной пятёрке.",
    "en": "Adones Nobre represented Rhyno from September 2023 and helped the team reach the 2024 IESF World Championship final in Riyadh. In June 2025 he signed with SAW as the club returned to a national roster.",
    "source": "https://www.hltv.org/news/42001/saw-return-to-full-portuguese-lineup-with-rhyno-duo"
  },
  "npc_0162": {
    "name": "cej0t",
    "ru": "Ян Дыль участвовал в международном эксперименте SAW весной 2025 года. Покинул состав в начале июня, когда организация решила вернуться к португальской пятёрке.",
    "en": "Jan Dyl took part in SAW's international experiment in spring 2025 and departed in early June as the organization returned to a Portuguese roster.",
    "source": "https://www.hltv.org/news/42001/saw-return-to-full-portuguese-lineup-with-rhyno-duo"
  },
  "npc_0176": {
    "name": "AZUWU",
    "ru": "Оскар Белл выступал в англоязычном составе SAW около четырёх месяцев в 2025 году. Вместе с командой сыграл на IEM Melbourne и MESA Nomadic Masters Spring.",
    "en": "Oscar Bell spent around four months in SAW's English-speaking roster in 2025, attending IEM Melbourne and MESA Nomadic Masters Spring.",
    "source": "https://www.hltv.org/news/42001/saw-return-to-full-portuguese-lineup-with-rhyno-duo"
  },
  "npc_0171": {
    "name": "Anlelele",
    "ru": "Антон Хюинь выступал в датской ECSTATIC в 2024–2026 годах. После слабого начала сезона 2026 клуб отправил большую часть пятёрки в запас, а в июле контракты Anlelele и Buzz истекли, завершив их совместный этап.",
    "en": "Anton Huynh represented Denmark's ECSTATIC during 2024–2026. A difficult start to 2026 led the club to bench most of the lineup, and his contract expired alongside Buzz's in July.",
    "source": "https://www.hltv.org/news/45152/buzz-and-anlelele-depart-ecstatic-nut-nut-placed-on-transfer-list"
  },
  "npc_0172": {
    "name": "nut nut",
    "ru": "Мартин Хольм Вестергор выступал в датском составе ECSTATIC вместе с TMB. Весной 2026 года оказался единственным игроком, которого клуб не перевёл в запас при перестройке пятёрки; в июле был выставлен на трансфер.",
    "en": "Martin Holm Vestergaard played alongside TMB in ECSTATIC's Danish roster. In spring 2026 he was the only player not benched during a lineup rebuild, before being placed on the transfer list in July.",
    "source": "https://www.hltv.org/news/45152/buzz-and-anlelele-depart-ecstatic-nut-nut-placed-on-transfer-list"
  },
  "npc_0173": {
    "name": "sirah",
    "ru": "Уильям Кьерсгор выступал за ECSTATIC в двух составах 2025 года: сначала с Kristou, затем с acoR. Вторая пятёрка дважды вошла в тройку на LAN.",
    "en": "William Kjærsgaard played in two ECSTATIC lineups in 2025, first with Kristou and then with acoR. The latter recorded two LAN top-three finishes.",
    "source": "https://www.hltv.org/stats/teams/lineups/11419/ecstatic"
  },
  "npc_0174": {
    "name": "TMB",
    "ru": "Томас Бундсбек оставался в ECSTATIC при нескольких изменениях состава с осени 2024 до весны 2026 года. Пятёрка с nicoodoz выиграла 53 из 98 карт.",
    "en": "Thomas Bundsbæk remained with ECSTATIC through several roster changes from autumn 2024 to spring 2026. Its lineup with nicoodoz won 53 of 98 maps.",
    "source": "https://www.hltv.org/stats/teams/lineups/11419/ecstatic"
  },
  "npc_0145": {
    "name": "bobeksde",
    "ru": "Юнатан Перссон провёл семь месяцев в международной пятёрке 9INE, с которой дошёл до финала Level Up LUND! и занял третье место на Glitched Masters. Летом 2025 года перешёл в шведскую EYEBALLERS вместо HEAP.",
    "en": "Jonatan Persson spent seven months with 9INE, reaching the Level Up LUND! final and finishing third at Glitched Masters. In summer 2025 he joined Sweden's EYEBALLERS in place of HEAP.",
    "source": "https://www.hltv.org/news/42092/eyeballers-to-replace-heap-with-bobeksde"
  },
  "npc_0146": {
    "name": "dex",
    "ru": "Себастьян Самуэльссон выступал за шведскую EYEBALLERS более двух лет. В 2026 году играл рядом с JW и Ro1f на международных турнирах, а в ноябре клуб перевёл его в запас, завершив 26-месячный период сотрудничества.",
    "en": "Sebastian Samuelsson represented Sweden's EYEBALLERS for over two years. He competed alongside JW and Ro1f in international events in 2026 before the club benched him in November, ending a 26-month partnership.",
    "source": "https://www.hltv.org/news/45944/eyeballers-bench-dex"
  },
  "npc_0150": {
    "name": "Ro1f",
    "ru": "Калле Юханссон покинул Johnny Speeds весной 2025 года после короткого периода в запасе. В мае подписал контракт с EYEBALLERS и получил возможность играть в одной команде с трёхкратным чемпионом Major JW.",
    "en": "Kalle Johansson left Johnny Speeds in spring 2025 after a brief period on the bench. In May he signed with EYEBALLERS and gained the opportunity to play alongside three-time Major champion JW.",
    "source": "https://www.hltv.org/news/41720/short-news-week-21"
  },
  "npc_0163": {
    "name": "kraghen",
    "ru": "В апреле 2025 года kraghen выступал за 9INE вместе с mantuu. В марте 2026-го продолжал представлять команду в обновлённой пятёрке с bnox и flayy.",
    "en": "In April 2025 kraghen represented 9INE alongside mantuu. In March 2026 he remained in its revised lineup with bnox and flayy.",
    "source": "https://www.hltv.org/ranking/teams/2026/march/9/13623"
  },
  "npc_0164": {
    "name": "raalz",
    "ru": "Расмус Стенсборг перешёл из Lyngby Vikings в Sprout в августе 2021 года. Как капитан участвовал в отборочных стадиях IEM Katowice и IEM Cologne 2022 и ESL Pro League 15. В 2023-м вернулся в Sprout после ухода годом ранее.",
    "en": "Rasmus Steensborg moved from Lyngby Vikings to Sprout in August 2021. As captain he competed in the IEM Katowice and Cologne 2022 play-ins and ESL Pro League 15. He returned to Sprout in 2023 after leaving the previous year.",
    "source": "https://www.hltv.org/news/34321/sprout-announce-raalz-departure"
  },
  "npc_0161": {
    "name": "bnox",
    "ru": "Бартош Небиш присоединился к 9INE в декабре 2025 года во время обновления международного состава. В мае 2026-го покинул активную пятёрку, а в июле продолжил карьеру в Sangal, вновь получив опыт международных соревнований.",
    "en": "Bartosz Niebisz joined 9INE in December 2025 during an international roster rebuild. He left the starting lineup in May 2026 and continued his career with Sangal in July, returning to international competition.",
    "source": "https://www.hltv.org/player/20309/bnox"
  },
  "npc_0115": {
    "name": "Sonic",
    "ru": "Аран Грусбек — южноафриканский игрок, выступавший за Wildcard на североамериканской сцене. Летом 2025 года ненадолго взял капитанские обязанности после перестановок в команде, а в сентябре перешёл в NRG вместо nosraC.",
    "en": "Aran Groesbeek is a South African player who represented Wildcard on the North American scene. He briefly took over calling duties during the summer 2025 roster changes before joining NRG in September in place of nosraC.",
    "source": "https://www.hltv.org/news/42605/nrg-sign-sonic-to-replace-nosrac"
  },
  "npc_0225": {
    "name": "cairne",
    "ru": "Артём Мушинский выступал за украинский TNL в 2025 году, затем вместе с составом перешёл в Inner Circle. В январе 2026 года получил контракт с Ninjas in Pyjamas, заменив ewjerkz и объединившись с r1nkle.",
    "en": "Artem Mushynskyi represented Ukraine's TNL in 2025 before moving with the roster to Inner Circle. In January 2026 he signed with Ninjas in Pyjamas, replacing ewjerkz and joining fellow Ukrainian player r1nkle.",
    "source": "https://www.hltv.org/news/43597/nip-complete-roster-with-cairne"
  },
  "npc_0226": {
    "name": "Dawy",
    "ru": "Давид Бибик участвовал в подъёме украинского TNL в 2025 году. В сентябре состав подписала Inner Circle перед дебютом на ESL Pro League Season 22; Dawy сохранил место в команде и после прихода headtr1ck весной 2026-го.",
    "en": "David Bibik was part of TNL's rise in 2025. Inner Circle signed the roster before its ESL Pro League Season 22 debut that September; Dawy retained his spot when headtr1ck arrived in spring 2026.",
    "source": "https://www.hltv.org/news/44084/inner-circle-sign-headtr1ck"
  },
  "npc_0227": {
    "name": "Flierax",
    "ru": "Артём Хиоара проявил себя в составе TNL, регулярно доходившем до поздних стадий онлайн-турниров и небольших LAN в 2025 году. В сентябре перешёл в Inner Circle вместе с пятёркой, а в марте 2026-го был выставлен на трансфер.",
    "en": "Artem Khioara made his name with TNL during its deep runs at online events and smaller LANs in 2025. He transferred to Inner Circle with the roster in September and was transfer-listed in March 2026.",
    "source": "https://www.hltv.org/news/44020/inner-circle-bench-and-transfer-list-flierax"
  },
  "npc_0228": {
    "name": "onic",
    "ru": "Виктор Бабий выступал за украинскую пятёрку TNL вместе с cairne, Dawy и Flierax. Осенью 2025 года перешёл в Inner Circle перед ESL Pro League Season 22, где получил возможность соревноваться с более сильными международными составами.",
    "en": "Viktor Babii represented TNL's Ukrainian lineup with cairne, Dawy and Flierax. He transferred to Inner Circle before ESL Pro League Season 22 in autumn 2025, gaining an opportunity to compete against stronger international rosters.",
    "source": "https://www.hltv.org/news/42725/inner-circle-complete-signing-of-tnl-roster"
  },
  "npc_0259": {
    "name": "ChildKing",
    "ru": "В августе 2025 года ChildKing выступал за Rare Atom вместе с kaze и Tiger. На 31 августа китайский состав занимал 36-е место в рейтинге Valve.",
    "en": "In August 2025 ChildKing played for Rare Atom alongside kaze and Tiger. The Chinese lineup ranked 36th in Valve's standings on August 31.",
    "source": "https://www.hltv.org/valve-ranking/teams/2025/august/31?teamId=5995"
  },
  "npc_0260": {
    "name": "L1haNg",
    "ru": "Ли Ихан перешёл из Newhappy в Rare Atom в апреле 2024 года. Дебютировал на Shanghai Major, затем сыграл на Budapest Major 2025. За 494 карты в клубе показал рейтинг 1,11, а в ноябре 2026 года получил испытательный срок в TYLOO.",
    "en": "Yihang Li joined Rare Atom from Newhappy in April 2024. He debuted at the Shanghai Major and later attended Budapest 2025. After averaging 1.11 across 494 maps with the team, he earned a TYLOO trial in November 2026.",
    "source": "https://www.hltv.org/news/46066/l1hang-joins-tyloo-on-trial"
  },
  "npc_0262": {
    "name": "Summer",
    "ru": "Цай Юйлунь — опытный игрок китайского Counter-Strike, выступавший за TYLOO. Осенью 2023 года вошёл в новое китайское ядро Rare Atom вместе с somebody и expro, получив опыт международного состава с европейскими игроками.",
    "en": "YuLun Cai is a veteran of Chinese Counter-Strike who represented TYLOO. In autumn 2023 he formed Rare Atom's new Chinese core with somebody and expro, gaining experience in a roster that also featured European players.",
    "source": "https://www.hltv.org/news/37220/rare-atom-signs-new-lineup-with-european-duo"
  },
  "npc_0220": {
    "name": "AntyVirus",
    "ru": "В июле 2026 года AntyVirus выступал за DragonClaw вместе с PeTeRoOo и Brylu. На 22 июля команда занимала 119-е место в рейтинге Valve.",
    "en": "In July 2026 AntyVirus represented DragonClaw alongside PeTeRoOo and Brylu. The team ranked 119th in Valve's standings on July 22.",
    "source": "https://www.hltv.org/valve-ranking/teams/2026/july/22?teamId=7969"
  },
  "npc_0221": {
    "name": "fanatyk",
    "ru": "fanatyk представлял DragonClaw в июле 2026 года в составе с AntyVirus и suonko. На 22 июля команда имела 925 очков Valve.",
    "en": "fanatyk represented DragonClaw alongside AntyVirus and suonko in July 2026. The team held 925 Valve points on July 22.",
    "source": "https://www.hltv.org/valve-ranking/teams/2026/july/22?teamId=7969"
  },
  "npc_0224": {
    "name": "suonko",
    "ru": "suonko входил в состав DragonClaw с fanatyk и Brylu, который в июле 2026 года находился в топ-120 рейтинга Valve.",
    "en": "suonko played in the DragonClaw lineup with fanatyk and Brylu that ranked in Valve's global top 120 in July 2026.",
    "source": "https://www.hltv.org/valve-ranking/teams/2026/july/22?teamId=7969"
  },
  "npc_0190": {
    "name": "beastik",
    "ru": "Себастьян Даньо — капитан чешского SINNERS. Весной 2026 года привёл состав к титулу BC Game Masters после побед над G2 и BIG, приблизив команду к приглашению на Cologne Major. В интервью HLTV разбирал влияние давления квалификации на игру.",
    "en": "Sebastian Daňo captained the Czech SINNERS roster to the BC Game Masters title in spring 2026, beating G2 and BIG and bringing the team closer to a Cologne Major invite. He discussed qualification pressure in an HLTV interview.",
    "source": "https://www.hltv.org/news/44223/beastik-the-pressure-of-thinking-about-the-major-got-to-us"
  },
  "npc_0191": {
    "name": "kisserek",
    "ru": "Камиль Банак представлял международную пятёрку SINNERS в 2025–2026 годах. Весной 2026-го вместе с beastik, SHOCK, MoDo и stressarN участвовал в успешной кампании на BC Game Masters, где команда завоевала редкий зарубежный LAN-титул.",
    "en": "Kamil Banak represented SINNERS' international lineup in 2025–2026. In spring 2026 he joined beastik, SHOCK, MoDo and stressarN in the BC Game Masters campaign that brought the club a rare international LAN title.",
    "source": "https://www.hltv.org/news/44192/sinners-surge-into-cologne-major-invite-range-with-bcg-masters-trophy"
  },
  "npc_0192": {
    "name": "Pepo",
    "ru": "Петер Ружичка выступал за SINNERS в двух составах 2025 года: сначала с ZEDKO, затем с kisserek. Во втором составе трижды попадал в тройку на LAN.",
    "en": "Peter Ružička played in two SINNERS lineups in 2025, first with ZEDKO and then with kisserek. The latter recorded three LAN top-three finishes.",
    "source": "https://www.hltv.org/stats/teams/lineups/10577/sinners"
  },
  "npc_0193": {
    "name": "SHOCK",
    "ru": "Макс Квапил — многолетний участник чешского SINNERS. Весной 2026 года вместе с капитаном beastik выиграл BC Game Masters: команда прошла G2 и BIG, завоевав лишь второй в истории организации LAN-трофей за пределами Чехии.",
    "en": "Max Kvapil is a longtime member of the Czech SINNERS lineup. In spring 2026 he helped captain beastik win BC Game Masters, overcoming G2 and BIG to claim only the organization's second LAN trophy outside Czechia.",
    "source": "https://www.hltv.org/news/44192/sinners-surge-into-cologne-major-invite-range-with-bcg-masters-trophy"
  },
  "npc_0194": {
    "name": "stressarN",
    "ru": "Джордан Маневски выступал за SINNERS вместе с Pepo в 2025 году, затем продолжил карьеру в обновлённом составе с MoDo. В марте 2026 года помог международной пятёрке выиграть BC Game Masters и приблизиться к приглашению на Cologne Major.",
    "en": "Jordan Manevski represented SINNERS alongside Pepo in 2025 before continuing with the rebuilt lineup featuring MoDo. In March 2026 he helped the team win BC Game Masters and move closer to a Cologne Major invite.",
    "source": "https://www.hltv.org/news/44192/sinners-surge-into-cologne-major-invite-range-with-bcg-masters-trophy"
  },
  "npc_0196": {
    "name": "cass1n",
    "ru": "Кассио Сантос — бразильский игрок, выступавший за аргентинскую организацию BESTIA. Остался в составе после ухода tomaszin в августе 2026 года.",
    "en": "Cássio Santos is a Brazilian player who represented Argentina's BESTIA. He remained on the roster after tomaszin departed in August 2026.",
    "source": "https://www.hltv.org/news/45389/bestia-bid-farewell-to-tomaszin"
  },
  "npc_0197": {
    "name": "Noktse",
    "ru": "Николас Давила руководил составом BESTIA в качестве капитана. Его бывший тиммейт tomaszin описывал командную игру того периода как основанную на заранее подготовленных тактиках.",
    "en": "Nicolás Dávila captained BESTIA. His former teammate tomaszin described the team's approach during that period as relying on prepared strategies and defaults.",
    "source": "https://www.hltv.org/news/44076/tomaszin-on-roster-changes-were-approaching-the-game-differently"
  },
  "npc_0198": {
    "name": "timo",
    "ru": "Кристиан Перес помог BESTIA квалифицироваться на Austin Major 2025, хотя команда не смогла посетить турнир из-за визовых проблем. В конце года выиграл DraculaN Season 4.",
    "en": "Cristhian Perez helped BESTIA qualify for Austin Major 2025, although visa issues prevented the team from attending. He won DraculaN Season 4 at the end of the year.",
    "source": "https://www.hltv.org/news/43852/bestia-bench-timo"
  },
  "npc_0199": {
    "name": "tomaszin",
    "ru": "Томас Корна провёл более трёх лет в BESTIA. На американском RMR к Shanghai Major показал рейтинг 1,42 за девять карт, а в 2025 году выиграл DraculaN Season 4.",
    "en": "Tomas Corna spent over three years with BESTIA. He posted a 1.42 rating across nine maps at the Shanghai Major Americas RMR and won DraculaN Season 4 in 2025.",
    "source": "https://www.hltv.org/news/45389/bestia-bid-farewell-to-tomaszin"
  },
  "npc_0178": {
    "name": "Gizmy",
    "ru": "Джек фон Шпрекельзен начинал в Monte Gen в 2023 году. С января 2025-го полтора года руководил основным составом Monte: выиграл три LAN-титула и дошёл до третьей стадии Cologne Major 2026, после чего покинул организацию.",
    "en": "Jack von Spreckelsen joined Monte Gen in 2023. From January 2025 he captained Monte's main roster for eighteen months, winning three LAN titles and reaching Stage 3 of the Cologne Major 2026 before departing the organization.",
    "source": "https://www.hltv.org/news/45036/monte-bid-gizmy-farewell"
  },
  "npc_0179": {
    "name": "ryu",
    "ru": "Гитис Глушаускас прошёл академию Monte Gen и в 2024 году получил первые возможности в основном составе Monte. В январе 2026 года вместе с phzy стал одним из первых международных новичков Astralis при переходе клуба на английскую коммуникацию.",
    "en": "Gytis Glušauskas developed with Monte Gen and received opportunities in Monte's main roster in 2024. In January 2026 he and phzy became Astralis' first international signings as the club switched to English communication.",
    "source": "https://www.hltv.org/news/43587/official-astralis-sign-phzy-and-ryu"
  },
  "npc_0282": {
    "name": "clax",
    "ru": "Тимур Сабиров выступал за 9 Pandas, а в августе 2024 года перешёл в Aurora в рамках обмена на r3salt. Позднее продолжил карьеру на европейской сцене в составе Sangal.",
    "en": "Timur Sabirov represented 9 Pandas before moving to Aurora in August 2024 as part of the trade for r3salt. He later continued competing on the European scene with Sangal.",
    "source": "https://www.hltv.org/news/39639/aurora-and-9-pandas-trade-r3salt-and-clax"
  },
  "npc_0283": {
    "name": "danistzz",
    "ru": "Данил Росляков выступал за BETBOOM до весны 2024 года, когда его место занял Magnojez из Spirit Academy. В 2025 году вернулся к международным матчам в составе Sangal вместе с Norwi и r3salt.",
    "en": "Danil Roslyakov represented BETBOOM until spring 2024, when Spirit Academy player Magnojez took his place. In 2025 he continued international competition with Sangal alongside Norwi and r3salt.",
    "source": "https://www.hltv.org/news/38559/betboom-bring-in-magnojez-for-danistzz"
  },
  "npc_0284": {
    "name": "Norwi",
    "ru": "Евгений Ермолин провёл более двух лет в Aurora, с ноября 2022 по апрель 2025 года. После этого продолжил карьеру в Sangal, где в 2025-м выступал вместе с clax и Patsi.",
    "en": "Evgeny Ermolin spent over two years with Aurora, from November 2022 to April 2025. He subsequently continued his career with Sangal, competing alongside clax and Patsi in 2025.",
    "source": "https://www.hltv.org/player/19882/norwi"
  },
  "npc_0286": {
    "name": "r3salt",
    "ru": "Евгений Фролов в 17 лет перешёл из VP.Prodigy в FORZE в начале 2023 года. Весной 2024-го его приобрела Aurora, а в августе клуб обменял молодого игрока на clax из 9 Pandas.",
    "en": "Evgeny Frolov moved from VP.Prodigy to FORZE at age 17 in early 2023. Aurora acquired him in spring 2024 before trading him for 9 Pandas player clax that August.",
    "source": "https://www.hltv.org/news/39639/aurora-and-9-pandas-trade-r3salt-and-clax"
  },
  "npc_0268": {
    "name": "Beccie",
    "ru": "Лукас Баудер Бальсельс выступал в молодом датском составе Sashi. Летом 2025 года вошёл в пятёрку с вернувшимся MistR, опытным снайпером Lucky и тренером HUNDEN; к ноябрю команда поднялась до 62-го места HLTV.",
    "en": "Lukas Bauder Balcells represented Sashi's young Danish roster. In summer 2025 he played alongside returning MistR, experienced AWPer Lucky and coach HUNDEN; by November the team reached 62nd in the HLTV ranking.",
    "source": "https://www.hltv.org/news/42244/mistr-returns-to-sashi"
  },
  "npc_0269": {
    "name": "Cabbi",
    "ru": "Каспер Йенсен перешёл из Espionage в Sashi в апреле 2024 года вместе со всей датской пятёркой. Продолжал выступать с Lucky и MistR, пока осенью 2026-го клуб не начал перестройку состава с попыткой смены региона Valve.",
    "en": "Casper Jensen moved from Espionage to Sashi with the entire Danish roster in April 2024. He continued playing alongside Lucky and MistR until the club began a roster overhaul in autumn 2026 involving an attempted Valve region switch.",
    "source": "https://www.hltv.org/news/45678/mistr-mutually-parts-ways-with-sashi"
  },
  "npc_0270": {
    "name": "MistR",
    "ru": "Миккель Томсен прошёл академию Astralis Talent, затем выступал за Espionage. Весной 2024 года вместе с пятёркой перешёл в Sashi, а летом 2025-го вернулся в её активный состав. В октябре 2026 года покинул клуб по взаимному соглашению.",
    "en": "Mikkel Thomsen came through Astralis Talent before representing Espionage. He moved to Sashi with the lineup in spring 2024, returned to its starting five in summer 2025 and left by mutual agreement in October 2026.",
    "source": "https://www.hltv.org/news/45678/mistr-mutually-parts-ways-with-sashi"
  },
  "npc_0272": {
    "name": "Zyphon",
    "ru": "Расмус Нордфосс стал известен в составе Copenhagen Flames, который занял место в топ-11 Stockholm Major 2021 и вышел в четвертьфинал Antwerp Major 2022. Летом 2022 года покинул клуб после успешного цикла выступлений.",
    "en": "Rasmus Nordfoss rose to prominence with Copenhagen Flames, which placed in the top eleven at the Stockholm Major 2021 and reached the Antwerp Major 2022 quarterfinals. He left the club in summer 2022 after that successful run.",
    "source": "https://www.hltv.org/news/34338/copenhagen-flames-announce-zyphon-exit"
  },
  "npc_0254": {
    "name": "mag1k3Y",
    "ru": "mag1k3Y выступал за GUN5 вместе с SELLTER в ноябре 2025 года. Команда поднялась на 27 позиций до 66-го места HLTV.",
    "en": "mag1k3Y played alongside SELLTER for GUN5 in November 2025, when the team climbed 27 places to 66th on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/november/24/13237"
  },
  "npc_0255": {
    "name": "Sdaim",
    "ru": "Sdaim представлял GUN5 вместе с tex1y и yiksrezo в ноябре 2025 года. Пятёрка имела 11 очков HLTV.",
    "en": "Sdaim represented GUN5 alongside tex1y and yiksrezo in November 2025, when the lineup held 11 HLTV points.",
    "source": "https://www.hltv.org/ranking/teams/2025/november/24/13237"
  },
  "npc_0256": {
    "name": "SELLTER",
    "ru": "Иван Мирошников выступал за FORZE вместе с tN1R и r3salt. Весной 2024 года клуб отправил состав в запас после неудачного начала сезона. В 2025-м продолжил соревновательную карьеру за GUN5.",
    "en": "Ivan Miroshnikov represented FORZE alongside tN1R and r3salt. In spring 2024 the club benched its roster after a difficult start to the season. He continued competing with GUN5 in 2025.",
    "source": "https://www.hltv.org/news/38683/forze-bench-roster-r3salt-joins-aurora"
  },
  "npc_0257": {
    "name": "tex1y",
    "ru": "tex1y выступал в составе GUN5 вместе с SELLTER и yiksrezo, который в ноябре 2025 года вошёл в топ-70 HLTV.",
    "en": "tex1y played alongside SELLTER and yiksrezo for GUN5, whose lineup entered HLTV's top 70 in November 2025.",
    "source": "https://www.hltv.org/ranking/teams/2025/november/24/13237"
  },
  "npc_0258": {
    "name": "yiksrezo",
    "ru": "yiksrezo представлял GUN5 в ноябре 2025 года вместе с mag1k3Y и tex1y. Команда за неделю поднялась на 27 мест в рейтинге HLTV.",
    "en": "yiksrezo represented GUN5 alongside mag1k3Y and tex1y in November 2025, when the team rose 27 places in HLTV's ranking.",
    "source": "https://www.hltv.org/ranking/teams/2025/november/24/13237"
  },
  "npc_0346": {
    "name": "felps",
    "ru": "Жуан Васконселос перешёл из Immortals в SK Gaming в феврале 2017 года. С апреля по июль помог бразильской пятёрке выиграть пять международных турниров, включая ESL One Cologne, и подняться на первое место мирового рейтинга.",
    "en": "João Vasconcellos moved from Immortals to SK Gaming in February 2017. From April to July he helped the Brazilian roster win five international events, including ESL One Cologne, and reach first in the world ranking.",
    "source": "https://www.hltv.org/news/21793/boltz-set-to-replace-felps-on-sk"
  },
  "npc_0445": {
    "name": "phzy",
    "ru": "Лове Смидебрант получил международный опыт в составе китайского Rare Atom. После полугода выступлений в этом проекте весной 2024 года покинул клуб, заявив о намерении продолжить карьеру на европейской сцене.",
    "en": "Love Smidebrant gained international experience with China's Rare Atom. After six months with the project he left in spring 2024, stating his intention to continue competing on the European scene.",
    "source": "https://www.hltv.org/news/38649/rare-atom-down-to-two-as-european-contingent-leaves"
  },
  "npc_0322": {
    "name": "Lobanjica",
    "ru": "Никола Мийоманович выступал за POGGERZ на BLAST Premier Fall Showdown 2021. Весной 2023 года с Twisted Minds дошёл до четвёртого места на азиатском отборе Paris Major, а затем продолжил выступления под тегом Unluko5.",
    "en": "Nikola Mijomanović represented POGGERZ at BLAST Premier Fall Showdown 2021. In spring 2023 he finished fourth at the Paris Major Asia RMR with Twisted Minds and continued playing under the Unluko5 name.",
    "source": "https://www.hltv.org/news/36172/twisted-minds-to-continue-as-unluko5-add-lekr0"
  },
  "npc_0332": {
    "name": "D0cC",
    "ru": "Шуайб Ахмад выиграл с POGGERZ отбор Calyx Dune Cup Fall 2021, получив путёвку на BLAST Premier Fall Showdown. В матче против HEROIC набрал 48 убийств и рейтинг 1,27; позднее представлял Unluko5 вместе с Lobanjica.",
    "en": "Shuaib Ahmad qualified for BLAST Premier Fall Showdown 2021 by winning the Calyx Dune Cup with POGGERZ. Against HEROIC he recorded 48 kills and a 1.27 rating; he later represented Unluko5 alongside Lobanjica.",
    "source": "https://www.hltv.org/matches/2351973/heroic-vs-poggerz-blast-premier-fall-showdown-2021"
  },
  "npc_0326": {
    "name": "freakazoid",
    "ru": "Райан Абадир вернулся в профессиональный CS весной 2015 года, подписав контракт с Cloud9. Летом команда трижды подряд дошла до финалов международных турниров. Позднее выступал в североамериканском составе Swole Patrol.",
    "en": "Ryan Abadir returned to professional Counter-Strike with Cloud9 in spring 2015. That summer the team reached three consecutive international event finals. He later represented North America's Swole Patrol.",
    "source": "https://www.hltv.org/news/29614/freakazoid-calls-it-quits"
  },
  "npc_0841": {
    "name": "Cooper",
    "ru": "Остин Абадир выступал на североамериканской профессиональной сцене за eUnited и Swole Patrol. В 2020 году играл в ESL Pro League и DreamHack Open Summer с Ze Pug Godz, а позднее продолжил соревнования вместе с Mythic.",
    "en": "Austin Abadir competed in North America for eUnited and Swole Patrol. In 2020 he appeared in ESL Pro League and DreamHack Open Summer with Ze Pug Godz, later continuing competition with Mythic.",
    "source": "https://www.hltv.org/player/15007/cooper"
  },
  "npc_0842": {
    "name": "fl0m",
    "ru": "Эрик Флом совмещал профессиональные матчи за Mythic с трансляциями Counter-Strike. В октябре 2025 года объявил собственный рейтинговый LAN-турнир в Лас-Вегасе с призовым фондом 30 тысяч долларов, став организатором соревнований на североамериканской сцене.",
    "en": "Erik Flom combined competitive play for Mythic with Counter-Strike streaming. In October 2025 he announced his own ranked LAN event in Las Vegas with a $30,000 prize pool, becoming a North American tournament organizer.",
    "source": "https://www.hltv.org/news/42840/fl0m-announces-30000-lan-in-las-vegas"
  },
  "npc_0261": {
    "name": "Marek",
    "ru": "Хуан Цзычи получил международный опыт в китайской Rare Atom как временная замена. В конце 2025 года выступал за клуб на Budapest Major, после которого организация завершила сотрудничество с ним и подписала chengking.",
    "en": "Tzu-Chi Huang gained international experience as a stand-in for China's Rare Atom. He represented the club at the Budapest Major in late 2025, after which it ended his spell and recruited chengking.",
    "source": "https://www.hltv.org/news/43424/rare-atom-sign-chengking"
  },
  "npc_0132": {
    "name": "sausol",
    "ru": "Пере Сольсона Саумель получил международный опыт в составе Partizan. В октябре 2022 года вернулся на испанскую сцену, подписав контракт с Movistar Riders вместо DeathZz. Позднее выступал в международной пятёрке Sangal.",
    "en": "Pere Solsona Saumell gained international experience with Partizan. In October 2022 he returned to the Spanish scene by joining Movistar Riders in place of DeathZz. He later represented Sangal's international lineup.",
    "source": "https://www.hltv.org/news/34863/sausol-completes-movistar-riders-move"
  },
  "npc_0156": {
    "name": "kashl1d",
    "ru": "Данила Дронов впервые познакомился с Counter-Strike: Source в восемь лет, а затем перешёл на FACEIT и начал стримить. В 2023 году появились его первые матчи на HLTV; в интервью 2026 года снайпер K27 назвал среди своих ориентиров s1mple, sh1ro и m0NESY.",
    "en": "Danila Dronov first played Counter-Strike: Source at eight before moving to FACEIT and streaming. His first HLTV appearances came in 2023; in a 2026 interview the K27 AWPer cited s1mple, sh1ro and m0NESY as influences.",
    "source": "https://www.hltv.org/news/45888/hltv-prospects-spotlight-xeedo-kashl1d-and-qw1nk1"
  },
  "npc_0157": {
    "name": "qw1nk1",
    "ru": "Даниил Кабылов начал играть на FACEIT в конце 2022 года вместе с друзьями. Уже в октябре 2023-го присоединился к K27, а к ноябрю 2026 года вошёл в число перспективных игроков по версии HLTV Prospects, заняв одиннадцатую позицию.",
    "en": "Daniil Kabilov began playing FACEIT with friends in late 2022. He joined K27 in October 2023 and by November 2026 was ranked eleventh in HLTV Prospects.",
    "source": "https://www.hltv.org/news/45888/hltv-prospects-spotlight-xeedo-kashl1d-and-qw1nk1"
  },
  "npc_0158": {
    "name": "relaxxie",
    "ru": "relaxxie выступал за K27 вместе с xeedo. На 15 декабря 2025 года состав занимал 41-е место мирового рейтинга HLTV.",
    "en": "relaxxie represented K27 alongside xeedo. On December 15, 2025, the lineup ranked 41 globally on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/december/15/13404"
  },
  "npc_0159": {
    "name": "X5G7V",
    "ru": "X5G7V выступал за K27 вместе с kashl1d. На 15 декабря 2025 года состав занимал 41-е место мирового рейтинга HLTV.",
    "en": "X5G7V represented K27 alongside kashl1d. On December 15, 2025, the lineup ranked 41 globally on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/december/15/13404"
  },
  "npc_0160": {
    "name": "xeedo",
    "ru": "Алексей Микулич после выхода CS2 вернулся к активной игре на FACEIT и добрался до топ-15 рейтинга Elo. По рекомендации zweih получил приглашение в K27. В ноябре 2026-го занял третью строчку HLTV Prospects.",
    "en": "Aleksey Mikulich returned to active FACEIT play after CS2's release and reached the top 15 in Elo. A recommendation from zweih led to an invitation to K27. He ranked third in HLTV Prospects in November 2026.",
    "source": "https://www.hltv.org/news/45888/hltv-prospects-spotlight-xeedo-kashl1d-and-qw1nk1"
  },
  "npc_0200": {
    "name": "avid",
    "ru": "avid выступал за Alliance вместе с twist. На 22 декабря 2025 года состав занимал 45-е место мирового рейтинга HLTV.",
    "en": "avid represented Alliance alongside twist. On December 22, 2025, the lineup ranked 45 globally on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/december/22/13404"
  },
  "npc_0201": {
    "name": "eraa",
    "ru": "eraa выступал за Alliance вместе с upE. На 22 декабря 2025 года состав занимал 45-е место мирового рейтинга HLTV.",
    "en": "eraa represented Alliance alongside upE. On December 22, 2025, the lineup ranked 45 globally on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/december/22/13404"
  },
  "npc_0202": {
    "name": "poiii",
    "ru": "Алекс Нюхольм Сундгрен развивался в EYEBALLERS под руководством JW. Летом 2025 года на правах свободного агента перешёл в Alliance, где продолжил учиться у опытного капитана twist.",
    "en": "Alex Nyholm Sundgren developed in EYEBALLERS under JW's guidance. In summer 2025 he joined Alliance on a free transfer, continuing his development under experienced in-game leader twist.",
    "source": "https://www.hltv.org/news/42097/alliance-announce-poiii-on-a-free-transfer"
  },
  "npc_0203": {
    "name": "twist",
    "ru": "Симон Элиассон дошёл до полуфинала ELEAGUE Major Atlanta 2017 с fnatic. Осенью 2019-го перешёл в NiP как снайпер, а в 2020 году сменил роль на рифлера после прихода nawwk. Позднее выступал за шведскую Alliance.",
    "en": "Simon Eliasson reached the ELEAGUE Major Atlanta 2017 semifinals with fnatic. He joined NiP as an AWPer in autumn 2019, switching to rifling in 2020 after nawwk took over the sniper role. He later represented Sweden's Alliance.",
    "source": "https://www.hltv.org/news/31167/nip-release-twist"
  },
  "npc_0204": {
    "name": "upE",
    "ru": "upE выступал за Alliance вместе с poiii. На 22 декабря 2025 года состав занимал 45-е место мирового рейтинга HLTV.",
    "en": "upE represented Alliance alongside poiii. On December 22, 2025, the lineup ranked 45 globally on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/december/22/13404"
  },
  "npc_0205": {
    "name": "bajmi",
    "ru": "Войцех Стшельчик выступал за польский ESC в успешной серии сентября 2025 года: команда выиграла 13 матчей подряд. В победном финале CCT Season 3 Europe Series 6 против BETBOOM его результат — 43 убийства и 75,3 среднего урона.",
    "en": "Wojciech Strzelczyk represented Poland's ESC during its 13-series winning streak in September 2025. In the CCT Season 3 Europe Series 6 final victory over BETBOOM he recorded 43 kills and 75.3 ADR.",
    "source": "https://www.hltv.org/news/42738/esc-win-cct-s3-s6-to-mark-13-series-wins-in-a-row"
  },
  "npc_0206": {
    "name": "moonwalk",
    "ru": "Бартош Миколайчик выступал за польский ESC в успешной серии сентября 2025 года: команда выиграла 13 матчей подряд. В победном финале CCT Season 3 Europe Series 6 против BETBOOM его результат — лучший рейтинг серии 1,38 и 53 убийства.",
    "en": "Bartosz Mikołajczyk represented Poland's ESC during its 13-series winning streak in September 2025. In the CCT Season 3 Europe Series 6 final victory over BETBOOM he recorded a series-best 1.38 rating and 53 kills.",
    "source": "https://www.hltv.org/news/42738/esc-win-cct-s3-s6-to-mark-13-series-wins-in-a-row"
  },
  "npc_0207": {
    "name": "olimp",
    "ru": "Патрык Возняк выступал за польский ESC в успешной серии сентября 2025 года: команда выиграла 13 матчей подряд. В победном финале CCT Season 3 Europe Series 6 против BETBOOM его результат — рейтинг 1,17 при равном счёте 44–44 по убийствам и смертям.",
    "en": "Patryk Woźniak represented Poland's ESC during its 13-series winning streak in September 2025. In the CCT Season 3 Europe Series 6 final victory over BETBOOM he recorded a 1.17 rating with a 44–44 kill-death record.",
    "source": "https://www.hltv.org/news/42738/esc-win-cct-s3-s6-to-mark-13-series-wins-in-a-row"
  },
  "npc_0208": {
    "name": "reiko",
    "ru": "Камиль Цегелко выступал за польский ESC в успешной серии сентября 2025 года: команда выиграла 13 матчей подряд. В победном финале CCT Season 3 Europe Series 6 против BETBOOM его результат — 45 убийств в трёхкарточном финале.",
    "en": "Kamil Cegiełko represented Poland's ESC during its 13-series winning streak in September 2025. In the CCT Season 3 Europe Series 6 final victory over BETBOOM he recorded 45 kills in the three-map final.",
    "source": "https://www.hltv.org/news/42738/esc-win-cct-s3-s6-to-mark-13-series-wins-in-a-row"
  },
  "npc_0209": {
    "name": "SaMey",
    "ru": "Давид Станчак выступал за польский ESC в успешной серии сентября 2025 года: команда выиграла 13 матчей подряд. В победном финале CCT Season 3 Europe Series 6 против BETBOOM его результат — рейтинг 1,08 и 41 убийство.",
    "en": "Dawid Stańczak represented Poland's ESC during its 13-series winning streak in September 2025. In the CCT Season 3 Europe Series 6 final victory over BETBOOM he recorded a 1.08 rating and 41 kills.",
    "source": "https://www.hltv.org/news/42738/esc-win-cct-s3-s6-to-mark-13-series-wins-in-a-row"
  },
  "npc_0210": {
    "name": "alpha",
    "ru": "Даниил Дёмин присоединился к Sprout в мае 2023 года и уже в 18 лет получил капитанскую роль в международной пятёрке с w0nderful, raalz и spooke. Позднее продолжил выступления за CYBERSHOKE.",
    "en": "Daniil Demin joined Sprout in May 2023 and at age 18 took over leadership of the international roster featuring w0nderful, raalz and spooke. He later continued competing with CYBERSHOKE.",
    "source": "https://www.hltv.org/news/36617/sprout-reveal-new-roster"
  },
  "npc_0211": {
    "name": "bl1x1",
    "ru": "Давид Степанянц развивался в составе CYBERSHOKE и выступал в европейских онлайн-турнирах вместе с glowiing. В 2026 году несколько раз упоминался в материалах HLTV Prospects; в августе клуб перевёл обоих игроков в запас.",
    "en": "David Stepanyants developed with CYBERSHOKE and competed in European online tournaments alongside glowiing. He featured in several HLTV Prospects reports in 2026, before both players were moved to the bench in August.",
    "source": "https://www.hltv.org/player/22803/bl1x1"
  },
  "npc_0212": {
    "name": "glowiing",
    "ru": "Александр Мациевич добился прорыва на международной сцене в возрасте 30 лет. В 2024 году помог 9 Pandas пройти квалификацию Copenhagen Major, обыграв GamerLegion; однако команда не смогла прибыть на турнир и уступила ей место.",
    "en": "Aleksandr Matsievich broke through internationally at age 30. In 2024 he helped 9 Pandas qualify for the Copenhagen Major by defeating GamerLegion, but travel difficulties prevented his team from attending and GamerLegion took its spot.",
    "source": "https://www.hltv.org/news/38469/glowiing-in-his-30s-who-is-9-pandas-star-rifler"
  },
  "npc_0213": {
    "name": "notineki",
    "ru": "Денис Калачёв провёл два года в составе CYBERSHOKE — с апреля 2024-го по апрель 2026-го. Среди выступлений за клуб выделяется победная карта Ancient против 9INE в декабре 2025 года, где его рейтинг составил 1,65.",
    "en": "Denis Kalachev spent two years with CYBERSHOKE from April 2024 to April 2026. A notable performance during that period came on Ancient against 9INE in December 2025, where he recorded a 1.65 rating in a map win.",
    "source": "https://www.hltv.org/stats/players/matches/21710/notineki"
  },
  "npc_0222": {
    "name": "Frontsiderr",
    "ru": "Frontsiderr выступал за Oramond вместе с fanatyk. На 15 декабря 2025 года состав занимал 44-е место мирового рейтинга HLTV.",
    "en": "Frontsiderr represented Oramond alongside fanatyk. On December 15, 2025, the lineup ranked 44 globally on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/december/15/13404"
  },
  "npc_0223": {
    "name": "SpavaQu",
    "ru": "SpavaQu выступал за Oramond вместе с suonko. На 15 декабря 2025 года состав занимал 44-е место мирового рейтинга HLTV.",
    "en": "SpavaQu represented Oramond alongside suonko. On December 15, 2025, the lineup ranked 44 globally on HLTV.",
    "source": "https://www.hltv.org/ranking/teams/2025/december/15/13404"
  },
  "npc_0230": {
    "name": "doc",
    "ru": "Данило Баррос выступал за Sharks с июня 2023 года по июль 2026-го. После партнёрства организации с DENDELE продолжил играть под новым тегом вместе с прежними партнёрами; осенью 2026 года выступил на Singapore Major.",
    "en": "Danilo Barros represented Sharks from June 2023 to July 2026. After the organization's partnership with DENDELE he continued with the roster under the new tag, appearing at the Singapore Major in late 2026.",
    "source": "https://www.hltv.org/player/22911/doc"
  },
  "npc_0231": {
    "name": "gafolo",
    "ru": "Виктор Андраде провёл несколько сезонов в Sharks начиная с января 2023 года. Летом 2026-го продолжил выступления с ядром команды под тегом DENDELE после заключения партнёрства, а в ноябре сыграл на Singapore Major.",
    "en": "Victor Andrade spent several seasons with Sharks starting in January 2023. In summer 2026 he continued with the team's core under the DENDELE tag following a partnership, and played at the Singapore Major in November.",
    "source": "https://www.hltv.org/player/20558/gafolo"
  },
  "npc_0232": {
    "name": "koala",
    "ru": "Жуан Пфеффер подписал контракт с Sharks в мае 2024 года. Летом 2026-го вместе с бразильской пятёркой продолжил выступления под тегом DENDELE после партнёрства организаций; в ноябре сыграл против Eternal Fire на Singapore Major.",
    "en": "João Pfeffer signed with Sharks in May 2024. In summer 2026 he continued competing under the DENDELE tag with his teammates following the organizations' partnership; in November he faced Eternal Fire at the Singapore Major.",
    "source": "https://www.hltv.org/news/45166/sharks-to-play-as-dendele-following-partnership"
  },
  "npc_0234": {
    "name": "rdnzao",
    "ru": "Даниел Монтейро выступал в бразильской пятёрке Sharks, а летом 2026 года продолжил карьеру под тегом DENDELE. В декабре 2026-го в серии ESL Challenger League против ShindeN набрал 48 убийств при 38 смертях и рейтинг 1,49.",
    "en": "Daniel Monteiro represented Sharks' Brazilian roster before continuing under the DENDELE tag in summer 2026. In December 2026 he recorded 48 kills, 38 deaths and a 1.49 rating against ShindeN in the ESL Challenger League.",
    "source": "https://www.hltv.org/matches/2400974/dendele-vs-shinden-esl-challenger-league-season-52-south-america-cup-4"
  },
  "npc_0273": {
    "name": "HUASOPEEK",
    "ru": "Матиас Ибаньес Эрнандес стал одним из лидеров 9z на XSE Pro League Guangzhou 2026. Команда завоевала первый международный LAN-трофей, а чилийский игрок получил свою первую медаль MVP HLTV.",
    "en": "Matias Ibañez Hernandez was a leading performer for 9z at XSE Pro League Guangzhou 2026. The team secured its first international LAN trophy and the Chilean player earned his first HLTV MVP medal.",
    "source": "https://www.hltv.org/news/45121/huasopeek-earns-career-first-mvp-award-at-xse-pro-league"
  },
  "npc_0274": {
    "name": "levi",
    "ru": "Гильерме Густаво выступал за W7M до перехода в 9z в июле 2025 года. Вместе с urban0 вошёл в обновлённую южноамериканскую пятёрку после ухода MartinezSa. В ноябре клуб перевёл бразильское дуо в запас.",
    "en": "Guilherme Gustavo represented W7M before joining 9z in July 2025. Alongside urban0 he entered the rebuilt South American lineup following MartinezSa's departure. The club benched the Brazilian duo in November.",
    "source": "https://www.hltv.org/news/43235/9z-sign-meyern-and-luchov"
  },
  "npc_0276": {
    "name": "urban0",
    "ru": "Лукас Урбано продолжил карьеру в 9z летом 2025 года после выступлений за W7M. Его приход вместе с levi позволил клубу вновь собрать полностью южноамериканский состав; позднее их места заняли meyern и luchov.",
    "en": "Lucas Urbano continued his career with 9z in summer 2025 after representing W7M. His arrival alongside levi restored an all-South-American lineup; their positions were later filled by meyern and luchov.",
    "source": "https://www.hltv.org/news/42317/9z-sign-brazilian-duo"
  },
  "npc_0235": {
    "name": "adamb",
    "ru": "Адам Онгстрём помог Metizport выиграть Svenska Cupen 2024 и дважды пройти на BLAST Premier Showdown. После неудачного Austin Major 2025 покинул клуб, выступал за OG, а в сентябре 2026 года получил контракт с NiP.",
    "en": "Adam Ångström helped Metizport win Svenska Cupen 2024 and qualify for BLAST Premier Showdown twice. After a difficult Austin Major 2025 he left the club, represented OG and joined NiP in September 2026.",
    "source": "https://www.hltv.org/player/20878/adamb"
  },
  "npc_0239": {
    "name": "spooke",
    "ru": "Улле Грундстрём получил контракт со Sprout в 2023 году вместе с w0nderful и raalz. В международном составе играл под руководством молодого капитана alpha; позднее представлял шведскую Johnny Speeds и OG.",
    "en": "Olle Grundström signed for Sprout in 2023 alongside w0nderful and raalz. In the international roster he played under young captain alpha, later representing Sweden's Johnny Speeds and OG.",
    "source": "https://www.hltv.org/news/36617/sprout-reveal-new-roster"
  },
  "npc_900000": {
    "name": "StRoGo",
    "ru": "Иван Шурпатов выступал за WW TEAM и транслировал матчи команды. В июле 2026 года проводил медийный турнир формата 2×2.",
    "en": "Ivan Shurpatov represented WW TEAM and streamed its matches. In July 2026 he hosted a media tournament in the 2v2 format.",
    "source": "https://twitchtracker.com/strogo/streams"
  },
  "npc_900001": {
    "name": "m3wsu",
    "ru": "Тимур Коренев выступал за WW TEAM вместе с deko. В сентябре 2026 года участвовал в матчах Exort Fiesta Series 2.",
    "en": "Timur Korenev represented WW TEAM alongside deko and participated in Exort Fiesta Series 2 matches in September 2026.",
    "source": "https://twitchtracker.com/strogo/streams"
  },
  "npc_900003": {
    "name": "ct0m",
    "ru": "Артём Максимов выступал за WW TEAM. В открытой квалификации GLuck Yungstar клуб отметил его рейтинг 1,57 в третьем раунде квалификации.",
    "en": "Artem Maksimov represented WW TEAM. During the GLuck Yungstar open qualifier the club highlighted his 1.57 rating in the third qualification round.",
    "source": "https://t.me/s/wTeamCs/3360"
  },
  "npc_900005": {
    "name": "kelieN",
    "ru": "Владимир Болдырев выступал за WW TEAM. В июле 2026 года участвовал в серии матчей MPKBK CIS LAN Season 6.",
    "en": "Vladimir Boldyrev represented WW TEAM and participated in MPKBK CIS LAN Season 6 matches in July 2026.",
    "source": "https://twitchtracker.com/strogo/streams"
  },
  "npc_900008": {
    "name": "des0ut",
    "ru": "В июле 2026 года des0ut был указан среди комментаторов турнира StRoGo FONCUP 2×2. В сентябре комментировал матчи WW TEAM.",
    "en": "In July 2026 des0ut was listed as a commentator for StRoGo FONCUP 2v2. In September he commentated WW TEAM matches.",
    "source": "https://twitchtracker.com/strogo/streams"
  },
  "npc_900020": {
    "name": "PCH3LK1N",
    "ru": "PCH3LK1N был заявлен комментатором медийной серии StRoGo и deepins против m3wsu и leva2k 18 июля 2026 года.",
    "en": "PCH3LK1N was listed as a commentator for the media series featuring StRoGo and deepins against m3wsu and leva2k on July 18, 2026.",
    "source": "https://twitchtracker.com/strogo/streams"
  },
  "npc_900028": {
    "name": "Quickhuntik",
    "ru": "Quickhuntik участвовал в трансляциях матчей команды StRoGo на FONBET MEDIA ELEAGUE в сентябре 2026 года.",
    "en": "Quickhuntik appeared in broadcasts of StRoGo's team at FONBET MEDIA ELEAGUE in September 2026.",
    "source": "https://www.twitchtranscripts.com/channel/strogo"
  },
  "npc_900018": {
    "name": "skywhywalker",
    "ru": "skywhywalker участвовал в совместных трансляциях FACEIT со StRoGo и был указан комментатором матчей WW TEAM на Exort Fiesta Series 2.",
    "en": "skywhywalker appeared in joint FACEIT streams with StRoGo and was listed as a commentator for WW TEAM matches at Exort Fiesta Series 2.",
    "source": "https://www.twitchtranscripts.com/channel/strogo"
  },
  "npc_900012": {
    "name": "Shadowkek",
    "ru": "Shadowkek был указан тренером WW TEAM на MPKBK CIS LAN Season 7 и комментатором матчей команды в закрытой квалификации Private Club.",
    "en": "Shadowkek was listed as WW TEAM's coach at MPKBK CIS LAN Season 7 and as a commentator during the Private Club closed qualifier.",
    "source": "https://twitchtracker.com/strogo/streams"
  },
  "npc_900023": {
    "name": "DangerLyoha",
    "ru": "DangerLyoha участвовал в медийном турнире StRoGo FONCUP 2×2 17 июля 2026 года.",
    "en": "DangerLyoha participated in the StRoGo FONCUP 2v2 media tournament on July 17, 2026.",
    "source": "https://twitchtracker.com/strogo/streams"
  },
  "npc_900011": {
    "name": "Evelone",
    "ru": "Evelone организовывал медийные шоу-матчи по CS2, включая встречу со StRoGo в январе 2026 года.",
    "en": "Evelone organized CS2 media showmatches, including an event featuring StRoGo in January 2026.",
    "source": "https://www.youtube.com/watch?v=txlnbHOQrPY"
  },
  "npc_900013": {
    "name": "Mokrivskyi",
    "ru": "Mokrivskyi участвовал в медийном шоу-матче Evelone по CS2 в январе 2026 года вместе с ct0m и m3wsu.",
    "en": "Mokrivskyi appeared in Evelone's January 2026 CS2 showmatch alongside ct0m and m3wsu.",
    "source": "https://www.youtube.com/watch?v=txlnbHOQrPY"
  },
  "npc_900016": {
    "name": "Skillz0r",
    "ru": "Skillz0r участвовал в январском шоу-матче Evelone по CS2 в 2026 году вместе с другими стримерами.",
    "en": "Skillz0r appeared in Evelone's January 2026 CS2 showmatch with other streamers.",
    "source": "https://www.youtube.com/watch?v=txlnbHOQrPY"
  },
  "npc_0126": {
    "name": "d1Ledez",
    "ru": "Даниил Кустов выступал за BETBOOM. Весной 2026 года после вынужденного отсутствия в европейском составе вернулся в основу; даже во время разлуки с командой участвовал в тренировках и разборах.",
    "en": "Daniil Kustov represented BETBOOM. In spring 2026 he returned to the starting roster after an absence from its European lineup, having continued to take part in team practice and review sessions.",
    "source": "https://www.hltv.org/news/44322/d1ledez-returns-to-betbooms-starting-roster-as-zorte-stays-for-the-season-over-artfr0st"
  },
  "npc_0214": {
    "name": "zorte",
    "ru": "Александр Загодыренко выступал за FORZE с февраля 2021 по июль 2023 года, затем продолжил карьеру в BETBOOM. Весной 2026 года сохранил место снайпера в команде после перестановок в составе.",
    "en": "Aleksandr Zagodyrenko represented FORZE from February 2021 to July 2023 before continuing his career with BETBOOM. He retained his AWP position after the team's roster changes in spring 2026.",
    "source": "https://www.hltv.org/news/44322/d1ledez-returns-to-betbooms-starting-roster-as-zorte-stays-for-the-season-over-artfr0st"
  },
  "npc_0323": {
    "name": "ohnePixel",
    "ru": "Марк Циммерман получил награду HLTV Streamer of the Year за 2023 год. В 2024-м вышел за пределы стриминга, поддержав состав DRILLAS и выступив его тренером на квалификации Shanghai Major.",
    "en": "Mark Zimmermann received HLTV's Streamer of the Year award for 2023. In 2024 he ventured beyond streaming by backing DRILLAS and coaching the roster during the Shanghai Major qualification campaign.",
    "source": "https://www.hltv.org/news/40219/ohnepixel-i-wanted-to-support-some-guys-who-otherwise-wouldnt-have-the-chance-to-go-to-a-major"
  },
  "npc_0324": {
    "name": "CeRq",
    "ru": "Цветелин Димитров провёл пять лет на североамериканской сцене: сначала в NRG, затем в Evil Geniuses. В 2019 году занял 18-е место в рейтинге HLTV, а в начале 2023-го покинул EG.",
    "en": "Tsvetelin Dimitrov spent five years on the North American scene, first with NRG and then Evil Geniuses. He placed eighteenth in HLTV's 2019 ranking and left EG at the start of 2023.",
    "source": "https://www.hltv.org/news/35341/cerq-leaves-evil-geniuses"
  },
  "npc_0327": {
    "name": "Pimp",
    "ru": "Якоб Виннече выступал за dignitas и SK, а летом 2016 года перешёл в Team Liquid. Вместе с североамериканским составом занял 3–4-е место на ESL One New York 2016; позднее стал свободным агентом.",
    "en": "Jacob Winneche played for dignitas and SK before joining Team Liquid in summer 2016. He reached the ESL One New York 2016 semifinals with the North American roster and later became a free agent.",
    "source": "https://www.hltv.org/news/20990/liquid-release-pimp"
  },
  "npc_0330": {
    "name": "jasonR",
    "ru": "Джейсон Рушельски получил возможность сыграть за OpTic в качестве замены в марте 2017 года. После весенних выступлений за команду покинул состав в июне, уступив место hazed.",
    "en": "Jason Ruchelski earned an opportunity to play for OpTic as a stand-in in March 2017. After competing with the roster through spring, he departed in June, with hazed taking his place.",
    "source": "https://www.hltv.org/news/20703/jasonr-leaves-optic-hazed-steps-in"
  },
  "npc_0443": {
    "name": "F1KU",
    "ru": "Польский игрок пришёл в OG в 2022 году и помог организации впервые отобраться на Major в Рио. Затем участвовал в Major в Париже и Остине; летом 2025-го покинул команду после более чем трёх лет выступлений.",
    "en": "The Polish player joined OG in 2022 and helped the organization qualify for its first Major in Rio. He later competed at the Paris and Austin Majors, leaving OG in summer 2025 after more than three years.",
    "source": "https://www.hltv.org/news/42363/f1ku-steps-away-from-og-after-over-three-years"
  },
  "npc_0520": {
    "name": "szejn",
    "ru": "Хуберт Святлы в 2021 году перешёл из Izako Boars в новую академию mousesports — MOUZ NXT. Развивался вместе с siuhy, torzsi и JDC в одном из первых крупных академических проектов CS:GO.",
    "en": "Hubert Światły moved from Izako Boars to mousesports' newly founded MOUZ NXT in 2021. He developed alongside siuhy, torzsi and JDC in one of CS:GO's early major academy projects.",
    "source": "https://www.hltv.org/news/31935/mousesports-announce-secondary-roster"
  },
  "npc_0133": {
    "name": "dukefissura",
    "ru": "Сулеймен Оразалы — участник соревновательной сцены Counter-Strike. В составе HOTU сыграл против Bebop на CCT Season 3 Europe Series 18. В протоколе серии у казахстанского игрока зафиксированы 65 убийств и рейтинг 1.19.",
    "en": "Suleimen Orazaly is a competitive Counter-Strike player. He represented HOTU against Bebop at CCT Season 3 Europe Series 18. The Kazakh player's series record included 65 kills and a 1.19 rating.",
    "source": "https://www.hltv.org/matches/2391208/cct-season-3-europe-series-18-round-of-16-3-cct-season-3-europe-series-18"
  },
  "npc_0134": {
    "name": "frontales",
    "ru": "Ким Аргунов — участник соревновательной сцены Counter-Strike. В составе HOTU сыграл против Bebop на CCT Season 3 Europe Series 18. Российский игрок участвовал в матчах состава вместе с mizu и n0rb3r7.",
    "en": "Kim Argunov is a competitive Counter-Strike player. He represented HOTU against Bebop at CCT Season 3 Europe Series 18. The Russian player competed alongside mizu and n0rb3r7.",
    "source": "https://www.hltv.org/matches/2391208/cct-season-3-europe-series-18-round-of-16-3-cct-season-3-europe-series-18"
  },
  "npc_0135": {
    "name": "kAlash",
    "ru": "Альтаир Аскаров — участник соревновательной сцены Counter-Strike. В составе HOTU сыграл против Bebop на CCT Season 3 Europe Series 18. Казахстанский игрок провёл серию вместе с соотечественником dukefissura.",
    "en": "Altair Askarov is a competitive Counter-Strike player. He represented HOTU against Bebop at CCT Season 3 Europe Series 18. The Kazakh player contested the series alongside compatriot dukefissura.",
    "source": "https://www.hltv.org/matches/2391208/cct-season-3-europe-series-18-round-of-16-3-cct-season-3-europe-series-18"
  },
  "npc_0136": {
    "name": "mizu",
    "ru": "Дмитрий Кондратьев — участник соревновательной сцены Counter-Strike. В составе HOTU сыграл против Bebop на CCT Season 3 Europe Series 18. В серии из трёх карт набрал 69 убийств при рейтинге 1.16 и был отмечен как лучший игрок матча.",
    "en": "Dmitry Kondratev is a competitive Counter-Strike player. He represented HOTU against Bebop at CCT Season 3 Europe Series 18. He recorded 69 kills and a 1.16 rating across three maps and was listed as the match's top player.",
    "source": "https://www.hltv.org/matches/2391208/cct-season-3-europe-series-18-round-of-16-3-cct-season-3-europe-series-18"
  },
  "npc_0165": {
    "name": "shield",
    "ru": "Робертс Типсис — участник соревновательной сцены Counter-Strike. В составе 9INE сыграл против BETBOOM на PGL Bucharest 2026 Europe Closed Qualifier. Латвийский игрок участвовал в европейской квалификации вместе с польско-датским ядром.",
    "en": "Roberts Tipsis is a competitive Counter-Strike player. He represented 9INE against BETBOOM at PGL Bucharest 2026 Europe Closed Qualifier. The Latvian player competed in European qualifying alongside the Polish-Danish core.",
    "source": "https://www.hltv.org/matches/2390823/9ine-vs-betboom-pgl-bucharest-2026-europe-closed-qualifier"
  },
  "npc_0233": {
    "name": "maxxkor",
    "ru": "Максимо Кортина — участник соревновательной сцены Counter-Strike. В составе DENDELE сыграл против NAOCOPULAS на Gamers Club Masters VII. Аргентинский участник выступал в южноамериканском составе вместе с бразильским ядром.",
    "en": "Máximo Cortina is a competitive Counter-Strike player. He represented DENDELE against NAOCOPULAS at Gamers Club Masters VII. The Argentinian player competed in a South American roster alongside its Brazilian core.",
    "source": "https://www.hltv.org/matches/2399958/dendele-vs-naocopulas-gamers-club-masters-vii"
  },
  "npc_0287": {
    "name": "flouzer",
    "ru": "Илья Селифонов — участник соревновательной сцены Counter-Strike. В составе Nuclear TigeRES сыграл против SPARTA на CCT Season 3 Contenders Eastern Europe Series 1. В протоколе матча отмечены 33 убийства, 14 ассистов и рейтинг 1.61.",
    "en": "Ilya Selifonov is a competitive Counter-Strike player. He represented Nuclear TigeRES against SPARTA at CCT Season 3 Contenders Eastern Europe Series 1. The match record includes 33 kills, 14 assists and a 1.61 rating.",
    "source": "https://www.hltv.org/stats/matches/120054/nuclear-tigeres-vs-sparta"
  },
  "npc_0288": {
    "name": "m1QUSE",
    "ru": "Денис Карпович — участник соревновательной сцены Counter-Strike. В составе Nuclear TigeRES сыграл против SPARTA на CCT Season 3 Contenders Eastern Europe Series 1. Белорусский игрок набрал 44 убийства, выиграл четыре клатча и показал рейтинг 1.84.",
    "en": "Denis Karpovich is a competitive Counter-Strike player. He represented Nuclear TigeRES against SPARTA at CCT Season 3 Contenders Eastern Europe Series 1. The Belarusian player recorded 44 kills, four clutches and a 1.84 rating.",
    "source": "https://www.hltv.org/stats/matches/120054/nuclear-tigeres-vs-sparta"
  },
  "npc_0289": {
    "name": "Re1GN",
    "ru": "Даниил Чеканин — участник соревновательной сцены Counter-Strike. В составе Nuclear TigeRES сыграл против SPARTA на CCT Season 3 Contenders Eastern Europe Series 1. Российский игрок участвовал в восточноевропейской серии вместе с z1k4.",
    "en": "Daniil Chekanin is a competitive Counter-Strike player. He represented Nuclear TigeRES against SPARTA at CCT Season 3 Contenders Eastern Europe Series 1. The Russian player competed in the Eastern European circuit alongside z1k4.",
    "source": "https://www.hltv.org/stats/matches/120054/nuclear-tigeres-vs-sparta"
  },
  "npc_0290": {
    "name": "senka",
    "ru": "Арсений Козловский — участник соревновательной сцены Counter-Strike. В составе Nuclear TigeRES сыграл против SPARTA на CCT Season 3 Contenders Eastern Europe Series 1. Белорусский участник состава набрал 19 ассистов и рейтинг 1.09.",
    "en": "Arseniy Kozlovsky is a competitive Counter-Strike player. He represented Nuclear TigeRES against SPARTA at CCT Season 3 Contenders Eastern Europe Series 1. The Belarusian member of the roster recorded 19 assists and a 1.09 rating.",
    "source": "https://www.hltv.org/stats/matches/120054/nuclear-tigeres-vs-sparta"
  },
  "npc_0291": {
    "name": "z1k4",
    "ru": "Тимур Асхадулин — участник соревновательной сцены Counter-Strike. В составе Nuclear TigeRES сыграл против SPARTA на CCT Season 3 Contenders Eastern Europe Series 1. Выступал в международном составе с российскими и белорусскими игроками.",
    "en": "Timur Askhadulin is a competitive Counter-Strike player. He represented Nuclear TigeRES against SPARTA at CCT Season 3 Contenders Eastern Europe Series 1. He competed in the international roster with Russian and Belarusian players.",
    "source": "https://www.hltv.org/stats/matches/120054/nuclear-tigeres-vs-sparta"
  },
  "npc_0298": {
    "name": "Wolffe",
    "ru": "Кайл Гринфилд — участник соревновательной сцены Counter-Strike. В составе LAG выступал против Take Flyte на североамериканской сцене 2025 года. Американский игрок представлял состав вместе с Sandman и consti.",
    "en": "Kyle Greenfield is a competitive Counter-Strike player. He represented LAG against Take Flyte during 2025 competition. The American player represented the roster alongside Sandman and consti.",
    "source": "https://www.hltv.org/stats/matches/performance/117209/lag-vs-take-flyte"
  },
  "npc_0299": {
    "name": "mason",
    "ru": "Мейсон Уоткинс — участник соревновательной сцены Counter-Strike. В составе LAG выступал против Take Flyte на североамериканской сцене 2025 года. Выступал в североамериканской пятёрке вместе с brett и Wolffe.",
    "en": "Mason Watkins is a competitive Counter-Strike player. He represented LAG against Take Flyte during 2025 competition. He competed in a North American lineup alongside brett and Wolffe.",
    "source": "https://www.hltv.org/stats/matches/performance/117209/lag-vs-take-flyte"
  },
  "npc_0300": {
    "name": "brett",
    "ru": "Бретт Райн — участник соревновательной сцены Counter-Strike. В составе LAG выступал против Take Flyte на североамериканской сцене 2025 года. Американский участник состава участвовал в региональной серии матчей с mason и consti.",
    "en": "Brett Rhein is a competitive Counter-Strike player. He represented LAG against Take Flyte during 2025 competition. The American player competed on the regional circuit alongside mason and consti.",
    "source": "https://www.hltv.org/stats/matches/performance/117209/lag-vs-take-flyte"
  },
  "npc_0182": {
    "name": "kye",
    "ru": "Кайке Бертолуччи прошёл академии paiN и FURIA. Весной 2024 года получил шанс в основном составе FURIA после ухода arT и выступал в качестве замены до летнего подписания skullz.",
    "en": "Kayke Bertolucci developed in the paiN and FURIA academies. In spring 2024 he earned an opportunity with FURIA's main roster after arT's departure and stood in until skullz joined that summer.",
    "source": "https://www.hltv.org/news/39353/official-furia-sign-skullz"
  },
  "npc_0185": {
    "name": "zevy",
    "ru": "Ромеу Рокко перешёл в paiN в августе 2022 года, заняв место снайпера. За почти год в составе держал рейтинг 1.14, а летом 2023-го покинул команду и продолжил карьеру в Fluxo.",
    "en": "Romeu Rocco joined paiN as its AWPer in August 2022. He averaged a 1.14 rating across nearly a year with the team, then left in summer 2023 to continue his career with Fluxo.",
    "source": "https://www.hltv.org/news/36616/fluxo-complete-roster-overhaul-with-zevy-pkl-t9rnay-additions"
  },
  "npc_0167": {
    "name": "FreeZe",
    "ru": "Лукас Хегманн выступал за немецкий состав ALTERNATE aTTaX. В ноябре 2023 года играл вместе со Spiidi, PerX и awzek; на тот момент HLTV фиксировал 105 карт за предыдущие три месяца с рейтингом 1.01.",
    "en": "Lukas Hegmann competed with Germany's ALTERNATE aTTaX. In November 2023 he played alongside Spiidi, PerX and awzek; HLTV recorded a 1.01 rating across 105 maps in the preceding three months.",
    "source": "https://www.hltv.org/news/37505/panix-returns-to-alternate-attax"
  },
  "npc_0242": {
    "name": "tO0RO",
    "ru": "Вадим Арков выступал за Virtus.pro в ноябре 2026 года. На Dust2 против BAKS 14 ноября набрал 23 убийства при 12 смертях и рейтинг 1.93, помогая команде выиграть карту 13:8.",
    "en": "Vadim Arkov represented Virtus.pro in November 2026. On Dust2 against BAKS on November 14, he recorded 23 kills, 12 deaths and a 1.93 rating in a 13:8 map victory.",
    "source": "https://www.hltv.org/stats/players/matches/24952/to0ro"
  },
  "npc_0246": {
    "name": "kl1m",
    "ru": "Климентий Кривошеев начинал как рифлер, затем освоил AWP. Во время аренды в MIBR показал рейтинг 1.23, дебютировал на крупных турнирах и сыграл на мейджорах в Будапеште и Кёльне. Бывший партнёр Qikert отмечал его способность быстро учиться.",
    "en": "Klimentii Krivosheev began as a rifler before switching to the AWP. His MIBR loan spell produced a 1.23 rating, his first elite events and Major appearances in Budapest and Cologne. Former teammate Qikert praised his ability to learn quickly.",
    "source": "https://www.hltv.org/news/45405/hltv-prospects-spotlight-kl1m"
  },
  "npc_0252": {
    "name": "sstiNiX",
    "ru": "Дмитрий Хлебников выступал на русскоязычной сцене и присоединился к AMKAL в марте 2025 года. В августе клуб объявил новую пятёрку под руководством nafany; этот период отражён в истории его профиля HLTV.",
    "en": "Dmitry Khlebnikov competed on the Russian-speaking scene and joined AMKAL in March 2025. The club announced a rebuilt roster led by nafany in August; this period is documented in his HLTV profile.",
    "source": "https://www.hltv.org/player/21431/sstinix"
  },
  "npc_0301": {
    "name": "Andrew",
    "ru": "Эндрю Баррелл выступал на североамериканской сцене. В апреле 2026 года с Aether дошёл до полуфинала CCT Season 3 North America Series 4, обыграв LAG 2:0, а в мае с ex-Aether занял второе место на FRAG Got Your 6 Gaming.",
    "en": "Andrew Burrell competed on the North American scene. In April 2026 he reached the CCT Season 3 North America Series 4 semifinals with Aether after beating LAG 2:0, then placed second at FRAG Got Your 6 Gaming with ex-Aether in May.",
    "source": "https://www.hltv.org/player/20573/andrew"
  },
  "npc_0325": {
    "name": "Anomaly",
    "ru": "Шведский автор контента, получивший известность благодаря юмористическим роликам о CS:GO, игровым предметам и нарезкам стримов. После выхода CS2 продолжил выпускать видео о скинах и обновлениях игры.",
    "en": "A Swedish content creator known for humorous CS:GO videos, in-game items and stream highlights. After CS2's release he continued making videos about skins and game updates.",
    "source": "https://www.youtube.com/@Anomaly"
  },
  "npc_0333": {
    "name": "joispoi24",
    "ru": "Англоязычный стример Counter-Strike, который, по информации собственного сайта, ведёт трансляции на Twitch с августа 2013 года. Его формат сочетает матчи CS, общение со зрителями и юмор.",
    "en": "An English-language Counter-Strike streamer who, according to his own website, has broadcast on Twitch since August 2013. His format combines CS matches, viewer interaction and humor.",
    "source": "https://golosefast.fans/about"
  },
  "npc_900006": {
    "name": "kise",
    "ru": "Игрок европейского FACEIT, чей публичный профиль существует с сентября 2015 года. В истории матчей зафиксированы выступления в ESEA Open и FPL Proving Grounds; 8 декабря 2026 года трекер отмечал 3928 Elo.",
    "en": "A European FACEIT player whose public account dates to September 2015. His match history includes ESEA Open and FPL Proving Grounds; the tracker recorded 3928 Elo on December 8, 2026.",
    "source": "https://faceittracker.net/players/kise"
  },
  "npc_900007": {
    "name": "STANISLAW9",
    "ru": "Станислав Девяткин выступал в Mokrivskiy Team на Streamers League #1 в апреле 2026 года. Вместе с baz, Skillz0r и партнёрами выиграл турнир медийных команд по CS2.",
    "en": "Stanislav Devyatkin represented Mokrivskiy Team at Streamers League #1 in April 2026. Alongside baz, Skillz0r and their teammates, he won the CS2 event for media teams.",
    "source": "https://www.cybersport.ru/tournaments/cs2/streamers-league-1"
  },
  "npc_900009": {
    "name": "karavay46",
    "ru": "Вадим Караваев выступал за Team Buster на Streamers League #1 в апреле 2026 года. В одной пятёрке с tried, Shoke и партнёрами занял четвёртое место на турнире.",
    "en": "Vadim Karavaev represented Team Buster at Streamers League #1 in April 2026. Playing alongside tried, Shoke and their teammates, he finished fourth at the event.",
    "source": "https://www.cybersport.ru/tournaments/cs2/streamers-league-1"
  },
  "npc_900010": {
    "name": "buster",
    "ru": "Вячеслав Леонтьев — русскоязычный стример и капитан медийных составов CS2. На Streamers League #1 в апреле 2026 года его команда с tried, Shoke, karavay46 и tenderlybae заняла четвёртое место.",
    "en": "Vyacheslav Leontyev is a Russian-language streamer and captain of media CS2 teams. At Streamers League #1 in April 2026, his roster with tried, Shoke, karavay46 and tenderlybae finished fourth.",
    "source": "https://www.cybersport.ru/tournaments/cs2/streamers-league-1"
  },
  "npc_900015": {
    "name": "Vodkaskndr",
    "ru": "Участник медийной сцены CS2 и рейтинговых матчей FACEIT. В июле 2025 года сыграл в специальном шоу-матче Evelone в формате восемь против двух, где его команда встретилась с baz и kyousuke.",
    "en": "A participant in the CS2 media scene and ranked FACEIT matches. In July 2025 he played in Evelone's special eight-versus-two showmatch, facing baz and kyousuke with his team.",
    "source": "https://esports.ru/counter-strike-2/news/baz-i-kyousuke-oderzhali-pobedu-v-shou-matche-2-vs-8-ot-evelone192/"
  },
  "npc_900017": {
    "name": "Forzorezor",
    "ru": "Участник медийных турниров Counter-Strike. В апреле 2026 года выступал за Team Evelone вместе с ct0m, shadowkek и sayurri, заняв второе место на Streamers League #1.",
    "en": "A participant in Counter-Strike media tournaments. In April 2026 he represented Team Evelone alongside ct0m, shadowkek and sayurri, finishing second at Streamers League #1.",
    "source": "https://www.cybersport.ru/tournaments/cs2/streamers-league-1"
  },
  "npc_900019": {
    "name": "tried",
    "ru": "Глеб Холмогоров — молодой российский игрок CS2, чья результативность в пистолетных раундах привлекла внимание HLTV Prospects. Весной 2026 года ненадолго вошёл в рейтинг перспективных игроков издания.",
    "en": "Gleb Kholmogorov is a young Russian CS2 player whose pistol-round performance attracted HLTV Prospects' attention. In spring 2026 he briefly entered the publication's prospect ranking.",
    "source": "https://www.hltv.org/news/45405/hltv-prospects-spotlight-kl1m"
  },
  "npc_900021": {
    "name": "Recrent",
    "ru": "Дмитрий Осинцев начал профессиональную карьеру в PUBG в 2018 году с Tornado Energy Storm, затем присоединился к NAVI вместе с BatulinS и Sadovnik. Выступал в международных квалификациях и занял третье место на Polaris Series 2018 с первым составом.",
    "en": "Dmitry Osintsev began his professional PUBG career in 2018 with Tornado Energy Storm before joining NAVI alongside BatulinS and Sadovnik. He competed in international qualifiers and placed third at Polaris Series 2018 with his first team.",
    "source": "https://navi.gg/en/publications/2932-recrent-player-profile"
  },
  "npc_900022": {
    "name": "sl4m",
    "ru": "Игорь Сопов — профессиональный комментатор Counter-Strike. В январе 2022 года официально вошёл в команду талантов WePlay; работал на BLAST Premier, WePlay Academy League, а ранее — на PGL Major Stockholm 2021.",
    "en": "Igor Sopov is a professional Counter-Strike commentator. He officially joined WePlay's talent team in January 2022, working on BLAST Premier and WePlay Academy League, having previously covered PGL Major Stockholm 2021.",
    "source": "https://weplayholding.com/press-room/thank-you-sl4m/"
  },
  "npc_900024": {
    "name": "DmitryLixxx",
    "ru": "Дмитрий Лиханов совмещает стриминг с выступлениями на медийных турнирах CS2. В августе 2025 года его команда заняла третье место на BetBoom Streamers Battle 3 после поражения от Team Shadowkek в матче за выход в финал.",
    "en": "Dmitry Likhanov combines streaming with CS2 media tournaments. In August 2025 his team finished third at BetBoom Streamers Battle 3 after losing to Team Shadowkek in the match for a grand-final place.",
    "source": "https://taverna.gg/cs2/news/team-shadowkek-sygraet-s-team-by_owl-v-grand-finale-betboom-streamers-battle-3-po-cs2/"
  },
  "npc_900025": {
    "name": "headmashin1e",
    "ru": "Игрок десятого уровня FACEIT, выступающий в европейской очереди и Народной лиге. В публичной выборке FACEITSync зафиксированы матчи за KROLIKI и серия из восьми побед на Nuke в девяти играх.",
    "en": "A FACEIT level-ten player competing in the European queue and Narodnaya League. A public FACEITSync sample records appearances for KROLIKI and eight Nuke wins across nine matches.",
    "source": "https://faceitsync.com/en/player/headmashin1e"
  },
  "npc_900026": {
    "name": "baz",
    "ru": "Олег Кулинич выступал на медийной сцене CS2. В апреле 2026 года вместе со STANISLAW9 и другими игроками Mokrivskiy Team выиграл Streamers League #1, одолев команду Evelone в борьбе за титул.",
    "en": "Oleg Kulinich competed in the CS2 media scene. In April 2026 he won Streamers League #1 with STANISLAW9 and the rest of Mokrivskiy Team, finishing ahead of Team Evelone.",
    "source": "https://www.cybersport.ru/tournaments/cs2/streamers-league-1"
  },
  "npc_900027": {
    "name": "LE4Rcs",
    "ru": "Стример и игрок десятого уровня FACEIT. В публичной истории матчей отмечены ESEA Advanced и открытая квалификация Moscow Cyber Games 2026; в выборке также есть 132 совместных матча с fANDERCS.",
    "en": "A streamer and FACEIT level-ten player. His public match history includes ESEA Advanced and the Moscow Cyber Games 2026 open qualifier, with a recorded sample of 132 games alongside fANDERCS.",
    "source": "https://faceitsync.com/en/le4rcs"
  },
  "npc_900029": {
    "name": "ByOwl",
    "ru": "Юлия Ивлева возглавляла Team By_Owl на Streamers League #1 в апреле 2026 года. В её составе выступали KENSI, m4ga, des0ut и Jamside; команда сыграла против Team Evelone 23 апреля.",
    "en": "Yulia Ivleva captained Team By_Owl at Streamers League #1 in April 2026. Her lineup included KENSI, m4ga, des0ut and Jamside, and faced Team Evelone on April 23.",
    "source": "https://www.cybersport.ru/tournaments/cs2/streamers-league-1"
  }
}
const CUSTOM_FICTION = {
  "npc_0000": {
    "ru": "s0n1c начинал с вечерних миксов и долгих разборов демо. В игре он ищет постоянный состав, где сможет раскрыть свой потенциал, а не просто гоняться за Elo. На тренировках пробует новые позиции, чтобы лучше понимать партнёров.",
    "en": "s0n1c started in evening mixes and spent hours reviewing demos. In the game he hopes to find a steady roster where he can develop instead of just chasing Elo. In practice he tries unfamiliar positions to understand his teammates better."
  },
  "npc_0001": {
    "ru": "skyito привык учиться на ошибках сильных соперников. Мечтает однажды пройти открытые квалификации вместе с друзьями, с которыми начинал играть. Особенно ценит партнёров, которые спокойно обсуждают проигранные раунды.",
    "en": "skyito learns from mistakes against strong opponents. He hopes to qualify for an open tournament with the friends he started playing with. He particularly values teammates who calmly discuss lost rounds."
  },
  "npc_0002": {
    "ru": "kiwi2004 начинал на домашнем компьютере и постепенно освоил командную игру в любительских лигах. Собирает собственную библиотеку раскидок и хочет попасть на первый LAN. Старается оценивать прогресс по качеству решений, а не только по счёту.",
    "en": "kiwi2004 started on a home computer and learned teamwork in amateur leagues. He collects utility lineups and hopes to reach his first LAN. He tries to judge progress by decisions rather than the scoreboard alone."
  },
  "npc_0003": {
    "ru": "apex_snow пришёл в соревновательный CS через небольшие онлайн-турниры. Его цель — стать надёжным тиммейтом, которому доверяют в решающих раундах. Пока ищет баланс между риском в дуэлях и терпеливой игрой.",
    "en": "apex_snow entered competitive CS through small online tournaments. His goal is to become a reliable teammate trusted in decisive rounds. He is still finding a balance between taking duels and playing patiently."
  }
}

static func describe(p: Dictionary, language: String = "ru") -> Dictionary:
	var ru := language == "ru"
	var id := str(p.get("id",""))
	if id == "you":
		return {"kind":"PLAYER","text":"Твоя история формируется по ходу карьеры." if ru else "Your story develops as your career progresses."}
	if bool(p.get("is_alias",false)) or id.begins_with("npc_alt_"):
		return {"kind":"PRIVATE","text":"Биография этого аккаунта не раскрыта." if ru else "This account has no public biography."}
	var expansion := Expansion.biography(id,ru)
	if not expansion.is_empty():
		return expansion
	if VERIFIED.has(id):
		var entry: Dictionary = VERIFIED[id]
		return {"kind":"VERIFIED","text":entry["ru" if ru else "en"],"source":entry["source"]}
	var reference := Lore.describe_reference(id,ru)
	if not reference.is_empty():
		return reference
	if CUSTOM_FICTION.has(id):
		return {"kind":"FICTION","text":CUSTOM_FICTION[id]["ru" if ru else "en"]}
	return {"kind":"FICTION","text":Lore.fictional(id,ru)}
