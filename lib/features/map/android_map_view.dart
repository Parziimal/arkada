import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Android'de haritanın Flutter'a nasıl gömüleceği (bkz. DECISIONS D36).
///
/// - `hybrid` (varsayılan): Flutter'ın "Hybrid Composition" modu. MapLibre'nin
///   kendi SurfaceView'ı gerçek bir Android görünümü olarak ekranda durur;
///   Flutter arayüzü üstüne ayrı katmanlarda çizilir. Görünüm hiç taşınmaz,
///   kopyalanmaz: arka plandan dönüşte de, sayfa/pencere kapanınca da harita
///   kendi çizdiği gibi görünür.
/// - `texture`: haritayı TextureView'a çizip Flutter'ın doku katmanı olarak
///   birleştirmek (D33). Emülatörde buluşma penceresi kapandıktan sonra
///   görüntünün donduğu görüldü.
/// - `virtual`: eklentinin varsayılanı (SurfaceView + sanal ekran). Uygulama
///   öne her geldiğinde harita boş kalabiliyordu (D33).
///
/// Derlerken `--dart-define=MAP_VIEW=texture|virtual` ile değiştirilebilir.
void configureAndroidMapView() {
  const mode = String.fromEnvironment('MAP_VIEW', defaultValue: 'hybrid');
  switch (mode) {
    case 'texture':
      MapLibreMap.useHybridComposition = true;
    case 'virtual':
      MapLibreMap.useHybridComposition = false;
    default:
      MapLibreMap.useHybridComposition = false;
      MapLibrePlatform.createInstance = HybridCompositionMapLibre.new;
  }
}

/// MapLibre'yi Android'de Hybrid Composition ile gösteren platform sınıfı.
/// (Eklentinin `useHybridComposition` bayrağı adına rağmen bu modu seçmiyor;
/// yalnızca TextureView'a geçiriyor.) iOS'ta eklentinin kendi görünümü kalır.
class HybridCompositionMapLibre extends MapLibreMethodChannel {
  static const _viewType = 'plugins.flutter.io/maplibre_gl';

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return super.buildView(
        creationParams,
        onPlatformViewCreated,
        gestureRecognizers,
      );
    }
    // Yerel tarafta SurfaceView kalsın (TextureView'a gerek yok).
    creationParams['options']?['useHybridComposition'] = false;
    return PlatformViewLink(
      viewType: _viewType,
      surfaceFactory: (context, controller) => AndroidViewSurface(
        controller: controller as AndroidViewController,
        gestureRecognizers:
            gestureRecognizers ??
            const <Factory<OneSequenceGestureRecognizer>>{},
        hitTestBehavior: PlatformViewHitTestBehavior.opaque,
      ),
      onCreatePlatformView: (params) {
        final controller =
            PlatformViewsService.initExpensiveAndroidView(
                id: params.id,
                viewType: _viewType,
                layoutDirection: TextDirection.ltr,
                creationParams: creationParams,
                creationParamsCodec: const StandardMessageCodec(),
                onFocus: () => params.onFocusChanged(true),
              )
              ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
              ..addOnPlatformViewCreatedListener(onPlatformViewCreated);
        unawaited(controller.create());
        return controller;
      },
    );
  }
}
