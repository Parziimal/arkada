import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_user.dart';

/// `invites/{code}` — arkadaşlık davet bağlantısı / QR kodu (D63).
///
/// E-posta ya da telefon paylaşmadan arkadaş eklemenin yolu: bağlantıyı açan
/// kişi sahibine bir arkadaşlık isteği gönderir, sahibi kabul eder. Bağlantı
/// kendiliğinden arkadaş yapmaz: sızan bir bağlantıyla yabancı biri haritada
/// görünemez.
class Invite {
  const Invite({
    required this.code,
    required this.ownerUid,
    required this.ownerName,
    required this.expiresAt,
    this.createdAt,
  });

  final String code;
  final String ownerUid;
  final String ownerName;
  final DateTime expiresAt;
  final DateTime? createdAt;

  /// firestore.rules ile aynı (`^[A-Za-z0-9]{10}$`).
  static const codeLength = 10;

  /// Bağlantı bu süre geçerli; süre dolunca Firestore TTL ile silinir.
  static const lifetime = Duration(hours: 48);

  /// Karıştırılması kolay harfler (0/O, 1/l/I) yok: elle yazılabilsin.
  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';

  /// 57^10 ≈ 3,6·10^17 olasılık: tahminle bulunamaz. Listeleme kurallarda kapalı.
  static String newCode([Random? random]) {
    final r = random ?? Random.secure();
    return String.fromCharCodes(
      List.generate(codeLength, (_) => _alphabet.codeUnitAt(r.nextInt(_alphabet.length))),
    );
  }

  static final _codePattern = RegExp(r'^[A-Za-z0-9]{10}$');

  static bool isValidCode(String code) => _codePattern.hasMatch(code);

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);

  /// Bağlantı yenilenmeli mi (bitmesine az kaldıysa paylaşmak anlamsız).
  bool isStale(DateTime now) => expiresAt.difference(now) < const Duration(hours: 6);

  factory Invite.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Invite(
      code: doc.id,
      ownerUid: d['ownerUid'] as String? ?? '',
      ownerName: d['ownerName'] as String? ?? '',
      expiresAt: (d['expiresAt'] as Timestamp?)?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// [ownerName] kurallardaki sınıra kırpılır.
  static String clipName(String name) {
    final runes = name.trim().runes.toList();
    return runes.length <= AppUser.maxNameLength
        ? name.trim()
        : String.fromCharCodes(runes.take(AppUser.maxNameLength));
  }
}

/// Davet bağlantısı biçimi: `https://<alan>/i/<kod>` ya da `arkada://i/<kod>`.
/// Alan adı Firebase Hosting'in (`<proje>.web.app`); bağlantı uygulama yoksa
/// orada bir "uygulamayı indir / aç" sayfası gösterir.
class InviteLink {
  static Uri build(String host, String code) => Uri(scheme: 'https', host: host, path: '/i/$code');

  /// Gelen bağlantıdaki davet kodu; davet bağlantısı değilse null.
  static String? codeFrom(Uri uri) {
    final List<String> segments;
    if (uri.scheme == 'arkada' && uri.host == 'i') {
      segments = ['i', ...uri.pathSegments];
    } else if (uri.scheme == 'https') {
      segments = uri.pathSegments;
    } else {
      return null;
    }
    final parts = segments.where((s) => s.isNotEmpty).toList();
    if (parts.length != 2 || parts[0] != 'i') return null;
    return Invite.isValidCode(parts[1]) ? parts[1] : null;
  }
}
