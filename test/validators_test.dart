import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_hairstyle/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('email', () {
      expect(Validators.email('a@b.com'), isNull);
      expect(Validators.email('bad'), isNotNull);
      expect(Validators.email(''), isNotNull);
    });
    test('phone', () {
      expect(Validators.phone('9876543210'), isNull);
      expect(Validators.phone('12345'), isNotNull);
      expect(Validators.phone('5876543210'), isNotNull);
    });
    test('password', () {
      expect(Validators.password('abc123'), isNull);
      expect(Validators.password('abc'), isNotNull);
    });
    test('amount', () {
      expect(Validators.amount('150'), isNull);
      expect(Validators.amount('-5'), isNotNull);
      expect(Validators.amount('abc'), isNotNull);
      expect(Validators.amount(''), isNotNull);
    });
  });
}
