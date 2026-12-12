import 'package:arkada/app.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/monitoring/crash_reporter.dart';
import 'package:arkada/data/repositories/consent_repository.dart';
import 'package:arkada/features/legal/consent_screen.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/state/crash_reporting.dart';
import 'package:arkada/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _Reporter implements CrashReporter {
  final applied = <CrashCollection>[];
  @override
  Future<void> apply(CrashCollection collection) async => applied.add(collection);
  @override
  Future<void> recordFatal(Object error, StackTrace stack) async {}
  @override
  Future<void> recordFlutterError(FlutterErrorDetails details) async {}
}

class _Location implements LocationSource {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.whileInUse;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.whileInUse;
  @override
  Future<void> openSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<LocationSample?> current() async => null;
  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      const Stream.empty();
}

/// D73: çökme raporları rıza ekranında anlatılır, rızadan sonra açılır,
/// Ayarlar'dan kapatılır.
void main() {
  testWidgets('rıza ekranı anlatır; rızadan önce durur, onaydan sonra gönderilir', (tester) async {
    final env = await TestEnv.create();
    await signInByLink(env.auth, 'yeni@x.com');
    final reporter = _Reporter();
    await tester.pumpWidget(env.wrap(
      const AuthGate(),
      overrides: [crashReporterProvider.overrideWithValue(reporter)],
    ));
    await tester.pumpAndSettle();

    expect(find.byType(ConsentScreen), findsOneWidget);
    expect(find.textContaining('sent to Google Firebase Crashlytics'), findsOneWidget);
    expect(find.textContaining('You can turn this off in Settings'), findsOneWidget);
    expect(reporter.applied, [CrashCollection.paused]);

    for (final k in ['consent-age', 'consent-accept', 'consent-terms', 'consent-continue']) {
      await tester.tap(find.byKey(Key(k)));
      await tester.pumpAndSettle();
    }
    expect(find.byType(ConsentScreen), findsNothing);
    expect(reporter.applied, [CrashCollection.paused, CrashCollection.on]);
  });

  testWidgets('Ayarlar: anahtar kapatınca vazgeçilir, açınca yine gönderilir', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await env.db
        .doc('users/u_demo/private/consent')
        .set({'version': ConsentRepository.currentVersion});
    final reporter = _Reporter();
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, ref, _) {
        ref.watch(crashReportingSyncProvider);
        return const SettingsScreen();
      }),
      overrides: [
        crashReporterProvider.overrideWithValue(reporter),
        locationSourceProvider.overrideWithValue(_Location()),
      ],
    ));
    await tester.pumpAndSettle();
    expect(reporter.applied, [CrashCollection.on]);

    final tile = find.byKey(const Key('crash-reports-switch'));
    // Dokunulabilir olana kadar (kurulmuş ama ekran dışında kalmasın).
    await tester.scrollUntilVisible(tile.hitTestable(), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Crash reports'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(env.prefs.getBool('crashReports'), isFalse);
    expect(reporter.applied, [CrashCollection.on, CrashCollection.optedOut]);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(reporter.applied, [CrashCollection.on, CrashCollection.optedOut, CrashCollection.on]);
  });
}
