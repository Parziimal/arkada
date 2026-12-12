// Gerçek ilk açılış izin akışı (Android cihaz/emülatör). Sahte konum YOK:
// gerçek Geolocator, gerçek sistem izin diyalogları, gerçek bildirim izni,
// gerçek ön plan servisi.
//
// Uygulamanın kendi açıklama diyaloglarına (📍, 🌙) bu test dokunur. Sistem
// pencerelerine ("Uygulama kullanılırken", "Her zaman izin ver" ayar sayfası,
// bildirim "İzin ver") CI betiği uiautomator ile dokunur:
//   scripts/ci/system_dialogs.py  (scripts/ci/e2e.sh başlatır)
// `E2E_PROBE:<ad>` satırında betik `dumpsys` ile servis/bildirim durumunu kaydeder;
// `E2E_ACTION:home` satırında uygulamayı arka plana atar, sonra geri getirir.
//
// Bekleme süreleri cömert: CI emülatöründe GPU yok (yazılımsal çizim); bir kare
// saniyeler sürebiliyor, sistem diyaloğu 20-30 sn geç açılabiliyor. Süreler
// yalnızca bir şey yavaşsa harcanır.
//
// Çalıştırma: flutter test integration_test/permissions_test.dart -d <cihaz>

import 'dart:async';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/notification_permission.dart';
import 'package:arkada/features/legal/consent_screen.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/main.dart' as app;
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:integration_test/integration_test.dart';

/// Emülatörün `geo fix` başlangıç noktası (Kadıköy).
const _gpsStart = GeoPoint(40.9876, 29.0287);

final _failures = <String>[];

void check(String name, bool ok, [String detail = '']) {
  final line = detail.isEmpty ? name : '$name ($detail)';
  if (!ok) _failures.add(line);
  debugPrint(ok ? 'E2E_PASS: $line' : 'E2E_FAIL: $line');
}

