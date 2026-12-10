/// Bir işi aynı anda en fazla bir kez çalıştırır; o sürerken gelen çağrılar
/// TEK bir ek çalıştırmada birleşir (işi bitince bir kez daha, güncel veriyle).
///
/// Harita eşitlemesi için (DECISIONS D46): yavaş cihazda her güncelleme
/// sıraya kendi eski anlık görüntüsüyle giriyordu; arkadaşlar hareket ettikçe
/// kuyruk büyüyor, yeni buluşma iğnesi onlarca saniye sonra çiziliyordu.
class CoalescingRunner {
  CoalescingRunner(this._task);

  final Future<void> Function() _task;
  bool _running = false;
  bool _again = false;

  /// Bir çalıştırma sürüyor mu (testler için).
  bool get isRunning => _running;

  /// İş çalışmıyorsa başlatır ve bitince döner. Çalışıyorsa bir sonraki
  /// turu işaretler ve hemen döner: o tur, işi süren çağrının içinde koşar.
  Future<void> run() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        await _task();
      } while (_again);
    } finally {
      _running = false;
      _again = false;
    }
  }
}
