import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/billing.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/gold_button.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';
import 'receipt.dart';

class BillingScreen extends ConsumerStatefulWidget {
  const BillingScreen({super.key, required this.salon, this.prefill});
  final Salon salon;

  /// An appointment to bill (optional).
  final DocRow? prefill;

  @override
  ConsumerState<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends ConsumerState<BillingScreen> {
  String _customerId = '';
  final _walkName = TextEditingController();
  final Map<String, double> _sel = {};
  String _staffId = '';
  String _disc = 'none'; // none | offer | percent | flat
  final _discVal = TextEditingController();
  String _offerId = '';
  String _pay = 'Cash';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final p = widget.prefill;
    if (p != null) {
      _customerId = p['customerId']?.toString() ?? '';
      _walkName.text = p['customerName']?.toString() ?? '';
      _staffId = p['staffId']?.toString() ?? '';
      final items = p['serviceItems'];
      if (items is List) {
        for (final i in items) {
          if (i is Map) _sel[i['name'].toString()] = asNum(i['price']);
        }
      }
    }
  }

  @override
  void dispose() {
    _walkName.dispose();
    _discVal.dispose();
    super.dispose();
  }

  List<BillItem> get _items => [for (final e in _sel.entries) BillItem(e.key, e.value)];

  DiscountSpec _spec(List<DocRow> offers) {
    switch (_disc) {
      case 'offer':
        final o = offers.where((x) => x['id'] == _offerId).toList();
        return o.isEmpty ? const DiscountSpec.none() : specFromOffer(o.first);
      case 'percent':
        return DiscountSpec('percent', double.tryParse(_discVal.text.trim()) ?? 0);
      case 'flat':
        return DiscountSpec('flat', double.tryParse(_discVal.text.trim()) ?? 0);
      default:
        return const DiscountSpec.none();
    }
  }

  String _label(List<DocRow> offers) {
    if (_disc == 'offer') {
      final o = offers.where((x) => x['id'] == _offerId).toList();
      return o.isEmpty ? '' : o.first['title'].toString();
    }
    if (_disc == 'percent') return '${_discVal.text.trim()}%';
    if (_disc == 'flat') return 'Flat';
    return '';
  }

  Future<void> _save(List<DocRow> customers, List<DocRow> staff, List<DocRow> offers) async {
    final items = _items;
    if (items.isEmpty) {
      toast(context, 'Select at least one service.');
      return;
    }
    setState(() => _busy = true);
    try {
      final spec = _spec(offers);
      final cust = customers.where((c) => c['id'] == _customerId).toList();
      final custName = cust.isNotEmpty
          ? cust.first['name'].toString()
          : (_walkName.text.trim().isEmpty ? 'Walk-in' : _walkName.text.trim());
      final st = staff.where((s) => s['id'] == _staffId).toList();
      final data = <String, dynamic>{
        'billNo': 'B${DateTime.now().millisecondsSinceEpoch ~/ 1000}',
        'customerId': cust.isNotEmpty ? _customerId : '',
        'customerName': custName,
        'items': items.map((i) => i.toMap()).toList(),
        'subtotal': subtotalOf(items),
        'discount': discountFor(items, spec),
        'discountLabel': _label(offers),
        'total': totalAfter(items, spec),
        'paymentMethod': _pay,
        'staffId': st.isNotEmpty ? _staffId : '',
        'staffName': st.isNotEmpty ? st.first['name'].toString() : '',
        'appointmentId': widget.prefill?['id']?.toString() ?? '',
      };
      await salonColOf(widget.salon.id, 'bills')
          .add({...data, 'createdAt': FieldValue.serverTimestamp()});
      if (!mounted) return;
      await showReceipt(context, widget.salon.name, {...data, 'createdAt': DateTime.now()});
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.salon.id;
    final services = ref.watch(servicesProvider(id)).value ?? <DocRow>[];
    final customers = ref.watch(customersProvider(id)).value ?? <DocRow>[];
    final staff = ref.watch(staffProvider(id)).value ?? <DocRow>[];
    final allOffers = ref.watch(offersProvider(id)).value ?? <DocRow>[];
    final now = DateTime.now();
    final offers = allOffers
        .where((o) => offerIsActive(o, now, validTill: asDate(o['validTill'])))
        .toList();

    final svcs = services.where((s) => s['active'] != false).toList()
      ..sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));
    final validCustomer = customers.any((c) => c['id'] == _customerId) ? _customerId : '';
    final validStaff = staff.any((s) => s['id'] == _staffId) ? _staffId : '';
    final validOffer = offers.any((o) => o['id'] == _offerId) ? _offerId : '';

