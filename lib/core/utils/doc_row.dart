import 'package:cloud_firestore/cloud_firestore.dart';

typedef DocRow = Map<String, dynamic>;

List<DocRow> rowsOf(QuerySnapshot<DocRow> s) =>
    s.docs.map((d) => <String, dynamic>{...d.data(), 'id': d.id}).toList();

DateTime? asDate(Object? v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  return null;
}

double asNum(Object? v) => v is num ? v.toDouble() : 0.0;

List<String> asStrings(Object? v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
