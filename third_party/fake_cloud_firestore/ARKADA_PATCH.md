# fake_cloud_firestore 4.5.0 — Arkada yaması

Kaynak: https://pub.dev/packages/fake_cloud_firestore (lisans: LICENSE, değiştirilmedi).

Tek değişiklik: `lib/src/mock_field_value_factory_platform.dart` içindeki
`MockFieldValueFactoryPlatform`, `MockPlatformInterfaceMixin` yerine
`FieldValueFactoryPlatform`'dan türetildi. Neden: `FakeFirebaseFirestore()` kurucusu bu sınıfı
`FieldValueFactoryPlatform.instance` olarak atıyor; mixin release derlemede
"`MockPlatformInterfaceMixin` is not intended for use in release builds." hatası veriyor ve
uygulama içi demo modu release APK'da açılamıyordu.

Örnek, test ve platform klasörleri boyutu küçültmek için çıkarıldı.
