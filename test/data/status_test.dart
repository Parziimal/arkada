import 'package:arkada/data/models/status_reply.dart';
import 'package:arkada/data/models/user_status.dart';
import 'package:arkada/data/repositories/status_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue, Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // FieldValue.serverTimestamp() ilk kullanımda fabrikasını seçer: sahte
  // Firestore önce kurulsun ki taslaktaki değer onun türünde olsun.
  setUpAll(FakeFirebaseFirestore.new);

  test('taslak: kurallardaki alanlar, metin kırpılır, süre 1-24, TTL bitişten 1 saat sonra', () {
    final now = DateTime(2026, 5, 1, 12);
    final d = UserStatus.draft(
      emoji: '📖',
      preset: StatusPreset.reading,
      text: '  ${'x' * 100}  ',
      hours: 30,
      now: now,
    );
    expect(d.keys.toSet(), {'emoji', 'preset', 'text', 'hours', 'updatedAt', 'expireAt'});
    expect(d['preset'], 'reading');
    expect((d['text'] as String).length, UserStatus.maxTextLength);
    expect(d['hours'], 24);
    expect(d['updatedAt'], isA<FieldValue>());
    expect((d['expireAt'] as Timestamp).toDate(), now.add(const Duration(hours: 25)));

    final custom = UserStatus.draft(emoji: '💬', text: 'Sahilde', hours: 0);
    expect(custom.containsKey('preset'), isFalse);
    expect(custom['text'], 'Sahilde');
    expect(custom['hours'], 1);
    final presetOnly = UserStatus.draft(emoji: '☕', preset: StatusPreset.coffee, text: '  ', hours: 3);
    expect(presetOnly.containsKey('text'), isFalse);
  });

  test('okuma: bilinmeyen hazır durum yok sayılır, bitiş = sunucu zamanı + süre', () {
    final t = DateTime(2026, 5, 1, 12);
    final s = UserStatus.fromMap('u', {
      'emoji': '',
      'preset': 'studying',
      'hours': 3,
      'updatedAt': Timestamp.fromDate(t),
    });
    expect(s.preset, StatusPreset.studying);
    expect(s.emoji, '📚'); // boş emoji → hazır durumun emojisi
    expect(s.expiresAt, DateTime(2026, 5, 1, 15));
    expect(s.isActive(DateTime(2026, 5, 1, 14, 59)), isTrue);
    expect(s.isActive(DateTime(2026, 5, 1, 15)), isFalse);

    final odd = UserStatus.fromMap('u', {'preset': 'party', 'text': 'Parti', 'hours': 99});
    expect(odd.preset, isNull);
    expect(odd.emoji, '💬');
    expect(odd.hours, UserStatus.maxHours);
  });

  test('depo: yaz, dinle, kaldır', () async {
    final db = FakeFirebaseFirestore();
    final repo = StatusRepository(db);
    final seen = <UserStatus?>[];
    final sub = repo.watch('a').listen(seen.add);
    await repo.set('a', emoji: '🙋', preset: StatusPreset.available, hours: 3);
    await Future<void>.delayed(Duration.zero);
    final doc = (await db.doc('statuses/a').get()).data()!;
    expect(doc['preset'], 'available');
    expect(doc['updatedAt'], isA<Timestamp>());
    expect(seen.last?.preset, StatusPreset.available);
    expect(seen.last?.isActive(DateTime.now()), isTrue);

    await repo.clear('a');
    await Future<void>.delayed(Duration.zero);
    expect(seen.last, isNull);
    await sub.cancel();
  });

  test('"Geliyorum" yanıtı (D65): o duruma bağlı; geri alınır; durum kalkınca silinir', () async {
    final db = FakeFirebaseFirestore();
    final repo = StatusRepository(db);
    await repo.set('a', emoji: '🙋', preset: StatusPreset.available, hours: 2);
    final status = UserStatus.fromMap('a', (await db.doc('statuses/a').get()).data()!);

    final mine = <StatusReply?>[];
    final sub = repo.watchReply('a', 'b').listen(mine.add);
    await repo.reply('a', 'b', status);
    await repo.reply('a', 'c', status);
    await Future<void>.delayed(Duration.zero);
    final doc = (await db.doc('statuses/a/replies/b').get()).data()!;
    expect(doc.keys.toSet(), {'kind', 'statusAt', 'createdAt', 'expireAt'});
    expect(doc['kind'], 'coming');
    expect((doc['expireAt'] as Timestamp).toDate(), status.expiresAt.add(const Duration(hours: 1)));
    expect(mine.last?.answers(status), isTrue);
    expect((await repo.watchReplies('a').first).map((r) => r.from).toSet(), {'b', 'c'});

    // Sahibi yeni bir durum koyunca eski yanıt o duruma sayılmaz.
    await Future<void>.delayed(const Duration(milliseconds: 2));
    await repo.set('a', emoji: '🙋', preset: StatusPreset.available, hours: 1);
    final next = UserStatus.fromMap('a', (await db.doc('statuses/a').get()).data()!);
    expect(mine.last?.answers(next), isFalse);

    await repo.cancelReply('a', 'b');
    await Future<void>.delayed(Duration.zero);
    expect(mine.last, isNull);

    await repo.clear('a');
    expect((await db.doc('statuses/a/replies/c').get()).exists, isFalse);
    expect((await db.doc('statuses/a').get()).exists, isFalse);
    await sub.cancel();
  });

  test('yanıt türü durumdan (D118): Müsaitim → Geliyorum, yalnız → yok, öbürleri → Ben de', () async {
    UserStatus status(StatusPreset? preset) => UserStatus(
          uid: 'a',
          emoji: preset?.emoji ?? '🎸',
          preset: preset,
          text: preset == null ? 'prova' : '',
          updatedAt: DateTime(2026, 1, 1),
          hours: 1,
        );
    expect(StatusReply.kindFor(status(StatusPreset.available)), StatusReply.coming);
    expect(StatusReply.kindFor(status(StatusPreset.alone)), isNull);
    for (final p in [...StatusPreset.values.where((p) => p != StatusPreset.available && p != StatusPreset.alone), null]) {
      expect(StatusReply.kindFor(status(p)), StatusReply.meToo, reason: '$p');
    }

    final db = FakeFirebaseFirestore();
    final repo = StatusRepository(db);
    await repo.set('a', emoji: '☕', preset: StatusPreset.coffee, hours: 2);
    final coffee = UserStatus.fromMap('a', (await db.doc('statuses/a').get()).data()!);
    await repo.reply('a', 'b', coffee);
    expect((await db.doc('statuses/a/replies/b').get()).data()!['kind'], 'metoo');
    final replies = await repo.watchReplies('a').first;
    expect(replies.single.kind, StatusReply.meToo);
    expect(replies.single.answers(coffee), isTrue);
    // Eski (türsüz) belgeler "Geliyorum" sayılır.
    expect(StatusReply.fromMap('c', const {}).kind, StatusReply.coming);
  });
}