/// Uygulama ön plandaysa kare çizerek, arka plandayken (sistem ayar sayfası
/// açıkken kare çizilmez) sadece bekleyerek [cond] doğru olana kadar bekler.
Future<bool> waitLive(
  WidgetTester t,
  FutureOr<bool> Function() cond, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    try {
      if (await cond()) return true;
    } catch (e) {
      debugPrint('E2E_WARN: $e');
    }
    if (SchedulerBinding.instance.framesEnabled) {
      await t.pump(const Duration(milliseconds: 250));
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  return false;
}

Future<void> checkpoint(WidgetTester t, String name) async {
  await waitLive(t, () => false, timeout: const Duration(milliseconds: 1200));
  debugPrint('E2E_CHECKPOINT:$name');
  await waitLive(t, () => false, timeout: const Duration(milliseconds: 3000));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'İlk açılış: gerçek konum + bildirim izinleri, ön plan servisi, arka planda paylaşım',
    (tester) async {
      await app.runArkada();

      final demoChip = find.byKey(const Key('demo-u_demo'));
      // Karşılama sayfaları (D85): temiz kurulumda girişten önce; atlanır.
      final skip = find.byKey(const Key('intro-skip'));
      await waitLive(
        tester,
        () => demoChip.evaluate().isNotEmpty || skip.evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      if (skip.evaluate().isNotEmpty) {
        await tester.tap(skip);
        await waitLive(tester, () => false, timeout: const Duration(milliseconds: 800));
      }
      check(
        'giriş ekranı açıldı',
        await waitLive(
          tester,
          () => demoChip.evaluate().isNotEmpty,
          timeout: const Duration(seconds: 60),
        ),
      );
      check(
        'başlangıçta konum izni yok (temiz kurulum)',
        await Geolocator.checkPermission() == LocationPermission.denied,
        '${await Geolocator.checkPermission()}',
      );
      await tester.scrollUntilVisible(
        demoChip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(demoChip);

      final homeFinder = find.byType(HomeMapScreen);
      // Açık rıza ekranı (D42): ilk girişte gelir.
      final consentFinder = find.byType(ConsentScreen);
      await waitLive(
        tester,
        () => homeFinder.evaluate().isNotEmpty || consentFinder.evaluate().isNotEmpty,
      );
      if (consentFinder.evaluate().isNotEmpty) {
        check('açık rıza ekranı konum izninden önce geldi',
            await Geolocator.checkPermission() == LocationPermission.denied);
        await tester.tap(find.byKey(const Key('consent-age')));
        await tester.tap(find.byKey(const Key('consent-accept')));
        await tester.tap(find.byKey(const Key('consent-terms')));
        await waitLive(tester, () => false, timeout: const Duration(milliseconds: 500));
        await tester.tap(find.byKey(const Key('consent-continue')));
      }
      check(
        'demo hesabıyla giriş → harita',
        await waitLive(tester, () => homeFinder.evaluate().isNotEmpty),
      );
      final container = ProviderScope.containerOf(tester.element(homeFinder));

      // 1) Uygulamanın açıklaması → sistemin "konum" diyaloğu.
      final explain = find.text('📍');
      final explained = await waitLive(
        tester,
        () => explain.evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      check(
        'konum izni istenmeden önce NEDEN açıklandı (📍 diyaloğu)',
        explained,
      );
      if (explained) {
        await checkpoint(tester, '01_explain_location');
        await tester.tap(find.widgetWithText(FilledButton, 'Allow'));
      }
      // Sistem diyaloğuna betik "While using the app" diye dokunur.

      // 2) Arka plan açıklaması → Android 11+ ayar sayfası ("Allow all the time").
      final explainBg = find.text('🌙');
      final bgExplained = await waitLive(
        tester,
        () => explainBg.evaluate().isNotEmpty,
        timeout: const Duration(seconds: 150),
      );
      check(
        'arka plan izni istenmeden önce açıklandı (🌙 diyaloğu)',
        bgExplained,
      );
      if (bgExplained) {
        await checkpoint(tester, '02_explain_background');
        await tester.tap(find.widgetWithText(FilledButton, 'Allow'));
      }
      // Ayar sayfasında betik "Allow all the time" seçip geri döner; ardından
      // bildirim izni diyaloğunda "Allow" der.

      final onboarded = await waitLive(
        tester,
        () => container.read(settingsProvider).onboardingDone,
        timeout: const Duration(seconds: 180),
      );
      check('izin akışı tamamlandı', onboarded);
      final perm = await Geolocator.checkPermission();
      check(
        'konum izni: HER ZAMAN (arka plan dahil)',
        perm == LocationPermission.always,
        '$perm',
      );
      check(
        'bildirim izni verildi (Android 13+)',
        await requestNotificationPermission(),
      );

      // 3) Gerçek GPS (emülatörün geo fix'i) → takip + yükleme.
      final tracker = container.read(locationTrackerProvider.notifier);
      TrackerState s() => container.read(locationTrackerProvider);
      check(
        'konum takibi başladı (arka plan modunda)',
        await waitLive(
          tester,
          () => s().tracking && s().background,
          timeout: const Duration(seconds: 60),
        ),
        'tracking=${s().tracking} background=${s().background} access=${s().access}',
      );
      check(
        'gerçek GPS konumu alındı',
        await waitLive(
          tester,
          () => s().me != null,
          timeout: const Duration(seconds: 90),
        ),
      );
      final me = s().me?.point;
      check(
        'GPS konumu emülatörün konumu (Kadıköy)',
        me != null && haversineMeters(me, _gpsStart) < 3000,
        me == null
            ? 'yok'
            : '${me.lat.toStringAsFixed(5)},${me.lng.toStringAsFixed(5)}',
      );
      final backend = container.read(backendProvider);
      check(
        'konum sunucuya yüklendi',
        await waitLive(
          tester,
          () async => (await backend.db.doc('locations/u_demo').get()).exists,
          timeout: const Duration(seconds: 60),
        ),
      );
      await checkpoint(tester, '03_map_after_permissions');
      // Android 12+ konum türündeki ön plan servisinin bildirimini 10 sn'ye
      // kadar geciktirir (kısa süren servisler bildirim göstermesin diye).
      // Servis yeni başladıysa bildirim listesi henüz boştur: bekle, sonra bak.
      await waitLive(tester, () => false, timeout: const Duration(seconds: 12));
      debugPrint('E2E_PROBE:fg');
      await waitLive(tester, () => false, timeout: const Duration(seconds: 6));

      // 4) Uygulama arka planda: paylaşım sürüyor mu? (betik HOME'a basar,
      // ~85 sn bekler, servis/bildirimi kaydeder, uygulamayı geri getirir.)
      // Takipçi dakikada bir "kalp atışı" yapar; o anda akışı yeniden kurmak
      // isterse (hareketsizlik değişince) eski kod bunu arka planda yapıyor,
      // Android 12+ ön plan servisini reddediyor ve paylaşım duruyordu (D35).
      // Uygulama arka plana geçince bu isteği oluştur: sıradaki kalp atışı
      // (en geç 60 sn sonra) arka planda olacak.
      final before = s().lastUploadAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final sentHomeAt = DateTime.now();
      debugPrint('E2E_ACTION:home');
      final wentBackground = await waitLive(
        tester,
        () =>
            SchedulerBinding.instance.lifecycleState !=
            AppLifecycleState.resumed,
        timeout: const Duration(seconds: 40),
      );
      check('uygulama arka plana alındı', wentBackground);
      tracker.debugRequestRestart();
      final requestedAt = DateTime.now();
      final afterHeartbeat = requestedAt.add(const Duration(seconds: 62));
      DateTime? uploadInBackground;
      DateTime? uploadAfterHeartbeat;
      await waitLive(tester, () {
        final u = s().lastUploadAt;
        final inBackground =
            SchedulerBinding.instance.lifecycleState !=
            AppLifecycleState.resumed;
        if (uploadInBackground == null &&
            u != null &&
            u.isAfter(before) &&
            u.isAfter(sentHomeAt) &&
            inBackground) {
          uploadInBackground = u;
        }
        if (uploadAfterHeartbeat == null &&
            u != null &&
            u.isAfter(afterHeartbeat) &&
            inBackground) {
          uploadAfterHeartbeat = u;
        }
        return SchedulerBinding.instance.lifecycleState ==
                AppLifecycleState.resumed &&
            DateTime.now().difference(sentHomeAt) > const Duration(seconds: 10);
      }, timeout: const Duration(seconds: 160));
      check(
        'uygulama arka plandayken konum yüklemeye devam etti',
        uploadInBackground != null,
        'son yükleme: ${s().lastUploadAt}',
      );
      check(
        'arka planda 1 dakikadan sonra da (kalp atışından sonra) yükleme sürdü',
        uploadAfterHeartbeat != null,
        uploadAfterHeartbeat == null
            ? 'istek ${requestedAt.toIso8601String()}, son yükleme ${s().lastUploadAt}'
            : 'istekten ${uploadAfterHeartbeat!.difference(requestedAt).inSeconds} sn sonra',
      );
      check(
        'uygulama ön plana geri geldi',
        SchedulerBinding.instance.lifecycleState == AppLifecycleState.resumed,
      );
      await checkpoint(tester, '04_back_in_app');

      // 5) Hayalet mod: servis ve bildirim kapanmalı (pil + gizlilik).
      container.read(settingsProvider.notifier).setGhostMode(true);
      check(
        'hayalet modda arka plan takibi kapandı',
        await waitLive(
          tester,
          () => !s().background,
          timeout: const Duration(seconds: 15),
        ),
      );
      await waitLive(tester, () => false, timeout: const Duration(seconds: 3));
      debugPrint('E2E_PROBE:ghost');
      await waitLive(tester, () => false, timeout: const Duration(seconds: 6));
      container.read(settingsProvider.notifier).setGhostMode(false);
      await waitLive(
        tester,
        () => s().background,
        timeout: const Duration(seconds: 15),
      );
      await tracker.refreshAccess();
      check(
        'hayalet mod kapanınca paylaşım geri geldi',
        s().background && s().tracking,
      );

      // CI: sistem pencerelerine dokunan betik (uiautomator) dursun ve onun
      // açtığı erişilebilirlik bağlantısı kapansın. Test bu bağlantı açıkken
      // biterse Flutter'ın test çerçevesi "SemanticsHandle açık kaldı" diye
      // testi düşürüyor (uygulamayla ilgisi yok; run 22'de görüldü).
      debugPrint('E2E_ACTION:stop_dialogs');
      final a11yOff = await waitLive(
        tester,
        () => !tester.binding.platformDispatcher.semanticsEnabled,
        timeout: const Duration(seconds: 45),
      );
      if (!a11yOff) {
        debugPrint('E2E_INFO: erişilebilirlik hâlâ açık (uiautomator?)');
      }

      debugPrint('E2E_SUMMARY: ${_failures.length} hata');
      expect(_failures, isEmpty, reason: _failures.join('\n'));
    },
    timeout: const Timeout(Duration(minutes: 14)),
  );
}
