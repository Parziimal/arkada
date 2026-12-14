import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

/// Testlerde yerel haritanın yerine geçen platform (maplibre_gl 0.28).
///
/// 0.28'den beri eklenti yerel tarafla yöntem kanalı yerine Pigeon iletileriyle
/// konuşuyor; kanal sahteleri artık araya girmiyor. Testler bunun yerine
/// [MapLibrePlatform.createInstance] ile bu sınıfı kurar.
///
/// - Varsayılan: harita yerinde düz bir zemin; görünüm "oluşmaz", denetleyici
///   kurulmaz (ekran testleri için).
/// - [create] true: görünüm oluşur, denetleyici kurulur. Uygulamanın kaynak
///   yazımları [geoJsonWrites]'a kaydedilir; stil yüklemesi
///   `onMapStyleLoadedPlatform(null)` ile tetiklenir.
///
/// Testin özel olarak beklemediği bütün çağrılar boş yanıtla tamamlanır.
class FakeMapPlatform extends MapLibrePlatform {
  FakeMapPlatform({
    this.background = const Color(0xFFEDE7F6),
    this.create = false,
    this.viewId = 7,
  });

  final Color background;
  final bool create;
  final int viewId;

  /// `setGeoJsonSource` ile yazılan GeoJSON'lar, kaynak adına göre (JSON metni).
  final geoJsonWrites = <String, List<String>>{};

  bool _created = false;

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) {
    if (create && !_created) {
      _created = true;
      scheduleMicrotask(() => onPlatformViewCreated(viewId));
    }
    return ColoredBox(color: background);
  }

  @override
  Future<void> initPlatform(int id) async {}

  @override
  Future<void> setGeoJsonSource(String sourceId, Map<String, dynamic> geojson) async {
    (geoJsonWrites[sourceId] ??= []).add(jsonEncode(geojson));
  }

  @override
  Future<List> queryRenderedFeatures(
    Point<double> point,
    List<String> layerIds,
    List<Object>? filter,
  ) async =>
      const [];

  @override
  Future<List> queryRenderedFeaturesInRect(
    Rect rect,
    List<String> layerIds,
    String? filter,
  ) async =>
      const [];

  /// Kamera çağrıları sırayla: `animate` (kayarak) ya da `move` (doğrudan).
  final cameraCalls = <String>[];

  /// Kamera güncellemelerinin JSON'u sırayla (ör. `['newLatLngZoom', [lat, lng], 17]`).
  final cameraUpdates = <Object?>[];

  @override
  Future<bool?> animateCamera(CameraUpdate cameraUpdate, {Duration? duration}) async {
    cameraCalls.add('animate');
    cameraUpdates.add(cameraUpdate.toJson());
    return true;
  }

  @override
  Future<bool?> moveCamera(CameraUpdate cameraUpdate) async {
    cameraCalls.add('move');
    cameraUpdates.add(cameraUpdate.toJson());
    return true;
  }

  /// `setLayerVisibility` ile verilen son görünürlük, katman kimliğine göre.
  final visibility = <String, bool>{};

  @override
  Future<void> setLayerVisibility(String layerId, bool visible) async {
    visibility[layerId] = visible;
  }

  /// Eklenen katmanlar, kimliğine göre: kaynak, özellikler ve süzgeç.
  final layers = <String, ({String source, Map<String, dynamic> properties, Object? filter})>{};

  static const _layerMethods = {
    #addCircleLayer, #addSymbolLayer, #addLineLayer, #addFillLayer, #addFillExtrusionLayer,
  };

  /// Geri kalan bütün yöntemler (kaynak/katman/görsel ekleme vb.) boş yanıt verir.
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (_layerMethods.contains(invocation.memberName)) {
      final [source as String, id as String, props as Map<String, dynamic>, ...] =
          invocation.positionalArguments;
      layers[id] = (source: source, properties: props, filter: invocation.namedArguments[#filter]);
    }
    return invocation.isMethod ? Future<Null>.value() : super.noSuchMethod(invocation);
  }
}
