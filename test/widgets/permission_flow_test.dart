import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/features/sharing/permission_flow.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:arkada_takip/state/settings_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// İzinleri adım adım veren sahte konum kaynağı.
class StepLocationSource implements LocationSource {
  LocationAccess access = LocationAccess.denied;
  final requests = <bool>[];
  int settingsOpened = 0;
  int locationSettingsOpened = 0;

  @override
  Future<LocationAccess> checkAccess() async => access;

  @override
  Future<LocationAccess> requestAccess({bool background = false}) async {
    requests.add(background);
    access = background ? LocationAccess.always : LocationAccess.whileInUse;
    return access;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;

  @override
  Future<LocationSample?> current() async =>
      LocationSample(point: const GeoPoint(40.98, 29.03), time: DateTime.now());

  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      const Stream.empty();
}

void main() {
  testWidgets(
    'izin akışı: önce açıklama + "kullanırken", sonra açıklama + "her zaman", '
    'ilk kurulumda bir kez bildirim izni; ikinci açılışta hiçbir şey sorulmaz',
    (tester) async {
      final env = await TestEnv.create();
      final source = StepLocationSource();
      var notificationAsks = 0;
      late WidgetRef ref;
      await tester.pumpWidget(env.wrap(
        Consumer(builder: (context, r, _) {
          ref = r;
          return Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => runPermissionFlow(context, r),
                child: const Text('start'),
              ),
            ),
          );
        }),
        overrides: [
          locationSourceProvider.overrideWithValue(source),
          notificationPermissionProvider.overrideWithValue(() async {
            notificationAsks++;
            return true;
          }),
        ],
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('start'));
      await tester.pumpAndSettle();
      expect(find.text('📍'), findsOneWidget); // neden açıklaması
      await tester.tap(find.widgetWithText(FilledButton, 'Allow'));
      await tester.pumpAndSettle();
      expect(find.text('🌙'), findsOneWidget); // arka plan açıklaması
      await tester.tap(find.widgetWithText(FilledButton, 'Allow'));
      await tester.pumpAndSettle();

      expect(source.requests, [false, true]); // önce ön plan, sonra arka plan
      expect(source.settingsOpened, 0); // ayrıca ayarlar sayfası açılmaz
      expect(notificationAsks, 1);
      expect(ref.read(settingsProvider).onboardingDone, isTrue);

      // İkinci açılış: izinler zaten var → diyalog yok, tekrar sorulmaz.
      await tester.tap(find.text('start'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(notificationAsks, 1);
    },
  );

  testWidgets('arka plan reddedilirse arka plan paylaşımı kapanır, bildirim sorulmaz',
      (tester) async {
    final env = await TestEnv.create();
    final source = StepLocationSource()..access = LocationAccess.whileInUse;
    var notificationAsks = 0;
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return Scaffold(
          body: TextButton(
            onPressed: () => runPermissionFlow(context, r),
            child: const Text('start'),
          ),
        );
      }),
      overrides: [
        locationSourceProvider.overrideWithValue(source),
        notificationPermissionProvider.overrideWithValue(() async {
          notificationAsks++;
          return true;
        }),
      ],
    ));
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
    expect(find.text('🌙'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Not now'));
    await tester.pumpAndSettle();
    expect(source.requests, isEmpty);
    expect(ref.read(settingsProvider).backgroundSharing, isFalse);
    expect(notificationAsks, 0);
  });
}
