import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_location.dart';

class LocationRepository {
  LocationRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('locations').doc(uid);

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

  /// Bir arkadaşın konumunu dinler. İzin yoksa (paylaşım kapalı / arkadaş değil)
  /// hata yerine `null` yayınlar.
  Stream<UserLocation?> watch(String uid) {
    return _doc(uid)
        .snapshots()
        .map<UserLocation?>((s) {
          final d = s.data();
          if (!s.exists || d == null || d['lat'] == null) return null;
          return UserLocation.fromMap(uid, d);
        })
        .transform(
          StreamTransformer<UserLocation?, UserLocation?>.fromHandlers(
            handleError: (error, stack, sink) => sink.add(null),
          ),
        );
  }
}
