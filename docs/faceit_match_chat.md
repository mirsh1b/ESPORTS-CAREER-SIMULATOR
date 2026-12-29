# FACEIT match chat v1

## Scope and design

- A single ranked match conversation is owned by MatchSimulator. Both teams and the human use the same total 8–10 message budget; this is a maximum, not a minimum or a guaranteed frequency. The human can send one distinct, nonempty message per round (120 characters, TEAM or ALL). NPCs leave one slot free for the human before the final round, cannot speak on the human's behalf, normally wait at least two rounds between automated messages, and have a four-round personal cooldown and three-line individual maximum. No popups.
- The round ledger, not imagined combat, triggers ace, clutch, three/four-kill, flash assist, trade, defuse, eco upset, save, three-round winning streak, close match and loss reactions. Warmup can contain an ordinary greeting or a rare fan reaction; final chat can contain GG. Replies refer to a real prior line, not a fictional conversation. No friend request, friendship or contract is silently created by dialogue.
- Match-time identity snapshots separate professional/veteran speaking eligibility from public recognition. A professional, including s1mple, never initiates FAN. A private alias is not publicly recognized from its owner or nickname. The human's current contract and explicitly public linked account are evaluated separately. Ordinary NPCs can react to both teammates and opponents; team-only messages are not delivered to spectators or opponents.
- Existing eight NPC personality styles weight speaker choice and wording. Curated game personas remain fictional dialogue, not actual quotes, claims of private behavior, or psychological assessments of real people. Original paired RU/EN banks cover 15 topics, ten base statements and ten topical continuations per topic, eight voice styles each with eight prefix and eight tail choices: 15 × 10 × 10 × 8 × 8 × 8 = 768,000 nominal full-form combinations before nicknames. Not every combination is eligible; wording overlaps and short forms are intentional. This is a combinatorial capacity, not a verified count of unique delivered lines.
- Match room overview shows three recent visible lines; Chat tab shows the full current match transcript and composer. LIVE spectator view shows public messages only. Account-local mute/block is honored by ID. Player-entered text is local, unformatted and control-character filtered. The current/last human match retains its recorded rows through the existing result save. Compact historical world summaries still discard detailed dialogue, rather than inflating millions of archive rows or exposing private chat.
- Chat uses an independent deterministic per-round seed, not the combat RNG. New frozen NPC matches use the same path; old unversioned games do not acquire invented historic messages on replay. No rating, friendship, reputation, report, financial, schedule, or combat balance changes.

## Public reference basis

The game uses existing public-reference roster handles and the actual in-game club/contract data, never an externally hardcoded current team or unverified quote. FACEIT's Code of Conduct distinguishes frustration and poor play from malicious disruption, discourages chat spam and ghosting: https://support.faceit.com/hc/en-us/articles/7479123364892-Code-of-Conduct . See also https://support.faceit.com/hc/en-us/articles/360009416539-verbal-abuse-spam-FAQ . All new wording is fictional game writing.

## Verification status

Static integration reviewed against main at commit 98c3d2dd486a6dc18223c3b8100202edde9d73a0. No Godot compile/import, simulation, gameplay run, performance measurement or GitHub Actions validation was requested for this change; no tests intentionally started. Graphical layout, actual unique-string count, long-run CPU/save overhead and edge-case replay remain unverified. A follow-up authorized targeted check should cover: warmup fan eligibility (including aliases, player and pro peer); native/fallback round triggers; sender/channel restrictions, muted accounts, duplicate/same-round send; final and overtime cap; spectator visibility; save/reopen; both languages at 1280×720 and 1600×900. Do not start a long world simulation to validate this feature unless specifically approved.

## Revision 2 — context and conversation refinement

