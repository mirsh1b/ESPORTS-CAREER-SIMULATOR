extends RefCounted

const DATA = [
	{
	  "name": "GH",
	  "role": "SUPPORT",
	  "base": 50,
	  "seed_elo": 1450,
	  "age": 31,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.63,
	    "TRAIN": 0.98,
	    "TEAM": 0.9,
	    "AIM": 0.63,
	    "DM": 0.54,
	    "REST": 1.2,
	    "OTHER": 1.71
	  },
	  "media_traits": [
	    "WARM",
	    90,
	    88,
	    79
	  ],
	  "media_goal": [
	    "Стать надёжным напарником в ретейках и командных выходах",
	    "Become a reliable partner in retakes and team executes"
	  ],
	  "legend_stats": {
	    "start": [
	      45,
	      51,
	      46,
	      52,
	      50,
	      64,
	      65,
	      73,
	      73,
	      55
	    ],
	    "caps": [
	      72,
	      77,
	      71,
	      77,
	      76,
	      86,
	      88,
	      93,
	      92,
	      79
	    ],
	    "maps": [
	      50,
	      58,
	      49,
	      54,
	      56
	    ],
	    "consistency": 68,
	    "potential": 79,
	    "style": "Надёжная поддержка и своевременные размены"
	  },
	  "ru": "Чемпион The International 2017 с Team Liquid, известен саппортской игрой. В CS его игровой образ ценит поддержку союзников, размены и полезные гранаты. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2017 champion with Team Liquid, known for support play. His fictional CS profile values teammate support, trades and useful grenades. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, чем помочь на карте?",
	        "Здорово, нужен саппорт?"
	      ],
	      "en": [
	        "Hey, how can I help on the map?",
	        "Need a support today?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дам смок, выходи по моей флешке.",
	        "Я рядом, разменяю если что."
	      ],
	      "en": [
	        "I'll smoke, go on my flash.",
	        "I'm nearby, I'll trade if needed."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Конечно, давайте вместе.",
	        "Го, до прака есть окно."
	      ],
	      "en": [
	        "Of course, let's play together.",
	        "Sure, there's time before scrims."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня тренировка в Доте.",
	        "Не успею, сыграем после."
	      ],
	      "en": [
	        "Dota practice today.",
	        "Can't make it, let's play after."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на командной сессии.",
	        "Разбираю игру, отвечу позже."
	      ],
	      "en": [
	        "In a team session now.",
	        "Reviewing the game, talk later."
	      ]
	    }
	  }
	},
	{
	  "name": "Nisha",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1800,
	  "age": 26,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.76,
	    "TRAIN": 1.03,
	    "TEAM": 0.73,
	    "AIM": 1.07,
	    "DM": 0.9,
	    "REST": 1.12,
	    "OTHER": 1.6
	  },
	  "media_traits": [
	    "RESERVED",
	    85,
	    54,
	    89
	  ],
	  "media_goal": [
	    "Поднять стабильность стрельбы на каждой основной карте",
	    "Improve duel consistency on every core map"
	  ],
	  "legend_stats": {
	    "start": [
	      59,
	      63,
	      55,
	      58,
	      63,
	      64,
	      64,
	      53,
	      51,
	      65
	    ],
	    "caps": [
	      85,
	      87,
	      81,
	      84,
	      88,
	      88,
	      88,
	      78,
	      76,
	      90
	    ],
	    "maps": [
	      60,
	      54,
	      55,
	      49,
	      57
	    ],
	    "consistency": 70,
	    "potential": 84,
	    "style": "Стабильные дуэли и адаптация позиции"
	  },
	  "ru": "Чемпион The International 2024 с Team Liquid, имеет опыт на кор-позициях. В CS его игровой образ уделяет внимание стабильности дуэлей и адаптации позиции. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2024 champion with Team Liquid, experienced in core roles. His fictional CS profile focuses on consistent duels and positional adaptation. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть время на карту?",
	        "Какие позиции сейчас тренируешь?"
	      ],
	      "en": [
	        "Hey, time for a map?",
	        "Which positions are you practicing?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Поменяю позицию после контакта.",
	        "Сначала безопасный размен, потом пик."
	      ],
	      "en": [
	        "I'll change position after contact.",
	        "Safe trade first, then peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, сыграю после разминки.",
	        "Принимаю, если начинаем сейчас."
	      ],
	      "en": [
	        "Sure, after my warmup.",
	        "I'm in if we're starting now."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня лучше индивидуальная тренировка.",
	        "Пас, не хватит времени."
	      ],
	      "en": [
	        "Individual practice today.",
	        "Pass, not enough time."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас тренирую реакцию.",
	        "Разбираю предыдущую игру."
	      ],
	      "en": [
	        "Training reaction right now.",
	        "Reviewing the previous game."
	      ]
	    }
	  }
	},
	{
	  "name": "Quinn",
	  "role": "ENTRY",
	  "base": 55,
	  "seed_elo": 1700,
	  "age": 27,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.93,
	    "TEAM": 0.69,
	    "AIM": 1.15,
	    "DM": 0.88,
	    "REST": 1.1,
	    "OTHER": 1.72
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    67,
	    61,
	    90
	  ],
	  "media_goal": [
	    "Улучшить эффективность первых контактов без лишних смертей",
	    "Improve opening impact without unnecessary deaths"
	  ],
	  "legend_stats": {
	    "start": [
	      57,
	      61,
	      51,
	      58,
	      59,
	      63,
	      57,
	      47,
	      53,
	      60
	    ],
	    "caps": [
	      81,
	      85,
	      75,
	      82,
	      84,
	      85,
	      82,
	      72,
	      79,
	      85
	    ],
	    "maps": [
	      57,
	      52,
	      47,
	      51,
	      55
	    ],
	    "consistency": 57,
	    "potential": 81,
	    "style": "Контроль первых дуэлей и быстрые размены"
	  },
	  "ru": "Профессиональный мидер, известный выступлениями за Gaimin Gladiators. В CS его игровой образ концентрируется на первых контактах и дисциплине разменов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Professional midlaner known for his Gaimin Gladiators career. His fictional CS profile concentrates on opening duels and disciplined trades. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто идёт первым?",
	        "Го, если есть нормальная разминка."
	      ],
	      "en": [
	        "Hey, who's taking first contact?",
	        "Let's go if we can warm up."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай флеш, первый контакт мой.",
	        "Не повторяем проигранный пик."
	      ],
	      "en": [
	        "Flash me in, I'll take contact.",
	        "Don't repeat a losing peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Принимаю, одна карта до прака.",
	        "Го, главное размены."
	      ],
	      "en": [
	        "I'm in, one map before scrims.",
	        "Sure, focus on trades."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотная подготовка.",
	        "Пас, сначала восстановлюсь."
	      ],
	      "en": [
	        "Heavy preparation today.",
	        "Pass, need a reset first."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На командной тренировке.",
	        "Сейчас разбираю дуэли."
	      ],
	      "en": [
	        "In team practice.",
	        "Reviewing duels right now."
	      ]
	    }
	  }
	},
	{
	  "name": "33",
	  "role": "IGL",
	  "base": 53,
	  "seed_elo": 1550,
	  "age": 29,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.61,
	    "TRAIN": 1.16,
	    "TEAM": 0.9,
	    "AIM": 0.54,
	    "DM": 0.43,
	    "REST": 1.12,
	    "OTHER": 1.8
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    93,
	    49,
	    88
	  ],
	  "media_goal": [
	    "Разработать несколько экономных раундов с нестандартными гранатами",
	    "Develop resource-efficient rounds using unconventional utility"
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      46,
	      45,
	      47,
	      51,
	      75,
	      70,
	      72,
	      63,
	      54
	    ],
	    "caps": [
	      69,
	      72,
	      70,
	      73,
	      77,
	      94,
	      91,
	      93,
	      85,
	      79
	    ],
	    "maps": [
	      53,
	      57,
	      63,
	      61,
	      52
	    ],
	    "consistency": 69,
	    "potential": 84,
	    "style": "Экспериментальная тактика и контроль утилити"
	  },
	  "ru": "Двукратный чемпион The International, известный новаторской игрой на третьей позиции. В CS его игровой образ специализируется на экспериментальной тактике и распределении ресурсов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion known for innovative offlane play. His fictional CS profile specializes in experimental tactics and resource allocation. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, хочу проверить одну схему.",
	        "Есть время на эксперимент с гранатами?"
	      ],
	      "en": [
	        "Hey, want to try a setup?",
	        "Time for a utility experiment?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сохраним смок до позднего раунда.",
	        "Распределим ресурсы, потом сменим темп."
	      ],
	      "en": [
	        "Save a smoke for the late round.",
	        "Allocate resources, then change tempo."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если готовы проверить новую идею.",
	        "Принимаю, начнём с отработки."
	      ],
	      "en": [
	        "Sure, if you're up for a new idea.",
	        "I'm in, let's rehearse first."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня командный разбор.",
	        "Пас, нужно закончить подготовку."
	      ],
	      "en": [
	        "Team review today.",
	        "Pass, need to finish prep."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Проверяю варианты стратегии.",
	        "На тренировке в Доте, позже."
	      ],
	      "en": [
	        "Exploring strategic options.",
	        "Dota practice now, later."
	      ]
	    }
	  }
	},
	{
	  "name": "ATF",
	  "role": "ENTRY",
	  "base": 54,
	  "seed_elo": 1650,
	  "age": 21,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_PRO",
	  "occupation_label_ru": "Профессиональный игрок в Доту",
	  "occupation_label_en": "Professional Dota 2 player",
	  "schedule_profile": "DOTA_PRO",
	  "life_preferences": {
	    "FACEIT": 0.7,
	    "TRAIN": 0.96,
	    "TEAM": 0.72,
	    "AIM": 1.18,
	    "DM": 0.98,
	    "REST": 1.07,
	    "OTHER": 1.76
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    66,
	    59,
	    94
	  ],
	  "media_goal": [
	    "Освоить агрессивные выходы с надёжной поддержкой команды",
	    "Master aggressive executes backed by reliable trades"
	  ],
	  "legend_stats": {
	    "start": [
	      56,
	      62,
	      52,
	      60,
	      58,
	      62,
	      55,
	      48,
	      52,
	      62
	    ],
	    "caps": [
	      83,
	      90,
	      78,
	      87,
	      85,
	      87,
	      81,
	      73,
	      77,
	      88
	    ],
	    "maps": [
	      54,
	      55,
	      53,
	      46,
	      58
	    ],
	    "consistency": 55,
	    "potential": 85,
	    "style": "Активное занятие пространства под размен"
	  },
	  "ru": "Профессиональный дотер, известный игрой на третьей позиции. В CS его игровой образ предпочитает активное занятие пространства и тренировку первых контактов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Professional Dota player known for offlane play. His fictional CS profile favors active space-taking and practicing opening contacts. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть слот под энтри?",
	        "Го, проверим быстрый выход."
	      ],
	      "en": [
	        "Hey, got an entry slot?",
	        "Let's try a fast execute."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Я займу пространство, держите размен.",
	        "Если быстрый выход не работает, меняем темп."
	      ],
	      "en": [
	        "I'll take space; be ready to trade.",
	        "If the rush fails, change tempo."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, успею до командной сессии.",
	        "Принимаю, если готовы сразу стартовать."
	      ],
	      "en": [
	        "Sure, time before team practice.",
	        "I'm in if we're starting right away."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня праки, позже сыграем.",
	        "Пас, сначала основная тренировка."
	      ],
	      "en": [
	        "Scrims today, let's play later.",
	        "Pass, main practice comes first."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на Дота-праке.",
	        "Разбираю матч, отвечу после."
	      ],
	      "en": [
	        "In Dota scrims now.",
	        "Reviewing a match, reply later."
	      ]
	    }
	  }
	},
	{
	  "name": "Stray228",
	  "role": "IGL",
	  "base": 45,
	  "seed_elo": 1200,
	  "age": 33,
	  "category": "STREAMER",
	  "talent": "ORDINARY",
	  "rank": 0,
	  "role_known": false,
	  "source": "",
	  "source_elo": 0,
	  "reference_status": "FICTION",
	  "preserve_seed_elo": false,
	  "media_pack_v1": true,
	  "occupation": "DOTA_STREAMER",
	  "occupation_label_ru": "Стример Dota 2",
	  "occupation_label_en": "Dota 2 streamer",
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.78,
	    "TRAIN": 0.7,
	    "TEAM": 0.91,
	    "AIM": 0.54,
	    "DM": 0.46,
	    "REST": 1.08,
	    "OTHER": 1.55
	  },
	  "media_traits": [
	    "WARM",
	    72,
	    90,
	    68
	  ],
	  "media_goal": [
	    "Собрать вечерний стак и провести серию без потери командной координации",
	    "Build an evening stack and complete a coordinated series"
	  ],
	  "legend_stats": {
	    "start": [
	      38,
	      42,
	      39,
	      40,
	      44,
	      55,
	      49,
	      45,
	      65,
	      43
	    ],
	    "caps": [
	      64,
	      68,
	      64,
	      65,
	      69,
	      79,
	      73,
	      71,
	      84,
	      68
	    ],
	    "maps": [
	      45,
	      46,
	      41,
	      38,
	      43
	    ],
	    "consistency": 52,
	    "potential": 71,
	    "style": "Темп команды и адаптация через общение"
	  },
	  "ru": "Стример Dota 2, известный трансляциями и обучающими игровыми форматами. В вымышленной CS-карьере развивает коммуникацию и управление темпом. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель, не утверждение о реальных привычках или рейтинге CS.",
	  "en": "Dota 2 streamer known for broadcasts and educational gaming formats. His fictional CS career emphasizes communication and tempo control. Age, personality, CS rating, skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Йо, народ, кто сегодня в стеке?",
	        "Привет, есть вечерняя катка?"
	      ],
	      "en": [
	        "Hey, who's stacking tonight?",
	        "Hey, got an evening game?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не спешите, давайте дождёмся информации.",
	        "Разменялись — теперь спокойно меняем темп."
	      ],
	      "en": [
	        "Wait for information before rushing.",
	        "We traded; now let's change the pace."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Залетаю, если все на связи.",
	        "Го, есть время до эфира."
	      ],
	      "en": [
	        "I'm in if everyone is on comms.",
	        "Sure, time before stream."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня Дота на стриме, перенесём.",
	        "Пас, нужно закончить эфир."
	      ],
	      "en": [
	        "Dota stream today, let's reschedule.",
	        "Pass, need to finish the broadcast."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас объясняю игру зрителям.",
	        "На трансляции, позже отвечу."
	      ],
	      "en": [
	        "Explaining the game to viewers now.",
	        "Live right now, reply later."
	      ]
	    }
	  }
	},
]
