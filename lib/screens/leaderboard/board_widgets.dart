import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/bp/bp_grid.dart';

String _pad(int n) => n.toString().padLeft(2, '0');

/// One player's row, shared by the leaderboards and the league group.
class BoardRow extends StatelessWidget {
  const BoardRow({
    super.key,
    required this.rank,
    required this.username,
    required this.isMe,
    required this.value,
    required this.detail,
    this.trailing,
  });

  final int rank;
  final String username;
  final bool isMe;
  final String value;
  final String detail;

  /// Between the name and the numbers.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    height: 56,
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: isMe ? BpColor.card : BpColor.transparent,
      border: Border.all(color: isMe ? BpColor.action : BpColor.divider, width: isMe ? BpSize.emphasis : BpSize.hairline),
    ),
    child: Row(
      children: [
        BoardRankBadge(rank: rank),
        const SizedBox(width: 14),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BpType.body.copyWith(color: BpColor.line),
                ),
              ),
              if (isMe) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  color: BpColor.action,
                  child: Text(
                    AppLocalizations.of(context).boardYou,
                    style: BpType.slotTag.copyWith(fontSize: 9, color: BpColor.ink),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!, const SizedBox(width: 12)],
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(value, style: BpType.statValue.copyWith(fontSize: 17, color: BpColor.line)),
            Text(detail, style: BpType.caption.copyWith(fontSize: 9, color: BpColor.textMuted)),
          ],
        ),
      ],
    ),
  );
}

/// #1 in drafting yellow, #2–3 outlined, the rest plain mono numbers.
class BoardRankBadge extends StatelessWidget {
  const BoardRankBadge({super.key, required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final text = BpType.monoButtonBold.copyWith(
      fontSize: 13,
      letterSpacing: 0,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (rank == 1) {
      return Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        color: BpColor.action,
        child: Text(_pad(rank), style: text.copyWith(color: BpColor.ink)),
      );
    }
    if (rank <= 3) {
      return Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(border: Border.all(color: BpColor.line, width: BpSize.stroke)),
        child: Text(_pad(rank), style: text.copyWith(color: BpColor.line)),
      );
    }
    return SizedBox(
      width: 32,
      child: Text(_pad(rank), textAlign: TextAlign.center, style: text.copyWith(color: BpColor.textMuted)),
    );
  }
}

class BoardSkeletonRow extends StatelessWidget {
  const BoardSkeletonRow({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 56,
    margin: const EdgeInsets.only(bottom: 6),
    child: const BpOutlined(color: BpColor.divider, width: BpSize.hairline, dashed: true, child: SizedBox.expand()),
  );
}

class BoardMessage extends StatelessWidget {
  const BoardMessage({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, size: 28, color: BpColor.textMuted),
      const SizedBox(height: 12),
      Text(text, textAlign: TextAlign.center, style: BpType.monoBody.copyWith(color: BpColor.textSecondary)),
    ],
  );
}
