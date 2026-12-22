import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../services/analytics/retention_events.dart';
import '../../services/ports.dart';
import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/content_l10n.dart';
import '../../presentation/bloc/premium/premium_cubit.dart';
import '../../presentation/bloc/progress/progress_cubit.dart';
import '../../router/routes.dart';
import '../../services/cosmetics.dart';
import '../../services/level_repository.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_grid.dart';
import '../../widgets/bp/bp_mini_board.dart';
import '../../widgets/bp/bp_screen.dart';
import '../../widgets/bp/bp_sheet.dart';
import '../../widgets/purchase_gate.dart';
import '../../widgets/starter_pack.dart';
import '../chapter_complete/chapter_complete_screen.dart';

/// 14 - Themes. Cosmetic only; tap a card → preview sheet → Equip / Buy
/// (coins, or the theme's store pack). The All themes bundle sits on top.
class ThemesScreen extends StatefulWidget {
  const ThemesScreen({super.key});

  @override
  State<ThemesScreen> createState() => _ThemesScreenState();
}

class _ThemesScreenState extends State<ThemesScreen> {
  BoardTheme? _preview;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final progress = context.watch<ProgressCubit>().state;
    final isPro = context.watch<PremiumCubit>().state.isPro;
    bool owned(BoardTheme t) => isPro || progress.unlocked.contains(t.id);
    // One offer at a time: the starter pack first.
    final starterPrice = StarterPack.offer(progress, context.read<PurchasesPort>(), isPro: isPro);
    final bundlePrice = context.read<PurchasesPort>().priceOf(Products.themesBundle);
    final showBundle = bundlePrice != null && !Cosmetics.themesForProduct(Products.themesBundle).every(progress.unlocked.contains) && !isPro;

    return Stack(
      children: [
        BpScreenScaffold(
          caption: l.themesCaption,
          title: l.themesTitle,
          trailing: BpCoinChip(coins: progress.coins, height: 40),
          body: CustomScrollView(
            slivers: [
              if (starterPrice != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(BpSpace.screen, 16, BpSpace.screen, 0),
                  sliver: SliverToBoxAdapter(child: StarterPackCard(price: starterPrice)),
                )
              else if (showBundle)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(BpSpace.screen, 16, BpSpace.screen, 0),
                  sliver: SliverToBoxAdapter(child: _BundleCard(price: bundlePrice)),
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(BpSpace.screen, 16, BpSpace.screen, bpBottom(context)),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    mainAxisExtent: 96 + 78 * math.max(1.0, MediaQuery.textScalerOf(context).scale(1)),
                  ),
                  itemCount: Cosmetics.themes.length,
                  itemBuilder: (context, i) {
                    final t = Cosmetics.themes[i];
                    final equipped = progress.equippedTheme == t.id;
                    final String status;
                    final Color statusColor;
                    if (equipped) {
                      status = l.equipped;
                      statusColor = BpColor.action;
                    } else if (progress.unlocked.contains(t.id)) {
                      status = l.owned;
                      statusColor = BpColor.textSecondary;
                    } else if (isPro) {
                      status = l.proIncluded;
                      statusColor = BpColor.textSecondary;
                    } else {
                      status = t.weekends != null ? l.themeFromWeekend : t.price == null ? '-' : l.priceCoins(t.price!);
                      statusColor = BpColor.textSecondary;
                    }
                    return _ThemeCard(
                      theme: t,
                      equipped: equipped,
                      status: status,
                      statusColor: statusColor,
                      onTap: () => setState(() => _preview = t),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        Positioned.fill(
          child: BpSheetHost(
            reducedMotion: MediaQuery.disableAnimationsOf(context),
            onScrimTap: () => setState(() => _preview = null),
            sheet: _preview == null
                ? null
                : _PreviewSheet(
                    theme: _preview!,
                    owned: owned(_preview!),
                    equipped: progress.equippedTheme == _preview!.id,
                    coins: progress.coins,
                    onClose: () => setState(() => _preview = null),
                  ),
          ),
        ),
      ],
    );
  }
}

/// "All themes" store bundle: every paid theme for one real-money price.
class _BundleCard extends StatelessWidget {
  const _BundleCard({required this.price});

  final String price;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return BpOutlined(
      color: BpColor.action,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.themesBundleTitle, style: BpType.button.copyWith(fontSize: 15, color: BpColor.action)),
          const SizedBox(height: 4),
          Text(l.themesBundleBody, style: BpType.caption.copyWith(color: BpColor.textSecondary, height: 1.4)),
          const SizedBox(height: 10),
          BpPrimaryButton(
            height: 46,
            onPressed: () => buyWithFeedback(context, Products.themesBundle),
            child: Text(l.themesBundleBuy(price), style: BpType.monoButtonBold.copyWith(color: BpColor.ink)),
          ),
        ],
      ),
    );
  }
}

