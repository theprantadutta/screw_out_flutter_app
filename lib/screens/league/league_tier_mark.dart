import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../services/league_service.dart';
import '../../widgets/bp/bp_grid.dart';

String leagueTierName(AppLocalizations l, LeagueTier tier) => switch (tier) {
  LeagueTier.sketch => l.leagueTierSketch,
  LeagueTier.draft => l.leagueTierDraft,
  LeagueTier.blueprint => l.leagueTierBlueprint,
  LeagueTier.prototype => l.leagueTierPrototype,
  LeagueTier.masterPlan => l.leagueTierMasterPlan,
};

/// A tier as line work: the same bolt head, one drafting step further each
/// tier. Dashed outline, then the outline drawn, centre lines, the drive
/// slot, and finally the dimension marks around it.
class LeagueTierMark extends StatelessWidget {
  const LeagueTierMark({super.key, required this.tier, this.size = 40, this.color = BpColor.line});

  final LeagueTier tier;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(size), painter: _TierPainter(tier.number, color)),
  );
}

class _TierPainter extends CustomPainter {
  const _TierPainter(this.step, this.color);

  final int step;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * .34;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = BpSize.stroke;
    final thin = Paint()
      ..color = color.withValues(alpha: color.a * .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = BpSize.hairline;

    void dashed(Path path, Paint paint, double dash, double gap) {
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += dash + gap) {
          canvas.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        }
      }
    }

    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 3 * i;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? hex.moveTo(p.dx, p.dy) : hex.lineTo(p.dx, p.dy);
    }
    hex.close();

    if (step == 1) {
      dashed(hex, pen, 3, 2.5);
      return;
    }
    canvas.drawPath(hex, pen);

    if (step >= 3) {
      final reach = size.shortestSide * .46;
      dashed(
        Path()
          ..moveTo(c.dx - reach, c.dy)
          ..lineTo(c.dx + reach, c.dy)
          ..moveTo(c.dx, c.dy - reach)
          ..lineTo(c.dx, c.dy + reach),
        thin,
        4,
        2,
      );
    }
    if (step >= 4) canvas.drawCircle(c, r * .55, pen);
    if (step >= 5) {
      // Corner marks, as on a finished sheet.
      final e = size.shortestSide / 2 - BpSize.stroke / 2;
      final leg = size.shortestSide * .16;
      for (final (sx, sy) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
        final corner = c + Offset(e * sx, e * sy);
        canvas
          ..drawLine(corner, corner.translate(-leg * sx, 0), pen)
          ..drawLine(corner, corner.translate(0, -leg * sy), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_TierPainter old) => old.step != step || old.color != color;
}

/// The whole ladder in one row: reached tiers in white, yours boxed in
/// yellow, the ones ahead faint and joined by a dashed line.
class LeagueLadder extends StatelessWidget {
  const LeagueLadder({super.key, required this.tier});

  final LeagueTier tier;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${leagueTierName(AppLocalizations.of(context), tier)}, ${tier.number} / ${LeagueTier.values.length}',
    child: Row(
      children: [
        for (final t in LeagueTier.values) ...[
          if (t != LeagueTier.values.first)
            Expanded(
              child: SizedBox(
                height: BpSize.stroke,
                child: CustomPaint(painter: _LinkPainter(solid: t.number <= tier.number)),
              ),
            ),
          SizedBox.square(
            dimension: 46,
            child: t == tier
                ? BpOutlined(
                    color: BpColor.action,
                    width: BpSize.emphasis,
                    fill: BpColor.card,
                    child: Center(child: LeagueTierMark(tier: t, size: 34)),
                  )
                : Center(
                    child: LeagueTierMark(
                      tier: t,
                      size: 34,
                      color: t.number < tier.number ? BpColor.lineDefault : BpColor.lineFaint,
                    ),
                  ),
          ),
        ],
      ],
    ),
  );
}

class _LinkPainter extends CustomPainter {
  const _LinkPainter({required this.solid});

  final bool solid;

  @override
  void paint(Canvas canvas, Size size) => paintBoardLine(canvas, size, solid ? BpColor.lineDefault : BpColor.lineFaint, dashed: !solid);

  @override
  bool shouldRepaint(_LinkPainter old) => old.solid != solid;
}

/// A horizontal drafting line across [size].
void paintBoardLine(Canvas canvas, Size size, Color color, {bool dashed = true}) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = BpSize.hairline;
  final y = size.height / 2;
  if (!dashed) {
    canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    return;
  }
  for (var x = 0.0; x < size.width; x += 7) {
    canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), paint);
  }
}
