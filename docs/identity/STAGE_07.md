# Stage 7 — recognition, evidence and uncertainty

Status: 7A foundation implemented and isolated regression passed; stage 7 remains IN PROGRESS.

## Contract

- A suspicion compares two stable account UIDs in the knowledge of one observer person (human or NPC). An account is not a person; a nickname or slot cannot serve as a UID. The calling stage-6 permission boundary must authenticate the observer, account UIDs and provenance of each event. This module cannot establish authorization itself.
- `scripts/identity_recognition.gd` is a small data-only utility. `clue` creates a whitelisted canonical observation, `record` deduplicates exact events in a caller-owned list, and `summary` derives a read-only projection of evidence available up to a specified day. No additional persistent registry is introduced.
- Sources: observed match style, public match history, and actual shared-contact evidence. Supporting and counter-evidence remain separate. A conflicting version of the same event contributes nothing; its records remain available for review. Sources and counts are not calibrated probabilities. States UNKNOWN, POSSIBLE, MIXED and COUNTER_EVIDENCE never confirm ownership. Explicit disclosure/verification must come through stage 5; no hidden OVR, private owner, artificial shortlist or automatic sanction in this helper.
- Legacy investigation records in faceit_accounts.gd are not trusted as new evidence. Their indirect reveal uses private owner/skill and the existing confidence process; neither those records nor their UI are migrated or silently treated as verified by 7A. Existing gameplay behavior and balance are unchanged.

## 7A validation (2026-12-11)

Isolated Godot 4.7.2.stable.official.ed1daf0bf; `godot --headless --path <isolated-project> --script res://tests/identity_recognition_test.gd`. 28 checks, 0 failures, exit 0. Checks cover canonical pair ordering, observer isolation, identical hero/NPC API, duplicate/replayed observations, chronological projection, malformed rows, hidden-source rejection, stripping private fields, supporting/counter-evidence, contradictory event exclusion, deterministic output, JSON round-trip and read-only projection. Tested script and test Git blob hashes match main: 72a1fd2779073cb0cc8229faaaa0b4411c9e199d and 36090e55cbe0e98f8e3bab44ef1a01f9aee127b3.

No full-game startup, graphical captures, actual user save, source authentication test or world simulation was performed. Direct git clone is blocked by DNS in the execution environment. No GitHub Actions run dispatched; no simulation workload. This isolated fixture is not a claim about a new stable build.

## Remaining 7B production gate

1. Finish/verify stages 3–6 or obtain an explicit integration override. Use their shared, permission-filtered observation graph rather than a second store.
2. Connect real, settled encounter evidence (match-time account UID and observable performance/style), public account history and mutually visible contacts for both player and NPC. Audit source/event provenance and deduplication at the producing boundaries; do not infer owner/operator from names or hidden stats. Unknown or absent evidence must remain unknown.
3. Replace the old investigation shortlist, hidden OVR and automatic indirect reveal together, preserve dated explicit disclosures only when supported by stage 5, and quarantine ambiguous legacy clues without deleting evidence. No unapproved probability or gameplay balance changes.
4. Implement a localized evidence UI with sources, date, uncertainty and counter-evidence; no false confirmation or hidden identity leakage. Keep permissions across account sale, loan, switch, rename, retirement and save/load. Test actual player and NPC paths, real saves, and current stable candidate in Godot; capture comparable UI screenshots, check sparse storage/performance and record release evidence.

No prior stage is closed by this increment.

## 7B.1 — personal encounter projection and FACEIT panel (2026-12-11)

The stage-6 `identity_knowledge.gd` foundation now exists, but its person/name/disclosure events do not yet authorize arbitrary account comparisons or verify links. This increment uses the existing archived match as the source, without creating any competing persistent store. It is an on-demand projection only.