class _ThemeCard extends StatefulWidget {
  const _ThemeCard({
    required this.theme,
    required this.equipped,
    required this.status,
    required this.statusColor,
    required this.onTap,
  });

  final BoardTheme theme;
  final bool equipped;
  final String status;
  final Color statusColor;
  final VoidCallback onTap;

  @override
  State<_ThemeCard> createState() => _ThemeCardState();
}

class _ThemeCardState extends State<_ThemeCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${AppLocalizations.of(context).themeName(widget.theme)}, ${widget.status}',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        bpUiTick?.call();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? .98 : 1,
        duration: BpMotion.tap,
        child: CustomPaint(
          foregroundPainter: widget.equipped
              ? const _OuterRing()
              : const BpBorderPainter(color: BpColor.lineMuted),
          child: Container(
            color: BpColor.card,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, c) => ThemeSwatch(theme: widget.theme, size: c.maxWidth, height: 96),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context).themeName(widget.theme),
                        style: BpType.button.copyWith(fontSize: 14, color: BpColor.line),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.status,
                        style: BpType.trayLabel.copyWith(letterSpacing: .8, color: widget.statusColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Equipped: 2.5 dp yellow ring outside the card.
class _OuterRing extends CustomPainter {
  const _OuterRing();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      (Offset.zero & size).inflate(1.25),
      Paint()
        ..color = BpColor.action
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_OuterRing oldDelegate) => false;
}

class _PreviewSheet extends StatelessWidget {
  const _PreviewSheet({
    required this.theme,
    required this.owned,
    required this.equipped,
    required this.coins,
    required this.onClose,
  });

  final BoardTheme theme;
  final bool owned;
  final bool equipped;
  final int coins;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final repo = context.read<LevelRepository>();
    final progress = context.read<ProgressCubit>();
    final level = repo.level(math.min(progress.state.currentLevel, repo.totalLevels)) ?? repo.level(1)!;
    final price = theme.price;
    final packId = theme.storeProductId;
    final packPrice = owned || packId == null ? null : context.read<PurchasesPort>().priceOf(packId);
    return BpSheetCard(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: Text(l.themeName(theme), style: BpType.sheetTitle.copyWith(color: BpColor.line))),
            Text(l.previewOnly, style: BpType.caption.copyWith(color: BpColor.textMuted)),
          ],
        ),
        Center(child: BpMiniBoard(level: level, size: 200, theme: theme)),
        Text(
          !owned && theme.weekends != null ? l.themeWeekendHow(theme.weekends!) : l.themesCaption,
          textAlign: TextAlign.center,
          style: BpType.caption.copyWith(height: 1.4, color: BpColor.textMuted),
        ),
        Row(
          children: [
            Expanded(
              child: BpOutlineButton(onPressed: onClose, child: Text(l.close, style: BpType.monoSmallButton)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: owned
                  ? BpPrimaryButton(
                      height: 48,
                      onPressed: equipped
                          ? null
                          : () async {
                              await progress.equipTheme(theme.id);
                              if (context.mounted) showBpToast(context, l.themeEquippedToast(l.themeName(theme)), kind: BpToastKind.success);
                              onClose();
                            },
                      child: Text(equipped ? l.equipped : l.equip, style: BpType.monoButtonBold.copyWith(color: BpColor.ink)),
                    )
                  : BpPrimaryButton(
                      height: 48,
                      onPressed: theme.weekends != null
                          ? () {
                              onClose();
                              context.push(AppRoutes.weekend);
                            }
                          : price == null
                          ? null
                          : () async {
                              if (coins < price) {
                                showBpToast(context, l.notEnoughCoins, kind: BpToastKind.error);
                                return;
                              }
                              final retention = RetentionEvents.of(context.read<AnalyticsPort>());
                              final ok = await progress.buyTheme(theme.id);
                              if (ok) retention.themeBoughtWithCoins(themeId: theme.id, price: price);
                              if (!context.mounted) return;
                              if (ok) {
                                await progress.equipTheme(theme.id);
                                if (!context.mounted) return;
                                context.read<SoundPort>().play(Sfx.purchase);
                                showBpToast(context, l.themePurchased, kind: BpToastKind.success);
                                onClose();
                              } else {
                                showBpToast(context, l.notEnoughCoins, kind: BpToastKind.error);
                              }
                            },
                      child: Text(theme.weekends != null ? l.themeFromWeekend : price == null ? '-' : l.buyFor(price), style: BpType.monoButtonBold.copyWith(color: BpColor.ink)),
                    ),
            ),
          ],
        ),
        if (packPrice != null)
          BpOutlineButton(
            height: 46,
            onPressed: () async {
              final outcome = await buyWithFeedback(context, packId!);
              if (outcome != PurchaseOutcome.granted || !context.mounted) return;
              await progress.equipTheme(theme.id);
              onClose();
            },
            child: Text(l.themeBuyStore(packPrice), style: BpType.monoSmallButton),
          ),
      ],
    );
  }
}
