import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/slots.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/salon.dart';
import '../authentication/auth_providers.dart';
import '../billing/billing_screen.dart';
import '../shared/salon_providers.dart';
import 'booking_flow_screen.dart';
import 'reschedule_screen.dart';

class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key, required this.salon});
  final Salon salon;

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  DateTime? _date = startOfDay(DateTime.now());
  String _status = 'all';
  late Stream<QuerySnapshot<DocRow>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = _build();
  }

  Stream<QuerySnapshot<DocRow>> _build() {
    final col = salonColOf(widget.salon.id, 'appointments');
    if (_date != null) {
      return col.where('dateKey', isEqualTo: dateKeyOf(_date!)).snapshots();
    }
    return col
        .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay(DateTime.now())))
        .orderBy('startAt')
        .limit(200)
        .snapshots();
  }

  void _setDate(DateTime? d) {
    setState(() {
      _date = d;
      _stream = _build();
    });
  }

  Future<void> _act(String action, DocRow a) async {
    final repo = ref.read(bookingRepositoryProvider);
    final sid = widget.salon.id;
    final id = a['id'] as String;
    final slots = asStrings(a['slotIds']);
    try {
      switch (action) {
        case 'confirm':
          await repo.setStatus(sid, id, 'confirmed');
          break;
        case 'complete':
          await repo.setStatus(sid, id, 'completed');
          break;
        case 'reject':
          if (!await confirmDialog(context, 'Reject booking?', 'The customer will see it as rejected.')) return;
          await repo.cancel(sid, id, slots, 'rejected');
          break;
        case 'cancel':
          if (!await confirmDialog(context, 'Cancel appointment?', 'The time slot will be freed.')) return;
          await repo.cancel(sid, id, slots, 'cancelled');
          break;
        case 'reschedule':
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => RescheduleScreen(salonId: sid, appointment: a, isOwner: true)));
          break;
        case 'bill':
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => BillingScreen(salon: widget.salon, prefill: a)));
          break;
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  static const _labels = {
    'confirm': 'Confirm',
    'reject': 'Reject',
    'complete': 'Mark completed',
    'cancel': 'Cancel',
    'reschedule': 'Reschedule',
    'bill': 'Create bill',
  };

  Color _statusColor(String s) {
    switch (s) {
      case 'confirmed':
        return Colors.green;
      case 'completed':
        return Colors.blue;
      case 'pending':
        return AppColors.gold;
      default:
        return Colors.redAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New'),
        onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => BookingFlowScreen(salon: widget.salon))),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: _date == null
                      ? null
                      : () => _setDate(_date!.subtract(const Duration(days: 1))),
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(_date == null ? 'All upcoming' : dateFmt.format(_date!)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _date ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (d != null) _setDate(startOfDay(d));
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: _date == null
                      ? null
                      : () => _setDate(_date!.add(const Duration(days: 1))),
                ),
                TextButton(
                  onPressed: () => _setDate(_date == null ? startOfDay(DateTime.now()) : null),
                  child: Text(_date == null ? 'Day view' : 'All'),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final s in ['all', ...AppStatus.all])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s == 'all' ? 'All' : s),
                      selected: _status == s,
                      onSelected: (_) => setState(() => _status = s),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<DocRow>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text(friendlyError(snap.error!)));
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                var rows = rowsOf(snap.data!);
                if (_status != 'all') rows = rows.where((r) => r['status'] == _status).toList();
                rows.sort((a, b) => (asDate(a['startAt']) ?? DateTime(2000))
                    .compareTo(asDate(b['startAt']) ?? DateTime(2000)));
                if (rows.isEmpty) {
                  return const EmptyState(icon: Icons.event_busy, text: 'No appointments found.');
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                  itemCount: rows.length,
                  itemBuilder: (ctx, i) {
                    final a = rows[i];
                    final status = a['status']?.toString() ?? '';
                    final actions = AppStatus.actionsFor(status);
                    final when = asDate(a['startAt']);
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(a['customerName']?.toString() ?? 'Customer',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold, fontSize: 16)),
                                ),
                                Chip(
                                  label: Text(status,
                                      style: const TextStyle(fontSize: 11, color: Colors.white)),
                                  backgroundColor: _statusColor(status),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                            Text(asStrings(a['serviceNames']).join(', ')),
                            Text(when == null ? '' : dateTimeFmt.format(when)),
                            Text('Staff: ${a['staffName'] ?? '-'} • ${money(asNum(a['total']))}'
                                ' • ${a['customerPhone'] ?? ''}',
                                style: const TextStyle(color: AppColors.grey, fontSize: 12)),
                            if (actions.isNotEmpty)
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final act in actions)
                                    TextButton(
                                      onPressed: () => _act(act, a),
                                      child: Text(_labels[act] ?? act),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
