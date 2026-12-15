import 'dart:async';

/// Firestore'a yazımın sonucu, arayüzün gözünden.
enum WriteOutcome {
  /// Sunucu onayladı.
  done,

  /// [awaitOrQueue]'nun süresi içinde onay gelmedi: yazım telefonda kuyrukta,
  /// yerel önbellekte şimdiden görünüyor, bağlantı gelince gönderilir.
  queued,
}

/// Bir Firestore yazımını kısa bir süre bekler (D142).
///
/// Çevrimdışıyken yazımın `Future`'ı bağlantı gelene dek (belki hiç) bitmez,
/// ama yazım yerel önbelleğe hemen düşer. Arayüz onu beklerse düğme dönen
/// çarkta, sohbet kutusu kilitli kalır. [wait] içinde bitmezse
/// [WriteOutcome.queued] döner. Süre içinde gelen gerçek hatalar (ör. kural
/// reddi) olduğu gibi fırlatılır; sonradan gelen hata yutulur (Firestore yerel
/// yazımı geri alır).
Future<WriteOutcome> awaitOrQueue(
  Future<Object?> write, {
  Duration wait = const Duration(seconds: 4),
}) async {
  try {
    await write.timeout(wait);
    return WriteOutcome.done;
  } on TimeoutException {
    unawaited(write.then<void>((_) {}, onError: (Object _) {}));
    return WriteOutcome.queued;
  }
}
