import 'package:flutter/material.dart';

import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';

String receiptText(String salonName, DocRow bill) {
  final b = StringBuffer();
  final d = asDate(bill['createdAt']) ?? DateTime.now();
  b.writeln(salonName);
  b.writeln('Receipt ${bill['billNo'] ?? ''}');
  b.writeln(dateTimeFmt.format(d));
  b.writeln('Customer: ${bill['customerName'] ?? 'Walk-in'}');
  if ((bill['staffName']?.toString() ?? '').isNotEmpty) {
    b.writeln('Served by: ${bill['staffName']}');
  }
  b.writeln('------------------------');
  final items = bill['items'];
  if (items is List) {
    for (final i in items) {
      if (i is Map) {
        final qty = (i['qty'] as num?)?.toInt() ?? 1;
        b.writeln('${i['name']} x$qty   ${money(asNum(i['price']) * qty)}');
      }
    }
  }
  b.writeln('------------------------');
  b.writeln('Subtotal: ${money(asNum(bill['subtotal']))}');
  if (asNum(bill['discount']) > 0) {
    final label = bill['discountLabel']?.toString() ?? '';
    b.writeln('Discount${label.isEmpty ? '' : ' ($label)'}: -${money(asNum(bill['discount']))}');
  }
  b.writeln('TOTAL: ${money(asNum(bill['total']))}');
  b.writeln('Paid by: ${bill['paymentMethod'] ?? 'Cash'}');
  b.writeln('Thank you! Powered by TrimPro');
  return b.toString();
}

Future<void> showReceipt(BuildContext context, String salonName, DocRow bill) {
  return showTextDialog(context, 'Receipt', receiptText(salonName, bill));
}
