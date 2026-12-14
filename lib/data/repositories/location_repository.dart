import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/geo/geo.dart';
import '../models/user_location.dart';

class LocationRepository {
  LocationRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('locations').doc(uid);

  /// "Yalnız semt" gören arkadaşlar için yuvarlanmış konum (D110).
  DocumentReference<Map<String, dynamic>> approxDoc(String uid) =>
      _db.collection('approxLocations').doc(uid);

  /// Bu süre boyunca güncellenmeyen son konum kendiliğinden silinir
  /// (Firestore TTL politikası `locations.expireAt`, DECISIONS D44). Uygulamayı
  /// çıkış yapmadan bırakan birinin konumu sonsuza dek kalmasın.
  static const ttl = Duration(days: 7);

  Future<void> publish(UserLocation location) => _doc(location.uid).set({
        ...location.toMap(),
        'expireAt': Timestamp.fromDate(location.updatedAt.add(ttl)),
      });

  /// Hayalet mod: konum belgesi tamamen silinir.
  Future<void> clear(String uid) => _doc(uid).delete();

  /// Yaklaşık konum: yalnız hücre merkezi ve zaman; doğruluk, hız, yön yok
  /// (yürüyüp yürümediği de semt kadar belirsiz kalsın).
  Future<void> publishApprox(String uid, GeoPoint cell, DateTime at) =>
      approxDoc(uid).set({
        'lat': cell.lat,
        'lng': cell.lng,
        'updatedAt': Timestamp.fromDate(at),
        'expireAt': Timestamp.fromDate(at.add(ttl)),
      });

  Future<void> clearApprox(String uid) => approxDoc(uid).delete();

  /// Bir arkadaşın konumunu dinler. İzin yoksa (paylaşım kapalı / arkadaş değil)
  /// hata yerine `null` yayınlar.
  Stream<UserLocation?> watch(String uid) => _watch(_doc(uid), UserLocation.fromMap);

  /// Arkadaşın yaklaşık konumu (bana "yalnız semt" açtıysa).
  Stream<UserLocation?> watchApprox(String uid) =>
      _watch(approxDoc(uid), UserLocation.approxFromMap);

  Stream<UserLocation?> _watch(
    DocumentReference<Map<String, dynamic>> doc,
    UserLocation Function(String uid, Map<String, dynamic> d) parse,
  ) {
    return doc
        .snapshots()
        .map<UserLocation?>((s) {
          final d = s.data();
          if (!s.exists || d == null || d['lat'] == null) return null;
          return parse(doc.id, d);
        })
        .transform(
          StreamTransformer<UserLocation?, UserLocation?>.fromHandlers(
            handleError: (error, stack, sink) => sink.add(null),
          ),
        );
  }
}