    final items = _items;
    final spec = _spec(offers);
    final sub = subtotalOf(items);
    final disc = discountFor(items, spec);
    final total = totalAfter(items, spec);

    return Scaffold(
      appBar: AppBar(title: const Text('New bill')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Customer'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: validCustomer,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: '', child: Text('Walk-in customer')),
                  for (final c in customers)
                    DropdownMenuItem(
                        value: c['id'] as String,
                        child: Text('${c['name']} (${c['phone'] ?? ''})')),
                ],
                onChanged: (v) => setState(() => _customerId = v ?? ''),
              ),
            ),
          ),
          if (validCustomer.isEmpty) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _walkName,
              decoration: const InputDecoration(labelText: 'Customer name (optional)'),
            ),
          ],
          const SizedBox(height: 16),
          const Text('Services', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          if (svcs.isEmpty && _sel.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Add services first (menu → Services).'),
            ),
          for (final s in svcs)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _sel.containsKey(s['name'].toString()),
              title: Text(s['name'].toString()),
              secondary: Text(money(asNum(s['price']))),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _sel[s['name'].toString()] = asNum(s['price']);
                } else {
                  _sel.remove(s['name'].toString());
                }
              }),
            ),
          const SizedBox(height: 8),
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Served by (optional)'),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: validStaff,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: '', child: Text('Not specified')),
                  for (final s in staff)
                    DropdownMenuItem(value: s['id'] as String, child: Text(s['name'].toString())),
                ],
                onChanged: (v) => setState(() => _staffId = v ?? ''),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Discount', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          Wrap(
            spacing: 8,
            children: [
              for (final d in const ['none', 'offer', 'percent', 'flat'])
                ChoiceChip(
                  label: Text(d == 'none' ? 'None' : (d == 'offer' ? 'Offer' : (d == 'percent' ? '% off' : '₹ off'))),
                  selected: _disc == d,
                  onSelected: (_) => setState(() => _disc = d),
                ),
            ],
          ),
          if (_disc == 'offer') ...[
            const SizedBox(height: 8),
            if (offers.isEmpty)
              const Text('No offers are active today.', style: TextStyle(color: AppColors.grey))
            else
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Offer'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: validOffer.isEmpty ? null : validOffer,
                    isExpanded: true,
                    hint: const Text('Choose an offer'),
                    items: [
                      for (final o in offers)
                        DropdownMenuItem(
                            value: o['id'] as String, child: Text(o['title'].toString())),
                    ],
                    onChanged: (v) => setState(() => _offerId = v ?? ''),
                  ),
                ),
              ),
          ],
          if (_disc == 'percent' || _disc == 'flat') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _discVal,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: _disc == 'percent' ? 'Percent (0-100)' : 'Amount (₹)'),
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 16),
          const Text('Payment method', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          Wrap(
            spacing: 8,
            children: [
              for (final m in kPaymentMethods)
                ChoiceChip(
                  label: Text(m),
                  selected: _pay == m,
                  onSelected: (_) => setState(() => _pay = m),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _row('Subtotal', money(sub)),
                  _row('Discount', '- ${money(disc)}'),
                  const Divider(),
                  _row('Total', money(total), bold: true),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GoldButton(
            label: 'Save bill & show receipt',
            loading: _busy,
            onPressed: () => _save(customers, staff, offers),
          ),
        ],
      ),
    );
  }

  Widget _row(String l, String v, {bool bold = false}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontSize: bold ? 18 : 14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(l, style: style), Text(v, style: style)],
      ),
    );
  }
}
