import 'dart:math';

import 'package:arkada_takip/data/models/invite.dart';
import 'package:arkada_takip/data/repositories/invite_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// D63: davet bağlantıları.
void main() {
  test('kod: 10 karakter, kurallardaki biçim, karıştırılan harfler yok, tekrar etmiyor', () {
    final codes = {for (var i = 0; i < 2000; i++) Invite.newCode(Random(i))};
    expect(codes.length, 2000);
    for (final c in codes) {
      expect(Invite.isValidCode(c), isTrue, reason: c);
      expect(c, isNot(matches(RegExp('[0O1lI]'))), reason: c);
    }
    expect(Invite.isValidCode('kisa'), isFalse);
    expect(Invite.isValidCode('AbCdEf-345'), isFalse);
    expect(Invite.isValidCode('AbCdEf23456'), isFalse);
  });

  test('bağlantı: oluşturma ve geri okuma; başka yollar davet sayılmaz', () {
    final link = InviteLink.build('arkada-x.web.app', 'AbCdEf2345');
    expect(link.toString(), 'https://arkada-x.web.app/i/AbCdEf2345');
    expect(InviteLink.codeFrom(link), 'AbCdEf2345');
    expect(InviteLink.codeFrom(Uri.parse('https://arkada-x.web.app/i/AbCdEf2345/')), 'AbCdEf2345');
    expect(InviteLink.codeFrom(Uri.parse('arkada://i/AbCdEf2345')), 'AbCdEf2345');
    for (final other in [
      'https://arkada-x.web.app/__/auth/action?mode=signIn&oobCode=x',
      'https://arkada-x.web.app/i/',
      'https://arkada-x.web.app/i/kisa',
      'https://arkada-x.web.app/i/AbCdEf2345/fazla',
      'https://arkada-x.web.app/x/AbCdEf2345',
      'http://arkada-x.web.app/i/AbCdEf2345',
      'arkada://x/AbCdEf2345',
      'javascript://i/AbCdEf2345',
    ]) {
      expect(InviteLink.codeFrom(Uri.parse(other)), isNull, reason: other);
    }
  });

  group('depo', () {
    late FakeFirebaseFirestore db;
    late DateTime now;
    late InviteRepository repo;

    setUp(() {
      db = FakeFirebaseFirestore();
      now = DateTime(2026, 12, 11, 10);
      repo = InviteRepository(db, clock: () => now);
    });

    test('bağlantım: ilk seferde oluşur, sonra aynısı; bitmesine 6 saatten az kalınca yenisi', () async {
      final a = await repo.mine('u1', 'Ali');
      expect(a.ownerUid, 'u1');
      expect(a.expiresAt, now.add(Invite.lifetime));
      now = now.add(const Duration(hours: 30));
      expect((await repo.mine('u1', 'Ali')).code, a.code);
      now = now.add(const Duration(hours: 13)); // 5 saat kaldı
      final b = await repo.mine('u1', 'Ali');
      expect(b.code, isNot(a.code));
      expect((await db.collection('invites').get()).docs.map((d) => d.id), [b.code]);
    });

    test('yeni bağlantı istenince eskisi silinir (artık çalışmaz)', () async {
      final a = await repo.mine('u1', 'Ali');
      final b = await repo.mine('u1', 'Ali', fresh: true);
      expect(b.code, isNot(a.code));
      expect(await repo.find(a.code), isNull);
      expect((await repo.find(b.code))!.ownerName, 'Ali');
    });

    test('bulma: geçerli, süresi dolmuş, olmayan, bozuk kod', () async {
      final a = await repo.mine('u1', 'Ali');
      expect((await repo.find(a.code))!.ownerUid, 'u1');
      expect(await repo.find('Yok2345678'), isNull);
      expect(await repo.find('bozuk'), isNull);
      now = now.add(Invite.lifetime);
      expect(await repo.find(a.code), isNull, reason: 'süresi doldu (TTL silmeden önce)');
    });

    test('uzun ad kurallardaki sınıra kırpılır; hesap silinince davetler gider', () async {
      final long = 'A' * 80;
      final a = await repo.mine('u1', long);
      expect(a.ownerName.length, 60);
      await repo.mine('u2', 'Banu');
      await repo.deleteAllOf('u1');
      final left = await db.collection('invites').get();
      expect(left.docs.map((d) => d.data()['ownerUid']), ['u2']);
    });
  });
}
