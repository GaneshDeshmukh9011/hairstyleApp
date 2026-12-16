import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/slots.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/gold_button.dart';
import '../../models/salon.dart';
import '../authentication/auth_providers.dart';
import '../shared/salon_providers.dart';
import 'slot_picker.dart';

class RescheduleScreen extends ConsumerWidget {
  const RescheduleScreen(
      {super.key, required this.salonId, required this.appointment, required this.isOwner});
  final String salonId;
  final DocRow appointment;
  final bool isOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salon = ref.watch(salonProvider(salonId));
    return Scaffold(
      appBar: AppBar(title: const Text('Reschedule')),
      body: salon.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e))),
        data: (s) => s == null
            ? const Center(child: Text('Salon not found.'))
            : _Body(salon: s, appointment: appointment, isOwner: isOwner),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.salon, required this.appointment, required this.isOwner});
  final Salon salon;
  final DocRow appointment;
  final bool isOwner;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  SlotOption? _pick;
  bool _busy = false;

  Future<void> _save() async {
    final a = widget.appointment;
    final pick = _pick;
    if (pick == null) return;
    setState(() => _busy = true);
    try {
      final duration = (a['durationMin'] as num?)?.toInt() ?? 30;
      final need = slotsNeeded(duration, widget.salon.slotMinutes);
      final newIds = slotIdsFor(pick.staffId, pick.start, need, widget.salon.slotMinutes);
      await ref.read(bookingRepositoryProvider).reschedule(
            salonId: widget.salon.id,
            appointmentId: a['id'] as String,
            customerId: a['customerId'].toString(),
            staffId: pick.staffId,
            staffName: pick.staffName,
            oldSlotIds: asStrings(a['slotIds']),
            newSlotIds: newIds,
            start: pick.start,
            end: pick.start.add(Duration(minutes: duration)),
            status: widget.isOwner ? a['status'].toString() : 'pending',
          );
      if (!mounted) return;
      toast(context, 'Rescheduled');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e));
        setState(() {
          _busy = false;
          _pick = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.appointment;
    final duration = (a['durationMin'] as num?)?.toInt() ?? 30;
    final staffId = a['staffId']?.toString() ?? 'salon';
    final staffName = a['staffName']?.toString() ?? 'Salon';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(asStrings(a['serviceNames']).join(', '),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text('With $staffName'),
        const SizedBox(height: 16),
        SlotPicker(
          salon: widget.salon,
          durationMin: duration,
          staff: [StaffRef(staffId, staffName)],
          ignoreIds: asStrings(a['slotIds']).toSet(),
          onChanged: (o) => setState(() => _pick = o),
        ),
        const SizedBox(height: 24),
        GoldButton(
          label: 'Confirm new time',
          loading: _busy,
          onPressed: _pick == null ? null : _save,
        ),
        if (!widget.isOwner)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('The salon will need to confirm the new time again.',
                style: TextStyle(fontSize: 12)),
          ),
      ],
    );
  }
}
