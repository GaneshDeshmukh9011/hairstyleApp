import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/slots.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/gold_button.dart';
import '../../models/app_user.dart';
import '../../models/salon.dart';
import '../authentication/auth_providers.dart';
import '../shared/salon_providers.dart';
import 'slot_picker.dart';

/// Used by customers (customer != null) and by owners for walk-in bookings.
class BookingFlowScreen extends ConsumerStatefulWidget {
  const BookingFlowScreen({super.key, required this.salon, this.customer});
  final Salon salon;
  final AppUser? customer;

  @override
  ConsumerState<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends ConsumerState<BookingFlowScreen> {
  final Set<String> _selected = {};
  String _staffId = 'any';
  SlotOption? _slot;
  bool _busy = false;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool get _isOwner => widget.customer == null;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _confirm(List<DocRow> services, int duration) async {
    if (_slot == null || _selected.isEmpty) return;
    if (_isOwner && !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final salon = widget.salon;
    final repo = ref.read(bookingRepositoryProvider);
    try {
      final chosen = services.where((s) => _selected.contains(s['name'])).toList();
      final items = [
        for (final s in chosen) {'name': s['name'], 'price': asNum(s['price'])}
      ];
      final total = chosen.fold(0.0, (t, s) => t + asNum(s['price']));
      final need = slotsNeeded(duration, salon.slotMinutes);
      final slot = _slot!;
      final ids = slotIdsFor(slot.staffId, slot.start, need, salon.slotMinutes);

      String customerId;
      String cName;
      String cPhone;
      String? refUid;
      Map<String, dynamic>? customerDoc;

      if (_isOwner) {
        cName = _name.text.trim();
        cPhone = _phone.text.trim();
        final found = await FirebaseFirestore.instance
            .collection('salons')
            .doc(salon.id)
            .collection('customers')
            .where('phone', isEqualTo: cPhone)
            .limit(1)
            .get();
        if (found.docs.isNotEmpty) {
          customerId = found.docs.first.id;
        } else {
          final created = await FirebaseFirestore.instance
              .collection('salons')
              .doc(salon.id)
              .collection('customers')
              .add({
            'name': cName,
            'phone': cPhone,
            'email': '',
            'source': 'owner',
            'createdAt': FieldValue.serverTimestamp(),
          });
          customerId = created.id;
        }
      } else {
        final u = widget.customer!;
        customerId = u.uid;
        cName = u.name;
        cPhone = u.phone ?? '';
        refUid = u.uid;
        customerDoc = {
          'name': u.name,
          'phone': u.phone ?? '',
          'email': u.email,
          'source': 'app',
        };
      }

      await repo.createAppointment(
        salonId: salon.id,
        customerId: customerId,
        slotIds: ids,
        start: slot.start,
        staffId: slot.staffId,
        bookingRefUid: refUid,
        customerDoc: customerDoc,
        data: {
          'salonId': salon.id,
          'salonName': salon.name,
          'customerName': cName,
          'customerPhone': cPhone,
          'serviceNames': chosen.map((s) => s['name'].toString()).toList(),
          'serviceItems': items,
          'total': total,
          'staffId': slot.staffId,
          'staffName': slot.staffName,
          'durationMin': duration,
          'endAt': Timestamp.fromDate(slot.start.add(Duration(minutes: duration))),
          'status': _isOwner ? 'confirmed' : 'pending',
          'source': _isOwner ? 'owner' : 'app',
        },
      );
      if (!mounted) return;
      toast(context,
          _isOwner ? 'Appointment created' : 'Booking requested. The salon will confirm it.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
        setState(() {
          _busy = false;
          _slot = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final salon = widget.salon;
    final services = ref.watch(servicesProvider(salon.id));
    final staffRows = ref.watch(staffProvider(salon.id));

    return Scaffold(
      appBar: AppBar(title: Text(_isOwner ? 'New appointment' : 'Book at ${salon.name}')),
      body: Builder(builder: (context) {
        if (!_isOwner && !salon.bookingEnabled) {
          return const Center(child: Text('Online booking is currently turned off.'));
        }
        if (services.hasError || staffRows.hasError) {
          return const Center(child: Text('Could not load salon details.'));
        }
        if (!services.hasValue || !staffRows.hasValue) {
          return const Center(child: CircularProgressIndicator());
        }
        final svcs = services.value!.where((s) => s['active'] != false).toList()
          ..sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));
        final allStaff = staffRows.value!;
        final chosen = svcs.where((s) => _selected.contains(s['name'])).toList();
        final duration = chosen.isEmpty
            ? 30
            : chosen.fold<int>(
                0, (t, s) => t + (asNum(s['durationMin']) > 0 ? asNum(s['durationMin']).round() : 30));
        final total = chosen.fold(0.0, (t, s) => t + asNum(s['price']));

        final eligible = allStaff.where((st) {
          if (st['available'] == false) return false;
          final offered = asStrings(st['services']);
          return offered.isEmpty || _selected.every(offered.contains);
        }).toList();
        final effectiveStaff =
            (_staffId != 'any' && eligible.any((e) => e['id'] == _staffId)) ? _staffId : 'any';

        List<StaffRef> candidates;
        if (allStaff.isEmpty) {
          candidates = const [StaffRef('salon', 'Salon')];
        } else if (effectiveStaff == 'any') {
          candidates = [for (final e in eligible) StaffRef(e['id'] as String, e['name'].toString())];
        } else {
          final e = eligible.firstWhere((x) => x['id'] == effectiveStaff);
          candidates = [StaffRef(e['id'] as String, e['name'].toString())];
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('1. Choose services', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            if (svcs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('This salon has not added services yet.'),
              ),
            for (final s in svcs)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _selected.contains(s['name']),
                title: Text(s['name'].toString()),
                subtitle: Text(
                    '${money(asNum(s['price']))} • ${asNum(s['durationMin']).round()} min'),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(s['name'].toString());
                  } else {
                    _selected.remove(s['name'].toString());
                  }
                  _slot = null;
                }),
              ),
            if (_selected.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('2. Choose staff', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              if (allStaff.isNotEmpty && eligible.isEmpty)
                const Text('No staff available for these services.',
                    style: TextStyle(color: AppColors.grey)),
              if (allStaff.isNotEmpty && eligible.isNotEmpty)
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Any available'),
                      selected: effectiveStaff == 'any',
                      onSelected: (_) => setState(() {
                        _staffId = 'any';
                        _slot = null;
                      }),
                    ),
                    for (final e in eligible)
                      ChoiceChip(
                        label: Text(e['name'].toString()),
                        selected: effectiveStaff == e['id'],
                        onSelected: (_) => setState(() {
                          _staffId = e['id'] as String;
                          _slot = null;
                        }),
                      ),
                  ],
                ),
              if (candidates.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('3. Choose date and time',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                SlotPicker(
                  key: ValueKey('${(_selected.toList()..sort()).join('|')}-$effectiveStaff-$duration'),
                  salon: salon,
                  durationMin: duration,
                  staff: candidates,
                  onChanged: (o) => setState(() => _slot = o),
                ),
              ],
              if (_isOwner) ...[
                const SizedBox(height: 16),
                const Text('4. Customer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Customer name'),
                        validator: (v) => Validators.required(v, 'Name'),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Mobile number'),
                        validator: Validators.phone,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Services: ${chosen.map((s) => s['name']).join(', ')}'),
                      Text('Duration: $duration min'),
                      Text('Total: ${money(total)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (_slot != null)
                        Text('When: ${dateTimeFmt.format(_slot!.start)} with ${_slot!.staffName}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              GoldButton(
                label: _isOwner ? 'Create appointment' : 'Confirm booking',
                loading: _busy,
                onPressed: _slot == null ? null : () => _confirm(svcs, duration),
              ),
            ],
          ],
        );
      }),
    );
  }
}
