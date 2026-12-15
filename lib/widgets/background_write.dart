import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:material_ui/material_ui.dart';

import 'time_format.dart';

/// Arayüzün beklemediği bir yazımı (istek kabul/ret, davete yanıt) gönderir;
/// sunucu reddederse kısa bir bildirim gösterir (D143). Önceden hata sessizce
/// çökme kaydına düşüyor, Firestore yerel değişikliği geri alınca düğme
/// "hiçbir şey yapmamış" gibi görünüyordu.
///
/// Çevrimdışıyken yazım kuyrukta bekler; ret ancak bağlantı gelince bildirilir.
/// Bildirim uygulamanın kökündeki [ScaffoldMessenger]'a gider: ekran o arada
/// kapanmış olsa da görünür.
void writeInBackground(BuildContext context, Future<void> write) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failed = context.l10n.actionFailed;
  unawaited(write.then<void>((_) {}, onError: (Object e) {
    if (e is FirebaseException) {
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    }
  }));
}
