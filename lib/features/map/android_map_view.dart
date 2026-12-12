import 'package:maplibre_gl/maplibre_gl.dart';

/// Android'de haritanın Flutter'a nasıl gömüleceği (bkz. DECISIONS D36, D84).
///
/// - `hybrid` (varsayılan): SurfaceView + Flutter'ın "Hybrid Composition" modu.
///   MapLibre'nin kendi SurfaceView'ı gerçek bir Android görünümü olarak ekranda
///   durur; Flutter arayüzü üstüne ayrı katmanlarda çizilir. Görünüm hiç
///   taşınmaz, kopyalanmaz: arka plandan dönüşte de, sayfa/pencere kapanınca da
///   harita kendi çizdiği gibi görünür.
/// - `texture`: haritayı TextureView'a çizip Flutter'ın doku katmanı olarak
///   birleştirmek (D33). Emülatörde buluşma penceresi kapandıktan sonra
///   görüntünün donduğu görüldü.
/// - `virtual`: eklentinin varsayılanı (SurfaceView + sanal ekran). Uygulama
///   öne her geldiğinde harita boş kalabiliyordu (D33).
///
/// maplibre_gl 0.28'den beri bu seçim eklentinin `androidView` seçeneğiyle
/// yapılıyor; önceden aynı şeyi kendi platform sınıfımız yapıyordu (D84).
/// Derlerken `--dart-define=MAP_VIEW=texture|virtual` ile değiştirilebilir.
/// iOS'ta etkisi yok.
AndroidMapView androidMapView() {
  const mode = String.fromEnvironment('MAP_VIEW', defaultValue: 'hybrid');
  return switch (mode) {
    'texture' => const AndroidMapView(surface: AndroidMapSurface.textureView),
    'virtual' => const AndroidMapView(),
    _ => const AndroidMapView(composition: AndroidComposition.hybridComposition),
  };
}
