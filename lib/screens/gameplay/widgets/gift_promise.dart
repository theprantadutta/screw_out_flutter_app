import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/blueprint_tokens.dart';
import '../../../l10n/app_localizations.dart';
import '../../../services/welcome_gift.dart';
import '../../../widgets/bp/bp_gift_strip.dart';

/// Result-card row on day one: what waits tomorrow and, while the player
/// can still be asked, the way to a reminder.
class GiftPromise extends StatefulWidget {
  const GiftPromise({super.key, this.onRemind});

  /// Asks for notification permission; true when allowed. Null = nothing to
  /// ask (already allowed, or already asked).
  final Future<bool> Function()? onRemind;

  @override
  State<GiftPromise> createState() => _GiftPromiseState();
}

class _GiftPromiseState extends State<GiftPromise> {
  bool _asked = false;
  bool _granted = false;

  Future<void> _remind() async {
    setState(() => _asked = true);
    final ok = await widget.onRemind!();
    if (mounted) setState(() => _granted = ok);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ask = widget.onRemind != null && !_asked;
    return BpGiftStrip(
      caption: l.giftTomorrow,
      title: l.giftTitle(WelcomeGift.coins),
      body: ask ? l.giftRemind : (_granted ? l.giftReminderSet : l.giftAnyDay),
      bodyColor: ask ? BpColor.action : (_granted ? BpColor.success : BpColor.textSecondary),
      trailing: ask
          ? const Icon(Symbols.notifications_sharp, size: 22, color: BpColor.action)
          : (_granted ? const Icon(Symbols.check_sharp, size: 22, weight: 700, color: BpColor.success) : null),
      onPressed: ask ? _remind : null,
    );
  }
}
