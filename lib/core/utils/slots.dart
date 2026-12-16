class StaffRef {
  const StaffRef(this.id, this.name);
  final String id;
  final String name;
}

class SlotOption {
  const SlotOption(this.start, this.staffId, this.staffName);
  final DateTime start;
  final String staffId;
  final String staffName;
}

String _two(int n) => n.toString().padLeft(2, '0');

String dateKeyOf(DateTime d) => '${d.year}${_two(d.month)}${_two(d.day)}';

String slotIdOf(String staffId, DateTime t) =>
    '${staffId}_${dateKeyOf(t)}_${_two(t.hour)}${_two(t.minute)}';

DateTime atTime(DateTime date, String hhmm) {
  final p = hhmm.split(':');
  final h = int.tryParse(p[0]) ?? 0;
  final m = p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0;
  return DateTime(date.year, date.month, date.day, h, m);
}

String hhmm(int hour, int minute) => '${_two(hour)}:${_two(minute)}';

int slotsNeeded(int durationMin, int slotMinutes) {
  if (slotMinutes <= 0) return 1;
  final n = (durationMin / slotMinutes).ceil();
  return n < 1 ? 1 : n;
}

List<String> slotIdsFor(String staffId, DateTime start, int need, int slotMinutes) {
  return [
    for (var i = 0; i < need; i++)
      slotIdOf(staffId, start.add(Duration(minutes: i * slotMinutes)))
  ];
}

bool isHoliday(DateTime d, List<int> holidays) => holidays.contains(d.weekday);

/// One option per start time. In "any staff" mode the first free staff is used.
List<SlotOption> availableSlots({
  required DateTime date,
  required String open,
  required String close,
  required int slotMinutes,
  required int durationMin,
  required List<StaffRef> staff,
  required Set<String> booked,
  required DateTime now,
  Set<String> ignore = const {},
}) {
  final out = <SlotOption>[];
  if (slotMinutes <= 0 || staff.isEmpty) return out;
  final openAt = atTime(date, open);
  final closeAt = atTime(date, close);
  final need = slotsNeeded(durationMin, slotMinutes);
  var t = openAt;
  while (!t.add(Duration(minutes: need * slotMinutes)).isAfter(closeAt)) {
    if (t.isAfter(now)) {
      for (final s in staff) {
        final ids = slotIdsFor(s.id, t, need, slotMinutes);
        final free = ids.every((id) => !booked.contains(id) || ignore.contains(id));
        if (free) {
          out.add(SlotOption(t, s.id, s.name));
          break;
        }
      }
    }
    t = t.add(Duration(minutes: slotMinutes));
  }
  return out;
}
