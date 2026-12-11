import 'package:arkada_takip/app.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/features/auth/login_screen.dart';
import 'package:arkada_takip/features/legal/consent_screen.dart';
import 'package:arkada_takip/features/update/update_required_screen.dart';
import 'package:arkada_takip/state/location_tracker.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _QuietLocation implements LocationSource {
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// D69: desteklenmeyen sürümde "Güncelleme gerekiyor".
void main() {
  final opened = <Uri>[];
  setUp(opened.clear);

  Widget app(TestEnv env, {required int build}) => env.wrap(
        const AuthGate(),
        overrides: [
          appBuildProvider.overrideWithValue(build),
          storeLauncherProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
          locationSourceProvider.overrideWithValue(_QuietLocation()),
        ],
      );

  testWidgets('en düşük sürümün altındaysa girişten önce güncelleme ekranı; mağaza açılır',
      (tester) async {
    final env = await TestEnv.create();
    await env.db.doc('config/app').set({
      'minBuild': 6,
      'storeUrl': 'https://apps.apple.com/app/id123',
    });
    await tester.pumpWidget(app(env, build: 5));
    await _settle(tester);
    expect(find.byType(UpdateRequiredScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('Update required'), findsOneWidget);

    await tester.tap(find.byKey(const Key('update-open-store')));
    expect(opened, [Uri.parse('https://apps.apple.com/app/id123')]);
  });

  testWidgets('uygulama açıkken en düşük sürüm yükselirse hemen engellenir', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(app(env, build: 7));
    await _settle(tester);
    expect(find.byType(ConsentScreen), findsOneWidget);

    await env.db.doc('config/app').set({'minBuild': 7});
    await _settle(tester);
    expect(find.byType(UpdateRequiredScreen), findsNothing, reason: 'aynı sürüm desteklenir');

    await env.db.doc('config/app').set({'minBuild': 8});
    await _settle(tester);
    expect(find.byType(UpdateRequiredScreen), findsOneWidget);
    // Android dışında (bu test makinesi) ve adres verilmemişse düğme yok.
    expect(find.byKey(const Key('update-open-store')), findsNothing);
  });

  testWidgets('geliştirme/demo derlemesi (sürüm bilinmiyor) hiç engellenmez; http adres yok sayılır',
      (tester) async {
    final env = await TestEnv.create();
    await env.db.doc('config/app').set({'minBuild': 999, 'storeUrl': 'http://kotu.example'});
    await tester.pumpWidget(app(env, build: 0));
    await _settle(tester);
    expect(find.byType(UpdateRequiredScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('güncelleme ekranı konum gönderimini durdurur', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const SizedBox();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await ref.read(locationTrackerProvider.notifier).start();
    expect(ref.read(locationTrackerProvider).tracking, isTrue);

    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const UpdateRequiredScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester);
    expect(ref.read(locationTrackerProvider).tracking, isFalse);
  });
}
