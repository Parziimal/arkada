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