- New lobbies carry `_faceit_chat_revision=2`; existing v1 LIVE rooms keep the prior dialogue path. Both revisions retain the same saved transcript schema. Frozen voice traits follow the physical player privately; the visible name is always the selected account. Public recognition requires public roster handle or account consent, with purchased/borrowed aliases excluded. Active club contracts are checked for public club recognition. Historical roster pro/veteran labels still suppress fan behavior; no new real-world biographical claims.
- Replies now answer the actual subject (praise, greeting, gratitude, apology, fan reaction, encouragement or friend request) and link to a single real earlier message. The player can click Reply or type an exact @nickname, with ambiguous explicit mentions failing closed. Unrecognized or insulting text does not receive a fabricated positive answer. No automatic friendship or invitation is performed.
- New triggers: pistol round, halftime, match point calculated from the actual score rules, regulation tie and overtime, four-round deficit recovered to a tie, three-round losing streak, exact multi-kill count and winner/loser-specific finish. A real last-round ace or clutch is prioritized over GG. Public/team channels retain existing access rules. Counts and scores come from the settled round ledger, not imagined events. Early match spam is reduced and two slots are reserved for the player and ending in human matches, one slot in NPC-only matches, subject to player usage.
- New interface: public/team filters, reply preview showing only visible/unmuted source messages, direct reply composer, send availability by round, retained draft while waiting, and Chat tab retained when a match finishes. Same cap, independent RNG and no gameplay/social balance changes.
- No new tests, simulations, CI workflow runs or Godot compilation requested or performed. Static review only; unique phrase count, graphics, save/replay, and actual engine compile remain unverified. The revision is not yet a tested stable build.

## Revision 3 — public interview themes and individual delivery

Seventeen public-reference profiles have explicitly documented communication themes (not copied quotes, not assessments of private personality). The source registry in `faceit_match_chat_delivery.gd` records HLTV interview IDs and the narrowly supported themes. All lines are original fictional writing; translated interviews do not establish native-language vocabulary. The roster's verified original handle and public recognition gate are required to use a named profile. An alias uses generic vocabulary, never reveals the owner through a named signature.

Every participant, including generated NPCs without public references, gets account-stable delivery variation, role-based preferences, existing personality and patience, party familiarity, and context-aware team-only follow-ups. No new gameplay attributes or changes to combat/economy/social outcomes. Fan reactions now distinguish restrained greetings from enthusiastic requests and occur less frequently; professional initiators remain excluded. Additional actual-ledger reactions cover two or more AWP kills, two or more headshots and a planted bomb. The cap remains 8–10; existing v1/v2 replay paths retain their original selection logic.

Public research basis (historical examples, not current roster claims):
- s1mple: https://www.hltv.org/news/28907, https://www.hltv.org/news/28912
- m0NESY: https://www.hltv.org/news/41494, https://www.hltv.org/news/45873
- donk: https://www.hltv.org/news/38186
- ZywOo: https://www.hltv.org/news/32656, https://www.hltv.org/news/36284
- NiKo: https://www.hltv.org/news/44574
- Aleksib: https://www.hltv.org/news/24145
- ropz: https://www.hltv.org/news/41213
- sh1ro: https://www.hltv.org/news/38092
- Jame: https://www.hltv.org/news/43911, https://www.hltv.org/news/40014
- apEX: https://www.hltv.org/news/45982
- Twistzz: https://www.hltv.org/news/42888
- karrigan: https://www.hltv.org/news/42271

- b1t: https://www.hltv.org/news/46197
- flameZ: https://www.hltv.org/news/36779 , https://www.hltv.org/news/45684
- XANTARES: https://www.hltv.org/news/25767 , https://www.hltv.org/news/43094
- frozen: https://www.hltv.org/news/45213
- device: https://www.hltv.org/news/42497

Static integration only. No tests, game launch, simulations or CI workflows started. Coverage is 17 interview-informed profiles plus generic role/trait delivery for all others; it is not individual research of every roster member. Unique generated text count and Godot runtime remain unverified.

## Revision 4 — persona catalog

