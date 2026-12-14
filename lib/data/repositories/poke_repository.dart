import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/poke.dart';

/// Arkadaşlar arası hızlı tepkiler, "Dürt" (D109).
class PokeRepository {
  PokeRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _inbox(String uid) =>
      _db.collection('users').doc(uid).collection('pokes');

  /// [from], arkadaşı [to]'ya [emoji] gönderir. Kurallar: yalnız arkadaşa,
  /// listedeki tepkiler, aynı kişiye en sık [Poke.cooldown]'da bir.
  Future<void> send({required String from, required String to, required String emoji}) =>
      _inbox(to).doc(from).set(Poke.draft(emoji));

  /// Bana gelen tepkiler, eskiden yeniye. Okuma hatasında boş liste.
  Stream<List<Poke>> watchInbox(String uid) => _inbox(uid)
      .snapshots()
      .map((q) => [for (final d in q.docs) Poke.fromMap(d.id, d.data())]
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)))
      .transform(
        StreamTransformer<List<Poke>, List<Poke>>.fromHandlers(
          handleError: (error, stack, sink) => sink.add(const []),
        ),
      );

  /// Gelen kutusunu boşaltır (hesabı silerken).
  Future<void> clearInbox(String uid) async {
    final docs = await _inbox(uid).get(const GetOptions(source: Source.server));
    for (final d in docs.docs) {
      await d.reference.delete();
    }
  }

  /// Arkadaşıma gönderdiğim son tepkinin belgesi (hesabı silerken).
  DocumentReference<Map<String, dynamic>> sentTo(String to, String from) =>
      _inbox(to).doc(from);
}
