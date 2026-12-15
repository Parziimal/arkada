import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/user_status.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/providers.dart';
import '../../widgets/time_format.dart';
import 'status_audience_screen.dart';

/// Hazır durumun bu dildeki metni.
String statusPresetLabel(AppLocalizations l, StatusPreset p) => switch (p) {
      StatusPreset.reading => l.statusReading,
      StatusPreset.studying => l.statusStudying,
      StatusPreset.eating => l.statusEating,
      StatusPreset.coffee => l.statusCoffee,
      StatusPreset.working => l.statusWorking,
      StatusPreset.sport => l.statusSport,
      StatusPreset.available => l.statusAvailable,
      StatusPreset.alone => l.statusAlone,
    };

/// "Ayşe geliyor", "Ayşe ve Can geliyor", "Ayşe ve 2 kişi daha geliyor" (D65).
String comingText(AppLocalizations l, List<String> names) => switch (names) {
      [final a] => l.comingOne(a),
      [final a, final b] => l.comingTwo(a, b),
      [final a, ...final rest] => l.comingMany(a, rest.length),
      [] => '',
    };

/// "Ayşe: ben de!", "Ayşe ve Can: ben de!", "Ayşe ve 2 kişi daha: ben de!" (D118).
String meTooText(AppLocalizations l, List<String> names) => switch (names) {
      [final a] => l.meTooOne(a),
      [final a, final b] => l.meTooTwo(a, b),
      [final a, ...final rest] => l.meTooMany(a, rest.length),
      [] => '',
    };

/// Durumuma yanıt verenler satırı: "Müsaitim"de "👋 Ayşe geliyor", öbür
/// durumlarda durumun simgesiyle "☕ Ayşe: ben de!".
String replyLine(AppLocalizations l, UserStatus mine, List<String> names) =>
    mine.preset == StatusPreset.available
        ? '👋 ${comingText(l, names)}'
        : '${mine.emoji} ${meTooText(l, names)}';

/// Kişinin yazdığı metin, yoksa hazır durumun metni.
String statusText(AppLocalizations l, UserStatus s) {
  if (s.text.isNotEmpty) return s.text;
  final p = s.preset;
  return p == null ? '' : statusPresetLabel(l, p);
}

/// "📖 Kitap okuyorum · 18:30 saatine kadar" satırı (kart ve listede).
class StatusLine extends StatelessWidget {
  const StatusLine({super.key, required this.status, this.showUntil = true, this.style});

  final UserStatus status;
  final bool showUntil;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final until = TimeOfDay.fromDateTime(status.expiresAt).format(context);
    return Text(
      [
        '${status.emoji} ${statusText(l, status)}',
        if (showUntil) l.statusUntil(until),
      ].join(' · '),
      key: Key('status-line-${status.uid}'),
      style: style,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// "Şu an ne yapıyorsun?" kartı: kendi avatarıma ya da "Durumun" düğmesine
/// dokununca açılır (D53).
class StatusSheet extends ConsumerStatefulWidget {
  const StatusSheet({super.key});

  @override
  ConsumerState<StatusSheet> createState() => _StatusSheetState();
}

class _StatusSheetState extends ConsumerState<StatusSheet> {
  StatusPreset? _preset;
  final _text = TextEditingController();
  int _hours = UserStatus.durations[1];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final current = ref.read(myStatusProvider);
    if (current != null) {
      _preset = current.preset;
      _text.text = current.text;
      if (UserStatus.durations.contains(current.hours)) _hours = current.hours;
    }
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _canShare => _preset != null || _text.text.trim().isNotEmpty;

  /// Firestore yazımı çevrimdışıyken sunucu onayını sonsuza dek bekleyebilir:
  /// kısa bir süre bekleyip kartı kapatırız (yazım kuyrukta kalır, bağlantı
  /// gelince gider). Gerçek hatalar (ör. kural reddi) gösterilir.
  Future<void> _run(Future<void> Function(String uid) action) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || _busy) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    try {
      await action(uid).timeout(const Duration(seconds: 4));
      // Kullanıcı o arada pencereyi kendisi kapattıysa alttaki ekran kapanmasın.
      if (mounted) navigator.pop();
    } on TimeoutException {
      if (mounted) navigator.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.statusSaveFailed('$e'))));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() => _run(
        (uid) => ref.read(statusRepoProvider).set(
              uid,
              emoji: _preset?.emoji ?? '💬',
              preset: _preset,
              text: _text.text,
              hours: _hours,
            ),
      );

  Future<void> _clear() => _run((uid) => ref.read(statusRepoProvider).clear(uid));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final current = ref.watch(myStatusProvider);
    final friends = ref.watch(friendViewsProvider);
    final sharing = friends.where((f) => f.link.shareLocation).length;
    final seeing = friends.where((f) => f.link.seesStatus).length;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.statusQuestion,
                key: const Key('status-sheet-title'),
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (current != null) ...[
                const SizedBox(height: 6),
                StatusLine(status: current, style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in StatusPreset.values)
                    ChoiceChip(
                      key: Key('status-preset-${p.name}'),
                      avatar: Text(p.emoji),
                      label: Text(statusPresetLabel(l, p)),
                      selected: _preset == p,
                      onSelected: (on) => setState(() => _preset = on ? p : null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('status-text'),
                controller: _text,
                maxLength: UserStatus.maxTextLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: l.statusCustomHint,
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_preset?.emoji ?? '💬', style: const TextStyle(fontSize: 18)),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
              Text(l.statusFor, style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final h in UserStatus.durations)
                    ChoiceChip(
                      key: Key('status-hours-$h'),
                      label: Text(l.statusHours(h)),
                      selected: _hours == h,
                      onSelected: (_) => setState(() => _hours = h),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(l.statusHint, style: theme.textTheme.bodySmall),
              // Kimler görsün (D136): konumumu görenlerin hepsi ya da bir kısmı.
              if (sharing > 0)
                ListTile(
                  key: const Key('status-audience'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.visibility_outlined),
                  title: Text(l.statusAudience),
                  subtitle: Text(
                    seeing == sharing
                        ? l.statusAudienceAll(sharing)
                        : l.statusAudienceSome(seeing, sharing),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => StatusAudienceScreen.open(context),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (current != null)
                    TextButton(
                      key: const Key('status-clear'),
                      onPressed: _busy ? null : _clear,
                      child: Text(l.statusClear),
                    ),
                  const Spacer(),
                  FilledButton(
                    key: const Key('status-share'),
                    onPressed: _busy || !_canShare ? null : _share,
                    child: Text(l.statusShare),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
