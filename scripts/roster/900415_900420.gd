extends RefCounted

const DATA = [
	{
	  "name": "Сергей Зверев",
	  "role": "SUPPORT",
	  "base": 27,
	  "seed_elo": 450,
	  "age": 63,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стилист и исполнитель",
	  "occupation_label_en": "Stylist and performer",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.3,
	    "TRAIN": 0.42,
	    "TEAM": 0.55,
	    "AIM": 0.31,
	    "DM": 0.23,
	    "REST": 1.45,
	    "OTHER": 1.65
	  },
	  "media_traits": [
	    "RESERVED",
	    70,
	    73,
	    42
	  ],
	  "media_goal": [
	    "Освоить базовые позиции и провести первую серию без спешки",
	    "Master basic positions and complete a first series without rushing."
	  ],
	  "legend_stats": {
	    "start": [
	      22,
	      25,
	      23,
	      24,
	      28,
	      30,
	      32,
	      34,
	      44,
	      27
	    ],
	    "caps": [
	      45,
	      48,
	      46,
	      48,
	      52,
	      55,
	      57,
	      61,
	      66,
	      50
	    ],
	    "maps": [
	      25,
	      28,
	      22,
	      23,
	      26
	    ],
	    "consistency": 39,
	    "potential": 53,
	    "style": "Аккуратная поддержка и редкие матчи"
	  },
	  "ru": "Игровой Зверев редко выходит в очередь между творческими проектами. Его приоритет — аккуратная поддержка и спокойное освоение карт; успех не зависит от известности, а тренировки конкурируют с рабочим временем. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Zverev queues infrequently between creative projects. Careful support and learning maps take priority; fame does not confer wins, and practice competes with work commitments. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что у нас за карта?",
	        "Всем привет, без лишней суеты."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Вот это раунд, теперь соберёмся.",
	        "Я помогу гранатой, только дайте тайминг."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, одну карту сыграю.",
	        "Принимаю, если недолго."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня съёмка, не получится.",
	        "Пас, оставим на другой день."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На подготовке к выступлению.",
	        "Сейчас занят образом, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Николай Воронов",
	  "role": "SUPPORT",
	  "base": 30,
	  "seed_elo": 550,
	  "age": 35,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Музыкант",
	  "occupation_label_en": "Musician",
	  "schedule_profile": "MUSIC",
	  "life_preferences": {
	    "FACEIT": 0.45,
	    "TRAIN": 0.79,
	    "TEAM": 0.78,
	    "AIM": 0.46,
	    "DM": 0.39,
	    "REST": 1.2,
	    "OTHER": 1.48
	  },
	  "media_traits": [
	    "CALM",
	    85,
	    65,
	    58
	  ],
	  "media_goal": [
	    "Освоить тайминги двух карт и найти стабильного напарника",
	    "Learn timings on two maps and find a reliable teammate."
	  ],
	  "legend_stats": {
	    "start": [
	      26,
	      28,
	      26,
	      29,
	      30,
	      34,
	      35,
	      40,
	      42,
	      31
	    ],
	    "caps": [
	      51,
	      54,
	      52,
	      56,
	      56,
	      63,
	      64,
	      69,
	      67,
	      58
	    ],
	    "maps": [
	      28,
	      33,
	      30,
	      26,
	      29
	    ],
	    "consistency": 42,
	    "potential": 60,
	    "style": "Ритмичные тайминги и терпеливая раскидка"
	  },
	  "ru": "Игровой Воронов переносит музыкальный ритм в тренировку таймингов и гранат. Матчи идут в свободные часы между творческой работой, а постепенное развитие зависит от терпения и командной практики. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Voronov brings musical rhythm into timing and utility practice. Matches fit between creative commitments, with progress driven by patience and team practice. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, сыграем в одном ритме?",
	        "Здорово, какую карту учим?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подождите мой тайминг на флешку.",
	        "Давайте синхронно, не по одному."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время до репетиции.",
	        "Принимаю, давай отработаем карту."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня музыка, катку перенесём.",
	        "Пас, хочу закончить упражнение."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Репетирую, потом отвечу.",
	        "Сейчас за клавишами, позже в игру."
	      ]
	    }
	  }
	},
	{
	  "name": "Кузьма Гридин",
	  "role": "RIFLER",
	  "base": 52,
	  "seed_elo": 1500,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Стример",
	  "occupation_label_en": "Streamer",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 1.13,
	    "TRAIN": 0.96,
	    "TEAM": 0.85,
	    "AIM": 1.03,
	    "DM": 0.86,
	    "REST": 1.02,
	    "OTHER": 1.12
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    65,
	    76,
	    83
	  ],
	  "media_goal": [
	    "Преодолеть 2000 ELO без смены постоянного стака",
	    "Break 2000 ELO while keeping a consistent squad."
	  ],
	  "legend_stats": {
	    "start": [
	      54,
	      55,
	      53,
	      52,
	      57,
	      48,
	      50,
	      45,
	      57,
	      52
	    ],
	    "caps": [
	      76,
	      77,
	      76,
	      74,
	      79,
	      70,
	      73,
	      68,
	      78,
	      75
	    ],
	    "maps": [
	      56,
	      51,
	      48,
	      47,
	      50
	    ],
	    "consistency": 55,
	    "potential": 75,
	    "style": "Активный гринд и точные размены"
	  },
	  "ru": "Игровой Кузьма строит соревновательную карьеру вокруг регулярных тренировок и вечернего рейтинга. Ироничная коммуникация сочетается с серьёзным отношением к разменам, разбору ошибок и стабильности. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Kuzma builds his competitive career around regular practice and evening ranked sessions. Dry humor accompanies a serious approach to trades, reviewing mistakes and consistency. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, кто сегодня гриндит?",
	        "Здорово, карту уже выбрали?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Разменяйте меня, не стойте за стеной.",
	        "Давайте без героизма, играем по инфе."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, я размялся.",
	        "Залетаю, если стак полный."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня другой эфир, завтра.",
	        "Устал, не хочу сливать рейтинг."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На стриме, потом гляну инвайт.",
	        "Разбираю демку, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Сергей Бурунов",
	  "role": "RIFLER",
	  "base": 42,
	  "seed_elo": 1100,
	  "age": 49,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Актёр",
	  "occupation_label_en": "Actor",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.57,
	    "TRAIN": 0.7,
	    "TEAM": 0.94,
	    "AIM": 0.55,
	    "DM": 0.47,
	    "REST": 1.25,
	    "OTHER": 1.46
	  },
	  "media_traits": [
	    "WARM",
	    68,
	    85,
	    62
	  ],
	  "media_goal": [
	    "Собрать дружескую команду и стать надёжным вторым номером",
	    "Build a friendly squad and become its reliable second contact."
	  ],
	  "legend_stats": {
	    "start": [
	      39,
	      40,
	      40,
	      37,
	      43,
	      47,
	      46,
	      42,
	      61,
	      42
	    ],
	    "caps": [
	      62,
	      65,
	      65,
	      61,
	      67,
	      71,
	      70,
	      66,
	      79,
	      67
	    ],
	    "maps": [
	      44,
	      46,
	      40,
	      39,
	      42
	    ],
	    "consistency": 49,
	    "potential": 69,
	    "style": "Комедийная коммуникация и своевременные размены"
	  },
	  "ru": "Вымышленный Бурунов играет после съёмок и предпочитает живую командную коммуникацию. Его игровой стиль строится на разменах и адаптации, а нерегулярная занятость делает планирование тренировок важным. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Burunov plays after shoots and enjoys lively team communication. Trades and adaptation define his style, while irregular commitments make practice planning important. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здрасте, коллеги, что за сценарий?",
	        "Привет, все роли распределили?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Давайте без дубля этого раунда.",
	        "Я за тобой, если что — разменяю."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Ладно, сыграем сцену до конца.",
	        "Го, пока окно между съёмками."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня смена, не получится.",
	        "Перенесём, надо выспаться."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На площадке, отвечу потом.",
	        "Сейчас записываю реплики, позже."
	      ]
	    }
	  }
	},
	{
	  "name": "Гарик Харламов",
	  "role": "SUPPORT",
	  "base": 46,
	  "seed_elo": 1250,
	  "age": 45,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Комик и актёр",
	  "occupation_label_en": "Comedian and actor",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.68,
	    "TRAIN": 0.78,
	    "TEAM": 1.05,
	    "AIM": 0.65,
	    "DM": 0.55,
	    "REST": 1.19,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "IMPULSIVE",
	    66,
	    89,
	    69
	  ],
	  "media_goal": [
	    "Выиграть любительский турнир с постоянной пятёркой",
	    "Win an amateur tournament with a regular five-player squad."
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      45,
	      42,
	      43,
	      46,
	      49,
	      48,
	      51,
	      64,
	      44
	    ],
	    "caps": [
	      67,
	      70,
	      67,
	      68,
	      71,
	      73,
	      73,
	      77,
	      82,
	      69
	    ],
	    "maps": [
	      48,
	      46,
	      43,
	      41,
	      44
	    ],
	    "consistency": 51,
	    "potential": 72,
	    "style": "Командная импровизация и поддержка"
	  },
	  "ru": "Игровой Харламов сочетает юмор с полезной командной информацией и поддержкой выхода. Съёмки ограничивают доступность, поэтому он старается ценить короткие совместные тренировки и сыгранность. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Kharlamov combines humor with useful calls and team support. Recording commitments limit availability, so short team sessions and coordination matter. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Ну что, состав комедии готов?",
	        "Привет, давайте сегодня без трагедии."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Шутки потом, флешка сейчас.",
	        "Не повторяем номер, поменяем выход."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, только без сольного концерта.",
	        "Принимаю, зови пятого."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня запись, не успею.",
	        "Пас, перенесём наш спектакль."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На съёмке, позже в чат.",
	        "Сейчас рабочий эфир."
	      ]
	    }
	  }
	},
	{
	  "name": "Дмитрий Нагиев",
	  "role": "IGL",
	  "base": 41,
	  "seed_elo": 1000,
	  "age": 59,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": true,
	  "media_pack_v1": true,
	  "occupation": "PERFORMER",
	  "occupation_label_ru": "Актёр и ведущий",
	  "occupation_label_en": "Actor and presenter",
	  "schedule_profile": "SCREEN",
	  "life_preferences": {
	    "FACEIT": 0.53,
	    "TRAIN": 0.81,
	    "TEAM": 0.95,
	    "AIM": 0.46,
	    "DM": 0.35,
	    "REST": 1.28,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "RESERVED",
	    82,
	    65,
	    72
	  ],
	  "media_goal": [
	    "Организовать стабильную команду и улучшить управление экономикой",
	    "Organize a consistent squad and improve its economy management."
	  ],
	  "legend_stats": {
	    "start": [
	      34,
	      33,
	      35,
	      34,
	      39,
	      55,
	      49,
	      46,
	      60,
	      45
	    ],
	    "caps": [
	      55,
	      54,
	      57,
	      56,
	      62,
	      79,
	      73,
	      70,
	      81,
	      69
	    ],
	    "maps": [
	      42,
	      47,
	      41,
	      43,
	      39
	    ],
	    "consistency": 56,
	    "potential": 71,
	    "style": "Контроль темпа и капитанская дисциплина"
	  },
	  "ru": "Игровой Нагиев предпочитает короткие точные указания, контролирует темп и старается не тратить раунды впустую. Работа ведущего и актёра ограничивает число матчей, а лидерство требует реальной сыгранности. Возраст, рейтинг, поведение, навыки и дальнейшая карьера — художественная игровая модель, не утверждение о реальном человеке.",
	  "en": "The fictional Nagiev favors short precise calls, tempo control and efficient rounds. Acting and hosting limit match availability, and leadership depends on genuine team coordination. Age, rating, behavior, skills and career are fictional game parameters, not claims about the real person.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Здравствуйте, у нас есть план?",
	        "Добрый вечер, распределим роли."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Без лишних слов: закуп и размен.",
	        "Сначала информация, затем решение."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Хорошо, сыграю одну серию.",
	        "Принимаю, соберите состав."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня смена, отложим.",
	        "Нет, времени на полноценную игру нет."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На записи передачи, позже.",
	        "Сейчас работаю, вернусь."
	      ]
	    }
	  }
	},
]
