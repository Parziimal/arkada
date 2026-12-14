import '../geo/geo.dart';

/// Haritada aranıp bulunan bir yer (kafe, park, istasyon, adres...).
class Place {
  const Place({
    required this.name,
    required this.point,
    this.category,
    this.address,
    this.osmRef,
  });

  final String name;
  final GeoPoint point;

  /// OSM türü (ör. `fast_food`, `cafe`, `park`, `station`), bilinmiyorsa null.
  final String? category;

  /// Okunur adres (sokak, semt, şehir), yoksa null.
  final String? address;

  /// OSM kimliği (`N123`, `W456`): yalnız açılış saati olabilecek yerlerde
  /// (dükkân, kafe, park...); adreslerde ve semtlerde null. Yer kartı açılış
  /// saatlerini bununla sorar (D120).
  final String? osmRef;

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

/// Arama ekranından "Haritada göster" ile dönen sonuçların hepsi (D121).
class PlaceResults {
  const PlaceResults(this.places, {this.category});

  final List<Place> places;

  /// Kategori kısayoluyla arandıysa o (şeritte simgesi görünür).
  final PlaceCategory? category;
}

/// Arama sonucunda yerin yanında gösterilen simge.
String placeEmoji(String? category) => switch (category) {
      'fast_food' => '🍔',
      'restaurant' || 'food_court' => '🍽️',
      'cafe' || 'coffee' => '☕',
      'bar' || 'pub' || 'biergarten' || 'nightclub' => '🍻',
      'ice_cream' || 'confectionery' || 'pastry' || 'bakery' => '🍰',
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

/// Yazmadan "yakındaki bütün kafeler" gibi aramalar için kısayollar (D56).
/// [osm]: Photon'un `include` filtresindeki OSM etiketleri (`anahtar.değer`).
/// Dar tutuldu: `leisure.garden` kilise/saray bahçelerini, `amenity.theatre`
/// "Sinema"da tiyatroları getiriyordu (gerçek Photon denemesi, D56).
/// [osmValues]: sonucun türü (Place.category) bu kümedeyse kategoriye uyar.
enum PlaceCategory {
  cafe('☕', ['amenity.cafe'], 'cafe'),
  food('🍔', ['amenity.restaurant', 'amenity.fast_food', 'amenity.food_court'], 'restaurant'),
  dessert(
    // 🧁 (Emoji 11) Android 9 öncesinde kutucuk görünüyordu; 🍰 her sürümde var.
    '🍰',
    ['amenity.ice_cream', 'shop.bakery', 'shop.pastry', 'shop.confectionery'],
    'dessert',
  ),
  bar('🍻', ['amenity.bar', 'amenity.pub', 'amenity.biergarten'], 'bar'),
  park('🌳', ['leisure.park'], 'park'),
  cinema('🎬', ['amenity.cinema'], 'cinema');

  const PlaceCategory(this.emoji, this.osm, this.keyword);

  final String emoji;
  final List<String> osm;

  /// Kategori filtresi olmayan servislerde (ORS yedeği) aranacak kelime.
  final String keyword;

  /// Bu kategoriye giren OSM değerleri (`cafe`, `fast_food`, `park`...).
  Set<String> get osmValues => {for (final t in osm) t.split('.').last};

  bool matches(Place p) => osmValues.contains(p.category);

  static PlaceCategory? byName(String? name) {
    for (final c in PlaceCategory.values) {
      if (c.name == name) return c;
    }
    return null;
  }
}