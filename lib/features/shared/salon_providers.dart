import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/doc_row.dart';
import '../../models/salon.dart';
import '../authentication/auth_providers.dart';

CollectionReference<DocRow> salonCol(Ref ref, String salonId, String name) =>
    ref.watch(firestoreProvider).collection('salons').doc(salonId).collection(name);

CollectionReference<DocRow> salonColOf(String salonId, String name) =>
    FirebaseFirestore.instance.collection('salons').doc(salonId).collection(name);

final salonProvider = StreamProvider.autoDispose.family<Salon?, String>((ref, salonId) {
  return ref
      .watch(firestoreProvider)
      .collection('salons')
      .doc(salonId)
      .snapshots()
      .map((d) => d.exists ? Salon.fromDoc(d) : null);
});

final servicesProvider = StreamProvider.autoDispose.family<List<DocRow>, String>(
    (ref, id) => salonCol(ref, id, 'services').snapshots().map(rowsOf));

final staffProvider = StreamProvider.autoDispose.family<List<DocRow>, String>(
    (ref, id) => salonCol(ref, id, 'staff').snapshots().map(rowsOf));

final offersProvider = StreamProvider.autoDispose.family<List<DocRow>, String>(
    (ref, id) => salonCol(ref, id, 'offers').snapshots().map(rowsOf));

final customersProvider = StreamProvider.autoDispose.family<List<DocRow>, String>(
    (ref, id) => salonCol(ref, id, 'customers').snapshots().map(rowsOf));

final inventoryProvider = StreamProvider.autoDispose.family<List<DocRow>, String>(
    (ref, id) => salonCol(ref, id, 'inventory').snapshots().map(rowsOf));

/// Salons customers can see: trial or active, and not expired.
final openSalonsProvider = StreamProvider.autoDispose<List<Salon>>((ref) {
  return ref
      .watch(firestoreProvider)
      .collection('salons')
      .where('status', whereIn: ['trial', 'active'])
      .snapshots()
      .map((s) => s.docs.map(Salon.fromDoc).where((x) => x.isUsable).toList());
});

/// Platform pricing the Super Admin can edit.
final plansProvider = StreamProvider.autoDispose<Map<String, double>>((ref) {
  return ref
      .watch(firestoreProvider)
      .collection('platform_settings')
      .doc('plans')
      .snapshots()
      .map((d) {
    final m = d.data() ?? {};
    return {
      'monthly': (m['monthly'] as num?)?.toDouble() ?? 1800,
      'yearly': (m['yearly'] as num?)?.toDouble() ?? 18000,
    };
  });
});
