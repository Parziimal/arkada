import '../geo/geo.dart';

/// Haritada aranıp bulunan bir yer (kafe, park, istasyon, adres...).
class Place {
  const Place({
    required this.name,
    required this.point,
    this.category,
    this.address,
  });

  final String name;
  final GeoPoint point;

  /// OSM türü (ör. `fast_food`, `cafe`, `park`, `station`), bilinmiyorsa null.
  final String? category;

  /// Okunur adres (sokak, semt, şehir), yoksa null.
  final String? address;

  String get emoji => placeEmoji(category);

  @override
  bool operator ==(Object other) =>
      other is Place &&
      other.name == name &&
      (other.point.lat - point.lat).abs() < 1e-6 &&
      (other.point.lng - point.lng).abs() < 1e-6;

  @override
  int get hashCode => Object.hash(
        name,
        (point.lat * 1e5).round(),
        (point.lng * 1e5).round(),
      );

  @override
  String toString() => 'Place($name, ${point.lat}, ${point.lng})';
}

/// Arama sonucunda yerin yanında gösterilen simge.
String placeEmoji(String? category) => switch (category) {
      'fast_food' => '🍔',
      'restaurant' || 'food_court' => '🍽️',
      'cafe' || 'coffee' => '☕',
      'bar' || 'pub' || 'biergarten' || 'nightclub' => '🍻',
      'ice_cream' || 'confectionery' || 'pastry' || 'bakery' => '🧁',
      'park' || 'garden' || 'nature_reserve' || 'playground' => '🌳',
      'station' || 'subway_entrance' || 'halt' || 'tram_stop' => '🚇',
      'bus_stop' || 'bus_station' => '🚌',
      'ferry_terminal' || 'pier' => '⛴️',
      'hospital' || 'clinic' || 'doctors' => '🏥',
      'pharmacy' => '💊',
      'school' || 'college' || 'kindergarten' => '🏫',
      'university' => '🎓',
      'library' => '📚',
      'cinema' || 'theatre' || 'arts_centre' => '🎬',
      'museum' || 'gallery' || 'attraction' || 'viewpoint' => '🏛️',
      'hotel' || 'hostel' || 'guest_house' => '🏨',
      'mall' || 'department_store' || 'supermarket' || 'convenience' => '🛍️',
      'bank' || 'atm' => '🏦',
      'fuel' => '⛽',
      'parking' => '🅿️',
      'place_of_worship' || 'mosque' => '🕌',
      'sports_centre' || 'fitness_centre' || 'stadium' || 'pitch' => '🏟️',
      'beach' => '🏖️',
      'city' || 'town' || 'village' || 'suburb' || 'neighbourhood' ||
      'quarter' || 'locality' || 'district' =>
        '🏙️',
      'house' || 'residential' || 'apartments' || 'building' || 'address' => '🏠',
      _ => '📍',
    };
