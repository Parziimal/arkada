import 'dart:math' as math;
import 'dart:convert';

import 'package:maplibre_gl/maplibre_gl.dart';

import '../../core/geo/geo.dart';
import '../../core/map_style/map_style.dart';
import '../../data/models/app_user.dart';
import '../../widgets/avatar_renderer.dart';

/// Haritada gösterilecek bir kişi.
class PersonMarker {
  const PersonMarker({
    required this.user,
    required this.point,
    this.isMe = false,
    this.stale = false,
  });

  final AppUser user;
  final GeoPoint point;
  final bool isMe;
  final bool stale;

  String get imageId => 'avatar-${user.uid}-${stale ? 's' : 'f'}${isMe ? '-me' : ''}';

  /// Görsel değişti mi anlamak için imza.
  String get imageSignature => [
        user.displayName,
        user.emoji,
        user.colorValue,
        user.photoBase64?.hashCode,
        stale,
        isMe,
      ].join('|');
}

class MeetupMarker {
  const MeetupMarker({required this.id, required this.title, required this.point});

  final String id;
  final String title;
  final GeoPoint point;
}

LatLng toLatLng(GeoPoint p) => LatLng(p.lat, p.lng);
GeoPoint toGeo(LatLng p) => GeoPoint(p.latitude, p.longitude);

/// Avatar / buluşma / rota katmanlarını yönetir. GeoJSON kaynakları sadece
/// veri değiştiğinde güncellenir.
class MapLayers {
  MapLayers(this.controller);

  final MapLibreMapController controller;

  static const peopleSource = 'people';
  static const peopleLayer = 'people-layer';
  static const meetupSource = 'meetups';
  static const meetupLayer = 'meetups-layer';
  static const routeSource = 'route';
  static const routeLayer = 'route-layer';
  static const routeCasingLayer = 'route-casing';
  static const meetupPinImage = 'meetup-pin';

  bool _ready = false;
  final _imageSignatures = <String, String>{};
  String? _lastPeople;
  String? _lastMeetups;
  String? _lastRoute;

  bool get ready => _ready;

  Future<void> init() async {
    _ready = false;
    _imageSignatures.clear();
    _lastPeople = _lastMeetups = _lastRoute = null;
    const empty = {'type': 'FeatureCollection', 'features': <dynamic>[]};
    await controller.addImage(meetupPinImage, await AvatarRenderer.renderMeetupPin());

    await controller.addGeoJsonSource(routeSource, empty);
    await controller.addLineLayer(
      routeSource,
      routeCasingLayer,
      const LineLayerProperties(
        lineColor: '#FFFFFF',
        lineWidth: 10,
        lineCap: 'round',
        lineJoin: 'round',
      ),
      enableInteraction: false,
    );
    await controller.addLineLayer(
      routeSource,
      routeLayer,
      const LineLayerProperties(
        lineColor: '#FF8FAB',
        lineWidth: 6,
        lineCap: 'round',
        lineJoin: 'round',
      ),
      enableInteraction: false,
    );

    await controller.addGeoJsonSource(meetupSource, empty);
    await controller.addSymbolLayer(
      meetupSource,
      meetupLayer,
      const SymbolLayerProperties(
        iconImage: meetupPinImage,
        iconSize: 0.55,
        iconAnchor: 'bottom',
        iconAllowOverlap: true,
        textField: ['get', 'title'],
        textFont: ['Noto Sans Bold'],
        textSize: 12,
        textOffset: [0, 0.4],
        textAnchor: 'top',
        textColor: '#C2416B',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 1.5,
        textAllowOverlap: false,
      ),
    );

    await controller.addGeoJsonSource(peopleSource, empty);
    await controller.addSymbolLayer(
      peopleSource,
      peopleLayer,
      const SymbolLayerProperties(
        iconImage: ['get', 'icon'],
        iconSize: 0.5,
        iconAnchor: 'bottom',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        symbolSortKey: ['get', 'sort'],
        textField: ['get', 'name'],
        textFont: ['Noto Sans Bold'],
        textSize: 12,
        textOffset: [0, 0.3],
        textAnchor: 'top',
        textColor: '#4A3F55',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 1.6,
        textOptional: true,
      ),
    );
    _ready = true;
  }

