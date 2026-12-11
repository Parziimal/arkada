import 'dart:async';

import 'package:arkada_takip/data/models/friendship.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:arkada_takip/state/settings_controller.dart';
import 'package:arkada_takip/state/viewer_watch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Friendship _f(String uid, {bool share = true, DateTime? since, String owner = 'me'}) =>
    Friendship(ownerUid: owner, friendUid: uid, shareLocation: share, since: since);

/// D71: yeni izleyici uyarısı ve dönemsel "konumunu N kişi görüyor".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late StreamController<List<Friendship>> friends;
  late DateTime now;
  late String? uid;
  late ProviderContainer c;

  final t0 = DateTime(2026, 12, 1, 12);

  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> emit(List<Friendship> list) async {
    friends.add(list);
    await settle();
  }

  ViewerNotice? notice() => c.read(viewerWatchProvider);

  /// Saati ilerletip uygulamayı yeniden açmış gibi yap.
  Future<void> later(Duration d) async {
    now = now.add(d);
    c.invalidate(viewerWatchProvider);
    await settle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    friends = StreamController<List<Friendship>>.broadcast();
    now = t0;
    uid = 'me';
    c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      currentUidProvider.overrideWith((ref) => uid),
      friendsProvider.overrideWith((ref) => friends.stream),
      viewerClockProvider.overrideWithValue(() => now),
    ]);
    c.listen(viewerWatchProvider, (_, _) {});
    await settle();
  });

  tearDown(() async {
    c.dispose();
    await friends.close();
  });

  test('arkadaş listesi gelmeden hiçbir şey yok', () {
    expect(notice(), isNull);
    expect(prefs.getStringList(ViewerWatch.knownKey('me')), isNull);
  });

  test('ilk açılışta mevcut arkadaşlar sessizce bilinir, ilk hatırlatma 30 gün sonra', () async {
    await emit([_f('a', since: t0.subtract(const Duration(days: 90))), _f('b'), _f('x', share: false)]);
    expect(notice(), isNull);
    expect(prefs.getStringList(ViewerWatch.knownKey('me')), unorderedEquals(['a', 'b']));

    await later(const Duration(days: 29));
    expect(notice(), isNull);
    await later(const Duration(days: 1));
    expect(notice(), isA<ViewerReminder>().having((r) => r.count, 'count', 2));

    c.read(viewerWatchProvider.notifier).acknowledge();
    await settle();
    expect(notice(), isNull);
    await later(const Duration(days: 29));
    expect(notice(), isNull, reason: 'onaydan sonra 30 gün sessiz');
    await later(const Duration(days: 1));
    expect(notice(), isA<ViewerReminder>());
  });

  test('yeni biri eklenince uyarı; kapatılınca 7 gün sonra hatırlatma', () async {
    await emit([_f('a')]);
    await emit([_f('a'), _f('b', since: now.add(const Duration(minutes: 1)))]);
    expect(notice(), isA<NewViewers>().having((n) => n.uids, 'uids', ['b']));

    // Uyarı kapatılana kadar kalır (uygulama yeniden açılsa da).
    await later(const Duration(hours: 5));
    expect(notice(), isA<NewViewers>());

    c.read(viewerWatchProvider.notifier).acknowledge();
    await settle();
    expect(notice(), isNull);
    expect(prefs.getStringList(ViewerWatch.knownKey('me')), unorderedEquals(['a', 'b']));

    await later(const Duration(days: 6));
    expect(notice(), isNull);
    await later(const Duration(days: 1));
    expect(notice(), isA<ViewerReminder>().having((r) => r.count, 'count', 2),
        reason: 'şeridi başkası kapatmış olabilir: bir hafta sonra yine sorulur');
  });

  test('birden çok yeni izleyici eklenme sırasıyla; sunucu saati gelmemiş olan en yeni', () async {
    await emit([_f('a')]);
    await emit([
      _f('a'),
      _f('c'),
      _f('b', since: now.add(const Duration(minutes: 2))),
      _f('d', since: now.add(const Duration(minutes: 1))),
    ]);
    expect(notice(), isA<NewViewers>().having((n) => n.uids, 'uids', ['d', 'b', 'c']));
  });

  test('gizlenen birine paylaşım yeniden açılınca yeni izleyici sayılır', () async {
    await emit([_f('a'), _f('b')]);
    await emit([_f('a'), _f('b', share: false)]);
    expect(notice(), isNull);
    expect(prefs.getStringList(ViewerWatch.knownKey('me')), ['a']);

    await emit([_f('a'), _f('b')]);
    expect(notice(), isA<NewViewers>().having((n) => n.uids, 'uids', ['b']));
  });

  test('ilk açılıştan önce kurulmuş arkadaşlık sonradan görünürse (eksik önbellek) uyarı yok', () async {
    await emit([_f('a')]);
    await emit([_f('a'), _f('old', since: t0.subtract(const Duration(days: 3)))]);
    expect(notice(), isNull);
    expect(prefs.getStringList(ViewerWatch.knownKey('me')), unorderedEquals(['a', 'old']));

    // Bir günden yeni olan (ya da telefon saati ileri) yine bildirilir.
    await emit([
      _f('a'),
      _f('old', since: t0.subtract(const Duration(days: 3))),
      _f('recent', since: t0.subtract(const Duration(hours: 2))),
    ]);
    expect(notice(), isA<NewViewers>().having((n) => n.uids, 'uids', ['recent']));
  });

  test('hayalet modda dönemsel hatırlatma bekler, yeni izleyici yine gösterilir', () async {
    await emit([_f('a')]);
    c.read(settingsProvider.notifier).setGhostMode(true);
    await later(const Duration(days: 31));
    expect(notice(), isNull);

    await emit([_f('a'), _f('b')]);
    expect(notice(), isA<NewViewers>());

    c.read(viewerWatchProvider.notifier).acknowledge();
    c.read(settingsProvider.notifier).setGhostMode(false);
    await settle();
    expect(notice(), isA<ViewerReminder>(), reason: 'süresi geçmiş hatırlatma hayalet kapanınca');
  });

  test('kimse görmüyorsa dönemsel hatırlatma yok', () async {
    await emit([_f('a', share: false)]);
    await later(const Duration(days: 60));
    expect(notice(), isNull);
  });

  test('kayıtlar hesaba göre; forget hesabın kayıtlarını siler', () async {
    await emit([_f('a')]);
    expect(prefs.getStringList(ViewerWatch.knownKey('me')), ['a']);

    uid = 'other';
    c.invalidate(currentUidProvider);
    await settle();
    // Hesap değişirken eski hesabın listesiyle karar verilmez.
    expect(notice(), isNull);
    expect(prefs.getStringList(ViewerWatch.knownKey('other')), isNull);
    await emit([_f('z', owner: 'other')]);
    expect(notice(), isNull, reason: 'başka hesabın ilk açılışı da sessiz');
    expect(prefs.getStringList(ViewerWatch.knownKey('other')), ['z']);
    expect(prefs.getStringList(ViewerWatch.knownKey('me')), ['a']);

    await ViewerWatch.forget(prefs, 'me');
    expect(prefs.getKeys().where((k) => k.startsWith('viewers.me.')), isEmpty);
    expect(prefs.getStringList(ViewerWatch.knownKey('other')), ['z']);
  });
}