All 377 named PRO/VETERAN/STREAMER roster entries in the base catalog, legacy streamer pack and expansion were inventoried ({"PRO":240,"VETERAN":51,"STREAMER":86}). The game gives every participant a deterministic account-specific delivery vector: rhythm, brevity, initiative, response, expressiveness, familiarity, addressing and register. Only the implemented knobs influence delivery; rhythm/addressing/register are reserved for later phrasing. Public verified handles can select an original individual signature. Hidden identities and renamed accounts cannot. The professional-peer gate recognizes former professionals listed as streamers; a public streamer no longer needs a pro contract to use a named voice. The 8–10 limit and separate RNG stay unchanged. Revision 4 is used only for new lobbies.

43 authored interview-reference entries (26 added from web-retrieved interview excerpts, 17 inherited references not re-verified in this pass). The remainder are marked ROSTER_ONLY; roster data does not establish a real person's behavior. No VOD playback, no comprehensive interview review, no real quotes. Every signature is fictional and context-gated. No tests, simulations or build verification.

Full audit: `docs/faceit_chat_persona_catalog.md`.

## Revision 5 — individual cadence and replies

16 additional interview-reference entries, total 59 authored profiles; 15 newly matched roster rows. The new references are listed in the persona registry and audit. New matches use the v5 delivery path: individual punctuation/cadence, restrained or expressive highlights, party greeting familiarity, short subject-specific replies and occasional omission of redundant addressed names among party mates. Ordinary NPCs also get role/theme-specific team follow-ups. An ace or clutch no longer loses its factual topic to generic praise in the new path. Named signatures remain public-account only. Old frozen v1-v4 lobbies keep their original rendering path. All language is fictional, not actual quotes, and no new real-person private behavior is inferred. No tests, engine or simulations run.

## Revision 6 — stable individual lexicons

Every newly frozen NPC now chooses the actual core phrase from persistent, topic-specific lexical preferences (greeting, positive highlight, pressure, response), rather than merely decorating a globally random core. Two preferred variants are used most of the time, with occasional alternatives. Verified public catalog IDs in the first 4096 reserved slots have distinct four-axis combinations by construction; account-local hashing is used for other identities, with possible collisions. A public account is required for named authored lines; secret/renamed accounts have no named signature in this layer. This is a distinction between language preference profiles, not a guarantee of unique individual messages.

30 explicitly authored four-context voice packs (120 bilingual phrase pairs) add distinctive greetings, team setbacks, praise acknowledgements and apology responses. All are fictional editorial writing; no fresh interview/VOD research was performed in this revision. Existing researched profiles retain their prior themes and source registry. Actual event facts are substituted before literal nicknames. Public chat does not receive team tactical suggestions; fan behavior remains gated by existing professional status. Old v1-v5 match generation paths unchanged. New v6 preserves 8–10 cap and combat RNG isolation. No tests, engine launch, CI or simulations requested or run. Updated catalog inventory: `docs/faceit_chat_lexicon_catalog.md`.

## Revision 7 — public source-informed event vocabulary

New source review: 20 distinct named characters (20 matched current catalog entries); 16 first-person published interviews/comments, 3 third-party reports, 1 automated transcript excerpt. Four original bilingual context-specific phrases per character (loss, flash support, close score, apology). For StRoGo the mixed-speaker Twitch transcript https://www.twitchtranscripts.com/channel/strogo/2820694179 around 00:49 was inspected for general team comms, not attributed to an individual speaker; KENSI's interview is the named evidence. For summit1g the auto-transcript excerpt is from a different game discussing competitive play; no claim it is FACEIT comms. Video interview descriptions and chapter titles were consulted but no audiovisual playback or full VOD review occurred. All authored dialogue is fictional, not quotes or verified private traits.

Every new lobby uses independent account-specific event-level lexical offsets for the 26 moment topics and 8 reply topics, on top of the four existing V6 lexical axes. Verified public streamers also have their own greeting/ending preference bank, including non-CS creators as fictional game characters; no claims about streaming during the match. The source pack is frozen only for verified named public accounts; secret/renamed accounts have no named pack. V1–V6 generation branches retained. No balance, combat RNG, social outcomes or message-cap changes. No tests, engine launch, simulations or CI. Research audit: `docs/faceit_chat_public_voice_research.md`.

## Revision 8 — pressure-aware individual dialogue

