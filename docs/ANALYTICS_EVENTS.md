# Analytics events (Firebase Analytics / GA4)

Every event the app sends to Firebase Analytics, what each param means and
when it fires, the user properties, and the GA4 custom definitions to
register. Modelled on Snake Classic's retention analytics.

## How events are sent

- Everything goes through `AnalyticsPort.track(name, params)`
  (`lib/services/ports.dart`), fanned out by `AnalyticsFacade`
  (`lib/services/analytics/analytics.dart`) to Firebase (release builds),
  the console (debug builds) and backend telemetry (`TelemetryRecorder`).
- New events go through the typed wrappers in
  `lib/services/analytics/retention_events.dart` (`RetentionEvents`), one
  method per event, so a call site can't misspell a name or a param. Add
  new events there, and list them here.
- Firebase Test Lab / Play pre-launch robots, monkey tests and devices in
  Test Harness Mode never reach Firebase (`TestLabDetector`,
  `platformAnalyticsClients`). Anything less certain is only tagged, with
  the `install_source` user property (`InstallSource`): real people
  sideload, so it must never switch anything off.
- Booleans reach GA4 as `1` / `0`. Nothing personal is ever sent (no
  emails, names, account or install ids).
- GA4 limits, checked in debug builds and by
  `test/services/retention_analytics_test.dart`: event names up to 40
  characters, up to 25 params, string values up to 100 characters, no
  reserved names (`app_update`, `first_open`, `screen_view`,
  `notification_open`, ...) and no `firebase_` / `google_` / `ga_`
  prefixes. User property names up to 24 characters, values up to 36.
- Backend telemetry reads `level_id`, `daily`, `moves`, `time_ms` and
  `resumed` from the level events. Those params are kept as they were.

Device-only state behind the retention params (lifetime sheet count,
onboarding, install week, the sheet open right now) lives in
`PlayerJourney` (`lib/services/analytics/player_journey.dart`,
SharedPreferences keys `ga_*`). On the first launch with this build, an
existing install's count starts at its number of cleared sheets, so a
long-time player's next sheet is not reported as their first.

## Level lifecycle

A "sheet visit" starts when a sheet is on screen (fresh start, replay after
a clear, or a resumed position) and ends in exactly one `level_completed`
or `level_abandoned`. So **`level_started` = `level_completed` +
`level_abandoned`**; a funnel built on them adds up. An in-place restart is
part of the same visit (it logs `level_restarted` and counts in
`restarts`), so it does not end the visit.

Shared params:

| Param | Type | Meaning |
|---|---|---|
| `level_id` | int | Campaign sheet id, or the date `yyyymmdd` for a daily sheet |
| `chapter` | int | Chapter of the sheet |
| `is_daily` | 0/1 | Daily sheet |
| `sheet_number` | int | Lifetime count of sheets started on this install, 1 = the first ever. A resumed visit keeps the number its sheet started with |
| `onboarding` | 0/1 | One of the player's first 3 sheets (`sheet_number` 1 to 3) |
| `moves` | int | Screws taken so far (current board, after undos and restarts) |
| `duration_seconds` | int | Play time on the sheet, pauses excluded, including time before a resume |
| `hints_used` | int | Hints used on the sheet |
| `undos` | int | Undos on the sheet |
| `restarts` | int | In-place restarts on the sheet |

| Event | When | Params |
|---|---|---|
| `level_started` | A sheet visit starts (`GameCubit` constructor) | `level_id`, `resumed` (0/1), `chapter`, `is_daily`, `sheet_number`, `onboarding`, `moves`, `duration_seconds` |
| `level_completed` | The sheet is cleared, once per visit | `level_id`, `daily` (0/1, original), `moves`, `time_ms` (original), `mastered` (0/1, no hint / restart / rescue), `chapter`, `is_daily`, `sheet_number`, `onboarding`, `duration_seconds`, `hints_used`, `undos`, `restarts`, `used_rescue` (0/1), `resumed` (0/1) |
| `level_abandoned` | The visit ends without a clear | `reason`, `level_id`, `chapter`, `is_daily`, `sheet_number`, `onboarding`, `moves`, `duration_seconds`, `hints_used`, `undos`, `restarts` |
| `first_input` | The first screw tap of each of the player's first 3 sheets (not for a resumed sheet that already has moves) | `level_id`, `sheet_number`, `seconds_since_start` (float, 1 decimal, since the sheet appeared, pauses excluded), `result` (`removed` / `blocked` / `tray_full`) |

