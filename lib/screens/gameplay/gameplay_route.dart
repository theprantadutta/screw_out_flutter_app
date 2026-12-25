import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../game/domain/level.dart';
import '../../game/generator/daily.dart';
import '../../game/generator/weekend.dart';
import '../../l10n/app_localizations.dart';
import '../../presentation/bloc/game/game_cubit.dart';
import '../../presentation/bloc/game/game_host.dart';
import '../../presentation/bloc/premium/premium_cubit.dart';
import '../../presentation/bloc/progress/progress_cubit.dart';
import '../../presentation/bloc/settings/settings_cubit.dart';
import '../../router/routes.dart';
import '../../services/analytics/player_journey.dart';
import '../../services/analytics/retention_events.dart';
import '../../services/app_game_host.dart';
import '../../services/cosmetics.dart';
import '../../services/daily_archive.dart';
import '../../services/daily_invite.dart';
import '../../services/level_repository.dart';
import '../../services/ports.dart';
import '../../services/progress_service.dart';
import '../../services/review_service.dart';
import '../../services/share_result.dart';
import '../../services/welcome_gift.dart';
import '../../core/di/injection.dart';
import '../../widgets/bp/bp_daily_strip.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_screen.dart';
import 'gameplay_screen.dart';
import 'widgets/gift_promise.dart';
import 'widgets/tutorial_overlay.dart';

/// `/play/:level` and `/daily/play`. Loads the sheet, resumes a saved
/// position, and swaps to the next sheet *in place* (MOTION_SPEC §7: board
/// out 180 ms, new board in) - the page itself never re-transitions.
class GameplayRoute extends StatefulWidget {
  const GameplayRoute({super.key, this.levelId, this.daily = false, this.archiveDay, this.weekendSheet});

  final int? levelId;
  final bool daily;

  /// A past daily (yyyymmdd) from the archive.
  final int? archiveDay;

  /// Sheet number (1 to 5) of this weekend's job.
  final int? weekendSheet;

  SpecialSheet? get special => archiveDay != null
      ? SpecialSheet.archive
      : (weekendSheet != null ? SpecialSheet.weekend : null);

  @override
  State<GameplayRoute> createState() => _GameplayRouteState();
}

class _GameplayRouteState extends State<GameplayRoute> {
  Level? _level;
  GameCubit? _cubit;
  int _session = 0;
  bool _visible = true;
  bool _tutorial = false;
  StreamSubscription<GameSessionState>? _tutorialSub;
  StreamSubscription<GameSessionState>? _inviteSub;

  /// Streak to show on the daily row of the result card; null = no row.
  int? _inviteStreak;

  /// The welcome gift row of the result card; null = no row.
  Widget? _gift;

  @override
  void initState() {
    super.initState();
    _start(widget.levelId, resume: true);
  }

  @override
  void didUpdateWidget(GameplayRoute old) {
    super.didUpdateWidget(old);
    if (old.levelId != widget.levelId || old.daily != widget.daily) {
      unawaited(_transitionTo(widget.levelId));
    }
  }

  Future<void> _transitionTo(int? id) async {
    final reduced = context.read<SettingsCubit>().state.reducedMotion;
    setState(() => _visible = false);
    await Future<void>.delayed(reduced ? BpMotion.reduced : BpMotion.transitionOut);
    if (!mounted) return;
    await _start(id, resume: true);
    if (mounted) setState(() => _visible = true);
  }

  Level? _load(LevelRepository repo, int? id) {
    final now = DateTime.now();
    if (widget.daily) return repo.daily(now);
    if (widget.special == SpecialSheet.archive) {
      final day = DailyArchive.parseKey(widget.archiveDay);
      return day == null ? null : repo.daily(day);
    }
    if (widget.weekendSheet case final n?) {
      final friday = WeekendSheets.fridayOf(now);
      return friday == null ? null : repo.weekend(friday, n);
    }
    return id == null ? null : repo.level(id);
  }

