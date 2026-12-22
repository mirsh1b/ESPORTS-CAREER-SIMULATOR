extends RefCounted

const DATA = [
	{
	  "name": "SumaiL",
	  "role": "AWP",
	  "base": 58,
	  "seed_elo": 1850,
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
	    "FACEIT": 0.7,
	    "TRAIN": 0.98,
	    "TEAM": 0.62,
	    "AIM": 1.16,
	    "DM": 0.85,
	    "REST": 1.09,
	    "OTHER": 1.78
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    74,
	    60,
	    91
	  ],
	  "media_goal": [
	    "Освоить снайперские клатчи против сильных соперников",
	    "Master sniper clutches against strong opponents"
	  ],
	  "legend_stats": {
	    "start": [
	      60,
	      69,
	      48,
	      58,
	      65,
	      63,
	      65,
	      46,
	      52,
	      66
	    ],
	    "caps": [
	      83,
	      90,
	      71,
	      82,
	      87,
	      85,
	      88,
	      70,
	      76,
	      89
	    ],
	    "maps": [
	      60,
	      52,
	      47,
	      57,
	      51
	    ],
	    "consistency": 63,
	    "potential": 85,
	    "style": "Точные первые выстрелы и клатчи"
	  },
	  "ru": "Чемпион The International 2015 в составе Evil Geniuses. В игровой интерпретации: точные первые выстрелы и клатчи. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2015 champion with Evil Geniuses. Fictional CS playstyle: precise opening shots and clutch play. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, нужен снайпер?",
	        "Здорово, какой план на пистолетку?"
	      ],
	      "en": [
	        "Hi, need a sniper?",
	        "Hey, what's the pistol-round plan?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Держу угол, не раскрывай позицию.",
	        "Сначала информация, потом решающий пик."
	      ],
	      "en": [
	        "I'll hold the angle; don't reveal it.",
	        "Information first, then the decisive peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время на одну карту.",
	        "Принимаю, если начнём сейчас."
	      ],
	      "en": [
	        "Sure, time for one map.",
	        "I'm in if we start now."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотный график Доты.",
	        "Пас, нужно подготовиться к праку."
	      ],
	      "en": [
	        "Dota schedule is packed today.",
	        "Pass, need to prepare for scrims."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас командная сессия.",
	        "Разбираю игру, отвечу позже."
	      ],
	      "en": [
	        "In a team session.",
	        "Reviewing a match, later."
	      ]
	    }
	  }
	},
	{
	  "name": "ana",
	  "role": "RIFLER",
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
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.82,
	    "TRAIN": 0.81,
	    "TEAM": 0.62,
	    "AIM": 1.08,
	    "DM": 0.88,
	    "REST": 1.25,
	    "OTHER": 1.3
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    43,
	    78
	  ],
	  "media_goal": [
	    "Научиться выигрывать сложные ретейки без риска для команды",
	    "Win difficult retakes without exposing the team"
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      59,
	      54,
	      57,
	      60,
	      65,
	      66,
	      47,
	      45,
	      68
	    ],
	    "caps": [
	      82,
	      83,
	      77,
	      80,
	      84,
	      86,
	      87,
	      72,
	      69,
	      90
	    ],
	    "maps": [
	      57,
	      53,
	      48,
	      56,
	      50
	    ],
	    "consistency": 64,
	    "potential": 83,
	    "style": "Терпеливые поздние выходы и клатчи"
	  },
	  "ru": "Двукратный чемпион The International в OG; известен игрой на керри. В CS его игровой образ ориентирован на терпеливые поздние выходы и клатчи. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion with OG, known for carry play. His fictional CS profile favors patient late executes and clutch decisions. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть спокойная катка?",
	        "Какой маппул сегодня?"
	      ],
	      "en": [
	        "Hey, up for a chill match?",
	        "What's the map pool today?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Подождём их ошибку, потом ретейк.",
	        "Я останусь на размене, не спешите."
	      ],
	      "en": [
	        "Wait for their mistake, then retake.",
	        "I'll stay for the trade; no rush."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время на пару карт.",
	        "Принимаю, если играем без спешки."
	      ],
	      "en": [
	        "Sure, time for a couple of maps.",
	        "I'm in if we play patiently."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня лучше отдохну.",
	        "Пас, сыграем в другой день."
	      ],
	      "en": [
	        "Taking a break today.",
	        "Not now, another day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас занят другой игрой.",
	        "Отойду, позже на связи."
	      ],
	      "en": [
	        "Busy with another game.",
	        "Away for a bit, talk later."
	      ]
	    }
	  }
	},
	{
	  "name": "Ceb",
	  "role": "IGL",
	  "base": 54,
	  "seed_elo": 1600,
	  "age": 34,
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
	    "FACEIT": 0.72,
	    "TRAIN": 0.89,
	    "TEAM": 1.04,
	    "AIM": 0.59,
	    "DM": 0.48,
	    "REST": 1.14,
	    "OTHER": 1.49
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    79,
	    85,
	    87
	  ],
	  "media_goal": [
	    "Собрать пятёрку, способную возвращаться в проигранные матчи",
	    "Build a five-stack that can recover from losing positions"
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      48,
	      47,
	      49,
	      53,
	      69,
	      65,
	      66,
	      77,
	      59
	    ],
	    "caps": [
	      70,
	      72,
	      71,
	      74,
	      78,
	      90,
	      87,
	      88,
	      93,
	      82
	    ],
	    "maps": [
	      55,
	      59,
	      50,
	      53,
	      48
	    ],
	    "consistency": 65,
	    "potential": 81,
	    "style": "Мотивация и перестройка командных раундов"
	  },
	  "ru": "Двукратный чемпион The International с OG, имеет опыт тренерской работы. В игровой версии предпочитает перестройку командных раундов и конструктивную коммуникацию. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion with OG and experienced coach. His fictional CS profile emphasizes mid-round adjustments and constructive team communication. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто сегодня капитан?",
	        "Здорово, собираем сыгранную пятёрку?"
	      ],
	      "en": [
	        "Hey, who's calling today?",
	        "Putting together a coordinated five?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не сдаём раунд заранее, пересоберём план.",
	        "Дайте друг другу пространство и информацию."
	      ],
	      "en": [
	        "Don't give up the round; reset the plan.",
	        "Give each other room and information."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все на связи.",
	        "Сыграю, потом обсудим ошибки."
	      ],
	      "en": [
	        "I'm in if everyone can communicate.",
	        "Let's play and review mistakes after."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня командные дела.",
	        "Давай после разбора."
	      ],
	      "en": [
	        "Team commitments today.",
	        "Let's do it after the review."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас обсуждаю тактику с командой.",
	        "Занят подготовкой, отвечу позже."
	      ],
	      "en": [
	        "Discussing tactics with the team.",
	        "Preparing right now, talk later."
	      ]
	    }
	  }
	},
	{
	  "name": "JerAx",
	  "role": "SUPPORT",
	  "base": 49,
	  "seed_elo": 1400,
	  "age": 34,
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
	    "FACEIT": 0.62,
	    "TRAIN": 1.06,
	    "TEAM": 0.83,
	    "AIM": 0.57,
	    "DM": 0.53,
	    "REST": 1.25,
	    "OTHER": 1.42
	  },
	  "media_traits": [
	    "CALM",
	    88,
	    73,
	    71
	  ],
	  "media_goal": [
	    "Освоить командные раскидки на всех пяти основных картах",
	    "Master team utility on all five core maps"
	  ],
	  "legend_stats": {
	    "start": [
	      44,
	      52,
	      43,
	      54,
	      47,
	      63,
	      66,
	      72,
	      65,
	      52
	    ],
	    "caps": [
	      69,
	      77,
	      68,
	      79,
	      73,
	      85,
	      88,
	      92,
	      86,
	      76
	    ],
	    "maps": [
	      50,
	      55,
	      58,
	      51,
	      46
	    ],
	    "consistency": 65,
	    "potential": 78,
	    "style": "Точные флешки и нестандартная поддержка"
	  },
	  "ru": "Двукратный чемпион The International в OG, знаменит игрой на четвёртой позиции. В CS его игровой образ опирается на поддержку и нестандартные гранаты. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Two-time International champion with OG, famous for position-four support play. His fictional CS profile emphasizes utility timing and creative support. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, нужна поддержка?",
	        "Какую раскидку тренируем?"
	      ],
	      "en": [
	        "Hey, need a support?",
	        "Which utility setup are we practicing?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дам флеш под твой тайминг.",
	        "Проверим угол вместе, не разрываемся."
	      ],
	      "en": [
	        "I'll flash for your timing.",
	        "Let's clear the angle together."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, возьму гранаты.",
	        "Сыграю, если есть время на разминку."
	      ],
	      "en": [
	        "Sure, I'll buy utility.",
	        "I'm in if there's time to warm up."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня без рейтинга, хочу восстановиться.",
	        "Пас, продолжим завтра."
	      ],
	      "en": [
	        "No ranked today, taking a break.",
	        "Pass for now, tomorrow works."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас разбираю командную игру.",
	        "Тренируюсь, отвечу после."
	      ],
	      "en": [
	        "Reviewing team play right now.",
	        "Practicing, I'll reply after."
	      ]
	    }
	  }
	},
	{
	  "name": "KuroKy",
	  "role": "IGL",
	  "base": 48,
	  "seed_elo": 1350,
	  "age": 34,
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
	    "FACEIT": 0.55,
	    "TRAIN": 1,
	    "TEAM": 0.97,
	    "AIM": 0.45,
	    "DM": 0.42,
	    "REST": 1.23,
	    "OTHER": 1.55
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    91,
	    62,
	    75
	  ],
	  "media_goal": [
	    "Довести командную экономику до стабильной игры на турнирных картах",
	    "Build reliable team economy across tournament maps"
	  ],
	  "legend_stats": {
	    "start": [
	      40,
	      43,
	      41,
	      46,
	      46,
	      70,
	      68,
	      69,
	      74,
	      55
	    ],
	    "caps": [
	      64,
	      67,
	      65,
	      70,
	      71,
	      91,
	      89,
	      90,
	      92,
	      78
	    ],
	    "maps": [
	      47,
	      54,
	      52,
	      58,
	      50
	    ],
	    "consistency": 66,
	    "potential": 77,
	    "style": "Экономика, дисциплина и контроль ресурсов"
	  },
	  "ru": "Чемпион The International 2017 с Team Liquid, известен капитанским и саппортским опытом. В CS его игровой образ развивает экономику и дисциплину раундов. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "The International 2017 champion with Team Liquid, known for captain and support experience. His fictional CS profile develops economy management and round discipline. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, роли уже распределили?",
	        "Здорово, начнём с экономики?"
	      ],
	      "en": [
	        "Hey, are roles assigned?",
	        "Shall we start with economy?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Не форсим без плана на следующий раунд.",
	        "Сохраняем гранаты для ретейка."
	      ],
	      "en": [
	        "Don't force without a plan for next round.",
	        "Save utility for the retake."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если есть полноценный стак.",
	        "Принимаю, обсудим закуп перед стартом."
	      ],
	      "en": [
	        "Sure, if we have a full stack.",
	        "I'm in, let's discuss buys first."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят подготовкой состава.",
	        "Не успею, перенесём."
	      ],
	      "en": [
	        "Preparing the roster today.",
	        "Can't make it; another time."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас смотрю командные записи.",
	        "Занят разбором, позже."
	      ],
	      "en": [
	        "Reviewing team recordings.",
	        "Busy with analysis, later."
	      ]
	    }
	  }
	},
	{
	  "name": "Puppey",
	  "role": "IGL",
	  "base": 55,
	  "seed_elo": 1650,
	  "age": 36,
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
	    "FACEIT": 0.73,
	    "TRAIN": 0.93,
	    "TEAM": 1.05,
	    "AIM": 0.6,
	    "DM": 0.49,
	    "REST": 1.15,
	    "OTHER": 1.52
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    76,
	    68,
	    86
	  ],
	  "media_goal": [
	    "Создать систему коллов для игры против пяти разных стилей",
	    "Create calls that adapt to five different opponent styles"
	  ],
	  "legend_stats": {
	    "start": [
	      45,
	      48,
	      46,
	      48,
	      53,
	      73,
	      67,
	      64,
	      76,
	      58
	    ],
	    "caps": [
	      71,
	      73,
	      71,
	      73,
	      78,
	      94,
	      89,
	      86,
	      94,
	      82
	    ],
	    "maps": [
	      55,
	      60,
	      51,
	      56,
	      52
	    ],
	    "consistency": 67,
	    "potential": 80,
	    "style": "Контроль карты и гибкие коллы"
	  },
	  "ru": "Чемпион первого The International с NAVI и многолетний капитан на профессиональной сцене Dota. В CS его игровой образ строит гибкие коллы и контроль карты. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Champion of the first International with NAVI and a long-time professional Dota captain. His fictional CS profile centers on flexible calls and map control. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, готов к командной игре?",
	        "Кто собирает информацию на карте?"
	      ],
	      "en": [
	        "Hey, ready for team play?",
	        "Who's gathering map information?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Заберём пространство, но оставим страховку.",
	        "Не повторяем колл, если они его читают."
	      ],
	      "en": [
	        "Take space but keep a safety net.",
	        "Change the call if they've read it."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, собирайте пятёрку.",
	        "Принимаю, если готовы играть по плану."
	      ],
	      "en": [
	        "Sure, get the five together.",
	        "I'm in if we're following a plan."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят командой.",
	        "Пас, в другой день разберёмся."
	      ],
	      "en": [
	        "Busy with the team today.",
	        "Pass, let's do another day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на командном обсуждении.",
	        "Смотрю драфты, потом отвечу."
	      ],
	      "en": [
	        "In a team discussion now.",
	        "Reviewing drafts, talk later."
	      ]
	    }
	  }
	},
]
