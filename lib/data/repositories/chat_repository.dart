import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/geo/geo.dart';
import '../models/chat_message.dart';

/// Buluşma sohbeti (DECISIONS D122): `meetups/{id}/messages`.
class ChatRepository {
  ChatRepository(this._db);

  final FirebaseFirestore _db;

  /// Bir buluşmada en çok bu kadar mesaj yüklenir (en yeniler).
  static const limit = 200;

  CollectionReference<Map<String, dynamic>> _messages(String meetupId) =>
      _db.collection('meetups').doc(meetupId).collection('messages');

  /// Eskiden yeniye. İzin yoksa (davetli değil) hata yerine boş liste.
  Stream<List<ChatMessage>> watch(String meetupId) => _messages(meetupId)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => [for (final d in q.docs) ChatMessage.fromDoc(d.id, d.data())]
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)))
      .transform(
        StreamTransformer<List<ChatMessage>, List<ChatMessage>>.fromHandlers(
          handleError: (error, stack, sink) => sink.add(const []),
        ),
      );

  Future<void> send({
    required String meetupId,
    required String from,
    required String name,
    required String text,
    required DateTime meetupExpiresAt,
    GeoPoint? at,
  }) =>
      _messages(meetupId).add(ChatMessage.draft(
        from: from,
        name: name,
        text: text,
        meetupExpiresAt: meetupExpiresAt,
        at: at,
      ));

  Future<void> delete(String meetupId, String messageId) =>
      _messages(meetupId).doc(messageId).delete();

  /// Bu buluşmada [uid]'in yazdığı bütün mesajlar (hesap silme, veri indirme).
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> mine(
    String meetupId,
    String uid,
  ) async =>
      (await _messages(meetupId).where('from', isEqualTo: uid).get()).docs;

  /// [uid]'in bu buluşmadaki mesajlarını siler (hesabı silerken).
  Future<void> deleteMine(String meetupId, String uid) async {
    for (final d in await mine(meetupId, uid)) {
      await d.reference.delete();
    }
  }

  /// Bütün mesajları siler (sahibi, buluşmayı silmeden önce).
  Future<void> clear(String meetupId) async {
    for (final d in (await _messages(meetupId).get()).docs) {
      await d.reference.delete();
    }
  }
}
