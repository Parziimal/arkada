import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/friend_circle.dart';
import 'providers.dart';

/// Arkadaş çemberleri (§5.8, D124): hesap başına, yalnız bu telefonda.
class MyCircles extends Notifier<List<FriendCircle>> {
  static String keyFor(String uid) => 'circles.$uid';

  @override
  List<FriendCircle> build() {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return const [];
    return decodeCircles(ref.read(sharedPrefsProvider).getString(keyFor(uid)));
  }

  /// Yeni çember; sınır doluysa ya da ad boşsa null.
  String? add(String name, String emoji, {Set<String> members = const {}}) {
    final n = _clean(name);
    if (n.isEmpty || state.length >= FriendCircle.maxCircles) return null;
    final id = 'c${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
    _save([...state, FriendCircle(id: id, name: n, emoji: emoji, members: members)]);
    return id;
  }

  void rename(String id, String name, String emoji) {
    final n = _clean(name);
    if (n.isEmpty) return;
    _update(id, (c) => c.copyWith(name: n, emoji: emoji));
  }

  void setMember(String id, String uid, bool member) => _update(
        id,
        (c) => c.copyWith(members: member ? {...c.members, uid} : ({...c.members}..remove(uid))),
      );

  void remove(String id) {
    _save([for (final c in state) if (c.id != id) c]);
    if (ref.read(activeCircleIdProvider) == id) {
      ref.read(activeCircleIdProvider.notifier).select(null);
    }
  }

  static String _clean(String name) {
    final t = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length > FriendCircle.maxName ? t.substring(0, FriendCircle.maxName) : t;
  }

  void _update(String id, FriendCircle Function(FriendCircle) f) =>
      _save([for (final c in state) c.id == id ? f(c) : c]);

  void _save(List<FriendCircle> circles) {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    state = List.unmodifiable(circles);
    final prefs = ref.read(sharedPrefsProvider);
    if (circles.isEmpty) {
      prefs.remove(keyFor(uid));
    } else {
      prefs.setString(keyFor(uid), encodeCircles(circles));
    }
  }

  /// Hesap silinince telefonda kalan çemberler de gitsin.
  static Future<void> forget(SharedPreferences prefs, String uid) => prefs.remove(keyFor(uid));
}

final myCirclesProvider = NotifierProvider<MyCircles, List<FriendCircle>>(MyCircles.new);

/// Haritada ve arkadaş listesinde seçili çember (null: herkes). Uygulama
/// yeniden açılınca herkes görünür: "arkadaşlarım nerede" şaşkınlığı olmasın.
class ActiveCircleId extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(currentUidProvider);
    return null;
  }

  void select(String? id) => state = id;
}

final activeCircleIdProvider = NotifierProvider<ActiveCircleId, String?>(ActiveCircleId.new);

/// Seçili çember (silinmişse null).
final activeCircleProvider = Provider<FriendCircle?>((ref) {
  final id = ref.watch(activeCircleIdProvider);
  if (id == null) return null;
  for (final c in ref.watch(myCirclesProvider)) {
    if (c.id == id) return c;
  }
  return null;
});
