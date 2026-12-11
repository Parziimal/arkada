import 'dart:async';

/// Bağlantı durumu akışını yumuşatır (D64): "çevrimdışı" ancak [delay] boyunca
/// sürerse iletilir, "çevrimiçi" hemen. Açılışta Firestore'un ilk anlık
/// görüntüsü önbellekten gelir; kısa kopmalarda şerit yanıp sönmesin.
Stream<bool> settledOnline(Stream<bool> online, {Duration delay = const Duration(seconds: 5)}) {
  late StreamController<bool> out;
  StreamSubscription<bool>? sub;
  Timer? pending;
  bool? last;

  void emit(bool v) {
    if (last == v) return;
    last = v;
    out.add(v);
  }

  out = StreamController<bool>(
    onListen: () {
      sub = online.listen(
        (v) {
          if (v) {
            pending?.cancel();
            pending = null;
            emit(true);
          } else {
            pending ??= Timer(delay, () {
              pending = null;
              emit(false);
            });
          }
        },
        onError: (Object _) {},
        onDone: () {
          pending?.cancel();
          out.close();
        },
      );
    },
    onPause: () => sub?.pause(),
    onResume: () => sub?.resume(),
    onCancel: () async {
      pending?.cancel();
      await sub?.cancel();
    },
  );
  return out.stream;
}
