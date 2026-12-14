import 'package:arkada/core/auth/mock_auth_service.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/auth/reauth_flow.dart';
import 'package:arkada/features/auth/sign_in_flow.dart';
import 'package:arkada/features/settings/account_actions.dart';
import 'package:arkada/features/settings/reauth_screen.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Hesap silmeden önce çıkış yapmadan kimlik doğrulama (D135).
void main() {
  testWidgets('e-posta hesabı: bağlantıyla doğrulanır, silme aynı yerde sürer', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    env.auth.requireRecentLogin = true;
    await tester.pumpWidget(env.wrap(
      const _WithIncomingLinks(child: SettingsScreen()),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocationSource())],
    ));
    await tester.pumpAndSettle();

    final tile = find.byKey(const Key('delete-account'));
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    // Önce kimlik sorulur; çıkış önerilmez.
    expect(find.byKey(const Key('reauth-needed')), findsOneWidget);
    expect(find.text("Confirm it's you first"), findsOneWidget);
    expect(find.text('Sign out'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-screen')), findsNothing);
    expect(env.auth.currentUser?.uid, 'u_demo');

    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reauth-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-screen')), findsOneWidget);
    expect(find.textContaining('one-time link to demo@arkada.app'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reauth-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-link-sent')), findsOneWidget);
    expect(find.text('We emailed a confirmation link to demo@arkada.app.'), findsOneWidget);
    // Tekrar gönderme bir süre kapalı.
    expect(
      tester.widget<TextButton>(find.byKey(const Key('reauth-resend'))).onPressed,
      isNull,
    );

    // Başka bir adrese giden bağlantı işe yaramaz; oturum değişmez.
    await env.auth.sendSignInLink('baska@ornek.com');
    env.links.open((await env.auth.demoInbox('baska@ornek.com'))!);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-error')), findsOneWidget);
    expect(find.byKey(const Key('reauth-screen')), findsOneWidget);
    expect(env.auth.currentUser?.uid, 'u_demo');
    expect(env.auth.needsRecentLoginToDelete, isTrue);

    // Doğru bağlantı: ekran kapanır, silme onayı hemen gelir.
    env.links.open((await env.auth.demoInbox('demo@arkada.app'))!);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-screen')), findsNothing);
    expect(env.auth.needsRecentLoginToDelete, isFalse);
    expect(env.auth.currentUser?.uid, 'u_demo');
    expect(find.text('Delete your account?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-delete-account')));
    await tester.pumpAndSettle();
    expect(env.auth.currentUser, isNull);
    expect(find.text('Your account has been deleted.'), findsOneWidget);
    expect((await env.db.doc('users/u_demo').get()).exists, isFalse);
  });

  testWidgets('telefon hesabı: SMS koduyla doğrulanır; yanlış kod geçmez', (tester) async {
    final env = await TestEnv.create();
    const phone = '+905551112233';
    final v = await env.auth.startPhoneSignIn(phone);
    final me = await v.confirm(MockAuthService.demoSmsCode);
    env.auth.requireRecentLogin = true;
    await tester.pumpWidget(env.wrap(const _DeleteButton()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reauth-start')));
    await tester.pumpAndSettle();
    expect(find.text("We'll text a one-time code to $phone."), findsOneWidget);
    await tester.tap(find.byKey(const Key('reauth-send')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-code')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('reauth-code')), '000000');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-error')), findsOneWidget);
    expect(env.auth.needsRecentLoginToDelete, isTrue);

    // Demo "gelen kutusu" kodu doldurur ve doğrular.
    await tester.tap(find.byKey(const Key('reauth-demo-inbox')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-screen')), findsNothing);
    expect(env.auth.needsRecentLoginToDelete, isFalse);
    expect(find.text('Delete your account?'), findsOneWidget);
    // Vazgeçince hiçbir şey silinmez, oturum açık kalır.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(env.auth.currentUser?.uid, me.uid);
  });

  testWidgets('geri dönülürse bekleyen bağlantı yok sayılır', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    env.auth.requireRecentLogin = true;
    await tester.pumpWidget(env.wrap(const _WithIncomingLinks(child: _DeleteButton())));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reauth-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reauth-send')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-screen')), findsNothing);
    expect(find.text('Delete your account?'), findsNothing);

    env.links.open((await env.auth.demoInbox('demo@arkada.app'))!);
    await tester.pumpAndSettle();
    // Bağlantı kullanılmadı: hâlâ doğrulama gerekiyor, oturum aynı.
    expect(env.auth.needsRecentLoginToDelete, isTrue);
    expect(env.auth.currentUser?.uid, 'u_demo');
    expect(find.text('Delete your account?'), findsNothing);
  });

  test('oturum açıkken gelen bağlantı yalnız doğrulama beklenirken kullanılır', () async {
    final env = await TestEnv.create();
    final c = ProviderContainer(overrides: [
      backendProvider.overrideWithValue(env.backend),
      sharedPrefsProvider.overrideWithValue(env.prefs),
      linkSourceProvider.overrideWithValue(env.links),
    ]);
    addTearDown(c.dispose);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    env.auth.requireRecentLogin = true;
    await env.auth.sendSignInLink('demo@arkada.app');
    final link = (await env.auth.demoInbox('demo@arkada.app'))!;

    // Doğrulama ekranı kapalı: bağlantı giriş bağlantısı sayılır ama işlenmez.
    expect(await c.read(signInFlowProvider.notifier).handleLink(link), isTrue);
    expect(c.read(reauthFlowProvider).step, ReauthStep.idle);
    expect(env.auth.needsRecentLoginToDelete, isTrue);

    final flow = c.read(reauthFlowProvider.notifier)..begin();
    expect(c.read(reauthFlowProvider).target, 'demo@arkada.app');
    await flow.send();
    expect(c.read(reauthFlowProvider).step, ReauthStep.checkEmail);
    // Panoda bağlantı yoksa anlaşılır hata.
    await flow.pasteLink('merhaba');
    expect(c.read(reauthFlowProvider).error, isNotNull);
    // Sarılmış bağlantı da çözülür (…/__/auth/links?link=<asıl>).
    final fresh = (await env.auth.demoInbox('demo@arkada.app'))!;
    await flow.pasteLink(
      'https://arkada.page.link/__/auth/links?link=${Uri.encodeComponent(fresh)}',
    );
    expect(c.read(reauthFlowProvider).step, ReauthStep.done);
    expect(env.auth.needsRecentLoginToDelete, isFalse);
    expect(env.auth.currentUser?.uid, 'u_demo');
  });

  testWidgets('hesapta e-posta da telefon da yoksa açıklama gösterilir', (tester) async {
    final env = await TestEnv.create();
    // Oturum kapanmışsa (ör. başka cihazdan) hedef yok.
    await tester.pumpWidget(env.wrap(const ReauthScreen()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reauth-no-target')), findsOneWidget);
    expect(find.byKey(const Key('reauth-send')), findsNothing);
  });
}

/// AuthGate'in yaptığı gibi gelen bağlantıları dinler.
class _WithIncomingLinks extends ConsumerWidget {
  const _WithIncomingLinks({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(incomingLinkHandlerProvider);
    return child;
  }
}

class _DeleteButton extends ConsumerWidget {
  const _DeleteButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: Center(
          child: FilledButton(
            key: const Key('delete'),
            onPressed: () => confirmAndDeleteAccount(context, ref),
            child: const Text('delete'),
          ),
        ),
      );
}

class _QuietLocationSource implements LocationSource {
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
