import 'dart:convert';

/// Arkadaş çemberi (§5.8, D124): "Aile", "Okul" gibi, yalnız bu telefonda.
/// Arkadaşlar hangi çemberde olduklarını görmez; sunucuda karşılığı yok.
class FriendCircle {
  const FriendCircle({
    required this.id,
    required this.name,
    required this.emoji,
    this.members = const {},
  });

  final String id;
  final String name;
  final String emoji;

  /// Üyelerin uid'leri. Arkadaşlıktan çıkan biri burada kalabilir; ekranlar
  /// yalnız hâlâ arkadaş olanları gösterir.
  final Set<String> members;

  static const maxCircles = 10;
  static const maxName = 30;

  /// Seçilebilen simgeler. Eski Android'de kutu çıkmasın diye birleşik
  /// (ZWJ) emojiler yok (D109'daki 🫶 gibi).
  static const emojis = ['👪', '🎓', '💼', '⚽', '🎉', '🏠', '❤️', '⭐'];

  FriendCircle copyWith({String? name, String? emoji, Set<String>? members}) => FriendCircle(
        id: id,
        name: name ?? this.name,
        emoji: emoji ?? this.emoji,
        members: members ?? this.members,
      );

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'members': [...members]..sort(),
      };

  static FriendCircle? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], name = j['name'], emoji = j['emoji'], members = j['members'];
    if (id is! String || name is! String || emoji is! String) return null;
    return FriendCircle(
      id: id,
      name: name,
      emoji: emoji,
      members: {
        if (members is List)
          for (final m in members)
            if (m is String) m,
      },
    );
  }
}

String encodeCircles(List<FriendCircle> circles) =>
    jsonEncode([for (final c in circles) c.toJson()]);

/// Bozuk ya da eski biçimli kayıt boş liste döner (uygulama çökmesin).
List<FriendCircle> decodeCircles(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final list = jsonDecode(raw);
    if (list is! List) return const [];
    return List.unmodifiable([
      for (final j in list) ?FriendCircle.fromJson(j),
    ]);
  } catch (_) {
    return const [];
  }
}
