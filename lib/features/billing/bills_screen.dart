import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';
import 'billing_screen.dart';
import 'receipt.dart';

class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key, required this.salon});
  final Salon salon;

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  DateTime _date = startOfDay(DateTime.now());
  late Stream<QuerySnapshot<DocRow>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = _build();
  }

  Stream<QuerySnapshot<DocRow>> _build() {
    return salonColOf(widget.salon.id, 'bills')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(_date))
        .where('createdAt', isLessThan: Timestamp.fromDate(_date.add(const Duration(days: 1))))
        .snapshots();
  }

  void _setDate(DateTime d) {
    setState(() {
      _date = startOfDay(d);
      _stream = _build();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Billing')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New bill'),
        onPressed: () => Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => BillingScreen(salon: widget.salon))),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _setDate(_date.subtract(const Duration(days: 1)))),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(dateFmt.format(_date)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) _setDate(d);
                    },
                  ),
                ),
                IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _setDate(_date.add(const Duration(days: 1)))),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<DocRow>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text(friendlyError(snap.error!)));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final rows = rowsOf(snap.data!)
                  ..sort((a, b) => (asDate(b['createdAt']) ?? DateTime(2000))
                      .compareTo(asDate(a['createdAt']) ?? DateTime(2000)));
                final total = rows.fold(0.0, (s, r) => s + asNum(r['total']));
                final byMethod = <String, double>{};
                for (final r in rows) {
                  final m = r['paymentMethod']?.toString() ?? 'Cash';
                  byMethod[m] = (byMethod[m] ?? 0) + asNum(r['total']);
                }
                return Column(
                  children: [
                    Card(
                      margin: const EdgeInsets.all(12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Daily report: ${money(total)} from ${rows.length} bills',
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            if (byMethod.isNotEmpty)
                              Text(byMethod.entries
                                  .map((e) => '${e.key}: ${money(e.value)}')
                                  .join('  •  '),
                                  style: const TextStyle(color: AppColors.grey, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: rows.isEmpty
                          ? const EmptyState(icon: Icons.receipt_long, text: 'No bills on this day.')
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
                              itemCount: rows.length,
                              itemBuilder: (ctx, i) {
                                final b = rows[i];
                                final d = asDate(b['createdAt']);
                                return Card(
                                  child: ListTile(
                                    leading: const Icon(Icons.receipt, color: AppColors.gold),
                                    title: Text('${b['customerName'] ?? 'Walk-in'} • ${money(asNum(b['total']))}'),
                                    subtitle: Text(
                                        '${d == null ? '' : timeFmt.format(d)} • ${b['paymentMethod'] ?? ''} • ${b['billNo'] ?? ''}'),
                                    onTap: () => showReceipt(ctx, widget.salon.name, b),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
