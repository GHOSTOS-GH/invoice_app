import 'package:flutter_test/flutter_test.dart';
import 'package:license_core/license_core.dart';

void main() {
  test('un PIN valide correspond seulement au même PIN et au même sel',
      () async {
    final salt = List<int>.generate(16, (index) => index + 10);
    final expected = await PinHasher.hash(pin: '4831', salt: salt);
    final same = await PinHasher.hash(pin: '4831', salt: salt);
    final otherPin = await PinHasher.hash(pin: '4832', salt: salt);
    final otherSalt = await PinHasher.hash(
      pin: '4831',
      salt: List<int>.generate(16, (index) => index + 11),
    );

    expect(PinHasher.matches(expected, same), isTrue);
    expect(PinHasher.matches(expected, otherPin), isFalse);
    expect(PinHasher.matches(expected, otherSalt), isFalse);
  });

  test('refuse les PIN qui ne comportent pas de 4 à 6 chiffres', () async {
    await expectLater(
      PinHasher.hash(pin: '123', salt: List<int>.filled(16, 1)),
      throwsFormatException,
    );
    await expectLater(
      PinHasher.hash(pin: '1234567', salt: List<int>.filled(16, 1)),
      throwsFormatException,
    );
  });
}
