import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_status.dart';

/// `statuses/{uid}`: "ne yapıyorum" durumu (DECISIONS D53).
class StatusRepository {
  StatusRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('statuses').doc(uid);

  Future<void> set(
    String uid, {
    required String emoji,
    StatusPreset? preset,
    String text = '',
    required int hours,
  }) =>
      _doc(uid).set(UserStatus.draft(
        emoji: emoji,
        preset: preset,
        text: text,
        hours: hours,
      ));

  Future<void> clear(String uid) => _doc(uid).delete();

  /// Durumu dinler. İzin yoksa (paylaşım kapalı / arkadaş değil) hata yerine
  /// `null` yayınlar. Süresi dolmuş olsa da verir: süre sağlayıcıda süzülür.
  Stream<UserStatus?> watch(String uid) {
    return _doc(uid)
        .snapshots()
        .map<UserStatus?>((s) {
          final d = s.data();
          if (!s.exists || d == null) return null;
          return UserStatus.fromMap(uid, d);
        })
        .transform(
          StreamTransformer<UserStatus?, UserStatus?>.fromHandlers(
            handleError: (error, stack, sink) => sink.add(null),
          ),
        );
  }
}
