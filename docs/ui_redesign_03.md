# ESPORTS CAREER SIMULATOR UI update 03 — approved concepts 09–12, 26–27, 30, 32

2026-12-11. The owner set these designs to highest priority. Changes are based on current main, retaining the native platform navigation and existing state/callbacks. The seven reapproved service designs (15, 17, 18, 20, 21, 22, 23) were already integrated in c1a1e774 and a2b07d9f; their UI blobs were present at the start of this pass. They are not duplicated.

- Training: true daily practice load, learning efficiency, duration and energy cost; responsive 2/3-column discipline cards with existing artwork and OVR/XP forecasts; compact layouts keep the existing subpages. Existing eligibility, activity timing, experience, recovery and analysis focus callbacks remain.
- Calendar: larger month/selected-date hierarchy, distinguishable date tiles, plan empty state, agenda typography and wider split breakpoint. Actual plans, dates, selection callbacks, busy/disabled gates and fixtures remain.
- Awards: annual leader/eligibility and Hall of Fame totals from saved data; retain rankings, honors, hall and personal archive tabs.
- About: career-path tiles, offline/local-save information and actual build diagnostic.
- FACEIT accounts: highest-Elo account first, adaptive wrapping, native orange sign-in styling and responsive registration. Existing account keys, local PIN, fees, restrictions, sign-in and deletion callbacks retained.
- FACEIT match history: archive-scoped match count and win rate, current Elo distinctly labeled; row hierarchy, actual signed Elo delta colors, empty-state matchmaking shortcut. Retain archive parser, paging and exact match-entry bindings. No new account or private owner resolution.
- FACEIT friends: local selected-tab styling, heading and clearer native contact list selection; preserve filtering, requests, presence, identity checks and communication callbacks.
- FACEIT season: desktop split, actual time remaining, progress from configured season days, explicit eligibility empty state; retain rank and award logic, archive, pagination and account-specific results.

## Verification boundary
Original approved mockups reviewed. Static source review only; no automated tests, simulation, export, workflow dispatch or graphical run performed in this pass. No verified current-game before/after screenshots. Full runtime and visual validation, 75% scale, narrow viewports, real nonempty data and current-main build remain pending. A commit is not a stable release. Do not treat this record as evidence that all screens are bug-free.