- `identity_encounters.gd` reads positive-day, complete 5v5 archive cards, requiring all ten unique stamped account UIDs and operators, matching recorded nicknames, and a frozen operator matching the requested observer. An unrelated history row cannot grant access. It returns scoreboard facts only; private operator/owner fields and hidden skill never reach the display. No lookup of today's owner, no backfilling legacy cards, no prehistory replay, no extra simulation.
- The common comparison API accepts the same history and observer parameters for the player and NPCs. Separate appearances with equal recorded map/role produce at most one weak supporting observation per map/role; simultaneous appearances oppose the hypothesis that one person operated both accounts in that match, not that they share an owner. No probabilities, automatic accusations, confirmation, sanctions or account/relationship mutations.
- `identity_recognition_ui.gd` replaces the legacy inquiry panel in `faceit_ui.gd` (profile and existing conversation entrypoints). RU/EN native controls, selector restricted to encountered account UIDs (only historical nicknames, dates and match references visible), separate similarity/coappearance metrics, dated explanations and a genuine unknown state. The human projection currently uses the existing last 20 active-account history entries; it does not scan the roster or all world matches. No storage limit is added. Direct message/friend controls remain. Legacy investigation evidence and old saved disclosures are preserved, not rendered as verified facts. The old ASK/motive actions are temporarily absent from this panel until permission-scoped disclosure is integrated.
- Existing legacy backend methods and moderation remain unchanged. In particular, legacy reports still consult old `revealed` records; do not claim that all old false confirmations are removed from internal moderation. The new comparison never supplies moderation evidence.

### Validation

Local isolated Godot 4.7.2.stable.official.ed1daf0bf; no career/world simulation or CI dispatch. Initial encounter test failed on JSON team numeric type (float vs int). Replaced typed-array membership with explicit numeric comparisons; final `identity_encounters_test.gd` 18 checks, 0 failures, exit 0. Native panel fixture `identity_recognition_ui_test.gd` 16 checks, 0 failures, exit 0 (real Godot controls with fake host, not full game). Covers authorization, both observer types, chronology, duplicate history, weak/counter evidence, corrupt stamps, JSON round-trip, no save mutation, Russian selection/clear, unknown target and private data exclusion in options. Git blob hashes checked against main: adapter a5a454eb1a59ac5c6314a88a725774a4a217c7ea, adapter test e2047a24a64f831cd564eab218c65957f9f92c4c, UI d76f369dbd658303d361feb577756a0137ada377, UI test 8e1bc310cc874015322bf40a97a2ce2f7747bda1. Production hook statically inspected at 6dddeff. No full-current-source or actual stable game capture, actual old-save migration, or full RU/EN layout audit. Git clone remains blocked by DNS.

### Remaining

Stage 7 remains IN PROGRESS. Integrate NPC autonomous recognition through the shared knowledge graph, stage-5 scoped voluntary disclosure and verified public/contact evidence; settle legacy investigation/moderation compatibility without changing sanction policy without agreement; account switching/history retention across transfers and long-term sparse knowledge; full current-source/game validation and real comparable captures. Neither a weak map/role match nor a simultaneous match proves permanent ownership. Earlier stages are not closed.

## Account-control suspicion (requested increment)

- Separate the question "did the person playing this account change?" from the question "which account belongs to which person?". `identity_boost_evidence.gd` derives observer-local observations from retained stamped match cards, via the existing encounter authorization adapter. The subject key is the account UID, not its nickname or current slot. Three encounters on different days establish a baseline; only repeated comparable rating changes and role differences on a familiar map contribute. Ordinary results can counter a hypothesis. The thresholds are conservative evidence heuristics, not probabilities or hidden skill tests; they never affect sanctions, Elo, reputation or contract economics. Old/missing stamps stay unknown. History is bounded to recent retained rows and 90 game days; no world scan or per-match simulation overhead.
- Private contact inquiry in the existing account investigation screen. Only a selected, currently available FACEIT acquaintance can provide a rumor, from their own stamped encounter history. The caller verifies real contact access; no contract or owner information is used to classify a suspicion. The receiver stores an unconfirmed rumor only, not the sender's private match evidence. No automatic global sharing or rumor-as-proof; duplicates, contradictory direct observations, future and malformed evidence are handled conservatively. Per-observer subject and row caps bound the sparse ledger. The same read-only evidence and conversation APIs accept a human or NPC observer. The legacy alt investigation is separate and not replaced by this change.
- Communication observations are supported in the ledger but automatic inference from dialogue is intentionally not wired until actual account-authenticated communication samples exist; hidden personality or ability is not substituted. Autonomous NPC-to-NPC private conversations, retention across account switches beyond available encounter history, localization/visual checks and real save/runtime validation remain open. No stage-completion claim. No new simulation or test run.

## 7B.2 — personal encounter memory and unified suspicion pipeline (2026-12-11)

