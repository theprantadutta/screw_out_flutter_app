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

## 11. After the 1.6.0 release

Live on Google Play since 2026-12-22 (16 / 1.6.0, new listing graphics, and
listing text in 15 languages).

- [x] API and dashboard deployed, database migrated (2026-12-22).
- [x] New GA4 fields registered (`docs/ANALYTICS_EVENTS.md`).
- [x] Nothing to set on Dashboard > App releases for Android: update prompts
      come from Google Play, and Android ignores "latest version" there. Leave
      the minimum version alone: it blocks players from opening the game.
- [x] Check-in on 2026-12-25 (numbers are in the private API repo,
      `docs/CHECKINS.md`). Work on next: the store page and day-1 return.
- [ ] Leave the store listing alone until about 2027-01-08, then compare it
      with that check-in.
- [ ] Play a weekend job on a real phone (opens Friday). Not yet played on a
      device, only in tests.
- [ ] Buy the Starter Pack once with a Play licence tester: 1,500 coins and
      Warm Copper must arrive, and the offer must disappear.
- [ ] After the first full week, check the league: groups close, results show
      and the prize coins arrive.
- [ ] Play a few sheets of chapters 6 to 8 on a phone and a tablet.
- [ ] Have native speakers read the new texts (translations were not checked
      by one).
- [ ] iOS: `docs/MACOS_NOTES.md`, "Start here", including the App Store
      Starter Pack.
- [ ] A week or two after release: compare `install_source` = `play` players
      before and after in GA4 (day-1 return, daily sheet, league, Pro screen
      views).

## 12. Next-day return (1.7.0)

Why: almost nobody comes back the next day, most new players stop before
sheet 6, and few were ever asked about reminders (the question waited for a
menu screen). Numbers: private API repo, `docs/CHECKINS.md`.

- [x] Reminder offer on the result card after sheet 3, as a quiet row. It
      replaces the soft-ask sheet, which stays as the fallback; nobody gets both.
- [x] Welcome gift: 50 coins, promised on that row on day one, collected once
      from Home on any of the next 7 days. Syncs as the unlocked item
      `welcome_gift`, so an account is paid once.
- [x] First-week reminders: one about 24 hours after the last visit, naming the
      next sheet and the gift. The 19:00 daily reminder waits until the player
      has opened a daily (first week only).
- [x] Daily invite from sheet 8 instead of 10. Not 5: tapping at random clears
      a typical daily about 8% of the time, against 68 to 100% for sheets 5 to 10.
- [x] Fixed on the way: "Don't allow" used to bring the Android question
      straight back, because two plugins each asked. Only Firebase asks now.
- [x] Checked 2026-12-25 on a phone (Galaxy A24) and a tablet (Tab A9).
- [ ] After release: GA4 `notification_permission` (placement `result_card`),
      `welcome_gift` promised to claimed, `push_opened` with
      `comeback_reminder`, `daily_entry` shown to opened.
- [ ] Review after 30 new store installs. A hint, not proof.

## Later

- Sheet timer: an idle app left open on a sheet keeps counting (a tablet on
  the charger showed 137 minutes on the tutorial). Consider pausing after
  ~2 minutes without a tap, or starting the clock at the first move.
- Accessibility pass (screen-reader labels on screws and plates, contrast).
- Update the six plugins behind the "Kotlin Gradle Plugin" build warning
  when they publish Built-in Kotlin support.
- Android monetization once Play billing is live (products already exist).
