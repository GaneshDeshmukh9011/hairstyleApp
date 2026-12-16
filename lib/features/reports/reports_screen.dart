import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/csv.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.salon});
  final Salon salon;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _period = 'month';
  bool _loading = true;
  String? _error;
  List<DocRow> _bills = [];
  List<DocRow> _expenses = [];
  List<DocRow> _appts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  (DateTime, DateTime) _range() {
    final n = DateTime.now();
    final today = startOfDay(n);
    switch (_period) {
      case 'today':
        return (today, today.add(const Duration(days: 1)));
      case 'week':
        return (today.subtract(const Duration(days: 6)), today.add(const Duration(days: 1)));
      case 'year':
        return (DateTime(n.year, 1, 1), DateTime(n.year + 1, 1, 1));
      default:
        return (DateTime(n.year, n.month, 1), DateTime(n.year, n.month + 1, 1));
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final (from, to) = _range();
      final f = Timestamp.fromDate(from);
      final t = Timestamp.fromDate(to);
      final id = widget.salon.id;
      final res = await Future.wait([
        salonColOf(id, 'bills')
            .where('createdAt', isGreaterThanOrEqualTo: f)
            .where('createdAt', isLessThan: t)
            .get()
            .then(rowsOf),
        salonColOf(id, 'expenses')
            .where('date', isGreaterThanOrEqualTo: f)
            .where('date', isLessThan: t)
            .get()
            .then(rowsOf),
        salonColOf(id, 'appointments')
            .where('startAt', isGreaterThanOrEqualTo: f)
            .where('startAt', isLessThan: t)
            .get()
            .then(rowsOf),
      ]);
      if (!mounted) return;
      setState(() {
        _bills = res[0];
        _expenses = res[1];
        _appts = res[2];
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = friendlyError(e);
          _loading = false;
        });
      }
    }
  }

  Map<String, List<double>> _group(List<DocRow> rows, String Function(DocRow) key, double Function(DocRow) val) {
    final m = <String, List<double>>{};
    for (final r in rows) {
      final k = key(r);
      final cur = m[k] ?? [0, 0];
      cur[0] += 1;
      cur[1] += val(r);
      m[k] = cur;
    }
    return m;
  }

  Widget _section(String title, Map<String, List<double>> data, {bool showCount = true}) {
    final entries = data.entries.toList()..sort((a, b) => b.value[1].compareTo(a.value[1]));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 6),
            if (entries.isEmpty) const Text('No data', style: TextStyle(color: AppColors.grey)),
            for (final e in entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text(showCount ? '${e.key} (${e.value[0].round()})' : e.key)),
                    Text(money(e.value[1])),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _exportBills() {
    final rows = _bills
        .map((b) => <Object?>[
              b['billNo'],
              asDate(b['createdAt'])?.toIso8601String() ?? '',
              b['customerName'],
              (b['items'] is List)
                  ? (b['items'] as List).map((i) => i is Map ? i['name'] : '').join(' + ')
                  : '',
              asNum(b['subtotal']),
              asNum(b['discount']),
              asNum(b['total']),
              b['paymentMethod'],
              b['staffName'],
            ])
        .toList();
    showTextDialog(
        context,
        'Bills CSV',
        toCsv(['Bill no', 'Date', 'Customer', 'Services', 'Subtotal', 'Discount', 'Total', 'Payment', 'Staff'],
            rows));
  }

  void _exportExpenses() {
    final rows = _expenses
        .map((e) => <Object?>[
              asDate(e['date'])?.toIso8601String() ?? '',
              e['category'],
              asNum(e['amount']),
              e['note'],
            ])
        .toList();
    showTextDialog(context, 'Expenses CSV', toCsv(['Date', 'Category', 'Amount', 'Note'], rows));
  }

  @override
  Widget build(BuildContext context) {
    final revenue = _bills.fold(0.0, (s, b) => s + asNum(b['total']));
    final spent = _expenses.fold(0.0, (s, e) => s + asNum(e['amount']));
    final profit = revenue - spent;

    final serviceRev = <String, List<double>>{};
    for (final b in _bills) {
      final items = b['items'];
      if (items is List) {
        for (final i in items) {
          if (i is Map) {
            final k = i['name'].toString();
            final qty = (i['qty'] as num?)?.toDouble() ?? 1;
            final cur = serviceRev[k] ?? [0, 0];
            cur[0] += qty;
            cur[1] += asNum(i['price']) * qty;
            serviceRev[k] = cur;
          }
        }
      }
    }
    final staffRev = _group(
        _bills.where((b) => (b['staffName']?.toString() ?? '').isNotEmpty).toList(),
        (b) => b['staffName'].toString(),
        (b) => asNum(b['total']));
    final payRev = _group(_bills, (b) => b['paymentMethod']?.toString() ?? 'Cash', (b) => asNum(b['total']));
    final custRev = _group(
        _bills.where((b) => (b['customerId']?.toString() ?? '').isNotEmpty).toList(),
        (b) => b['customerName']?.toString() ?? 'Customer',
        (b) => asNum(b['total']));
    final expCat = _group(_expenses, (e) => e['category']?.toString() ?? 'Other', (e) => asNum(e['amount']));
    final apptCount = <String, List<double>>{};
    for (final a in _appts) {
      final k = a['status']?.toString() ?? '';
      final cur = apptCount[k] ?? [0, 0];
      cur[0] += 1;
      apptCount[k] = cur;
    }
    final topCust = Map<String, List<double>>.fromEntries(
        (custRev.entries.toList()..sort((a, b) => b.value[1].compareTo(a.value[1]))).take(5));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Export CSV',
            onSelected: (v) => v == 'bills' ? _exportBills() : _exportExpenses(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'bills', child: Text('Export bills (CSV)')),
              PopupMenuItem(value: 'exp', child: Text('Export expenses (CSV)')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              children: [
                for (final p in const [
                  ['today', 'Daily'],
                  ['week', 'Weekly'],
                  ['month', 'Monthly'],
                  ['year', 'Annual'],
                ])
                  ChoiceChip(
                    label: Text(p[1]),
                    selected: _period == p[0],
                    onSelected: (_) {
                      setState(() => _period = p[0]);
                      _load();
                    },
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          children: [
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('Profit & loss',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    const SizedBox(height: 8),
                                    _line('Revenue (${_bills.length} bills)', money(revenue)),
                                    _line('Expenses', '- ${money(spent)}'),
                                    const Divider(),
                                    _line(profit >= 0 ? 'Profit' : 'Loss', money(profit.abs()),
                                        bold: true, color: profit >= 0 ? Colors.green : Colors.redAccent),
                                  ],
                                ),
                              ),
                            ),
                            _section('Service-wise revenue', serviceRev),
                            _section('Staff performance', staffRev),
                            _section('Payment methods', payRev),
                            _section('Top customers', topCust),
                            _section('Expenses by category', expCat),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Appointments (${_appts.length})',
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    const SizedBox(height: 6),
                                    if (apptCount.isEmpty)
                                      const Text('No data', style: TextStyle(color: AppColors.grey)),
                                    for (final e in apptCount.entries)
                                      Text('${e.key}: ${e.value[0].round()}'),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _line(String l, String v, {bool bold = false, Color? color}) {
    final s = TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontSize: bold ? 18 : 14, color: color);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(l, style: s), Text(v, style: s)]),
    );
  }
}