16 additional source-linked named entries (16 previously without research references), with four original bilingual contextual lines each (loss, trade, pressure, praise reply). The pressure line can be appended to the existing DRY exact streak context without replacing it. The ledger uses YOU/OPPONENT, and both sides' streaks and relative scores use those exact values. Sources: `docs/faceit_chat_public_voice_research.md`. Nix's Dota 2 interview is explicitly a fictional cross-game adaptation. PCH3LK1N's support role is a third-party account. No actual audiovisual review. All others in the new pack use direct published interview/comment excerpts. All dialogue is original fiction.

Every new match freezes account-local preferences for trailing, leading, close score, endings and sensitivity. During an ongoing match, optional team-only suffixes use the actual speaker-side score and completed-round streak. No effect on match psychology, Elo, combat or relationships. Earlier replay paths retained; message cap unchanged. No tests, builds, engine launch or simulations.

## Revision 9 — individual social register

14 new named source-linked packs, four original bilingual contexts per pack (team setback, party apology, teammate praise acknowledgement, opponent respect). Every new lobby freezes individual party, stranger, opponent and openness preferences. Same-party status is actual match party membership, not inferred friendship. The public opponent clutch line preserves the clutch event; opponent replies remain acknowledgements, with no private tactical suggestions added. Professional fan eligibility and message cap remain unchanged. Named packs require verified original public accounts; alias vocabulary is account-local. V1–V8 rendering paths retained. Sources in `docs/faceit_chat_public_voice_research.md`. No runtime tests, simulations, CI or builds run.

## Revision 10 — wider public-source and role-lexicon coverage

37 new source-linked entries, 111 original bilingual context pairs (loss, trade acknowledgement, apology). 146/517 catalogue rows have references. Each match also freezes an individual role vocabulary preference, reset wording, apology wording and rhythm, with distinct four-axis combinations in the reserved canonical public slot range. Account-local hashed profiles for all other accounts can collide. Only verified original public accounts get named lines. New role-clause additions are limited to ongoing own-team events. The trade branch preserves the actual trade event explicitly. No social decisions, Elo, gameplay balance or message cap changes. Old match revisions retain their paths. Research is limited to publicly retrieved text/excerpts, not audiovisual playback. No tests, builds, engine or simulations run.

## Revision 11 — 50 individual voice packs

Added 50 previously unprofiled named roster entries: 30 based on public interview/comment text or excerpts (27 direct, 3 cross-game), 20 original fictional packs without behavioral evidence. Three bilingual contexts each (team setback, trade acknowledgement, apology), with literal recipient substitution. Existing V10 renderer consumes frozen three-pair packs unchanged, so no additional generation layer or old replay path change is necessary. New lobbies carry revision 11. The source registry and per-person evidence classification are in `docs/faceit_chat_public_voice_research.md`. No tests, engine launch, simulations or CI. No balance or cap change.

## Revision 12 — 50 further individual voices

Added 50 previously unprofiled named roster entries: 28 with public material references (24 direct text, 2 third-party, 1 video synopsis, 1 cross-game), 22 original fictional models without behavioral evidence. Three bilingual contexts each (team setback, actual trade acknowledgement, apology). Reuses the V10 renderer and frozen account-specific packs; no new runtime layer. V1–V11 replays keep their stored voice packs. The evidence inventory is `docs/faceit_chat_public_voice_research.md`. No tests, builds, engine launch, simulations or CI. No gameplay or message-cap change.

## Revision 13 — 50 further individual voices

Added 50 previously unprofiled named roster entries: 16 with public material references (13 direct text, 2 third-party, 1 cross-game), 34 original fictional models without behavioral evidence. Three bilingual contexts each (team setback, actual trade acknowledgement, apology). Reuses V10 renderer and frozen account-specific packs; no new runtime layer. V1–V12 replays keep stored voice packs. Evidence inventory: `docs/faceit_chat_public_voice_research.md`. No tests, builds, engine launch, simulations or CI. No gameplay or message-cap change.

