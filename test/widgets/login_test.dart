import 'package:arkada_takip/app.dart';
import 'package:arkada_takip/features/auth/login_screen.dart';
import 'package:arkada_takip/features/auth/sign_in_flow.dart';
import 'package:arkada_takip/features/legal/consent_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Future<void> _enter(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('login-id')), text);
  await tester.tap(find.byKey(const Key('login-continue')));
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final f = find.byKey(Key(key));
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void _clipboard(WidgetTester tester, String? text) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => call.method == 'Clipboard.getData' ? {'text': text} : null,
  );
}

void main() {
  testWidgets('geçersiz giriş: hata gösterilir, bir şey gönderilmez', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const LoginScreen()));
    await tester.pumpAndSettle();
    await _enter(tester, '0532 123');
    expect(find.textContaining('Enter a valid phone number'), findsOneWidget);
    expect(find.byKey(const Key('sms-code')), findsNothing);
    await _enter(tester, 'ayse@ornek');
    expect(find.textContaining('Enter a valid phone number'), findsOneWidget);
  });

  testWidgets('telefon: SMS kodu; yanlış kod hata, doğru kodla giriş', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    await _enter(tester, '0555 000 00 02'); // Mehmet'in demo numarası
    expect(find.text('We sent a 6-digit code to +90 555 000 00 02.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('sms-code')), '000000');
    await tester.pumpAndSettle();
    expect(find.text('The code is wrong.'), findsOneWidget);
    expect(env.auth.currentUser, isNull);

    await _tapKey(tester, 'demo-inbox'); // demo: kodu doldurur ve doğrular
    expect(env.auth.currentUser?.uid, 'u_mehmet');
  });

  testWidgets('telefon: numarayı değiştir başa döner, yazılan kalır', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const LoginScreen()));
    await tester.pumpAndSettle();
    await _enter(tester, '05550000002');
    await _tapKey(tester, 'change-target');
    expect(find.byKey(const Key('login-id')), findsOneWidget);
    expect(find.text('05550000002'), findsOneWidget);
  });

  testWidgets('e-posta: bağlantı gönderilir; bağlantıya dokununca yeni hesap açılır', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    await _enter(tester, 'Yeni@Ornek.com');
    expect(find.text('We emailed a sign-in link to yeni@ornek.com.'), findsOneWidget);
    expect(env.prefs.getString('signInEmail'), 'yeni@ornek.com');

    // Kullanıcı e-postadaki bağlantıya dokundu → uygulama bağlantıyla açıldı.
    env.links.open((await env.auth.demoInbox('yeni@ornek.com'))!);
    await tester.pumpAndSettle();
    expect(env.auth.currentUser?.email, 'yeni@ornek.com');
    expect(env.prefs.getString('signInEmail'), isNull, reason: 'adres girişten sonra silinir');
    // Yeni hesap: önce açık rıza.
    expect(find.byType(ConsentScreen), findsOneWidget);
  });

  testWidgets('e-posta: Firebase\'in sarmaladığı bağlantı da tanınır', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    await _enter(tester, 'demo@arkada.app');
    final inner = (await env.auth.demoInbox('demo@arkada.app'))!;
    env.links.open(
      'https://proje.firebaseapp.com/__/auth/links?link=${Uri.encodeComponent(inner)}',
    );
    await tester.pumpAndSettle();
    expect(env.auth.currentUser?.uid, 'u_demo');
  });

  testWidgets('e-posta: bağlantı başka cihazda açıldıysa adres sorulur', (tester) async {
    final env = await TestEnv.create();
    await env.auth.sendSignInLink('demo@arkada.app');
    final link = (await env.auth.demoInbox('demo@arkada.app'))!;
    // Uygulama bu bağlantıyla soğuk açıldı; bu cihazda bekleyen adres yok.
    env.links.initialLink = Uri.parse(link);
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    expect(find.text('Which email address was this sign-in link sent to?'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('link-email')), 'baska@x.com');
    await _tapKey(tester, 'link-email-continue');
    expect(find.text('This link was sent to a different email address.'), findsOneWidget);
    expect(env.auth.currentUser, isNull);

    await tester.enterText(find.byKey(const Key('link-email')), 'demo@arkada.app');
    await _tapKey(tester, 'link-email-continue');
    expect(env.auth.currentUser?.uid, 'u_demo');
  });

  testWidgets('e-posta: tarayıcıda açılan bağlantı kopyalanıp yapıştırılabilir', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    await _enter(tester, 'demo@arkada.app');

    _clipboard(tester, 'merhaba');
    await _tapKey(tester, 'paste-link');
    expect(find.textContaining('No sign-in link on the clipboard'), findsOneWidget);

    _clipboard(tester, (await env.auth.demoInbox('demo@arkada.app'))!);
    await _tapKey(tester, 'paste-link');
    expect(env.auth.currentUser?.uid, 'u_demo');
  });

  testWidgets('e-posta: kullanılmış bağlantı reddedilir', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    await _enter(tester, 'demo@arkada.app');
    env.links.open('https://arkada.demo/giris?mode=signIn&oobCode=eski');
    await tester.pumpAndSettle();
    expect(find.textContaining('invalid or has expired'), findsOneWidget);
    expect(env.auth.currentUser, isNull);
  });

  testWidgets('tekrar gönder 60 sn bekletir', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const LoginScreen()));
    await tester.pumpAndSettle();
    await _enter(tester, 'demo@arkada.app');
    TextButton resend() => tester.widget<TextButton>(find.byKey(const Key('resend')));
    expect(resend().onPressed, isNull);
    expect(find.textContaining('Resend ('), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
    final flow = container.read(signInFlowProvider.notifier);
    final sent = container.read(signInFlowProvider).sentAt!;
    flow.clock = () => sent.add(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 1));
    expect(resend().onPressed, isNotNull);
    expect(find.text('Resend link'), findsOneWidget);
  });
}
