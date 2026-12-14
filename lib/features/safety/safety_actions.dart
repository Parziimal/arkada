import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/safety_repository.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';

/// "Engelle": onay → engel kaydı + arkadaşlık ve isteklerin silinmesi (D43).
/// Engellendiyse true döner.
Future<bool> confirmAndBlock(
  BuildContext context,
  WidgetRef ref, {
  required String uid,
  required String name,
}) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.blockConfirmTitle(name)),
      content: Text(l.blockConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('confirm-block'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(ctx).colorScheme.error,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l.block),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  final me = ref.read(currentUidProvider);
  if (me == null) return false;
  try {
    await ref.read(safetyRepoProvider).block(me, uid);
    messenger.showSnackBar(SnackBar(content: Text(l.blocked(name))));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l.errorUnknown('$e'))));
    return false;
  }
}

/// "Şikâyet et": neden + isteğe bağlı açıklama + "ayrıca engelle" (D43).
///
/// [quote]: şikâyet edilen mesaj (buluşma sohbeti, D122); açıklamanın sonuna
/// eklenir, toplam 500 harfi geçmez.
Future<void> showReportDialog(
  BuildContext context,
  WidgetRef ref, {
  required String uid,
  required String name,
  String? quote,
}) async {
  final l = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final result = await showDialog<(ReportReason, String, bool)>(
    context: context,
    builder: (_) => _ReportDialog(name: name),
  );
  if (result == null) return;
  final (reason, typed, alsoBlock) = result;
  var note = typed;
  if (quote != null && quote.isNotEmpty) {
    note = [if (typed.trim().isNotEmpty) typed.trim(), '«$quote»'].join('\n');
    if (note.length > 500) note = note.substring(0, 500);
  }
  final me = ref.read(currentUidProvider);
  if (me == null) return;
  try {
    await ref
        .read(safetyRepoProvider)
        .report(from: me, target: uid, reason: reason, note: note);
    if (alsoBlock) await ref.read(safetyRepoProvider).block(me, uid);
    messenger.showSnackBar(SnackBar(content: Text(l.reportSent)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(l.errorUnknown('$e'))));
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.name});

  final String name;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  ReportReason? _reason;
  bool _block = true;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final labels = {
      ReportReason.spam: l.reportReasonSpam,
      ReportReason.inappropriate: l.reportReasonInappropriate,
      ReportReason.harassment: l.reportReasonHarassment,
      ReportReason.other: l.reportReasonOther,
    };
    return AlertDialog(
      title: Text(l.reportTitle(widget.name)),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SingleChildScrollView(
        child: RadioGroup<ReportReason>(
          groupValue: _reason,
          onChanged: (v) => setState(() => _reason = v),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final r in ReportReason.values)
                RadioListTile<ReportReason>(
                  key: Key('report-${r.name}'),
                  value: r,
                  dense: true,
                  title: Text(labels[r]!),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  key: const Key('report-note'),
                  controller: _note,
                  maxLength: SafetyRepository.maxNoteLength,
                  maxLines: 3,
                  minLines: 1,
                  decoration: InputDecoration(labelText: l.reportNote),
                ),
              ),
              CheckboxListTile(
                key: const Key('report-also-block'),
                value: _block,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (v) => setState(() => _block = v ?? false),
                title: Text(l.reportAlsoBlock),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('report-send'),
          onPressed: _reason == null
              ? null
              : () => Navigator.pop(context, (_reason!, _note.text, _block)),
          child: Text(l.reportSend),
        ),
      ],
    );
  }
}

/// Arkadaş listesi, arkadaş kartı ve gelen istek için ortak "⋮" menüsü öğeleri.
enum SafetyAction { block, report }

/// [SafetyAction] seçimini işler.
Future<void> runSafetyAction(
  BuildContext context,
  WidgetRef ref,
  SafetyAction action, {
  required String uid,
  required String name,
}) =>
    switch (action) {
      SafetyAction.block => confirmAndBlock(context, ref, uid: uid, name: name),
      SafetyAction.report => showReportDialog(context, ref, uid: uid, name: name),
    };