`level_abandoned.reason`:
- `quit_to_menu`: the player left the sheet (back, exit, another route).
- `background_kill`: the app was killed (by the OS, swiped away, or a
  crash) while the sheet was open. Found at the next launch, from the
  open-sheet marker `PlayerJourney` keeps, so it arrives with that launch.
  `moves` and `duration_seconds` are as of the last time the app went to
  the background.

In-level events (unchanged, now through `RetentionEvents`). Their params:
`level_id`, `daily` (0/1), `moves`, plus:

| Event | When | Extra params |
|---|---|---|
| `level_restarted` | Restart button | |
| `stuck` | The tray filled with no way out | |
| `blocked_tap` | Tap on a screw under a panel | `screw` (screw id, e.g. `A-1`) |
| `undo_used` | Undo | |
| `hint_used` | A hint shown | `rewind` (moves undone first) |
| `rescue_used` | Extra tray slot | `via` (`pro` / `ad` / `coins`) |

## Tutorial

| Event | When | Params |
|---|---|---|
| `tutorial_started` | The first-sheet spotlight is shown | |
| `tutorial_completed` | The spotlight ends | `reason`: absent when the player made the first move, `skipped` (Skip tapped), `spotlight_unavailable` |

## Ads

| Event | When | Params |
|---|---|---|
| `interstitial_decision` | Once per level-complete card dismissed (Next / Replay), when the ad service is running | `outcome`, `level_id` |
| `ad_load_stats` | One per ad format per app session, sent when the app goes to the background (skipped while our own full-screen ad is what backgrounds it), then the counters reset. Never one event per failure | `format` (`interstitial` / `rewarded` / `app_open` / `banner`), `requests`, `filled`, `failed` (ints), `top_error_code` (int, the commonest load error code; absent with no failure) |
| `ad_impression` | A full-screen ad is shown | `format`, `placement` (rewarded), `level_id` (interstitial) |
| `rewarded_ad_started` / `rewarded_ad_completed` | A rewarded video was asked for / its reward earned | `placement` (`hint` / `rescue`) |
| `rewarded_ad_abandoned` | A rewarded video closed without the reward | `placement` |

`interstitial_decision.outcome` (`InterstitialOutcome` in
`lib/services/ads/ad_gate.dart`, the first rule that applies, in this
order): `ads_off` (Pro / Remove ads / no consent / SDK not ready, or Pro
arrived during the tap guard), `daily`, `too_few_clears` (one of the first
15 sheets or fewer than 15 clears), `first_session`, `cadence` (fewer than
6 completions since the last one), `gap` (6 min since the last
interstitial or 3 min since any full-screen ad), `not_loaded` (every rule
allowed it but no ad was ready), `shown`.

AdMob error codes in `top_error_code`: 0 internal, 1 invalid request,
2 network, 3 no fill.

## Notifications

| Event | When | Params |
|---|---|---|
| `notification_permission` | Each step of the soft-ask and OS prompt | `stage` (`soft_shown` / `soft_accepted` / `soft_declined` / `os_granted` / `os_denied`), `placement` (`result_card`: the welcome gift row after sheet 3, from 1.7.0; `third_clear`: the soft-ask sheet, now the fallback for players the card did not ask). On the card there is no `soft_declined`: ignoring the row sends nothing. Dismissing the soft-ask counts as `soft_declined` |
| `push_opened` | A notification was tapped | `push_type`, `cold_start` (0/1, the tap launched the app), `age_minutes` (int, since it was sent or scheduled to fire; absent when unknown) |

`push_type` is the payload's `type`: local `daily_reminder` and
`comeback_reminder`; server `daily_reminder`, `streak_at_risk`,
`win_back`, `pro_coins`, `subscription_payment_issue`; `unknown` without a
type. Local reminders carry `fire_at` (epoch ms) in their payload, and FCM
messages shown while the app is open carry `sent_ms`, so their age is
known. GA's automatic `notification_open` has no type.

## Economy and habit

| Event | When | Params |
|---|---|---|
| `theme_bought_with_coins` | A theme bought with coins in the Themes screen | `theme_id`, `price` (coins) |
| `streak_broken` | A daily sheet is cleared after one or more missed days (the break is only knowable then) | `previous_streak` (days in the streak that ended) |
| `welcome_gift` | The first-week gift, 50 coins (from 1.7.0): promised on the result card on day one, collected once from Home on day 2 to 8 | `stage` (`promised` / `claimed`) |
| `daily_entry` | The daily sheet's entry points: the row on the result card (`shown` at most once a day, `opened` when tapped) and the Home entry (`opened`) | `stage` (`shown` / `opened`), `placement` (`result_card` / `home`), `streak` (current streak in days, 0 = none) |
| `purchase_started` | The store sheet opens for a product | `product_id`, `product_type` |
| `purchase_completed` | A verified purchase (coin pack, theme pack, Pro) | `product_id`, `product_type` |
| `remove_ads_purchase` | A verified Remove ads purchase | `product_id`, `product_type` |

