import 'dart:async';
import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:arkada_takip/core/auth/auth_service.dart';
import 'package:arkada_takip/core/monitoring/crash_reporter.dart';
import 'package:arkada_takip/core/monitoring/firebase_crash_reporter.dart';
import 'package:arkada_takip/data/repositories/consent_repository.dart';
import 'package:arkada_takip/state/crash_reporting.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:arkada_takip/state/settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCrashReporter implements CrashReporter {
  final applied = <CrashCollection>[];
  final fatals = <Object>[];
  final flutterErrors = <FlutterErrorDetails>[];

  @override
  Future<void> apply(CrashCollection collection) async => applied.add(collection);

  @override
  Future<void> recordFatal(Object error, StackTrace stack) async => fatals.add(error);

  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async =>
      flutterErrors.add(details);
}

/// D73: çökme raporları yalnız güncel rızadan sonra ve Ayarlar açıkken.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('karar: rıza, oturum, Ayarlar', () {
    late StreamController<AuthUser?> auth;
    late StreamController<int?> consent;
    late FakeCrashReporter reporter;
    late ProviderContainer c;

    Future<void> settle() async {
      for (var i = 0; i < 3; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      auth = StreamController<AuthUser?>.broadcast();
      consent = StreamController<int?>.broadcast();
      reporter = FakeCrashReporter();
      c = ProviderContainer(overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        authStateProvider.overrideWith((ref) => auth.stream),
        consentVersionProvider.overrideWith((ref) => consent.stream),
        crashReporterProvider.overrideWithValue(reporter),
      ]);
      c.listen(crashReportingSyncProvider, (_, _) {});
      await settle();
    });

    tearDown(() async {
      c.dispose();
      await auth.close();
      await consent.close();
    });

    test('oturum yüklenirken hiçbir şey yapılmaz (son karar geçerli kalır)', () {
      expect(c.read(crashCollectionProvider), CrashCollection.undecided);
      expect(reporter.applied, isEmpty);
    });

    test('oturum yok → durdur; rıza yüklenirken karar yok', () async {
      auth.add(null);
      await settle();
      expect(reporter.applied, [CrashCollection.paused]);

      auth.add(const AuthUser(uid: 'u1', email: 'a@b.c'));
      await settle();
      expect(c.read(crashCollectionProvider), CrashCollection.undecided);
      expect(reporter.applied, [CrashCollection.paused]);
    });

    test('eski rıza sürümü gönderilmez; güncel rızadan sonra gönderilir', () async {
      auth.add(const AuthUser(uid: 'u1', email: 'a@b.c'));
      await settle();
      consent.add(ConsentRepository.currentVersion - 1);
      await settle();
      expect(reporter.applied, [CrashCollection.paused]);

      consent.add(ConsentRepository.currentVersion);
      await settle();
      expect(reporter.applied, [CrashCollection.paused, CrashCollection.on]);
    });

    test('Ayarlar\'dan kapatılınca vazgeçildi (bekleyenler silinir); açılınca yine gönderilir',
        () async {
      auth.add(const AuthUser(uid: 'u1', email: 'a@b.c'));
      await settle();
      consent.add(ConsentRepository.currentVersion);
      await settle();
      c.read(settingsProvider.notifier).setCrashReports(false);
      await settle();
      c.read(settingsProvider.notifier).setCrashReports(true);
      await settle();
      expect(reporter.applied, [CrashCollection.on, CrashCollection.optedOut, CrashCollection.on]);

      // Çıkış: rıza bilinmiyor, durdurulur.
      auth.add(null);
      await settle();
      expect(reporter.applied.last, CrashCollection.paused);
    });

    test('kapalı ayar uygulama yeniden açılınca da kapalı', () async {
      final prefs = c.read(sharedPrefsProvider);
      await prefs.setBool('crashReports', false);
      c.invalidate(settingsProvider);
      auth.add(const AuthUser(uid: 'u1', email: 'a@b.c'));
      await settle();
      consent.add(ConsentRepository.currentVersion);
      await settle();
      expect(reporter.applied, [CrashCollection.optedOut]);
    });
  });

  group('Crashlytics çağrıları', () {
    late List<String> calls;
    var unsent = true;

    Future<void> run(CrashCollection collection, {bool allowSending = true}) =>
        applyCrashCollection(
          collection,
          allowSending: allowSending,
          setEnabled: (v) async => calls.add('enabled=$v'),
          hasUnsent: () async {
            calls.add('check');
            return unsent;
          },
          sendUnsent: () async => calls.add('send'),
          deleteUnsent: () async => calls.add('delete'),
        );

    setUp(() {
      calls = [];
      unsent = true;
    });

    test('açılınca önce cihazda bekleyenler gönderilir, sonra toplama açılır', () async {
      await run(CrashCollection.on);
      expect(calls, ['check', 'send', 'enabled=true']);
      calls.clear();
      unsent = false;
      await run(CrashCollection.on);
      expect(calls, ['check', 'enabled=true']);
    });

    test('vazgeçince toplama kapanır, bekleyenler silinir', () async {
      await run(CrashCollection.optedOut);
      expect(calls, ['enabled=false', 'check', 'delete']);
    });

    test('rıza yokken yalnız durur: bekleyenler silinmez, gönderilmez', () async {
      await run(CrashCollection.paused);
      expect(calls, ['enabled=false']);
    });

    test('hata ayıklama derlemesi hiç göndermez', () async {
      await run(CrashCollection.on, allowSending: false);
      expect(calls, ['enabled=false']);
    });

    test('karar yokken dokunulmaz', () async {
      await run(CrashCollection.undecided);
      expect(calls, isEmpty);
    });
  });

  group('yakalanmamış hatalar', () {
    late FlutterExceptionHandler? savedFlutter;
    late ErrorCallback? savedPlatform;

    setUp(() {
      savedFlutter = FlutterError.onError;
      savedPlatform = PlatformDispatcher.instance.onError;
    });
    tearDown(() {
      FlutterError.onError = savedFlutter;
      PlatformDispatcher.instance.onError = savedPlatform;
    });

    test('Flutter ve platform hataları rapora gider; önceki davranış korunur', () {
      final printed = <FlutterErrorDetails>[];
      FlutterError.onError = printed.add;
      var previousPlatformCalls = 0;
      PlatformDispatcher.instance.onError = (e, s) {
        previousPlatformCalls++;
        return false;
      };
      final reporter = FakeCrashReporter();
      installCrashHandlers(reporter);

      final details = FlutterErrorDetails(exception: StateError('çizim'));
      FlutterError.reportError(details);
      expect(printed, [details], reason: 'konsola yine yazılır');
      expect(reporter.flutterErrors, [details]);

      final handled = PlatformDispatcher.instance.onError!(StateError('zaman uyumsuz'), StackTrace.current);
      expect(handled, isFalse, reason: 'motor yine günlüğe yazar');
      expect(previousPlatformCalls, 1);
      expect(reporter.fatals.single, isA<StateError>());
    });
  });
}