  Future<void> setPeople(List<PersonMarker> people) async {
    if (!_ready) return;
    for (final p in people) {
      if (_imageSignatures[p.imageId] != p.imageSignature) {
        _imageSignatures[p.imageId] = p.imageSignature;
        await controller.addImage(
          p.imageId,
          await AvatarRenderer.render(p.user, faded: p.stale, highlight: p.isMe),
        );
      }
    }
    final fc = {
      'type': 'FeatureCollection',
      'features': [
        for (final p in people)
          {
            'type': 'Feature',
            'id': p.user.uid,
            'properties': {
              'uid': p.user.uid,
              'icon': p.imageId,
              'name': p.isMe ? '' : p.user.displayName.split(' ').first,
              'sort': p.isMe ? 1 : 0,
            },
            'geometry': {
              'type': 'Point',
              'coordinates': [p.point.lng, p.point.lat],
            },
          },
      ],
    };
    final json = jsonEncode(fc);
    if (json == _lastPeople) return;
    _lastPeople = json;
    await controller.setGeoJsonSource(peopleSource, fc);
  }

  Future<void> setMeetups(List<MeetupMarker> meetups) async {
    if (!_ready) return;
    final fc = {
      'type': 'FeatureCollection',
      'features': [
        for (final m in meetups)
          {
            'type': 'Feature',
            'id': m.id,
            'properties': {'meetupId': m.id, 'title': m.title},
            'geometry': {
              'type': 'Point',
              'coordinates': [m.point.lng, m.point.lat],
            },
          },
      ],
    };
    final json = jsonEncode(fc);
    if (json == _lastMeetups) return;
    _lastMeetups = json;
    await controller.setGeoJsonSource(meetupSource, fc);
  }

  Future<void> setRoute(List<GeoPoint>? points, {bool dashed = false}) async {
    if (!_ready) return;
    final fc = {
      'type': 'FeatureCollection',
      'features': [
        if (points != null && points.length >= 2)
          {
            'type': 'Feature',
            'properties': <String, dynamic>{},
            'geometry': {
              'type': 'LineString',
              'coordinates': [for (final p in points) [p.lng, p.lat]],
            },
          },
      ],
    };
    final json = jsonEncode(fc) + dashed.toString();
    if (json == _lastRoute) return;
    _lastRoute = json;
    await controller.setGeoJsonSource(routeSource, fc);
    await controller.setLayerProperties(
      routeLayer,
      LineLayerProperties(
        lineDasharray: dashed ? [1.5, 1.5] : [1, 0],
        lineColor: '#FF8FAB',
        lineWidth: 6,
        lineCap: 'round',
        lineJoin: 'round',
      ),
    );
  }

  /// 2D ↔ 3D bina görünümü.
  Future<void> setBuildings3d(bool on) async {
    await controller.setLayerVisibility(MapStyleBuilder.building3dLayer, on);
    await controller.setLayerVisibility(MapStyleBuilder.building2dLayer, !on);
  }

  /// Tıklanan noktadaki kişi/buluşmayı bulur.
  Future<({String? uid, String? meetupId})> hitTest(
    math.Point<double> point,
  ) async {
    try {
      final features = await controller.queryRenderedFeatures(
        point,
        [peopleLayer, meetupLayer],
        null,
      );
      for (final f in features) {
        final props = (f is Map ? f['properties'] : null) as Map?;
        if (props == null) continue;
        if (props['uid'] != null) return (uid: props['uid'] as String, meetupId: null);
        if (props['meetupId'] != null) {
          return (uid: null, meetupId: props['meetupId'] as String);
        }
      }
    } catch (_) {}
    return (uid: null, meetupId: null);
  }
}
