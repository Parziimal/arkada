import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/geo/geo.dart';
import '../models/chat_message.dart';

/// İki arkadaş arasındaki son mesaj: ne zaman, kimden (D130).
typedef ChatThread = ({DateTime at, String from});

/// Birebir sohbet (DECISIONS D130).
///
/// - Mesajlar `chats/{a~b}/messages/{mid}`; a ve b küçükten büyüğe.
/// - Her kişinin sohbet dizini `users/{uid}/threads/{peer}`: son mesajın
///   zamanı ve göndereni. Okunmamış rozeti buradan; hesap silerken eski
///   arkadaşlarla yazışmalar da buradan bulunur.
class DirectChatRepository {
  DirectChatRepository(this._db);

  final FirebaseFirestore _db;

  /// Bir sohbette en çok bu kadar mesaj yüklenir (en yeniler).
  static const limit = 200;

  static String chatId(String a, String b) => a.compareTo(b) < 0 ? '$a~$b' : '$b~$a';

  CollectionReference<Map<String, dynamic>> _messages(String a, String b) =>
      _db.collection('chats').doc(chatId(a, b)).collection('messages');

  CollectionReference<Map<String, dynamic>> _threads(String owner) =>
      _db.collection('users').doc(owner).collection('threads');

  /// Eskiden yeniye. İzin yoksa (arkadaş değil) hata yerine boş liste.
  Stream<List<ChatMessage>> watch(String me, String peer) => _messages(me, peer)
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

  /// Mesaj ve iki tarafın dizini tek toplu yazımda.
  Future<void> send({
    required String me,
    required String peer,
    required String name,
    required String text,
    GeoPoint? at,
  }) {
    final batch = _db.batch();
    batch.set(
      _messages(me, peer).doc(),
      ChatMessage.directDraft(from: me, to: peer, name: name, text: text, at: at),
    );
    final thread = {
      'at': FieldValue.serverTimestamp(),
      'from': me,
      'expireAt': Timestamp.fromDate(DateTime.now().add(ChatMessage.keepDirect)),
    };
    batch.set(_threads(peer).doc(me), thread);
    batch.set(_threads(me).doc(peer), thread);
    return batch.commit();
  }

  Future<void> delete(String me, String peer, String messageId) =>
      _messages(me, peer).doc(messageId).delete();

  /// Sohbet dizinim: karşı taraf → son mesaj. Hata olursa boş.
  Stream<Map<String, ChatThread>> watchThreads(String me) => _threads(me)
      .snapshots()
      .map((q) => {
            for (final d in q.docs)
              d.id: (
                // Bekleyen yazımda sunucu zamanı henüz yok: şimdi say.
                at: (d.data()['at'] as Timestamp?)?.toDate() ?? DateTime.now(),
                from: d.data()['from'] as String? ?? '',
              ),
          })
      .transform(
        StreamTransformer<Map<String, ChatThread>, Map<String, ChatThread>>.fromHandlers(
          handleError: (error, stack, sink) => sink.add(const {}),
        ),
      );

  /// Yazıştığım herkes için yazdığım mesajlar: karşı taraf → mesajlar
  /// (veri indirme, hesap silme). Arkadaşlık bitmiş olsa da kendi
  /// mesajlarımı okuyabilirim (kurallar).
  Future<Map<String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>> mine(
    String me, {
    GetOptions? options,
  }) async {
    final out = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    for (final t in (await _threads(me).get(options)).docs) {
      final docs =
          (await _messages(me, t.id).where('from', isEqualTo: me).get(options)).docs;
      out[t.id] = docs;
    }
    return out;
  }

  /// Hesabı silerken: yazdığım bütün mesajlar, karşı taraftaki dizin kaydım
  /// ve kendi dizinim. Karşı tarafın mesajları onun verisi; arkadaşlık
  /// bitince okunamaz, en geç 7 günde TTL ile silinir.
  Future<void> deleteAll(String me) async {
    for (final MapEntry(key: peer, value: docs) in (await mine(me)).entries) {
      for (final d in docs) {
        await d.reference.delete();
      }
      await _threads(peer).doc(me).delete();
      await _threads(me).doc(peer).delete();
    }
  }
}