- `identity_encounter_memory.gd` is a reserved observer-local branch of the existing stage-6 knowledge graph, not another identity registry. It retains references to the last 20 personal ranked matches (the previous recent-match window, now per physical observer). Archive pruning preserves the referenced cards and stamps. No account history or save is deleted by this window.
- The common `profile_match_archive.record_elo` hook serves ordinary, LIVE and background matches. Only a complete 5v5 board with ten unique frozen operators/accounts and consistent actual Elo fields is remembered. The old account owner does not inherit the operator's memories. Prehistory generation, incomplete results, malformed references and late duplicate events do not produce new signals.
- Existing parallel stage-8 autonomous teammate observations are retained. Fixed a GDScript type-inference error and require three distinct earlier days; style is compared on the same recorded map, rating only within the same model version, and headshots must be valid counts. No new suspicion, sanction, Elo or economic thresholds added in this increment.
- `identity_boost_evidence.report` merges personal match references with authorized legacy history. Event-time observations take precedence; the `ranked:` and `match:` namespaces are normalized in the read-only projection, not in saved data. Legacy reconstruction is used only when no captured event exists. Conflicting saved versions remain ambiguous and cannot inflate confidence. Contact inquiry uses that same report; hearsay alone cannot satisfy direct-evidence requirements.
- FACEIT profile inquiry can now open from personal encounter memory after an account switch, without granting new friendship/reporting permissions. The panel displays encounter count and last meeting. No separate suspicion producer was retained.
- Stage-5 disclosure integration, full account/person navigation, automatic communication-pattern evidence, current-build graphical/save regression, legacy moderation evidence policy and long-term performance validation remain open. No ownership confirmation or punishment is inferred from this evidence. Earlier stages are not closed.

### Targeted validation

Local Godot 4.7.2.stable.official.ed1daf0bf; five isolated suites, final 89 checks, zero failures: memory 26, actual archive writer/settlement/pruning 10, encounter projection 18, native panel fixture 16, integrated suspicion pipeline 19. The archive fixture uses the actual `record`, `record_elo`, and `prune` methods with constructed boards, not a simulated career. The final candidate fixed a reproduced parser error. Fixtures cover distinct-day baselines, cross-account and loan operator isolation, human/NPC parity, invalid HS, mixed rating models/maps, JSON round-trip, namespace duplicates/conflicts and rumor refusal with weak evidence. Tested core blobs on main: memory cb40cc1b795e680c7369c2945534a81b2bf52e6d, boost projection a96d8e110f4f78519f844d9b25e3ceaf0a3135e4, archive b86eef9563ae0c689cb534e8c2674b0d131ffb56, encounters 77419bba3903422a5954c005a08e1c93217a9bf7, suspicion 6beedf0e88df98bedb7a0ed868adb603fb6314c6. Native panel fixture was run on 2fb4a100a75f754b1cf1cea74b601e83d9816371; later parallel UI changes and the full FACEIT profile route are not covered by that fixture. Archive and integration tests committed; full current source, actual stable export, real disk saves and comparable in-game captures remain unverified. Direct GitHub clone blocked by DNS. No GitHub Actions dispatch, career/world simulation or balance changes.

Stage 7 remains IN PROGRESS.

## Account-control suspicion: communication and social encounters (9aa2960)

Actual reciprocal FACEIT messages receive a frozen account pair; communication evidence comes from read ordinary messages with a paired reply. Delayed responses must match the original account pair; NPC observation occurs at delivery, player observation when the conversation is opened. Legacy unstamped messages, LINK person-only identities, recall/actions and unread messages are not evidence. The bounded sample store retains numerical text features, not another copy of text. Three distinct earlier days in a comparable topic and language establish a baseline; noisy samples remain unknown. Text style is a weak clue, never identification.

The parallel encounter memory integration is preserved. One match cannot vote twice under different event prefixes; one day/channel supplies at most one observation and contradictory evidence remains inconclusive. Autonomous rumors may travel during already scheduled social visits between mutually trusted NPC friends as well as completed team sessions. No extra visits, simulation RNG, relationship changes, global broadcasts or automatic sanctions. Existing 14-day per-speaker cooldown and deterministic willingness gate remain.

Static review only. A 22-check isolated fixture is authored, not run; full game/save/runtime/visual regression remains open. Actual NPC-to-NPC free-text dialogue and other platform attribution still depend on their production event sources. No stage-completion claim or change to economic/match/reputation balance.

## 7B.2b — acknowledged disclosures and actual communication exposure (2026-12-11)

