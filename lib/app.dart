import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/repositories/consent_repository.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/profile_setup_screen.dart';
import 'features/auth/sign_in_flow.dart';
import 'features/legal/consent_screen.dart';
import 'features/map/home_map_screen.dart';
import 'features/onboarding/intro_screen.dart';
import 'features/update/update_required_screen.dart';
import 'l10n/gen/app_localizations.dart';
import 'state/crash_reporting.dart';
import 'state/providers.dart';
import 'state/settings_controller.dart';
import 'theme/arkada_theme.dart';

export 'theme/arkada_theme.dart';

class ArkadaApp extends ConsumerWidget {
  const ArkadaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(settingsProvider.select((s) => s.locale));
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final accent = ref.watch(settingsProvider.select((s) => s.accent));
    return MaterialApp(
      title: 'Arkada',
      debugShowCheckedModeBanner: false,
      theme: themeFor(Brightness.light, accent),
      darkTheme: themeFor(Brightness.dark, accent),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const AuthGate(),
    );
  }
}

/// Oturum durumuna göre karşılama / giriş / açık rıza / profil oluşturma / harita.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    // E-postadaki giriş bağlantısı uygulamayı açtığında yakala (D47).
    ref.watch(incomingLinkHandlerProvider);
    // Çökme raporları: rıza ve Ayarlar'a göre aç/kapat (D73).
    ref.watch(crashReportingSyncProvider);
    // Oturum kapalıyken de dinlenir: yeniden girişte duraklatılmış sağlayıcı
    // build sırasında uyanıp hata vermez. Hesap değişince (uid) yeniden
    // yüklenirken önceki kişinin rızası/profili bir kare bile kullanılmaz:
    // isLoading iken açılış ekranı gösterilir.
    final consent = ref.watch(consentVersionProvider);
    final profile = ref.watch(myProfileProvider);
    final introSeen = ref.watch(settingsProvider.select((s) => s.introSeen));
    // Desteklenmeyen sürüm: girişten bile önce (D69).
    if (ref.watch(updateRequiredProvider)) return const UpdateRequiredScreen();
    return auth.when(
      loading: () => const _Splash(),
      error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
      data: (user) {
        if (user == null) {
          // İlk açılışta önce karşılama sayfaları (§4.9, D85).
          return introSeen ? const LoginScreen() : const IntroScreen();
        }
        // Açık rıza (KVKK) profil ve konumdan önce gelir (D42).
        if (consent.isLoading) return const _Splash();
        if ((consent.value ?? 0) < ConsentRepository.currentVersion) {
          return const ConsentScreen();
        }
        if (profile.isLoading) return const _Splash();
        return profile.when(
          loading: () => const _Splash(),
          error: (e, _) => Scaffold(body: Center(child: Text('$e'))),
          data: (p) {
            if (p == null) return ProfileSetupScreen(authUser: user);
            // Arkadaşlarım beni e-posta/telefonla bulabilsin (D37).
            ref.watch(lookupSyncProvider(
              (user.uid, user.email, user.phone, user.emailVerified),
            ));
            return const HomeMapScreen();
          },
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Text('🗺️', style: TextStyle(fontSize: 64)),
        ),
      );
}

/// Arka uç başlatılamazsa (ör. eksik Firebase ayarı) gösterilir.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.error});

  final String error;

  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('😵', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 16),
                  const Text(
                    'Başlatılamadı / Startup failed',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  SelectableText(error, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      );
}
