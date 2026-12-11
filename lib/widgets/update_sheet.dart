import 'package:material_ui/material_ui.dart';

import '../core/theme/blueprint_tokens.dart';
import '../l10n/app_localizations.dart';
import 'bp/bp_buttons.dart';
import 'bp/bp_sheet.dart';

/// Which update sheet (see [showUpdateSheet]).
enum UpdateSheetKind {
  /// Android, routine Play update: "Update now / Later". "Update now" hands
  /// over to Play's blocking flow, which downloads, installs and restarts
  /// the app by itself.
  offer,

  /// iOS, a newer build on the App Store: dismissible, "Update" opens the
  /// store.
  notice,

  /// Both platforms, this build is below the dashboard's minimum supported
  /// version: no "Later", no scrim or drag dismiss, back refused.
  required,
}

/// Shows one of the update sheets in the app's bottom-sheet style.
///
/// [onUpdate] runs on the primary button and says whether it worked (the
/// store opened, or Play's flow ran). For [UpdateSheetKind.offer] it is not
/// used: the sheet resolves to true for "Update now" and the caller starts
/// Play's flow once the sheet is gone. For [UpdateSheetKind.notice] the
/// sheet closes with true once the store opened. A failed [onUpdate] keeps
/// the sheet up with a line saying so. The required sheet never closes by
/// itself: returning from the store without updating must not drop the
/// player into a build already declared unfit.
///
/// Resolves to true for "Update", false or null for "Later", the scrim or
/// back.
Future<bool?> showUpdateSheet(
  BuildContext context, {
  required UpdateSheetKind kind,
  required bool play,
  String? version,
  Future<bool> Function()? onUpdate,
}) {
  final blocking = kind == UpdateSheetKind.required;
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: BpColor.transparent,
    barrierColor: BpColor.scrim,
    elevation: 0,
    isScrollControlled: true,
    isDismissible: !blocking,
    enableDrag: !blocking,
    builder: (context) => UpdateSheet(kind: kind, play: play, version: version, onUpdate: onUpdate),
  );
}

class UpdateSheet extends StatefulWidget {
  const UpdateSheet({super.key, required this.kind, required this.play, this.version, this.onUpdate});

  final UpdateSheetKind kind;
  /// Google Play (Android) rather than the App Store (iOS) wording.
  final bool play;
  final String? version;
  final Future<bool> Function()? onUpdate;

  @override
  State<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<UpdateSheet> {
  bool _busy = false;
  bool _failed = false;

  bool get _blocking => widget.kind == UpdateSheetKind.required;

  Future<void> _update() async {
    final onUpdate = widget.onUpdate;
    if (widget.kind == UpdateSheetKind.offer || onUpdate == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    var ok = false;
    try {
      ok = await onUpdate();
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !ok;
    });
    if (ok && !_blocking) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (title, body) = switch (widget.kind) {
      UpdateSheetKind.offer => (l.updateAvailableTitle, l.updateOfferBody),
      UpdateSheetKind.notice => (l.updateAvailableTitle, l.updateNoticeBody(widget.version ?? '')),
      UpdateSheetKind.required => (l.updateRequiredTitle, widget.play ? l.updateRequiredBodyPlay : l.updateRequiredBody),
    };
    return PopScope(
      canPop: !_blocking,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(BpSize.sheetInset, 0, BpSize.sheetInset, 14),
          child: BpSheetCard(
            children: [
              Text(title, style: BpType.stuckTitle.copyWith(color: BpColor.line)),
              Text(body, style: BpType.monoBody.copyWith(color: BpColor.textSecondary, height: 1.5)),
              if (_failed)
                Text(
                  l.updateOpenStoreFailed,
                  style: BpType.monoBody.copyWith(color: BpColor.blocked, height: 1.4),
                ),
              BpPrimaryButton(
                onPressed: _busy ? null : _update,
                child: Text(l.updateNow, style: BpType.monoButtonBold.copyWith(color: BpColor.ink)),
              ),
              if (!_blocking)
                BpOutlineButton(
                  height: 46,
                  onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                  child: Text(l.updateLater, style: BpType.monoSmallButton),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
