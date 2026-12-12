import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Uygulamaya gömülü Nunito yazı tipinin lisansı (SIL OFL 1.1, D103).
/// Paket lisanslarını Flutter kendisi ekliyor; varlık olarak gelen yazı
/// tipininkini biz ekliyoruz. Lisans sayfası açılınca okunur.
void registerFontLicense() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Nunito'], text);
  });
}
