import 'package:arkada/core/device/local_alerts.dart';
import 'package:arkada/data/repositories/direct_chat_repository.dart';
import 'package:arkada/data/repositories/meetup_repository.dart';
import 'package:arkada/data/repositories/poke_repository.dart';
import 'package:arkada/state/app_lifecycle.dart';
import 'package:arkada/state/event_alerts.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../widgets/helpers.dart';
import 'location_tracker_test.dart' show setLifecycle;

class FakeAlerts implements LocalAlerts {
  final shown = <({int id, String title, String body, String? route})>[];
  int cancels = 0;
  String? route;

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? route,
  }) async =>
      shown.add((id: id, title: title, body: body, route: route));

  @override
  Future<void> cancelAll() async => cancels++;

  @override
  Future<String?> takeRoute() async {
    final r = route;
    route = null;
    return r;
  }

  @override
  Future<bool> requestPermission() async => true;
}

/// D149: uygulama arka plandayken istek, davet, mesaj ve dürt için yerel
/// bildirim; ön plandayken bildirim yok, dönünce perde temizlenir.
void main() {
  testWidgets('arka planda gelen istek, davet, mesaj ve dürt bildirilir; öncekiler bildirilmez',
      (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final alerts = FakeAlerts();
    final container = ProviderContainer(overrides: [
      backendProvider.overrideWithValue(env.backend),
      sharedPrefsProvider.overrideWithValue(env.prefs),
      localAlertsProvider.overrideWithValue(alerts),
      // Tohum verisi ve ön plandaki olaylar arka plana geçişten önce kalsın.
      alertClockProvider.overrideWithValue(
          () => DateTime.now().add(const Duration(milliseconds: 1))),
    ]);
    addTearDown(container.dispose);
    await setLifecycle(AppLifecycleState.resumed);
    container.listen(friendViewsProvider, (_, _) {});
    container.listen(eventAlertsProvider, (_, _) {});

    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump(const Duration(milliseconds: 10));
      }
    }

    await settle();
    expect(alerts.cancels, greaterThanOrEqualTo(1), reason: 'açılışta perde temizlenir');
    expect(container.read(friendViewsProvider).any((f) => f.user?.displayName == 'Ayşe Yılmaz'),
        isTrue);

    // Ön plandayken gelen dürt bildirim olmaz (haritada kısa not var).
    final pokes = PokeRepository(env.db);
    await pokes.send(from: 'u_ayse', to: 'u_demo', emoji: '👋');
    await settle();
    expect(alerts.shown, isEmpty);

    // Telefon cebe: bildirimler hemen (30 sn tolerans beklenmez).
    await setLifecycle(AppLifecycleState.paused);
    await settle();
    expect(container.read(appVisibleNowProvider), isFalse);
    expect(alerts.shown, isEmpty, reason: 'arka plandan önceki dürt bildirilmez');

    await env.db.collection('friendRequests').doc('u_yeni_u_demo').set({
      'from': 'u_yeni',
      'to': 'u_demo',
      'fromName': 'Yeni Kişi',
      'createdAt': Timestamp.now(),
    });
    await settle();
    await DirectChatRepository(env.db)
        .send(me: 'u_ayse', peer: 'u_demo', name: 'Ayşe Yılmaz', text: 'gizli metin');
    await settle();
    await pokes.send(from: 'u_mehmet', to: 'u_demo', emoji: '🔥');
    await settle();
    await MeetupRepository(env.db).create(
      ownerId: 'u_ayse',
      ownerName: 'Ayşe Yılmaz',
      title: 'Kahve',
      point: const GeoPoint(41.0, 29.0),
      inviteeUids: ['u_demo'],
      duration: const Duration(hours: 2),
    );
    await settle();

    final byBody = {for (final a in alerts.shown) a.body: a};
    expect(alerts.shown, hasLength(4), reason: alerts.shown.toString());
    expect(byBody['Yeni Kişi seni arkadaş olarak eklemek istiyor']?.title, 'Arkadaşlık isteği');
    expect(byBody['Yeni Kişi seni arkadaş olarak eklemek istiyor']?.route, 'friends');
    expect(byBody['Sana mesaj yazdı']?.title, 'Ayşe Yılmaz');
    expect(byBody['Sana mesaj yazdı']?.route, 'chat:u_ayse');
    expect(alerts.shown.any((a) => a.body.contains('gizli metin')), isFalse,
        reason: 'mesaj metni bildirimde yazmaz');
    expect(byBody['Sana 🔥 gönderdi']?.title, startsWith('Mehmet'));
    expect(byBody['Ayşe Yılmaz seni çağırıyor: Kahve']?.route, 'meetups');

    // Demo'nun kendi buluşmasında Ayşe vardı; Deniz isteğimi kabul etti.
    final mine = await MeetupRepository(env.db).create(
      ownerId: 'u_demo',
      ownerName: 'Demo',
      title: 'Sahil',
      point: const GeoPoint(41.0, 29.0),
      inviteeUids: ['u_ayse'],
      duration: const Duration(hours: 2),
    );
    await settle();
    await env.db.doc('meetups/$mine').update({'arrivals.u_ayse': Timestamp.now()});
    await env.db
        .doc('users/u_demo/friends/u_deniz')
        .set({'shareLocation': true, 'since': Timestamp.now()});
    await settle();
    expect(alerts.shown.map((a) => a.body),
        containsAll(['Buluşma noktasına vardı: Sahil', 'Deniz Koç isteğini kabul etti']));
    expect(alerts.shown, hasLength(6));
    alerts.shown.removeRange(4, 6);

    // Yeni bir olay öncekileri tekrar bildirtmez.
    await pokes.send(from: 'u_zeynep', to: 'u_demo', emoji: '❤️');
    await settle();
    expect(alerts.shown, hasLength(5));

    // Dönünce perde temizlenir; ön planda yeni olay bildirilmez.
    final cancels = alerts.cancels;
    await setLifecycle(AppLifecycleState.resumed);
    await settle();
    expect(alerts.cancels, cancels + 1);
    await pokes.send(from: 'u_can', to: 'u_demo', emoji: '🤗');
    await settle();
    expect(alerts.shown, hasLength(5));

    // Ayarlardan kapatılınca arka planda da bildirim yok.
    container.read(settingsProvider.notifier).setEventAlerts(false);
    await setLifecycle(AppLifecycleState.paused);
    await settle();
    await pokes.send(from: 'u_elif', to: 'u_demo', emoji: '😂');
    await settle();
    expect(alerts.shown, hasLength(5));
    expect(env.prefs.getBool('eventAlerts'), isFalse);
    container.dispose();
  });

  testWidgets('ileri saatli buluşma: kabul ettiysem başlamadan önce bir kez hatırlatılır (D153)',
      (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final alerts = FakeAlerts();
    final container = ProviderContainer(overrides: [
      backendProvider.overrideWithValue(env.backend),
      sharedPrefsProvider.overrideWithValue(env.prefs),
      localAlertsProvider.overrideWithValue(alerts),
      alertClockProvider.overrideWithValue(
          () => DateTime.now().add(const Duration(milliseconds: 1))),
    ]);
    addTearDown(container.dispose);
    await setLifecycle(AppLifecycleState.resumed);
    container.listen(friendViewsProvider, (_, _) {});
    container.listen(eventAlertsProvider, (_, _) {});

    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
        await tester.pump(const Duration(milliseconds: 10));
      }
    }

    final repo = MeetupRepository(env.db);
    final starts = DateTime.now().add(const Duration(minutes: 10));
    Future<String> plan(String title) => repo.create(
          ownerId: 'u_ayse',
          ownerName: 'Ayşe Yılmaz',
          title: title,
          point: const GeoPoint(41.0, 29.0),
          inviteeUids: ['u_demo'],
          duration: const Duration(hours: 2),
          startsAt: starts,
        );
    final yes = await plan('Sinema');
    await plan('Davetli kaldım');
    await repo.respond(yes, 'u_demo', true);
    await settle();

    await setLifecycle(AppLifecycleState.paused);
    await settle();
    final time = '${starts.hour.toString().padLeft(2, '0')}:'
        '${starts.minute.toString().padLeft(2, '0')}';
    expect(alerts.shown.map((a) => (a.title, a.body, a.route)),
        [('Sinema', 'Başlangıç $time · yola çıkma vakti', 'meetups')]);

    // Arka plandayken gelen ileri saatli davet saatiyle yazar.
    await repo.create(
      ownerId: 'u_ayse',
      ownerName: 'Ayşe Yılmaz',
      title: 'Kahvaltı',
      point: const GeoPoint(41.0, 29.0),
      inviteeUids: ['u_demo'],
      duration: const Duration(hours: 2),
      startsAt: DateTime.now().add(const Duration(hours: 20)),
    );
    await settle();
    expect(alerts.shown.last.body, startsWith('Ayşe Yılmaz seni çağırıyor: Kahvaltı · Başlangıç: '));
    alerts.shown.removeLast();

    // Öne gelip yeniden arka plana geçince tekrar hatırlatılmaz.
    await setLifecycle(AppLifecycleState.resumed);
    await settle();
    await setLifecycle(AppLifecycleState.paused);
    await settle();
    expect(alerts.shown, hasLength(1));
    container.dispose();
  });
}