- Shared `identity_disclosure_history.gd` extracts only valid acknowledged selective LINK disclosures from the existing observer's knowledge. LINK's historical reader delegates to the same projection. FACEIT displays the historical dates and, when comparing two encountered account UIDs, whether one person previously disclosed both. No subject IDs, current owner lookup, new permission, inferred link, new saved registry or gameplay effect. Future, malformed, non-disclosure and legacy unverified rows are excluded. Transfers/revocation do not convert historical knowledge into current ownership.
- The existing merged suspicion dossier is the sole behavior summary/timeline in the recognition panel; the duplicate summary is replaced with the separate existing private-contact action. Local acknowledged disclosure or behavioral observations can open recognition on a FACEIT profile without extending the active account's friendship, contact or report permissions. RU/EN labels distinguish behavioral suspicion, rumor and historical disclosure.
- New human complaints no longer copy the legacy `revealed` guess into their verified-evidence flag. Existing historical complaints are not rewritten. Existing independent-reporter/day requirements, adjudication, sanction/refund rules and RNG are unchanged; historical disclosure is not proof of smurfing.
- Communication reads now receive exact visible incoming serials and both raw thread/feed mirrors. Conflicting copies of either question or response are ignored; receipt-only metadata differences are harmless. Replies require matching frozen stamps and cannot be recalled/actions. Legacy watermark updates remain compatible but cannot create new communication observations. Processing is chronological and replay-safe. No thresholds, text templates or new simulation loops changed.

### Targeted validation

Godot 4.7.2.stable.official.ed1daf0bf, local isolated project. Disclosure projection: 21 checks, zero failures; exact new helper blob d77c263ca2a74035f607de5b6e952c3743e5cff4 and test 07d8b97bab685a068f19e0e324589311524be602, exact Knowledge 6cbb1d26ee906c1298fa039e89a1b75db6fb7cb5, dependency fixture containing the actual UID/name functions (unrelated LINK cosmetic code omitted). Communication visibility: 14 checks, zero failures; exact changed module 0e2992ee758c4643727a8c9ada17e630f92ad7fa and test 922681f5f397217326028b1b1233197c489a7b14, previous isolated suspicion/session dependencies (not a full current-checkout regression). Cases cover observer parity/isolation, transfer-safe historical interpretation, malformed/future disclosure rows, JSON replay, exact visibility selection, mirrored duplicates/conflicts and missing/mismatched/recalled response stamps. Production UI, disclosure acknowledgement and moderation/read-hook edits statically inspected only.

Stage 7 remains IN PROGRESS until full current-source compile, actual profile/visibility layout in game, real SaveManager disk round trip, production disclosure/revocation/transfer and NPC social event lifecycle, legacy investigation backend audit and long-career overhead validation. No CI dispatched or world simulation performed. No earlier stage marked complete.

## Account-control suspicion — final hardening pass (9fbd522)

The requested behavior-detection scope is implemented in the source: settled personal encounter evidence (play style/performance and resolved teammate responses), reciprocal FACEIT message samples, separate support/counter-evidence/uncertainty, private contact inquiries and rare autonomous trusted-visit/team-session rumors. The behavior dossier is the single UI projection; source identities and hidden account ownership are not disclosed. No automatic accusation, ownership confirmation or sanction follows from suspicion.

Read-time hardening: validate the actual signed-in account UID against both frozen message stamps and the contact's physical operator slot; reject future/expired messages, mismatched stamps, recalled/action responses and conflicting mirrors. Player observations are dated by the actual visible read, not the original send/reply date; opening an inbox cannot recreate the NPC's earlier delivery knowledge. Existing exact-visible mirror validation and read receipt behavior are preserved. Canonical event deduplication retains conflicting evidence and avoids consuming history with equivalent prefixes. Autonomous rumor cooldowns fail closed on malformed/read-only state and are suppressed during prehistory. No extra simulation loop, random draws, economic or sanctions changes.

The 35-check communication fixture and 14-check visibility fixture were updated for this contract; these new revisions were not executed, per the user's no-test/no-simulation instruction. Earlier isolated passing results above apply only to their recorded blobs. The requested development increment is handed off without claiming a verified build or closing the full stage 7 gate. Runtime/SaveManager/visual and long-career regression remain deferred; no invented NPC text or new separate chat simulation is added.

## Local verification requested by the owner (2026-12-11)

Snapshot checked: `33e65be97a7ff18f723ad921f83041650ecc8533`. After the run, all eleven fixture files and tested stage-7 implementation blobs were unchanged at main `feedf2ffbe25a3345ae21e6210d21890fb45d244`. Godot 4.7.2.stable.official.ed1daf0bf, Linux, isolated local project.

