import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_hairstyle/core/utils/billing.dart';

void main() {
  const items = [BillItem('Haircut', 150), BillItem('Beard Styling', 100)];

  test('subtotal adds all lines', () {
    expect(subtotalOf(items), 250);
    expect(subtotalOf([const BillItem('Facial', 400, qty: 2)]), 800);
  });

  test('no discount', () {
    expect(totalAfter(items, const DiscountSpec.none()), 250);
  });

  test('percent discount', () {
    expect(discountFor(items, const DiscountSpec('percent', 10)), 25);
    expect(totalAfter(items, const DiscountSpec('percent', 10)), 225);
  });

  test('percent is capped at 100', () {
    expect(totalAfter(items, const DiscountSpec('percent', 500)), 0);
  });

  test('flat discount never exceeds subtotal', () {
    expect(totalAfter(items, const DiscountSpec('flat', 50)), 200);
    expect(totalAfter(items, const DiscountSpec('flat', 9999)), 0);
    expect(totalAfter(items, const DiscountSpec('flat', -20)), 250);
  });

  test('Sunday Special: haircut 150 -> 99', () {
    const spec = DiscountSpec('fixedPrice', 99, serviceName: 'Haircut');
    expect(discountFor([const BillItem('Haircut', 150)], spec), 51);
    expect(totalAfter([const BillItem('Haircut', 150)], spec), 99);
    // Other services are untouched.
    expect(totalAfter(items, spec), 199);
    // No haircut in the bill -> no discount.
    expect(totalAfter([const BillItem('Facial', 400)], spec), 400);
  });

  test('offerIsActive checks switch, expiry and weekday', () {
    final sunday = DateTime(2026, 12, 20, 12); // a Sunday
    final monday = DateTime(2026, 12, 21, 12);
    final offer = {'active': true, 'days': ['Sun']};
    expect(offerIsActive(offer, sunday), isTrue);
    expect(offerIsActive(offer, monday), isFalse);
    expect(offerIsActive({'active': false}, sunday), isFalse);
    expect(offerIsActive({'active': true}, sunday, validTill: DateTime(2026, 12, 19)), isFalse);
    expect(offerIsActive({'active': true}, sunday, validTill: DateTime(2026, 12, 20)), isTrue);
  });
}
