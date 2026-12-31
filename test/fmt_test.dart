import 'package:flutter_test/flutter_test.dart';
import 'package:mambanda_music/core/fmt.dart';

void main() {
  test('phone numbers match their network', () {
    expect(validPhone('670 123 456', 'MTN MoMo'), isTrue);
    expect(validPhone('+237 670123456', 'MTN MoMo'), isTrue);
    expect(validPhone('690123456', 'MTN MoMo'), isFalse);
    expect(validPhone('690123456', 'Orange Money'), isTrue);
    expect(validPhone('655123456', 'Orange Money'), isTrue);
    expect(validPhone('67012345', 'MTN MoMo'), isFalse);
  });

  test('numbers and times read well', () {
    expect(fmtN(73700), '73,700');
    expect(compact(5200000), '5.2M');
    expect(compact(48200), '48K');
    expect(compact(1240), '1.2K');
    expect(mmss(65), '1:05');
  });
}
