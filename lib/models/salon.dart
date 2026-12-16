import 'package:cloud_firestore/cloud_firestore.dart';

class Salon {
  const Salon({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.status,
    required this.plan,
    this.ownerName = '',
    this.phone = '',
    this.address = '',
    this.openTime = '10:00',
    this.closeTime = '21:00',
    this.holidays = const [],
    this.slotMinutes = 30,
    this.bookingEnabled = true,
    this.logoUrl = '',
    this.trialEndsAt,
    this.subscriptionEndsAt,
  });

  final String id;
  final String name;
  final String ownerId;
  final String ownerName;
  final String status; // trial | active | expired | inactive
  final String plan; // trial | monthly | yearly
  final String phone;
  final String address;
  final String openTime; // HH:mm
  final String closeTime; // HH:mm
  final List<int> holidays; // DateTime.weekday values (1 = Monday)
  final int slotMinutes;
  final bool bookingEnabled;
  final String logoUrl;
  final DateTime? trialEndsAt;
  final DateTime? subscriptionEndsAt;

  DateTime? get expiry => status == 'active' ? subscriptionEndsAt : trialEndsAt;

  /// Mirrors the server-side rule: premium features need a live trial or plan.
  bool get isUsable {
    final now = DateTime.now();
    if (status == 'trial') return trialEndsAt != null && trialEndsAt!.isAfter(now);
    if (status == 'active') {
      return subscriptionEndsAt != null && subscriptionEndsAt!.isAfter(now);
    }
    return false;
  }

  int get daysLeft {
    final e = expiry;
    if (e == null) return 0;
    final hours = e.difference(DateTime.now()).inHours;
    return hours <= 0 ? 0 : (hours / 24).ceil();
  }

  factory Salon.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Salon(
      id: doc.id,
      name: d['name'] as String? ?? '',
      ownerId: d['ownerId'] as String? ?? '',
      ownerName: d['ownerName'] as String? ?? '',
      status: d['status'] as String? ?? 'inactive',
      plan: d['plan'] as String? ?? 'trial',
      phone: d['phone'] as String? ?? '',
      address: d['address'] as String? ?? '',
      openTime: d['openTime'] as String? ?? '10:00',
      closeTime: d['closeTime'] as String? ?? '21:00',
      holidays: d['holidays'] is List
          ? (d['holidays'] as List).whereType<num>().map((e) => e.toInt()).toList()
          : <int>[],
      slotMinutes: (d['slotMinutes'] as num?)?.toInt() ?? 30,
      bookingEnabled: d['bookingEnabled'] as bool? ?? true,
      logoUrl: d['logoUrl'] as String? ?? '',
      trialEndsAt: (d['trialEndsAt'] as Timestamp?)?.toDate(),
      subscriptionEndsAt: (d['subscriptionEndsAt'] as Timestamp?)?.toDate(),
    );
  }
}
