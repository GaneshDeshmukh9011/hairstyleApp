import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/slots.dart';

/// All appointment writes go through here.
///
/// Double-booking protection: every booking creates one "slot" document per
/// 30-minute block, with a deterministic id (staff + date + time). Security
/// rules only allow *creating* a slot, never updating it, so if another
/// booking already holds the slot the whole batch is rejected.
class BookingRepository {
  BookingRepository(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _salon(String id) =>
      _db.collection('salons').doc(id);

  Future<Set<String>> bookedSlotIds(String salonId, String dateKey) async {
    final s = await _salon(salonId)
        .collection('slots')
        .where('dateKey', isEqualTo: dateKey)
        .get();
    return s.docs.map((d) => d.id).toSet();
  }

  Future<String> createAppointment({
    required String salonId,
    required String customerId,
    required Map<String, dynamic> data,
    required List<String> slotIds,
    required DateTime start,
    required String staffId,
    String? bookingRefUid,
    Map<String, dynamic>? customerDoc,
  }) async {
    final apptRef = _salon(salonId).collection('appointments').doc();
    final batch = _db.batch();
    batch.set(apptRef, {
      ...data,
      'customerId': customerId,
      'slotIds': slotIds,
      'dateKey': dateKeyOf(start),
      'startAt': Timestamp.fromDate(start),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final id in slotIds) {
      batch.set(_salon(salonId).collection('slots').doc(id), {
        'staffId': staffId,
        'dateKey': dateKeyOf(start),
        'start': Timestamp.fromDate(start),
        'customerId': customerId,
        'appointmentId': apptRef.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    if (bookingRefUid != null) {
      batch.set(
        _db.collection('users').doc(bookingRefUid).collection('bookingRefs').doc(apptRef.id),
        {'salonId': salonId, 'createdAt': FieldValue.serverTimestamp()},
      );
    }
    if (customerDoc != null) {
      batch.set(_salon(salonId).collection('customers').doc(customerId), customerDoc,
          SetOptions(merge: true));
    }
    await batch.commit();
    return apptRef.id;
  }

  Future<void> setStatus(String salonId, String appointmentId, String status) {
    return _salon(salonId).collection('appointments').doc(appointmentId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Cancels or rejects and frees the time slots again.
  Future<void> cancel(String salonId, String appointmentId, List<String> slotIds,
      String status) async {
    final batch = _db.batch();
    batch.update(_salon(salonId).collection('appointments').doc(appointmentId), {
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final id in slotIds) {
      batch.delete(_salon(salonId).collection('slots').doc(id));
    }
    await batch.commit();
  }

  Future<void> reschedule({
    required String salonId,
    required String appointmentId,
    required String customerId,
    required String staffId,
    required String staffName,
    required List<String> oldSlotIds,
    required List<String> newSlotIds,
    required DateTime start,
    required DateTime end,
    required String status,
  }) async {
    final toDelete = oldSlotIds.where((i) => !newSlotIds.contains(i)).toList();
    final toCreate = newSlotIds.where((i) => !oldSlotIds.contains(i)).toList();
    final batch = _db.batch();
    batch.update(_salon(salonId).collection('appointments').doc(appointmentId), {
      'startAt': Timestamp.fromDate(start),
      'endAt': Timestamp.fromDate(end),
      'dateKey': dateKeyOf(start),
      'slotIds': newSlotIds,
      'staffId': staffId,
      'staffName': staffName,
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final id in toDelete) {
      batch.delete(_salon(salonId).collection('slots').doc(id));
    }
    for (final id in toCreate) {
      batch.set(_salon(salonId).collection('slots').doc(id), {
        'staffId': staffId,
        'dateKey': dateKeyOf(start),
        'start': Timestamp.fromDate(start),
        'customerId': customerId,
        'appointmentId': appointmentId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}
