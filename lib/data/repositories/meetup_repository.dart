import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/geo/geo.dart';
import '../models/meetup.dart';

class MeetupRepository {
  MeetupRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _meetups =>
      _db.collection('meetups');

  /// Bana ait ya da davet edildiğim buluşmalar (aktif olanlar).
  Stream<List<Meetup>> watchMine(String uid) => _meetups
      .where('invitees', arrayContains: uid)
      .where('active', isEqualTo: true)
      .snapshots()
      .map((s) => s.docs.map(Meetup.fromDoc).toList());

  Stream<Meetup?> watch(String id) => _meetups
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? Meetup.fromDoc(s) : null)
      .handleError((_) {});

  Future<String> create({
    required String ownerId,
    required String ownerName,
    required String title,
    required GeoPoint point,
    required List<String> inviteeUids,
    required Duration duration,
    bool race = false,
    DateTime? startsAt,
  }) async {
    final doc = _meetups.doc();
    final invitees = {ownerId, ...inviteeUids}.toList();
    // İleri saatliyse süre başlangıçtan sayılır (D153).
    final expiresAt = (startsAt ?? DateTime.now()).add(duration);
    await doc.set({
      'ownerId': ownerId,
      'ownerName': ownerName,
      'title': title,
      'lat': point.lat,
      'lng': point.lng,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(expiresAt),
      // Bitişten bir gün sonra kendiliğinden silinir (TTL, D44). Bitiş
      // değiştirilirse (ileride "uzat") bu alan da güncellenmeli.
      'expireAt': Timestamp.fromDate(expiresAt.add(Meetup.ttlAfterEnd)),
      'active': true,
      'invitees': invitees,
      'participants': {
        for (final u in invitees) u: u == ownerId ? 'accepted' : 'invited',
      },
      'progress': <String, dynamic>{},
      'arrivals': <String, dynamic>{},
      if (race) 'race': true,
      if (startsAt != null) 'startsAt': Timestamp.fromDate(startsAt),
    });
    return doc.id;
  }

  Future<void> respond(String meetupId, String uid, bool accept) =>
      _meetups.doc(meetupId).update({
        'participants.$uid': accept ? 'accepted' : 'declined',
      });

  /// Kendi mesafe/ETA bilgimi yayınlarım (bkz. DECISIONS D10).
  Future<void> publishProgress(
    String meetupId,
    String uid,
    MeetupProgress progress,
  ) =>
      _meetups.doc(meetupId).update({'progress.$uid': progress.toMap()});

  /// Noktaya vardığım an (sunucu saati). Kurallar bunu bir kez, yalnız
  /// kabul etmiş katılımcının kendisi için ve buluşma sürerken kabul eder (D67).
  Future<void> markArrived(String meetupId, String uid) =>
      _meetups.doc(meetupId).update({
        'arrivals.$uid': FieldValue.serverTimestamp(),
      });

  /// Sadece sahibi bitirebilir.
  Future<void> end(String meetupId) =>
      _meetups.doc(meetupId).update({'active': false});
}