## Revision 14 — 50 further individual voices

Added 50 previously unprofiled named roster entries: 19 with public material references (15 direct text, 1 third-party, 1 video headline/synopsis, 2 cross-game), 31 original fictional models without behavioral evidence. Three bilingual contexts each (team setback, actual trade acknowledgement, apology). Reuses V10 renderer and frozen account-specific packs; no new runtime layer. V1–V13 replays keep stored voice packs. Evidence inventory: `docs/faceit_chat_public_voice_research.md`. No tests, builds, engine launch, simulations or CI. No gameplay or message-cap change.

## Revision 15 — seventy further individual voices

Added 70 previously procedural named roster entries: 16 with public material references (12 direct text, 1 third-party, 3 editorial account), 54 original fictional models without behavioral evidence. Three bilingual contexts each (team setback, actual trade acknowledgement, apology). Reuses V10 renderer and frozen account-specific packs; no new runtime layer. V1–V14 replays keep stored voice packs. Evidence inventory: `docs/faceit_chat_public_voice_research.md`. No tests, builds, engine launch, simulations or CI. No gameplay or message-cap change.

## Revision 16 — final 100 previously procedural named voices

Added 100 previously procedural named roster entries: 9 with public material references (5 direct text, 2 third-party, 1 video synopsis, 1 non-CS adaptation), 91 original fictional models without behavioral evidence. Three bilingual contexts each (team setback, actual trade acknowledgement, apology). Reuses V10 renderer and frozen account-specific packs; no new runtime layer. V1–V15 replays keep stored voice packs. Evidence inventory: `docs/faceit_chat_public_voice_research.md`. No tests, builds, engine launch, simulations or CI. No gameplay or message-cap change.

## Revision 17 — friend-playtest hardening

Literal @mention resolution now uses the longest eligible full nickname, rejects multiple or ambiguous mentions, and removes the entire nickname before interpreting the message. Conservative response classification avoids acknowledging negative/insulting phrases as praise. Human messages can repeat in later rounds; the one-per-round and global 8–10 limit remain. Warm-up fan probability reduced to 20% for new matches. Composer checks the current simulator/result before submitting, hides reply controls when finished/exhausted, and disables writing for non-player matches. Existing Russian-only localization contract is retained. No balance, save schema or combat changes; prior NPC generation revisions remain selected for old frozen lobbies. Static review only, no engine build, CI, or simulation.

## Версия 18 — чат матча

В новых лобби `scripts/match_conversation.gd` выбирает короткую реплику по событию завершённого раунда. Например, клатч важнее установки бомбы. Учитываются сторона, роль, характер и совместная игра в пати. Персональные реплики вымышлены и доступны только на узнаваемом аккаунте из игрового каталога. Старые лобби сохраняют свою версию генерации, записанные сообщения остаются без изменений.

«Ответить» выбирает канал исходной реплики и вставляет ник. Цитата ссылается на номер сообщения и отображается только для доступного собеседника в том же канале. У команды и общего канала отдельные черновики на время работы панели. Быстрая фраза дополняет текст, отправка происходит по кнопке или Enter. Вопрос о плане, просьба дать флешку или дроп могут вызвать ответ напарника. Диалог не управляет закупом, боем или добавлением в друзья.

Если игрок цитирует свежую реплику, её автор может ответить уже в следующем раунде. Это исключение из паузы не распространяется на повторные ответы и не увеличивает лимит сообщений. Игроки не отвечают на устаревшие вопросы о плане, закупе, флешке или связи.

Проверка `tests/match_conversation_test.gd` охватывает каталог, упоминания, видимость переписки, сохранённые реплики, действия в панели и совпадение событий, экономики и состояния генератора боя между версиями 17 и 18.

## Версия 19 — голоса профи и гостей

В новых лобби выбор собеседника и его реплики учитывает игровые интересы, роль, стиль общения, принадлежность к команде и личные фразы открытого профиля. Персональные наборы не назначаются по одному лишь совпадению ника. [Реестр материалов, охват и проверка](faceit_match_voice_19.md).