| Suite | Checks | Failures |
|---|---:|---:|
| identity_recognition_test | 28 | 0 |
| identity_disclosure_history_test | 21 | 0 |
| identity_communication_visibility_test | 14 | 0 |
| identity_communication_test | 35 | 0 |
| identity_encounters_test | 18 | 0 |
| identity_encounter_memory_test | 43 | 0 |
| identity_encounter_archive_test | 10 | 0 |
| identity_encounter_integration_test | 32 | 0 |
| identity_recognition_ui_test | 16 | 0 |
| identity_boost_evidence_test | 23 | 0 |
| identity_encounter_refs_test | 16 | 0 |
| **Total** | **256** | **0** |

All eleven processes exited 0. Exact tested core blobs: recognition 72a1fd2779073cb0cc8229faaaa0b4411c9e199d, disclosure history d77c263ca2a74035f607de5b6e952c3743e5cff4, suspicion 1734e759bfdfb9af8a2b192935ebceca2f603851, communication 79270970af5889dfec4fb34581b2edf25e67ebc1, encounters 68f56be1d65d2c7387de01bf33d0f3f1cfa146ee, memory 4d785bc1293a35e5679ee4fad9ef916941ef15eb, refs 2d723ca01297c85c0ef28b08cc42e5d676bafb15, archive 0954a33458fd530668ee7e511dcd80785c9add0d, boost dossier f037e521af69c2c896ac8db4df61593d426dd3a3, UI be913d4f2ece9dafbe0b527fbd914aa24443e537. Existing isolated dependency copies (including match-session capture and LINK identity helpers) are not a full exact main checkout; the session dependency changed in parallel. UI fixtures instantiate actual controls with a fake host, not the current full game. Archive fixtures and JSON round trips are not SaveManager disk integration.

Reference-window benchmark: 62,382 us old versus 16,851 us optimized, median of seven repeats over 1,300 synthetic observer windows (3.70x for this operation only); 5,000 seeded equivalence cases passed. No claim about overall world speed.

Existing Identity lifecycle validation run [48775533203](https://github.com/mirsh1b/From-FACEIT-to-Legend/actions/runs/48775533203) failed on older revision ed6b869b09417a0ffe01ed93c8f5a1f9d247c5e3 at identity_match_session_test (37/38, save roundtrip), before reaching recognition. Current test now compares numeric JSON values across integral/float types, but a full current-session regression has not been run here. Successful Windows export alone is not evidence that the identity suite passed. Previous failure not claimed fixed by this pass.

Stage 7 targeted regression is green. Full current-project compile, real SaveManager disk checkpoint/reload, production transaction/revocation/social lifecycle, live graphical verification and long-career overhead gates remain open. Direct git checkout blocked by DNS; no full current Linux source package available in this pass. No code, balance or sanction changes; no world/calendar simulation or GitHub Actions dispatch; no user save modified. Stage remains IN PROGRESS.

## Settlement and profile CPU optimization (2026-12-11)

- Reuse the validated scoreboard and frozen participant stamps within one completed ranked match. Decode each overlapping historical card at most once in the same settlement. Observer-specific copies exclude the observer and opponent team responses; the private operator lookup never reaches profile rendering. No persistent or cross-career cache.
- Do not invoke full identity settlement validation while any of the ten actual Elo records is missing a required field. The original complete numerical, UID, score and operator checks remain authoritative, including replay and malformed data behavior.
- Reuse the authorized ordered recent views when opening FACEIT recognition and checking previous encounters. The existing twenty-match window, historical retention, chronological order and candidate comparison remain unchanged.
- Historical suspicion reconstruction rejects only records whose frozen stamps do not contain the requested account, then applies the same full observer/team/date validation. The dossier uses its existing validated views rather than decoding the same board twice.
- No changes to NPC population, RNG, calendar, match engine, balance, memory windows, storage format, sanctions or private information permissions.

Static source review only. A complete current-card decode formerly occurred once for initial authentication, up to ten times for familiarity and another ten times when dialogue existed; the new path prepares it once per complete settlement. This is a count of redundant decode operations, not a measured runtime improvement. Added `tests/identity_encounter_cache_test.gd` for detached projections, both teams' dialogue privacy, malformed/foreign/future data, cache locality and identical history window/order. New fixture and prior regression suites are not executed in this pass; no CI or career simulation dispatched. Existing 256/256 verification applies to its recorded pre-optimization revision, not this change. Full-game performance and release gates remain open.
