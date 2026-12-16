import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/doc_row.dart';
import '../shared/salon_providers.dart';

DateTime _startOfToday() => startOfDay(DateTime.now());

double sumTotal(List<DocRow> rows) =>
    rows.fold(0.0, (s, r) => s + ((r['total'] as num?)?.toDouble() ?? 0));

final todayAppointmentsProvider =
    StreamProvider.autoDispose.family<List<DocRow>, String>((ref, salonId) {
  final start = _startOfToday();
  final end = start.add(const Duration(days: 1));
  return salonCol(ref, salonId, 'appointments')
      .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
      .where('startAt', isLessThan: Timestamp.fromDate(end))
      .snapshots()
      .map(rowsOf);
});

final pendingAppointmentsProvider =
    StreamProvider.autoDispose.family<List<DocRow>, String>((ref, salonId) {
  return salonCol(ref, salonId, 'appointments')
      .where('status', isEqualTo: 'pending')
      .snapshots()
      .map(rowsOf);
});

final upcomingAppointmentsProvider =
    StreamProvider.autoDispose.family<List<DocRow>, String>((ref, salonId) {
  return salonCol(ref, salonId, 'appointments')
      .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime.now()))
      .orderBy('startAt')
      .limit(10)
      .snapshots()
      .map(rowsOf);
});

final todayBillsProvider =
    StreamProvider.autoDispose.family<List<DocRow>, String>((ref, salonId) {
  return salonCol(ref, salonId, 'bills')
      .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(_startOfToday()))
      .snapshots()
      .map(rowsOf);
});

final monthBillsProvider =
    StreamProvider.autoDispose.family<List<DocRow>, String>((ref, salonId) {
  final n = DateTime.now();
  return salonCol(ref, salonId, 'bills')
      .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime(n.year, n.month, 1)))
      .snapshots()
      .map(rowsOf);
});

/// Bills of the last 7 days (today included), for the weekly chart.
final weekBillsProvider =
    StreamProvider.autoDispose.family<List<DocRow>, String>((ref, salonId) {
  final start = _startOfToday().subtract(const Duration(days: 6));
  return salonCol(ref, salonId, 'bills')
      .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
      .snapshots()
      .map(rowsOf);
});

final recentBillsProvider =
    StreamProvider.autoDispose.family<List<DocRow>, String>((ref, salonId) {
  return salonCol(ref, salonId, 'bills')
      .orderBy('createdAt', descending: true)
      .limit(5)
      .snapshots()
      .map(rowsOf);
});
