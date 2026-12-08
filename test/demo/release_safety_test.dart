import 'package:cloud_firestore_platform_interface/cloud_firestore_platform_interface.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// Mock arka uç release APK'da da açılabilmeli. Flutter, release derlemede
/// `MockPlatformInterfaceMixin` taşıyan bir platform örneği atandığında
/// AssertionError fırlatır (testler debug modda çalıştığı için bunu doğrudan
/// göremeyiz; bu yüzden tipi kontrol ediyoruz).
void main() {
  test('FakeFirebaseFirestore global platform örneğini mock mixin ile değiştirmez', () {
    FakeFirebaseFirestore();
    expect(
      FieldValueFactoryPlatform.instance,
      isNot(isA<MockPlatformInterfaceMixin>()),
    );
  });
}
