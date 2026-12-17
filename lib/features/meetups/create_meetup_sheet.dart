import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/async/queued_write.dart';
import '../../core/geo/geo.dart';
import '../../data/models/meetup.dart';
import '../../state/providers.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';

/// Haritada uzun basılan noktada buluşma oluşturur ve arkadaşları davet eder.
class CreateMeetupSheet extends ConsumerStatefulWidget {
  const CreateMeetupSheet({super.key, required this.point, this.initialTitle});

  final GeoPoint point;

  /// Aranan bir yerden gelindiyse yerin adı (başlık olarak önerilir).
  final String? initialTitle;

  @override
  ConsumerState<CreateMeetupSheet> createState() => _CreateMeetupSheetState();
}

class _CreateMeetupSheetState extends ConsumerState<CreateMeetupSheet> {
  final _title = TextEditingController();
  final _selected = <String>{};
  int _hours = 2;

  /// İleri saatli buluşma (D153); `null` ise hemen başlar.
  DateTime? _startsAt;
  bool _race = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final t = widget.initialTitle?.trim();
    if (t != null && t.isNotEmpty) {
      _title.text = t.length > Meetup.maxTitleLength
          ? t.substring(0, Meetup.maxTitleLength)
          : t;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final l = context.l10n;
    if (_selected.isEmpty) {
      setState(() => _error = l.selectAtLeastOne);
      return;
    }
    final me = ref.read(myProfileProvider).value;
    if (me == null) return;
    setState(() => _busy = true);
    try {
      // Çevrimdışıyken buluşma kuyrukta bekler, haritada şimdiden görünür (D142).
      await awaitOrQueue(ref.read(meetupRepoProvider).create(
            ownerId: me.uid,
            ownerName: me.displayName,
            title: _title.text.trim().isEmpty ? '📍' : _title.text.trim(),
            point: widget.point,
            inviteeUids: _selected.toList(),
            duration: Duration(hours: _hours),
            race: _race,
            // Seçilen saat bu arada geçtiyse buluşma hemen başlar.
            startsAt: _startsAt != null && _startsAt!.isAfter(DateTime.now())
                ? _startsAt
                : null,
          ));
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.meetupCreated)));
    } catch (e) {
      if (mounted) setState(() => _error = l.errorUnknown('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saat seçilir: bugün geçmişse yarın; beş dakikadan yakınsa "şimdi".
  Future<void> _pickStart() async {
    final now = DateTime.now();
    final suggested = _startsAt ?? nextHalfHour(now.add(const Duration(minutes: 30)));
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(suggested),
    );
    if (picked == null || !mounted) return;
    setState(() => _startsAt = startFor(picked, DateTime.now()));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final friends = ref.watch(friendViewsProvider);
    // [_create] profili okur; dinlenmeyen sağlayıcı duraklatılır (ana ekran
    // dışından açılırsa "Oluştur" sessizce hiçbir şey yapmasın).
    ref.watch(myProfileProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.createMeetup, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              key: const Key('meetup-title'),
              controller: _title,
              maxLength: Meetup.maxTitleLength,
              decoration: InputDecoration(
                labelText: l.meetupTitle,
                hintText: l.meetupTitleHint,
              ),
            ),
            const SizedBox(height: 12),
            Text(l.meetupWhen),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('meetup-when-now'),
                  label: Text(l.meetupWhenNow),
                  selected: _startsAt == null,
                  onSelected: (_) => setState(() => _startsAt = null),
                ),
                ChoiceChip(
                  key: const Key('meetup-when-later'),
                  avatar: const Icon(Icons.schedule, size: 18),
                  label: Text(_startsAt == null
                      ? l.meetupWhenPick
                      : capitalized(startsText(context, _startsAt!), context.lang)),
                  selected: _startsAt != null,
                  onSelected: (_) => _pickStart(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(l.duration),
            Wrap(
              spacing: 8,
              children: [
                for (final h in const [1, 2, 4, 8, 24])
                  ChoiceChip(
                    label: Text(l.hoursShort('$h')),
                    selected: _hours == h,
                    onSelected: (_) => setState(() => _hours = h),
                  ),
              ],
            ),
            if (_startsAt != null)
              Text(l.meetupDurationFromStart, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            Text(l.inviteFriends),
            for (final f in friends)
              CheckboxListTile(
                key: Key('invite-${f.uid}'),
                value: _selected.contains(f.uid),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(f.uid);
                  } else {
                    _selected.remove(f.uid);
                  }
                }),
                secondary: UserAvatar(user: f.user, radius: 18),
                title: Text(f.user?.displayName ?? '…'),
              ),
            // Yarış modu (D67): varış sırası + yoldayken arka planda ETA.
            SwitchListTile(
              key: const Key('race-mode'),
              contentPadding: EdgeInsets.zero,
              value: _race,
              onChanged: (v) => setState(() => _race = v),
              title: Text(l.raceMode),
              subtitle: Text(_race ? '${l.raceModeHint} ${l.raceSafety}' : l.raceModeHint),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('create-meetup'),
              onPressed: _busy ? null : _create,
              child: Text(l.create),
            ),
          ],
        ),
      ),
    );
  }
}

/// [t]'den sonraki ilk tam ya da buçuk saat (19:10 → 19:30).
@visibleForTesting
DateTime nextHalfHour(DateTime t) {
  final base = DateTime(t.year, t.month, t.day, t.hour);
  return t.minute == 0 && t.second == 0
      ? t
      : base.add(Duration(minutes: t.minute < 30 ? 30 : 60));
}

/// Seçilen saatin anı: bugün geçtiyse yarın; şu ana 5 dk'dan yakınsa `null` (şimdi).
@visibleForTesting
DateTime? startFor(TimeOfDay picked, DateTime now) {
  var at = DateTime(now.year, now.month, now.day, picked.hour, picked.minute);
  if (at.isBefore(now.subtract(const Duration(minutes: 5)))) at = DateTime(now.year, now.month, now.day + 1, picked.hour, picked.minute);
  return at.difference(now) < const Duration(minutes: 5) ? null : at;
}

