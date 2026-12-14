import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/status_reply.dart';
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

  CollectionReference<Map<String, dynamic>> _replies(String owner) =>
      _doc(owner).collection('replies');

  /// Durumu kaldırır; ona gelen yanıtlar da silinir (D65). Önce yanıtlar:
  /// üst belge silinince alt koleksiyon bazı istemcilerde listelenmiyor. Arada
  /// gelen bir yanıt eski duruma bağlı kalır, sayılmaz; TTL siler.
  Future<void> clear(String uid) async {
    await clearReplies(uid);
    await _doc(uid).delete();
  }

  /// Durumuma gelen bütün yanıtları siler (durumu kaldırırken, hesabı silerken).
  Future<void> clearReplies(String owner) async {
    final replies = await _replies(owner).get();
    for (final d in replies.docs) {
      await d.reference.delete();
    }
  }

  /// [owner]'ın etkin durumuna [from] adına yanıt: "Müsaitim"e "Geliyorum 👋"
  /// (D65), öbürlerine "Ben de" (D118); tür durumdan çıkar.
  Future<void> reply(String owner, String from, UserStatus status) =>
      _replies(owner).doc(from).set(StatusReply.draft(status));

  /// Yanıtı geri alır.
  Future<void> cancelReply(String owner, String from) =>
      _replies(owner).doc(from).delete();

  /// [from]'un [owner]'a verdiği yanıt. İzin yoksa ya da yoksa `null`.
  Stream<StatusReply?> watchReply(String owner, String from) => _replies(owner)
      .doc(from)
      .snapshots()
      .map<StatusReply?>((s) {
        final d = s.data();
        return !s.exists || d == null ? null : StatusReply.fromMap(from, d);
      })
      .transform(
        StreamTransformer<StatusReply?, StatusReply?>.fromHandlers(
          handleError: (error, stack, sink) => sink.add(null),
        ),
      );

  /// Durumuma gelen yanıtlar (yalnız sahibi okuyabilir).
  Stream<List<StatusReply>> watchReplies(String owner) => _replies(owner)
      .snapshots()
      .map((q) => [for (final d in q.docs) StatusReply.fromMap(d.id, d.data())])
      .transform(
        StreamTransformer<List<StatusReply>, List<StatusReply>>.fromHandlers(
          handleError: (error, stack, sink) => sink.add(const []),
        ),
      );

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
