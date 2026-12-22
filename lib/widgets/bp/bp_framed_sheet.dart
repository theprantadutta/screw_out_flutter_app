import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../game/domain/level.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/content_l10n.dart';
import '../../services/cosmetics.dart';
import 'bp_grid.dart';
import 'bp_mini_board.dart';

/// Framed board preview (floating) + TITLE / PLATES / REWARD title block.
class BpFramedSheet extends StatefulWidget {
  const BpFramedSheet({super.key, required this.level, required this.theme, required this.reduced, required this.reward});

  final Level level;
  final BoardTheme theme;
  final bool reduced;

  /// Coins for the first clear.
  final int reward;

  @override
  State<BpFramedSheet> createState() => _BpFramedSheetState();
}

class _BpFramedSheetState extends State<BpFramedSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (!widget.reduced) _float.repeat(reverse: true);
  }

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final level = widget.level;
    final small = BpType.caption.copyWith(fontSize: 9, letterSpacing: .9, color: BpColor.textMuted);
    final value = BpType.button.copyWith(fontSize: 14, color: BpColor.line, fontFeatures: const [FontFeature.tabularFigures()]);
    const line = BorderSide(color: BpColor.lineDefault, width: BpSize.stroke);
    Widget cell(String label, String v, {Color? color, bool right = true}) => Container(
      decoration: BoxDecoration(border: right ? const BorderDirectional(end: line) : null),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: small),
          const SizedBox(height: 2),
          Text(v, style: value.copyWith(color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
    return BpOutlined(
      fill: BpColor.sheet,
      child: Column(
        children: [
          SizedBox(
            height: 244,
            child: AnimatedBuilder(
              animation: _float,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, widget.reduced ? 0 : 3 - 9 * Curves.easeInOut.transform(_float.value)),
                child: child,
              ),
              child: Center(
                child: BpMiniBoard(level: level, size: 300 * .69, theme: widget.theme),
              ),
            ),
          ),
          Container(
            decoration: const BoxDecoration(border: Border(top: line)),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 14, child: cell(l.dailyTitle, l.levelTitle(level))),
                  Expanded(flex: 10, child: cell(l.dailyPlates, l.platesScrews(level.panels.length, level.screws.length))),
                  Expanded(flex: 10, child: cell(l.dailyReward, '+${widget.reward}\u00a0¢', color: BpColor.action, right: false)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