  Future<void> _start(int? id, {required bool resume}) async {
    final repo = context.read<LevelRepository>();
    final progressService = context.read<ProgressService>();
    final settings = context.read<SettingsCubit>();
    final analytics = context.read<AnalyticsPort>();
    final host = AppGameHost(
      progress: progressService,
      progressCubit: context.read<ProgressCubit>(),
      premium: context.read<PremiumCubit>(),
      ads: context.read<AdsPort>(),
      analytics: analytics,
      review: getIt.isRegistered<ReviewService>() ? getIt<ReviewService>() : null,
    );
    // A replay keeps the open sheet: a weekend sheet stays the same past
    // Sunday midnight.
    final level = (widget.special == null ? null : _level) ?? _load(repo, id);
    if (level == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(AppRoutes.campaign);
      });
      return;
    }
    final saved = resume ? await progressService.savedGame(level.id) : null;
    if (!mounted) return;
    final old = _cubit;
    await _tutorialSub?.cancel();
    unawaited(_inviteSub?.cancel());
    final cubit = GameCubit(
      level: level,
      host: host,
      resume: saved,
      isDaily: widget.daily,
      special: widget.special,
      journey: getIt.isRegistered<PlayerJourney>() ? getIt<PlayerJourney>() : null,
    );
    final showTutorial = level.id == 1 && !widget.daily && !settings.state.tutorialDone && (saved == null || saved.state.moves == 0);
    if (showTutorial) {
      RetentionEvents.of(analytics).tutorialStarted();
      _tutorialSub = cubit.stream.listen((s) {
        if (s.moves > 0 && _tutorial) _endTutorial();
      });
    }
    if (!widget.daily && widget.special == null) {
      _inviteSub = cubit.stream.listen((s) {
        final result = s.result;
        final reward = s.reward;
        if (result == null || reward == null) return;
        unawaited(_inviteSub?.cancel());
        unawaited(_resultRow(cubit, result, reward));
      });
    }
    setState(() {
      _level = level;
      _cubit = cubit;
      _inviteStreak = null;
      _gift = null;
      _session++;
      _tutorial = showTutorial;
    });
    await old?.close();
  }

  /// At most one extra row on the result card.
  Future<void> _resultRow(GameCubit cubit, LevelResult result, LevelReward reward) async {
    if (!await _maybePromiseGift(cubit, result, reward) && mounted) await _maybeInviteToDaily(cubit, result, reward);
  }

  /// Day one: what waits tomorrow, with the reminder offer while the player
  /// can still be asked. Same timing rule as the daily row below.
  Future<bool> _maybePromiseGift(GameCubit cubit, LevelResult result, LevelReward reward) async {
    final events = RetentionEvents.of(context.read<AnalyticsPort>());
    final settings = context.read<SettingsCubit>();
    final progress = context.read<ProgressCubit>().state;
    if (!WelcomeGift.promiseOn(result: result, reward: reward, progress: progress, today: DateTime.now())) return false;
    if (!await WelcomeGift.promiseUnused()) return false;
    final ask = getIt.isRegistered<ReminderAsk>() ? getIt<ReminderAsk>() : null;
    final canAsk = await ask?.canAsk() ?? false;
    if (!mounted || cubit != _cubit || cubit.state.overlay != GameOverlay.none) return false;
    setState(
      () => _gift = GiftPromise(
        onRemind: !canAsk
            ? null
            : () async {
                final ok = await ask!.accept();
                if (ok && !settings.state.dailyReminder) await settings.setDailyReminder(true);
                return ok;
              },
      ),
    );
    await WelcomeGift.markPromised();
    if (canAsk) await ask!.offerShown();
    events.welcomeGift(stage: 'promised');
    return true;
  }

  /// Puts today's daily on the result card when [DailyInvite] allows it. The
  /// card rises about a second after the win; if this isn't ready by then the
  /// row waits for another sheet rather than popping in.
  Future<void> _maybeInviteToDaily(GameCubit cubit, LevelResult result, LevelReward reward) async {
    final analytics = context.read<AnalyticsPort>();
    final today = DateTime.now();
    final progress = context.read<ProgressCubit>().state;
    if (!DailyInvite.eligible(result: result, reward: reward, progress: progress, today: today)) return;
    if (!await DailyInvite.availableOn(today)) return;
    if (!mounted || cubit != _cubit || cubit.state.overlay != GameOverlay.none) return;
    final streak = progress.streakOn(today);
    setState(() => _inviteStreak = streak);
    await DailyInvite.markShown(today);
    RetentionEvents.of(analytics).dailyEntry(stage: 'shown', placement: 'result_card', streak: streak);
  }

  void _endTutorial({String? reason}) {
    if (!mounted) return;
    context.read<SettingsCubit>().markTutorialDone();
    RetentionEvents.of(context.read<AnalyticsPort>()).tutorialCompleted(reason: reason);
    if (mounted) setState(() => _tutorial = false);
  }

  @override
  void dispose() {
    _tutorialSub?.cancel();
    _inviteSub?.cancel();
    _cubit?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final level = _level;
    final cubit = _cubit;
    if (level == null || cubit == null) return const BpGridBackground();
    final repo = context.read<LevelRepository>();
    final ads = context.read<AdsPort>();
    final special = widget.special;
    final next = widget.daily || special != null ? null : repo.level(level.id + 1);
    final reduced = context.watch<SettingsCubit>().state.reducedMotion;
    final progress = context.watch<ProgressCubit>().state;

    final inviteStreak = _inviteStreak;

    void afterResult() => unawaited(ads.maybeShowInterstitial(levelId: level.id));

    final callbacks = GameplayCallbacks(
      nextLabel: widget.daily ? l.backHome : special != null ? l.back : (next != null ? l.nextSheet(next.code) : l.sheets),
      onExit: () => special != null ? bpBack(context) : context.go(widget.daily ? AppRoutes.home : AppRoutes.chapterPath(level.chapter)),
      // Special sheets leave back to where they came from, so their second
      // button needs its own way to the chapters.
      onSecondary: special == null ? null : () => context.go(AppRoutes.campaign),
      onReplay: () {
        afterResult();
        unawaited(_start(level.id, resume: false));
      },
      onShare: widget.daily
          ? (result, origin) {
              final done = {...progress.dailyDone, DailySheets.dateKey(DateTime.now())};
              unawaited(
                shareText(
                  dailyShareText(
                    l,
                    code: result.level.code,
                    moves: result.moves,
                    time: result.elapsed,
                    mastered: result.mastered,
                    streak: dailyStreak(done, DateTime.now(), saved: progress.savedDays),
                  ),
                  origin: origin,
                ),
              );
            }
          : null,
      extraRow: inviteStreak == null
          ? _gift
          : BpDailyStrip(
              date: DateTime.now(),
              streak: inviteStreak,
              done: false,
              showBody: true,
              onPressed: () {
                RetentionEvents.of(context.read<AnalyticsPort>()).dailyEntry(
                  stage: 'opened',
                  placement: 'result_card',
                  streak: inviteStreak,
                );
                context.go(AppRoutes.daily);
              },
            ),
      onNext: (reward) {
        afterResult();
        if (special != null) {
          bpBack(context);
        } else if (widget.daily) {
          context.go(AppRoutes.home);
        } else if (reward?.chapterCompleted != null) {
          context.go(AppRoutes.chapterCompletePath(reward!.chapterCompleted!));
        } else if (next != null) {
          context.go(AppRoutes.playPath(next.id));
        } else {
          context.go(AppRoutes.campaign);
        }
      },
    );

    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: reduced ? BpMotion.reduced : BpMotion.transitionOut,
      curve: BpMotion.standardIn,
      child: BlocProvider<GameCubit>.value(
        key: ValueKey('${level.id}-$_session'),
        value: cubit,
        child: GameplayScreen(
          key: ValueKey('screen-${level.id}-$_session'),
          coins: progress.coins,
          callbacks: callbacks,
          feedback: AppGameFeedback(context.read<SettingsCubit>(), context.read<SoundPort>()),
          adAvailable: ads.rewardedAvailable,
          theme: Cosmetics.resolve(progress.equippedTheme),
          tutorial: _tutorial
              ? (visuals) => TutorialOverlay(
                  visuals: visuals,
                  screwId: level.screws.first.id,
                  reducedMotion: reduced,
                  onSkip: () => _endTutorial(reason: 'skipped'),
                  onUnavailable: () => _endTutorial(reason: 'spotlight_unavailable'),
                )
              : null,
        ),
      ),
    );
  }
}