A daily sheet completed is `level_completed` with `is_daily` = 1.

## Weekly league

| Event | When | Params |
|---|---|---|
| `league_viewed` | The league screen loaded, once per visit | `status` (`active` / `notJoined` / `settling` / `signedOut` / `offline` / `unsupported`), `tier` (1 to 5), `rank`, `group_size` (only when known) |
| `league_result_shown` | A finished week's result sheet opens (again if it was closed without collecting) | `outcome` (`promoted` / `stayed` / `relegated`), `tier` (after the week), `rank`, `group_size`, `prize_coins` (0 = no prize) |
| `league_result_collected` | The result was collected | `outcome`, `prize_coins` (what the server paid; 0 when another device collected first) |

## App updates

The update prompts on Home (`lib/services/update/`, see `UpdatePrompts`).
Never named `app_update`: Firebase reserves that name and drops the event
silently.

| Event | When | Params |
|---|---|---|
| `play_update` | Android: each step of the Play in-app update and of the dashboard's minimum supported version | `stage`, `result` (only some stages) |
| `ios_update` | iOS: each step of the dashboard's update notice and blocking sheet | `stage` |

`play_update.stage` (`PlayUpdateStage`):
- `offered`: our "Update now / Later" sheet is on screen (routine release).
- `accepted`: "Update now" on it (Play's blocking flow starts).
- `snoozed`: "Later", the scrim or back on it (asked again after 24 h).
- `urgent`: a release published with update priority 4 or 5 ran Play's
  blocking flow without asking (ignores the snooze).
- `flexible_fallback`: Play would only run the background download.
- `immediate_result`: Play's blocking screen returned. `result`:
  `success` / `userDeniedUpdate` (backed out, snoozed like Later) /
  `inAppUpdateFailed` / `error`.
- `auto_completed`: a finished background download was installed on Home
  at launch. `result`: `home`.
- `required`: the dashboard's minimum supported version. `result`: `shown`
  (the blocking sheet is up), `play` (its button ran Play's blocking flow),
  `downloaded` (a waiting download installed), `unavailable` (Play can't
  run it, the store listing opened instead), `error`.

`ios_update.stage` (`IosUpdateStage`): `notice_shown`, `notice_snoozed`
("Later", the scrim or back; 24 h), `notice_store` (Update tapped, the App
Store opens), `required_shown` (the blocking sheet is up), `required_store`
(its button opened the App Store).

## User properties

| Property | Values | Set |
|---|---|---|
| `install_week` | ISO week of the install, e.g. `2026-W50` | Every launch, from the first value ever computed: the install date (`InstallIdentity`), or the first clear if older |
| `onboarding_done` | `0` / `1` | Every launch, and `1` as soon as the player's 3rd sheet ends (cleared or left) or a 4th starts |
| `notif_permission` | `granted` / `denied` (asked and not allowed) / `unknown` (not allowed, never asked) | When notifications initialise at launch, and after the soft-ask |
| `install_source` | Android `play` / `other_store` / `sideload`; iOS `app_store` / `testflight`; `unknown` | Every launch, before the app's first event. Also a Crashlytics custom key and a field of the telemetry batch. GA's automatic `first_open` is sent before it is set |

`install_source` notes: every Play track counts as `play`, internal testing
included. `sideload` is an APK opened by hand or `adb install`, so our own
builds land there. iOS Xcode and ad hoc builds are `unknown`, App Review is
`testflight`.

## GA4 custom definitions to register

GA4 Admin > Data display > Custom definitions. A param only shows in
reports once it is registered, and **only from the day it is registered**
(no backfill), so register these **before the release** that ships the
events. One definition covers a param name across every event that uses it
(for example `reason` covers both `level_abandoned` and
`tutorial_completed`). Params registered earlier can be skipped.

Event-scoped custom dimensions (dimension name: param):

- [x] `abandon_reason`: `reason`
- [x] `ad_outcome`: `outcome`
- [x] `ad_format`: `format`
- [x] `ad_top_error_code`: `top_error_code`
- [x] `funnel_stage`: `stage` (also covers `play_update` and `ios_update`)
- [x] `permission_placement`: `placement`
- [x] `push_type`: `push_type`
- [x] `push_cold_start`: `cold_start`
- [x] `first_input_result`: `result` (also covers `play_update`)
- [x] `sheet_number`: `sheet_number`
- [x] `onboarding_sheet`: `onboarding`
- [x] `is_daily`: `is_daily`
- [x] `level_id`: `level_id`
- [x] `chapter`: `chapter`
- [x] `resumed`: `resumed`
- [x] `used_rescue`: `used_rescue`
- [x] `mastered`: `mastered`
- [x] `theme_id`: `theme_id`
- [x] `rescue_via`: `via`
- [x] `product_id`: `product_id`
- [x] `product_type`: `product_type`
- [x] `special_sheet`: `special` (2026-12-22)
- [x] `pro_screen_source`: `source` (2026-12-22; Firebase's own install events
  also send `source`, so filter reports to the `pro_viewed` event)
- [x] `league_tier`: `tier` (2026-12-22)
- [x] `league_status`: `status` (2026-12-22)

Event-scoped custom metrics (metric name: param, unit):

- [x] `level_moves`: `moves` (standard)
- [x] `level_duration_seconds`: `duration_seconds` (seconds)
- [x] `level_time_ms`: `time_ms` (milliseconds)
- [x] `level_hints_used`: `hints_used` (standard)
- [x] `level_undos`: `undos` (standard)
- [x] `level_restarts`: `restarts` (standard)
- [x] `first_input_seconds`: `seconds_since_start` (seconds)
- [x] `ad_load_requests`: `requests` (standard)
- [x] `ad_load_filled`: `filled` (standard)
- [x] `ad_load_failed`: `failed` (standard)
- [x] `push_age_minutes`: `age_minutes` (minutes)
- [x] `theme_coin_price`: `price` (standard)
- [x] `previous_streak`: `previous_streak` (standard)

User-scoped custom dimensions:

- [x] `install_week`
- [x] `onboarding_done`
- [x] `notif_permission`
- [x] `install_source` (2026-12-22)

The update events (`play_update`, `ios_update`) need no new definitions:
their `stage` and `result` params are covered by `funnel_stage` and
`first_input_result` above.

All of these are registered (checked in GA4 on 2026-12-22; the ones without a
date were added 2026-12-11). Tick new ones here as they are added.

That is 25 event-scoped dimensions, 13 metrics and 4 user-scoped
dimensions, inside a standard property's limits (50 / 50 / 25).

## Archive, streak saver, weekend job, Pro screen (2026-12-22)

| Event | Params | When |
|---|---|---|
| `streak_saver` | `stage` (`offered`, `used`), `streak`, `via` (`coins`, `pro`) | The offer showed on the daily screen, or was taken |
| `daily_archive` | `stage` (`opened`, `locked_tap`) | Past sheets opened, or a Pro-only day tapped |
| `weekend_job` | `stage` (`opened`, `finished`), `sheets` | Weekend screen opened, or the fifth sheet cleared |
| `starter_pack_shown` | none | The starter pack offer was on the Themes screen (buying it is `purchase_completed` with product type `starter_pack`) |
| `pro_viewed` | `source` (`settings`, `archive`, `link`) | The Pro screen opened |

Level events carry `special` (`archive` or `weekend`) on these sheets. They
are left out of our own dashboard telemetry, whose ids mean campaign sheets.
In GA4: `special_sheet`, `rescue_via` (covers `via` here too) and
`pro_screen_source`.

## Useful reports

- Onboarding funnel: `level_started` with `sheet_number` 1, 2, 3, then
  `level_completed` / `level_abandoned` split by `sheet_number` and
  `reason`. `first_input.seconds_since_start` by `sheet_number` shows
  whether new players see what to tap.
- Frustration: `level_abandoned` by `level_id` with `moves`,
  `hints_used`, `restarts`; `stuck` and `blocked_tap` by `level_id`.
- Ads: `interstitial_decision` by `outcome`; fill rate per format =
  `filled` / `requests` from `ad_load_stats`.
- Retention cohorts: any report split by the `install_week` user property.
- Real players only: filter any report to `install_source` = `play`,
  `app_store` or `other_store`. In Crashlytics, filter by the
  `install_source` key.
- Updates: `play_update` by `stage` (offered vs accepted vs snoozed, and
  `immediate_result` by `result`); compare with the share of active users
  on the latest version (Play Console > Statistics > App version) before
  and after a release.
