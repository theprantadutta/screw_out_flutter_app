import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/blueprint_tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../services/league_service.dart';
import '../../services/ports.dart';
import '../../widgets/bp/bp_buttons.dart';
import '../../widgets/bp/bp_screen.dart';
import '../../widgets/bp/bp_sheet.dart';
import 'league_tier_mark.dart';

/// The end of a league week. Resolves to the coins collected, or null when
/// the player closed it without collecting (it comes back next time).
Future<int?> showLeagueResultSheet(BuildContext context, LeagueResult result) => showModalBottomSheet<int>(
  context: context,
  backgroundColor: BpColor.transparent,
  barrierColor: BpColor.scrim,
  elevation: 0,
  isScrollControlled: true,
  builder: (_) => LeagueResultSheet(result: result, onCollect: () => context.read<LeaguePort>().collect(result)),
);

class LeagueResultSheet extends StatefulWidget {
  const LeagueResultSheet({super.key, required this.result, required this.onCollect});

  final LeagueResult result;
  final Future<int?> Function() onCollect;

  @override
  State<LeagueResultSheet> createState() => _LeagueResultSheetState();
}

class _LeagueResultSheetState extends State<LeagueResultSheet> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _collect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    int? coins;
    try {
      coins = await widget.onCollect();
    } on Object {
      coins = null;
    }
    if (!mounted) return;
    if (coins == null) {
      setState(() {
        _busy = false;
        _failed = true;
      });
      return;
    }
    if (coins > 0) context.read<SoundPort>().play(Sfx.coin);
    Navigator.of(context).pop(coins);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = widget.result;
    final tier = leagueTierName(l, r.tierAfter);
    final coins = r.totalCoins;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(BpSize.sheetInset, 0, BpSize.sheetInset, 14),
        child: BpSheetCard(
          children: [
            BpCaption(l.leagueResultCaption),
            Row(
              children: [
                LeagueTierMark(tier: r.tierAfter, size: 60),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    switch (r.outcome) {
                      LeagueOutcome.promoted => l.leagueResultUp(tier),
                      LeagueOutcome.stayed => l.leagueResultStay(tier),
                      LeagueOutcome.relegated => l.leagueResultDown(tier),
                    },
                    style: BpType.sheetTitle.copyWith(color: BpColor.line),
                  ),
                ),
              ],
            ),
            Text(
              l.leagueResultLine(r.rank, r.groupSize, r.sheets),
              style: BpType.monoBody.copyWith(color: BpColor.textSecondary),
            ),
            if (r.groupSize < 2)
              Text(l.leagueResultSolo, style: BpType.monoBody.copyWith(color: BpColor.textSecondary)),
            if (coins > 0)
              Row(
                children: [
                  const BpCoinGlyph(size: 20, stroke: 3),
                  const SizedBox(width: 10),
                  Text('+$coins', textDirection: TextDirection.ltr, style: BpType.reward.copyWith(color: BpColor.action)),
                ],
              ),
            if (_failed)
              Text(l.leagueCollectFailed, style: BpType.monoBody.copyWith(color: BpColor.blocked, height: 1.4)),
            BpPrimaryButton(
              onPressed: _busy ? null : _collect,
              child: Text(
                coins > 0 ? l.leagueCollect : l.leagueContinue,
                style: BpType.monoButtonBold.copyWith(color: BpColor.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
