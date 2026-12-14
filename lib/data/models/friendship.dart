import 'package:cloud_firestore/cloud_firestore.dart';

/// `users/{ownerUid}/friends/{friendUid}`
///
/// [shareLocation]: sahibi (ownerUid) konumunu bu arkadaşla paylaşıyor mu.
/// [approx]: paylaşıyorsa yalnız semt kadarını mı (~1 km, D110). Alan
/// yoksa tam konum (eski belgeler ve yeni arkadaşlıklar).
/// [noStatus]: sahibi "durumumu görmesin" dedi mi (D136). Alan yoksa konumu
/// gören arkadaş durumu da görür.
class Friendship {
  const Friendship({
    required this.ownerUid,
    required this.friendUid,
    required this.shareLocation,
    this.approx = false,
    this.noStatus = false,
    this.since,
  });

  final String ownerUid;
  final String friendUid;
  final bool shareLocation;
  final bool approx;
  final bool noStatus;
  final DateTime? since;

  /// Bu arkadaş benim konumumu yalnız semt olarak mı görüyor.
  bool get seesApprox => shareLocation && approx;

  /// Bu arkadaş durumumu görüyor mu (kurallardaki showsStatusTo).
  bool get seesStatus => shareLocation && !noStatus;

  factory Friendship.fromDoc(
    String ownerUid,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? const {};
    return Friendship(
      ownerUid: ownerUid,
      friendUid: doc.id,
      shareLocation: d['shareLocation'] as bool? ?? true,
      approx: d['approx'] as bool? ?? false,
      noStatus: d['noStatus'] as bool? ?? false,
      since: (d['since'] as Timestamp?)?.toDate(),
    );
  }
}

/// `friendRequests/{from}_{to}`
class FriendRequest {
  const FriendRequest({
    required this.from,
    required this.to,
    required this.fromName,
    this.toName,
    this.createdAt,
  });

  final String from;
  final String to;
  final String fromName;
  final String? toName;
  final DateTime? createdAt;

  String get id => idFor(from, to);

  static String idFor(String from, String to) => '${from}_$to';

  /// Yanıtlanmayan istek bu süre sonra kendiliğinden silinir (TTL, D44).
  static const ttl = Duration(days: 30);

  factory FriendRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return FriendRequest(
      from: d['from'] as String,
      to: d['to'] as String,
      fromName: d['fromName'] as String? ?? '',
      toName: d['toName'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() => {
        'from': from,
        'to': to,
        'fromName': fromName,
        if (toName != null) 'toName': toName,
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(DateTime.now().add(ttl)),
      };
}
