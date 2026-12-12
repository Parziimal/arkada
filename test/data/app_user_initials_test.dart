// D105: avatar baş harfleri — görünen karakter bölünmez, Türkçe büyütme.
import 'package:arkada/data/models/app_user.dart';
import 'package:flutter_test/flutter_test.dart';

String initials(String name) => AppUser(uid: 'u', displayName: name).initials;

void main() {
  test('ad ve soyadın ilk harfi', () {
    expect(initials('Ayşe Yılmaz'), 'AY');
    expect(initials('Mehmet Ali Kaya'), 'MK');
    expect(initials('  can  '), 'C');
  });

  test('Türkçe büyütme: i → İ, ı → I', () {
    expect(initials('ilker'), 'İ');
    expect(initials('ırmak işık'), 'Iİ');
    expect(initials('İpek Işık'), 'İI', reason: 'yazıldığı gibi büyük harf kalır');
    expect(initials('çağla öztürk'), 'ÇÖ');
  });

  test('görünen karakter bölünmez', () {
    expect(initials('🇹🇷 Takım'), '🇹🇷T');
    expect(initials('👍🏽 Onay'), '👍🏽O');
    expect(initials('👨‍👩‍👧 Aile'), '👨‍👩‍👧A');
    // Birleşik aksan (e + ◌́) tek harf.
    expect(initials('émile'), 'É');
  });

  test('boş ad', () {
    expect(initials('   '), '?');
  });
}
