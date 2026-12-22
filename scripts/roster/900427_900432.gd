extends RefCounted

const DATA = [
	{
	  "name": "Miposhka",
	  "role": "IGL",
	  "base": 49,
	  "seed_elo": 1450,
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
	  "schedule_profile": "DOTA_FLEX",
	  "life_preferences": {
	    "FACEIT": 0.53,
	    "TRAIN": 0.81,
	    "TEAM": 0.97,
	    "AIM": 0.45,
	    "DM": 0.36,
	    "REST": 1.2,
	    "OTHER": 1.68
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    94,
	    72,
	    76
	  ],
	  "media_goal": [
	    "Выстроить систему коллов и выиграть матч за счёт экономики",
	    "Build a calling system and win through economy"
	  ],
	  "legend_stats": {
	    "start": [
	      42,
	      40,
	      43,
	      43,
	      45,
	      66,
	      62,
	      63,
	      72,
	      52
	    ],
	    "caps": [
	      62,
	      60,
	      63,
	      63,
	      65,
	      86,
	      82,
	      84,
	      89,
	      73
	    ],
	    "maps": [
	      51,
	      55,
	      50,
	      49,
	      47
	    ],
	    "consistency": 68,
	    "potential": 75,
	    "style": "Командная экономика и поздние решения"
	  },
	  "ru": "Двукратный чемпион The International, известный опытом капитана. В вымышленной версии CS переносит внимание к коммуникации, ресурсам и подготовке в роль IGL; механические навыки развиваются отдельно. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Two-time International champion known for captaincy. His fictional CS IGL profile emphasizes communication, resources and preparation; mechanical skills develop independently. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, кто у нас отвечает за коллы?",
	        "Здорово, давай согласуем роли."
	      ],
	      "en": [
	        "Hi, who's making the calls?",
	        "Hey, let's agree on the roles."
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Сначала экономика, потом решение.",
	        "Не пикаем по одному, дождёмся информации."
	      ],
	      "en": [
	        "Save utility for the retake.",
	        "Give short info and we'll adapt."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, если все согласны с планом.",
	        "Принимаю, есть время на одну серию."
	      ],
	      "en": [
	        "Sure, let's play with a clear plan.",
	        "I'm in for a coordinated game."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня разбор командных игр, пас.",
	        "Давай перенесём, сейчас нет окна."
	      ],
	      "en": [
	        "Dota team commitments today.",
	        "Let's play when we're all free."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На стратегическом разборе.",
	        "Сейчас занят подготовкой команды."
	      ],
	      "en": [
	        "Reviewing team strategy.",
	        "Busy with the next session."
	      ]
	    }
	  }
	},
	{
	  "name": "Mira",
	  "role": "SUPPORT",
	  "base": 50,
	  "seed_elo": 1500,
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
	    "FACEIT": 0.59,
	    "TRAIN": 0.78,
	    "TEAM": 1.01,
	    "AIM": 0.57,
	    "DM": 0.45,
	    "REST": 1.16,
	    "OTHER": 1.78
	  },
	  "media_traits": [
	    "RESERVED",
	    84,
	    58,
	    78
	  ],
	  "media_goal": [
	    "Освоить раскидки на пяти картах и стать надёжным саппортом",
	    "Master utility on five maps and become a dependable support"
	  ],
	  "legend_stats": {
	    "start": [
	      46,
	      49,
	      46,
	      49,
	      47,
	      60,
	      63,
	      68,
	      57,
	      51
	    ],
	    "caps": [
	      67,
	      70,
	      67,
	      71,
	      68,
	      80,
	      83,
	      86,
	      78,
	      74
	    ],
	    "maps": [
	      50,
	      53,
	      48,
	      45,
	      52
	    ],
	    "consistency": 64,
	    "potential": 76,
	    "style": "Утилити и своевременная подстраховка"
	  },
	  "ru": "Двукратный чемпион The International, известный игрой на позиции поддержки. В CS его вымышленная версия любит своевременные гранаты, перекрытие углов и размены, а не погоню за личной статистикой. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Two-time International champion known for support play. The fictional CS profile prioritizes timely utility, covering angles and trades over individual stats. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, я на саппорте.",
	        "Здорово, какие гранаты нужны?"
	      ],
	      "en": [
	        "Hey, need a support player?",
	        "Hi, what map are you queuing?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Скажи тайминг, дам флеш.",
	        "Я закрою угол, не спешите."
	      ],
	      "en": [
	        "I'll flash for your contact.",
	        "Hold the crossfire; don't overextend."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, могу сыграть одну.",
	        "Принимаю, если есть готовый стак."
	      ],
	      "en": [
	        "Sure, send the invite.",
	        "I have time before the team session."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня в Доте плотный день.",
	        "Пас, уже договорился о тренировке."
	      ],
	      "en": [
	        "Not free today, got practice.",
	        "Let's move it to tomorrow."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "На праке, позже на связи.",
	        "Сейчас разбираю карту с командой."
	      ],
	      "en": [
	        "In a team practice block.",
	        "Reviewing utility setups."
	      ]
	    }
	  }
	},
	{
	  "name": "Larl",
	  "role": "RIFLER",
	  "base": 52,
	  "seed_elo": 1550,
	  "age": 24,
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
	    "FACEIT": 0.66,
	    "TRAIN": 0.89,
	    "TEAM": 0.72,
	    "AIM": 0.83,
	    "DM": 0.65,
	    "REST": 1.13,
	    "OTHER": 1.7
	  },
	  "media_traits": [
	    "CALM",
	    78,
	    70,
	    85
	  ],
	  "media_goal": [
	    "Освоить разные роли и закрепиться в стабильном стаке",
	    "Learn multiple roles and settle into a reliable stack"
	  ],
	  "legend_stats": {
	    "start": [
	      53,
	      57,
	      51,
	      55,
	      55,
	      60,
	      55,
	      48,
	      55,
	      59
	    ],
	    "caps": [
	      76,
	      80,
	      74,
	      79,
	      79,
	      82,
	      78,
	      71,
	      79,
	      81
	    ],
	    "maps": [
	      55,
	      50,
	      46,
	      44,
	      52
	    ],
	    "consistency": 58,
	    "potential": 79,
	    "style": "Универсальная адаптация и тайминги"
	  },
	  "ru": "Победитель The International 2023 на позиции мидера. Игровая версия CS развивается как универсальный рифлер, который меняет темп и учится читать привычки противников, сохраняя приоритет Dota. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Winner of The International 2023 as a midlaner. His fictional CS counterpart develops as a flexible rifler, varying tempo and learning opponent habits while prioritizing Dota. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, какую карту играем?",
	        "Йо, есть место под рифлера?"
	      ],
	      "en": [
	        "Hi, want to try a different map?",
	        "Hey, who's covering mid?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Можно поменять темп в следующем раунде.",
	        "Я подстроюсь под вашу позицию."
	      ],
	      "en": [
	        "We can switch sides and adapt.",
	        "Trade first, then take the space."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть окно между играми.",
	        "Залетаю, сначала разогреюсь."
	      ],
	      "en": [
	        "Sure, let's queue a map.",
	        "I'm in if the stack is ready."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня праки до вечера.",
	        "Пас, потом попробуем."
	      ],
	      "en": [
	        "Main practice today, sorry.",
	        "I'll be free another day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас тренируюсь в Доте.",
	        "На разборе, вернусь позже."
	      ],
	      "en": [
	        "Studying the match.",
	        "Playing a Dota scrim."
	      ]
	    }
	  }
	},
	{
	  "name": "TORONTOTOKYO",
	  "role": "RIFLER",
	  "base": 57,
	  "seed_elo": 1800,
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
	    "FACEIT": 0.8,
	    "TRAIN": 0.87,
	    "TEAM": 0.78,
	    "AIM": 0.91,
	    "DM": 0.72,
	    "REST": 1.05,
	    "OTHER": 1.66
	  },
	  "media_traits": [
	    "AMBITIOUS",
	    64,
	    65,
	    91
	  ],
	  "media_goal": [
	    "Выработать стабильные решения под давлением и выиграть кубок",
	    "Develop reliable decisions under pressure and win a cup"
	  ],
	  "legend_stats": {
	    "start": [
	      60,
	      59,
	      58,
	      56,
	      59,
	      66,
	      61,
	      53,
	      60,
	      64
	    ],
	    "caps": [
	      80,
	      80,
	      79,
	      77,
	      80,
	      86,
	      82,
	      75,
	      82,
	      84
	    ],
	    "maps": [
	      58,
	      54,
	      50,
	      48,
	      57
	    ],
	    "consistency": 60,
	    "potential": 81,
	    "style": "Инициатива и гибкое чтение раунда"
	  },
	  "ru": "Чемпион The International 2021 с опытом разных ролей в Dota. Его вымышленный CS-профиль строится на инициативе, перестройке тактики и самостоятельной оценке риска. Одноимённый FACEIT-аккаунт не считается подтверждённым. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "International 2021 champion with experience across Dota roles. His fictional CS profile emphasizes initiative, tactical adaptation and independent risk assessment. A same-name FACEIT account is not treated as verified. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, что по плану на карту?",
	        "Йо, готов проверить новый выход?"
	      ],
	      "en": [
	        "Hey, what's the plan for this map?",
	        "Ready to try a new execute?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Если они повторяют раунд, меняем темп.",
	        "Я займу пространство, держите размен."
	      ],
	      "en": [
	        "If they repeat the setup, change tempo.",
	        "I'll take space; cover the trade."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, есть время до тренировки.",
	        "Принимаю, сыграем с нормальной инфой."
	      ],
	      "en": [
	        "Sure, time before practice.",
	        "I'm in if we share useful info."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня плотный график в Доте.",
	        "Пас, перенесём на свободный день."
	      ],
	      "en": [
	        "Dota schedule is packed today.",
	        "Pass, let's find a free day."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас на командной тренировке.",
	        "Разбираю драфт, отвечу позже."
	      ],
	      "en": [
	        "In team practice now.",
	        "Reviewing a draft."
	      ]
	    }
	  }
	},
	{
	  "name": "gpk",
	  "role": "ENTRY",
	  "base": 54,
	  "seed_elo": 1650,
	  "age": 25,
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
	    "FACEIT": 0.72,
	    "TRAIN": 0.92,
	    "TEAM": 0.68,
	    "AIM": 1,
	    "DM": 0.84,
	    "REST": 1.07,
	    "OTHER": 1.75
	  },
	  "media_traits": [
	    "COMPETITIVE",
	    67,
	    56,
	    88
	  ],
	  "media_goal": [
	    "Сделать первый контакт стабильным на сильных картах",
	    "Make opening duels consistent on strongest maps"
	  ],
	  "legend_stats": {
	    "start": [
	      58,
	      60,
	      51,
	      56,
	      57,
	      59,
	      53,
	      46,
	      50,
	      60
	    ],
	    "caps": [
	      80,
	      82,
	      74,
	      79,
	      80,
	      81,
	      76,
	      69,
	      74,
	      82
	    ],
	    "maps": [
	      55,
	      52,
	      45,
	      43,
	      50
	    ],
	    "consistency": 54,
	    "potential": 79,
	    "style": "Точные дуэли и быстрые перестроения"
	  },
	  "ru": "Известен профессиональной карьерой мидера Dota. В игровой интерпретации ориентирован на индивидуальные дуэли, контроль реакции и повторяемые упражнения; доступность для CS зависит от командного графика. Возраст, характер, игровые навыки, будущая карьера и расписание — художественная игровая модель, а не сведения о реальных привычках или рейтинге CS.",
	  "en": "Known for his professional Dota midlane career. His fictional CS version focuses on duels, reaction and repeatable drills; availability depends on team commitments. Age, personality, CS skills, future career and schedule are fictional game parameters, not claims about real habits or CS rating.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть катка после прака?",
	        "Йо, что по серверу?"
	      ],
	      "en": [
	        "Hey, got time after scrims?",
	        "Hi, which server?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай инфу, попробую забрать первый контакт.",
	        "Не будем повторять один и тот же пик."
	      ],
	      "en": [
	        "Give me info, I'll take the first duel.",
	        "Let's not repeat the same peek."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, быстро соберёмся.",
	        "Залетаю, пока есть окно."
	      ],
	      "en": [
	        "Sure, assemble the stack quickly.",
	        "I'm in while I've got a gap."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня занят командой.",
	        "Пас, надо закончить тренировку."
	      ],
	      "en": [
	        "Team duties today.",
	        "Pass, need to finish practice."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас играю прак.",
	        "На разборе ошибок, позже."
	      ],
	      "en": [
	        "In a scrim now.",
	        "Reviewing mistakes, later."
	      ]
	    }
	  }
	},
	{
	  "name": "Save-",
	  "role": "SUPPORT",
	  "base": 50,
	  "seed_elo": 1500,
	  "age": 24,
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
	    "FACEIT": 0.64,
	    "TRAIN": 0.83,
	    "TEAM": 0.88,
	    "AIM": 0.55,
	    "DM": 0.42,
	    "REST": 1.1,
	    "OTHER": 1.8
	  },
	  "media_traits": [
	    "ANALYTICAL",
	    84,
	    69,
	    82
	  ],
	  "media_goal": [
	    "Выстроить надёжную систему поддержки на трёх картах",
	    "Build reliable support play on three maps"
	  ],
	  "legend_stats": {
	    "start": [
	      43,
	      47,
	      45,
	      46,
	      49,
	      60,
	      58,
	      65,
	      66,
	      50
	    ],
	    "caps": [
	      67,
	      71,
	      69,
	      70,
	      73,
	      81,
	      80,
	      85,
	      86,
	      74
	    ],
	    "maps": [
	      50,
	      55,
	      47,
	      54,
	      49
	    ],
	    "consistency": 62,
	    "potential": 78,
	    "style": "Точные флешки и страховка разменов"
	  },
	  "ru": "Профессиональный саппорт Dota 2. В игровой версии ценит тайминг помощи и синхронные размены, не гонится за фрагами. Возраст, характер, CS-рейтинг, навыки, будущая карьера и расписание — художественная игровая модель.",
	  "en": "Dota 2 support specialist. His fictional CS profile favors coordinated utility, trades and enabling teammates over personal frags. Age, personality, CS rating, skills, future career and schedule are fictional game parameters.",
	  "media_dialogue": {
	    "HELLO": {
	      "ru": [
	        "Привет, есть окно между праками?",
	        "Здорово, кто будет первым выходить?"
	      ],
	      "en": [
	        "Hey, need a utility player?",
	        "Hi, who's taking the first contact?"
	      ]
	    },
	    "PLAY": {
	      "ru": [
	        "Дай тайминг флешки, подстроюсь.",
	        "Не жми без инфы, я прикрою отход."
	      ],
	      "en": [
	        "I'll set up the flash and follow you.",
	        "Save a smoke for the late round."
	      ]
	    },
	    "PARTY_ACCEPT": {
	      "ru": [
	        "Го, только распределим гранаты.",
	        "Залетаю на одну карту до прака."
	      ],
	      "en": [
	        "Sure, I'll fill support.",
	        "Invite me if we can start before practice."
	      ]
	    },
	    "PARTY_DECLINE": {
	      "ru": [
	        "Сегодня разбор драфтов, не успею.",
	        "Пас, команде нужен полный день."
	      ],
	      "en": [
	        "Team work today, can't join.",
	        "Let's play when the schedule opens."
	      ]
	    },
	    "BUSY": {
	      "ru": [
	        "Сейчас командный сбор.",
	        "На разборе реплеев, позже."
	      ],
	      "en": [
	        "Reviewing support timings.",
	        "In Dota scrims now."
	      ]
	    }
	  }
	},
]
