import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import 'bp_buttons.dart';
import 'bp_grid.dart';

/// The welcome gift as a drawing-list row, the sibling of the daily row:
/// promised on the result card, collected on Home. Not a button when
/// [onPressed] is null.
class BpGiftStrip extends StatefulWidget {
  const BpGiftStrip({
    super.key,
    required this.caption,
    required this.title,
    this.body,
    this.bodyColor = BpColor.textSecondary,
    this.trailing,
    this.onPressed,
  });

  final String caption;
  final String title;
  final String? body;
  final Color bodyColor;
  final Widget? trailing;
  final VoidCallback? onPressed;

  @override
  State<BpGiftStrip> createState() => _BpGiftStripState();
}

class _BpGiftStripState extends State<BpGiftStrip> {
  bool _down = false;

  void _press(bool down) {
    if (widget.onPressed != null && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: widget.onPressed != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapCancel: () => _press(false),
        onTapUp: (_) => _press(false),
        onTap: widget.onPressed == null
            ? null
            : () {
                bpUiTick?.call();
                widget.onPressed!();
              },
        child: BpOutlined(
          fill: _down ? BpColor.pressFill : BpColor.sheet,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 42),
            child: Row(
              children: [
                const SizedBox(width: 40, child: Icon(Symbols.redeem_sharp, size: 28, color: BpColor.action)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BpType.caption.copyWith(fontSize: 9, letterSpacing: .9, color: BpColor.textMuted),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: BpType.button.copyWith(height: 1.2, color: BpColor.line),
                      ),
                      if (widget.body case final body?) ...[
                        const SizedBox(height: 3),
                        Text(
                          body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: BpType.monoBody.copyWith(fontSize: 11, height: 1.35, color: widget.bodyColor),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.trailing != null) ...[const SizedBox(width: 10), widget.trailing!],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
