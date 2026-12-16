import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../core/widgets/dialogs.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key, required this.salon});
  final Salon salon;

  Future<void> _adjust(BuildContext context, String id, DocRow data, String type) async {
    final title = type == 'restock'
        ? 'Add stock'
        : (type == 'sale' ? 'Sell product' : 'Use product');
    final qty = await askNumber(context, '$title: ${data['name']}');
    if (qty == null) return;
    final db = FirebaseFirestore.instance;
    final salonRef = db.collection('salons').doc(salon.id);
    final ref = salonRef.collection('inventory').doc(id);
    await db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final cur = asNum(snap.data()?['stock']);
      final next = type == 'restock' ? cur + qty : cur - qty;
      if (next < 0) throw StateError('Not enough stock. Available: ${cur.round()}');
      tx.update(ref, {'stock': next});
      tx.set(ref.collection('log').doc(), {
        'type': type,
        'qty': qty,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (type == 'sale') {
        final price = asNum(data['sellingPrice']);
        final total = price * qty;
        tx.set(salonRef.collection('bills').doc(), {
          'billNo': 'P${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
          'customerId': '',
          'customerName': 'Product sale',
          'items': [
            {'name': data['name'], 'price': price, 'qty': qty, 'type': 'product'}
          ],
          'subtotal': total,
          'discount': 0.0,
          'discountLabel': '',
          'total': total,
          'paymentMethod': 'Cash',
          'staffId': '',
          'staffName': '',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });
    if (context.mounted) toast(context, 'Stock updated');
  }

  Future<void> _history(BuildContext context, String id, DocRow data) async {
    final snap = await FirebaseFirestore.instance
        .collection('salons')
        .doc(salon.id)
        .collection('inventory')
        .doc(id)
        .collection('log')
        .get();
    final rows = snap.docs.map((d) => d.data()).toList();
    rows.sort((a, b) {
      final x = asDate(a['createdAt']) ?? DateTime(2000);
      final y = asDate(b['createdAt']) ?? DateTime(2000);
      return y.compareTo(x);
    });
    final text = rows.isEmpty
        ? 'No stock movements yet.'
        : rows.map((r) {
            final d = asDate(r['createdAt']);
            return '${d == null ? '' : dateTimeFmt.format(d)}  ${r['type']}  ${asNum(r['qty']).round()}';
          }).join('\n');
    if (context.mounted) await showTextDialog(context, 'History: ${data['name']}', text);
  }

  @override
  Widget build(BuildContext context) {
    return CrudScreen(
      config: CrudConfig(
        title: 'Inventory',
        itemName: 'product',
        icon: Icons.inventory_2,
        collection: salonColOf(salon.id, 'inventory'),
        fields: [
          const FieldDef('name', 'Product name', FieldType.text, required: true),
          const FieldDef('purchasePrice', 'Purchase price (₹)', FieldType.number),
          const FieldDef('sellingPrice', 'Selling price (₹)', FieldType.number),
          const FieldDef('stock', 'Available stock', FieldType.number, required: true),
          const FieldDef('lowStockLevel', 'Low-stock alert at', FieldType.number, initial: 5),
        ],
        titleOf: (r) => r['name']?.toString() ?? '',
        subtitleOf: (r) =>
            'Stock: ${asNum(r['stock']).round()} • Buy ${money(asNum(r['purchasePrice']))}'
            ' • Sell ${money(asNum(r['sellingPrice']))}',
        badgeOf: (r) => asNum(r['stock']) <= asNum(r['lowStockLevel'])
            ? const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Chip(
                  label: Text('Low', style: TextStyle(fontSize: 11, color: Colors.white)),
                  backgroundColor: Colors.redAccent,
                  visualDensity: VisualDensity.compact,
                ),
              )
            : null,
        actions: [
          CrudAction('Add stock', (c, id, d) => _adjust(c, id, d, 'restock')),
          CrudAction('Sell (adds a bill)', (c, id, d) => _adjust(c, id, d, 'sale')),
          CrudAction('Use in salon', (c, id, d) => _adjust(c, id, d, 'usage')),
          CrudAction('Stock history', (c, id, d) => _history(c, id, d)),
        ],
      ),
    );
  }
}

/// Number of products at or below their low-stock level.
int lowStockCount(List<DocRow> products) => products
    .where((r) => asNum(r['stock']) <= asNum(r['lowStockLevel']))
    .length;

