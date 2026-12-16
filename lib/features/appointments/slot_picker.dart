import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/slots.dart';
import '../../models/salon.dart';
import '../../repositories/booking_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Pick a date and a free time slot. Re-create it with a new Key when the
/// service duration or staff choice changes.
class SlotPicker extends StatefulWidget {
  const SlotPicker({
    super.key,
    required this.salon,
    required this.durationMin,
    required this.staff,
    required this.onChanged,
    this.ignoreIds = const {},
  });

  final Salon salon;
  final int durationMin;
  final List<StaffRef> staff;
  final Set<String> ignoreIds;
  final ValueChanged<SlotOption?> onChanged;

  @override
  State<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends State<SlotPicker> {
  late final List<DateTime> _days;
  DateTime? _day;
  Future<Set<String>>? _booked;
  SlotOption? _sel;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _days = [
      for (var i = 0; i < 14; i++)
        DateTime(today.year, today.month, today.day).add(Duration(days: i))
    ].where((d) => !isHoliday(d, widget.salon.holidays)).toList();
    _day = _days.isEmpty ? null : _days.first;
    _load();
  }

  void _load() {
    if (_day == null) return;
    _booked = BookingRepository(FirebaseFirestore.instance)
        .bookedSlotIds(widget.salon.id, dateKeyOf(_day!));
  }

  @override
  Widget build(BuildContext context) {
    if (_days.isEmpty) {
      return const Text('This salon has no open days.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Select date', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final d in _days)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(dateFmt.format(d).substring(0, 10).trim()),
                    selected: _day == d,
                    onSelected: (_) {
                      setState(() {
                        _day = d;
                        _sel = null;
                        _load();
                      });
                      widget.onChanged(null);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Text('Select time', style: TextStyle(fontWeight: FontWeight.bold)),
            const Spacer(),
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: () => setState(_load),
            ),
          ],
        ),
        FutureBuilder<Set<String>>(
          future: _booked,
          builder: (context, snap) {
            if (snap.hasError) return Text(friendlyError(snap.error!));
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final opts = availableSlots(
              date: _day!,
              open: widget.salon.openTime,
              close: widget.salon.closeTime,
              slotMinutes: widget.salon.slotMinutes,
              durationMin: widget.durationMin,
              staff: widget.staff,
              booked: snap.data!,
              now: DateTime.now(),
              ignore: widget.ignoreIds,
            );
            if (opts.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No free slots on this day. Try another date.',
                    style: TextStyle(color: AppColors.grey)),
              );
            }
            return Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final o in opts)
                  ChoiceChip(
                    label: Text(timeFmt.format(o.start)),
                    selected: _sel != null && _sel!.start == o.start,
                    onSelected: (_) {
                      setState(() => _sel = o);
                      widget.onChanged(o);
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
