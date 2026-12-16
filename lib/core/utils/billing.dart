import '../constants/app_constants.dart';

class BillItem {
  const BillItem(this.name, this.price, {this.qty = 1, this.type = 'service'});
  final String name;
  final double price;
  final int qty;
  final String type;

  double get lineTotal => price * qty;

  Map<String, dynamic> toMap() =>
      {'name': name, 'price': price, 'qty': qty, 'type': type};
}

class DiscountSpec {
  const DiscountSpec(this.type, this.value, {this.serviceName});
  const DiscountSpec.none()
      : type = 'none',
        value = 0,
        serviceName = null;

  /// none | percent | flat | fixedPrice
  final String type;
  final double value;
  final String? serviceName;
}

double round2(double v) => (v * 100).roundToDouble() / 100;

double subtotalOf(List<BillItem> items) =>
    round2(items.fold(0.0, (s, i) => s + i.lineTotal));

double discountFor(List<BillItem> items, DiscountSpec d) {
  final sub = subtotalOf(items);
  double disc = 0;
  switch (d.type) {
    case 'percent':
      final p = d.value < 0 ? 0.0 : (d.value > 100 ? 100.0 : d.value);
      disc = sub * p / 100;
      break;
    case 'flat':
      disc = d.value;
      break;
    case 'fixedPrice':
      for (final i in items) {
        if (i.name == d.serviceName && i.price > d.value) {
          disc += (i.price - d.value) * i.qty;
        }
      }
      break;
  }
  if (disc < 0) disc = 0;
  if (disc > sub) disc = sub;
  return round2(disc);
}

double totalAfter(List<BillItem> items, DiscountSpec d) =>
    round2(subtotalOf(items) - discountFor(items, d));

DiscountSpec specFromOffer(Map<String, dynamic> o) {
  final v = o['value'];
  return DiscountSpec(
    (o['type'] ?? 'flat').toString(),
    v is num ? v.toDouble() : 0,
    serviceName: o['serviceName']?.toString(),
  );
}

/// True when the offer is enabled, not expired and valid on this weekday.
/// [validTill] and dates are passed in as DateTime so this stays testable.
bool offerIsActive(Map<String, dynamic> o, DateTime now, {DateTime? validTill}) {
  if (o['active'] == false) return false;
  if (validTill != null) {
    final end = DateTime(validTill.year, validTill.month, validTill.day, 23, 59, 59);
    if (now.isAfter(end)) return false;
  }
  final days = o['days'];
  if (days is List && days.isNotEmpty) {
    if (!days.contains(kWeekdayNames[now.weekday - 1])) return false;
  }
  return true;
}
