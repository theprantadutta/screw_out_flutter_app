# Screw Out roadmap (from 2026-10-31)

Android payments are not live yet (iOS payments are). Until they are, work
on things that need no Play billing. Every item must look right on phones
**and** tablets (Android Tab A9 here, iPad on the Mac): check the tablet
before calling anything done. iOS-only checks are collected in
[MACOS_NOTES.md](MACOS_NOTES.md).

Status: `[ ]` todo · `[~]` in progress · `[x]` done (commit noted).

## Why these items

Live data on 2026-10-31 (58 accounts, 115 sessions, 32 push tokens):
no crashes; the server notification log was **empty** (no push ever sent);
sheets 8 and 12 are early difficulty spikes (sheet 12: 25 tray-full moments,
12 restarts, 1 of 2 players through); the golden tests fail on whichever
machine did not record them.

## 1. Notifications that actually reach players

- [x] **App:** always schedule the on-device 19:00 daily reminder (dc0be64). It was
      skipped whenever the app had an API session (anyone who allowed
      notifications), on the assumption the server would send it; the server
      never did, so nobody got a reminder.
- [x] **API:** retire the server `daily-sheet-reminder` job (api e03beca) (the device owns
      that reminder now, so nobody gets two). Keep the server-only pushes:
      streak-at-risk (21:30), win-back (idle 7 to 90 days), Pro coins.
- [ ] **Ops (owner, on the server):** in the production `.env`, delete
      `HANGFIRE_SERVER_ENABLED` (or set it to `true`) and set
      `HANGFIRE_REDIS_PREFIX=screw_out_hangfire:`, then restart the API. Without
      this no background job runs: no pushes, no subscription expiry, no Pro
      monthly coins. Verify on the dashboard's System sheet (A-09).
- iOS: see MACOS_NOTES (permission prompt, APNs key in Firebase, local
  notification while foregrounded).

## 2. Ease the chapter-1 spikes (sheets 8 and 12)

- [x] Make sheets 8 and 12 gentler (4109767: sheet 12 random-win 3.8% to 77%, sheet 8 40% to 68%; old saves on those sheets restart fresh) (the campaign should feel easy), keep
      every sheet solver-valid (`dart run tool/validate_levels.dart`).

## 3. Golden tests that pass on every machine

- [x] Compare goldens with a small tolerance (5% off the Mac, strict on the Mac; test/flutter_test_config.dart) so the Mac (reference) and
      Windows renders both pass; real layout changes still fail.

## 4. Share your daily result

- [x] (c67510a) "Share" on the daily result card and on the Daily screen once done:
      `Screw Out · D-289 · 11 moves ◆` plus the store link. Uses the system
      share sheet (`share_plus`). **iPad needs a popover anchor**
      (`sharePositionOrigin`) or it crashes: see MACOS_NOTES.

## 5. Streak rewards

- [x] (0bfee33) Coins when today's daily extends a streak to 3, 7 or 14 days (then
      every 7 days). Shown on the daily result card. Coins only, no real
      money. Awarded once per milestone day (idempotent ledger key), so a
      second device pulling the same daily never pays twice.

## 6. Weekly leaderboard

- [x] (api f6a892d) **API:** new board `weekly`: sheets first cleared since Monday 00:00
      UTC (replays don't count).
- [x] (c77927b) **App:** a WEEK tab next to SHEETS / DAILY / STREAK, so new players
      have a board they can top. Check the four tabs fit a 360 dp phone.

## 7. Workshop record (milestones)

- [x] (a9d1470) A "Workshop record" page with badges earned from progress already on
      the device (chapters finished, sheets cleared, ◆ count, best streak,
      dailies played), plus a toast the moment one is earned. Entry from the
      campaign screen. No server needed (all derived from synced data).

## 8. More sheets

- [x] Chapters 6 to 8 (sheets 101 to 160), bundled and offline: Clockwork
      (round plates), Mirror Works (symmetric sheets), Grand Assembly (the
      biggest). Longer rather than meaner; screws sit at least 36 units apart so
      every visible head can be tapped cleanly on a 360 dp phone.
- [x] DWG 004 and 005: the covered screw now peeks out from under its plate,
      so it is clear why the plate below does not fall.
- [x] API: `LevelPackRules.BundledChapters` 5 to 8, before any chapter 9 pack.
- [x] Store listing files say 160 sheets in 8 chapters (upload with the release).

## 9. A clearer daily sheet

- [x] Home shows today's sheet by title with the date, the streak or the
      reward (a full row on tall screens, a wider button on short ones).
- [x] After a new campaign sheet, from sheet 10 on, the result card points at
      today's daily once a day. Never a popup, never during play.

## 10. Weekly leagues, archive, streak saver, weekend job, Pro screen

- [x] Weekly leagues (app and API).
- [x] Past sheets: a month calendar of old dailies. Last 7 days free, the rest
      with Pro. 10 coins each, never counts for streaks or the daily board.
- [x] Streak saver: covers one missed day, offered the day after, from a
      3-day streak up. 100 coins; Pro gets one free a month.
- [x] Weekend job: five bigger sheets, Friday to Sunday, same for everyone.
      20 coins each plus 150 for all five. Earns the Graphite Pencil theme
      (1 weekend) and Brass Works (4 weekends); neither is sold.
- [x] Pro screen (`/pro`), opened only by the player: from Settings and the
      archive.
- [x] Home's leaderboard button shows a yellow mark while a league result waits.
- [x] Test robots no longer create guest accounts.
- [x] Starter pack: $1.99 once, 1,500 coins + Warm Copper, from 10 sheets, on
      the Themes screen. Live on Play; App Store Connect still to do (Mac).

Archive clears, saved days and weekend sheets sync as `unlocked_items`
(`daily_archive`, `streak_saver`, `weekend_sheet`), so they needed no new tables.

## Later

- Sheet timer: an idle app left open on a sheet keeps counting (a tablet on
  the charger showed 137 minutes on the tutorial). Consider pausing after
  ~2 minutes without a tap, or starting the clock at the first move.
- Accessibility pass (screen-reader labels on screws and plates, contrast).
- Crash reporting (Firebase Crashlytics) now that both stores are live.
- Update the six plugins behind the "Kotlin Gradle Plugin" build warning
  when they publish Built-in Kotlin support.
- Android monetization once Play billing is live (products already exist).
