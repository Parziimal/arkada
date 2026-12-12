import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Sürüm derlemesinde bir ekran parçası çizilirken hata olursa Flutter'ın gri
/// kutusu yerine bu kart görünür (GELISTIRME_PLANI §8 "Hata sınırları", D95).
/// Hata ayrıca Crashlytics'e gider (D73, `installCrashHandlers`). Hata ayıklama
/// derlemesinde Flutter'ın ayrıntılı kırmızı ekranı kalır.
void installFriendlyErrorWidget() {
  if (kDebugMode) return;
  ErrorWidget.builder = (details) => FriendlyError(details: details);
}

/// "Bu bölüm gösterilemedi" kartı: yeniden dene (aynı parçayı bir daha
/// çizer) ve, geri gidilebiliyorsa, ana ekrana dön.
///
/// Ağacın herhangi bir yerinde, bozuk bir ortamda çizilebilir: uygulamanın
/// çevirilerine, temasına ya da bir Material atasına dayanmaz; dar bir yerde
/// yalnız bir simge gösterir.
class FriendlyError extends StatelessWidget {
  const FriendlyError({super.key, this.details});

  final FlutterErrorDetails? details;

  static const _ink = Color(0xFF5B4B63);
  static const _card = Color(0xFFFFF0F4);
  static const _accent = Color(0xFFC2185B);

  bool _turkish(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode ??
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return code != 'en';
  }

  /// Hatası olan parçayı (bu kartın hemen üstündeki öğe) yeniden çizer.
  static void _retry(BuildContext context) {
    context.visitAncestorElements((e) {
      e.markNeedsBuild();
      return false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tr = _turkish(context);
    final nav = Navigator.maybeOf(context);
    final canGoHome = nav != null && nav.canPop();
    return Directionality(
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      child: Material(
        type: MaterialType.transparency,
        // Dikkat: içteki bağlam değil, bu kartın kendi bağlamı (yeniden
        // dene, hatası olan üst öğeyi bulmak için onu kullanır).
        child: LayoutBuilder(
          builder: (_, c) {
            if (c.maxWidth < 180 || c.maxHeight < 120) {
              return Semantics(
                label: tr ? 'Gösterilemedi' : 'Could not be shown',
                child: const Center(
                  child: Icon(Icons.error_outline_rounded, color: _accent, size: 20),
                ),
              );
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Container(
                  key: const Key('friendly-error'),
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('😕', style: TextStyle(fontSize: 36)),
                        const SizedBox(height: 8),
                        Text(
                          tr ? 'Bu bölüm gösterilemedi' : "This part couldn't be shown",
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr
                              ? 'Bir hata oldu. Kayıt edildi; tekrar deneyebilirsin.'
                              : 'Something went wrong. It was recorded; you can try again.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _ink, fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            TextButton(
                              key: const Key('friendly-error-retry'),
                              style: TextButton.styleFrom(
                                foregroundColor: _accent,
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: () => _retry(context),
                              child: Text(tr ? 'Tekrar dene' : 'Try again'),
                            ),
                            if (canGoHome)
                              TextButton(
                                key: const Key('friendly-error-home'),
                                style: TextButton.styleFrom(
                                  foregroundColor: _accent,
                                  minimumSize: const Size(48, 48),
                                ),
                                onPressed: () => nav.popUntil((r) => r.isFirst),
                                child: Text(tr ? 'Ana ekrana dön' : 'Back to home'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
