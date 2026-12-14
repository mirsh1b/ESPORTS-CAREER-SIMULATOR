# Account access and release channels

The Windows launcher is a standalone EXE: accounts are provisioned in the embedded GDScript resources. No launcher-accounts.dat is needed, created or read. Any previously distributed .dat file is ignored. Passwords are verified with PBKDF2-HMAC-SHA256, 600,000 iterations, independent 32-byte salts, and constant-time digest comparison. The input field is masked by default, verification runs off the UI thread, and rejected attempts have bounded local delays. Passwords are not stored in plaintext. The optional remembered login uses Windows DPAPI CurrentUser protection.

The embedded verifiers implement a convenience access gate, **not server-backed authorization or DRM**. The repository and binary releases are public, and the embedded verifiers can be extracted and attacked offline. Six-digit passwords are weak. Genuine access control needs a private origin, server-side password verification and authorization of every download (including manifest and range requests), short-lived tokens and signed manifests. Never store plaintext passwords in source control. Changing a built-in password requires a new launcher release.

- demon2 uses the existing latest published, smoke-tested main release; it preserves the prior installation and state.
- Since 2026-12-14, artem666 and soul both follow the shared published Windows Stable automatically. No separate promotion is required. Neither profile accepts a local pin or rollback.
- The artem666 install directory is "From FACEIT to Legend - artem666" beside the launcher, and its settings, news and backups are under user://accounts/artem666. The pending patch cannot continue against a different approved release. Account switching is disabled during game launch, play or an active operation; it clears the remembered login before restarting the launcher.
- Game save directories themselves are unchanged: the already published older executable cannot be retroactively modified. On the same Windows account do not load a newer career in an older game; use separate Windows profiles or separate backups. The updater continues its existing pre-update backup behavior.
- The launcher self-update still uses the shared launcher executable, independent of the selected account. Boot confirmation does not grant game access.

No test or simulation was initiated by this change. Editor-only existing fixtures retain their editor entry path. The existing Windows startup integration uses a separate short-lived artifact with a synthetic embedded verifier. The published executable is still the production export and is used by the existing boot and self-update smoke checks. No external credential override is allowed.

The sign-in screen lists available versions from the shared read-only release resolver. Clicking a row fills only the login and clears a previous password when switching. The refresh button requests metadata before sign-in, never game payloads or installation state.

Launcher v1 - Final Beta: the launcher starts its own mandatory update check immediately before authentication and every 5 seconds; no game payloads are downloaded until sign-in. The login footer shows product version, monotonic build number and updater state. The old nr-launcher-v1 pointer and CI build-number comparison are unchanged. During an active game, only launcher metadata is checked; replacement waits for a safe point. A transfer failure backs off for five minutes while polling continues; a build that fails the rollback handshake is not automatically retried until a newer build is published. The existing verified EXE replacement helper is reused.

The signed-in Accounts tab shows account logins and their available game versions. It refreshes on open, every 5 seconds while visible, and on demand. The sign-in screen and this tab share the same read-only channel metadata resolver. An unavailable or malformed release is shown as unavailable; no game downloads, account switching or installation state changes are triggered by this view.

## Shared Windows Stable

The launcher reads the public release once for all rows, with a five-second timer and backoff on failure. Automatic profiles require a validated Windows Stable manifest with a positive Stable number. A stale redirect cannot downgrade an installed Stable. During activation the launcher checks the current release again, including its commit, file metadata and Stable number.

The old file launcher/channels/artem666.json remains for compatibility with older launcher builds only. The new launcher ignores it and its cached revision. An older client first takes the ordinary shared launcher self-update; updating the JSON pointer is not part of game releases. An obsolete pending patch is deselected once the newer Stable is confirmed; downloaded files are not erased.

Final Beta adds the manual launcher update button before login, a visible version/build/status footer and a self-update handoff that restores window geometry and the selected login only. The self-update job contains no password or authenticated session; the optional Windows-protected remembered login is stored independently. Windows still must terminate the original process before replacing its executable, so a short automatic window transition is possible. The new login UI is drawn before boot confirmation. Manual checking can retry a backed-off or previously rolled-back build; automatic rollback protection remains enabled.

## Remembered account

The Windows sign-in form includes a default-on `Запомнить вход` checkbox. After successful authentication the launcher saves the last username and, when selected, the actual password encrypted using Windows DPAPI CurrentUser in a separate user-data file. The password is sent to the local PowerShell DPAPI helper only over redirected stdin (base64 is transport encoding, not encryption), never in command-line arguments, logs or plaintext files. The helper is time-bounded and runs on the authentication worker. On subsequent startup (including self-update) it decrypts the saved credential and verifies it against the current embedded password verifier before enabling game operations. Invalid credentials or unavailable DPAPI fall back to normal sign-in; non-Windows environments remember only the username. Clearing the checkbox retains only the last username after successful sign-in; Switch Account deletes the saved entry before restarting. No external credential file is required. This is a local convenience feature, not server authentication; another process running as the same Windows user can access that user's DPAPI-protected data. Do not enable remembered login on a shared Windows profile.

## Faster release discovery

The five-second background check cache-busts the mutable MAIN release redirect and launcher self-update pointer. An independent GitHub releases/latest API lookup on startup, at most every 180 seconds automatically and with a 20-second manual minimum, resolves an exact immutable release tag. Manual requests share any in-flight lookup. Actual detection depends on network and cache propagation, not push delivery.

The launcher home version card shows availability for artem666 and soul from the same Stable manifest, not the version installed on a remote machine. An unavailable or malformed Windows Stable is shown as unconfirmed.
