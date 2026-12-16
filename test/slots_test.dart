import 'package:flutter_test/flutter_test.dart';
import 'package:rebel_hairstyle/core/utils/slots.dart';

void main() {
  final day = DateTime(2026, 12, 21); // future relative to "now" below
  final now = DateTime(2026, 12, 20, 8);
  const a = StaffRef('a', 'Asha');
  const b = StaffRef('b', 'Bala');

  List<SlotOption> slots(List<StaffRef> staff, Set<String> booked,
          {int duration = 30, Set<String> ignore = const {}}) =>
      availableSlots(
        date: day,
        open: '10:00',
        close: '12:00',
        slotMinutes: 30,
        durationMin: duration,
        staff: staff,
        booked: booked,
        now: now,
        ignore: ignore,
      );

  test('generates slots between opening and closing', () {
    final s = slots([a], {});
    expect(s.length, 4); // 10:00, 10:30, 11:00, 11:30
    expect(s.first.start, DateTime(2026, 12, 21, 10));
    expect(s.last.start, DateTime(2026, 12, 21, 11, 30));
  });

  test('a booked slot is not offered again (no double booking)', () {
    final booked = {slotIdOf('a', DateTime(2026, 12, 21, 10, 30))};
    final s = slots([a], booked);
    expect(s.any((o) => o.start == DateTime(2026, 12, 21, 10, 30)), isFalse);
    expect(s.length, 3);
  });

  test('any-staff mode falls back to the other staff member', () {
    final booked = {slotIdOf('a', DateTime(2026, 12, 21, 10))};
    final s = slots([a, b], booked);
    final first = s.firstWhere((o) => o.start == DateTime(2026, 12, 21, 10));
    expect(first.staffId, 'b');
  });

  test('time is gone when every staff member is busy', () {
    final t = DateTime(2026, 12, 21, 10);
    final booked = {slotIdOf('a', t), slotIdOf('b', t)};
    expect(slots([a, b], booked).any((o) => o.start == t), isFalse);
  });

  test('long services need consecutive free slots', () {
    // 60 minutes = 2 slots. 10:30 is busy, so 10:00 and 10:30 are unavailable.
    final booked = {slotIdOf('a', DateTime(2026, 12, 21, 10, 30))};
    final s = slots([a], booked, duration: 60);
    expect(s.map((o) => o.start.hour * 60 + o.start.minute).toList(), [660]); // only 11:00
  });

  test('own slots can be ignored when rescheduling', () {
    final own = slotIdOf('a', DateTime(2026, 12, 21, 10));
    final s = slots([a], {own}, ignore: {own});
    expect(s.any((o) => o.start == DateTime(2026, 12, 21, 10)), isTrue);
  });

  test('past times are hidden', () {
    final s = availableSlots(
      date: DateTime(2026, 12, 20),
      open: '10:00',
      close: '12:00',
      slotMinutes: 30,
      durationMin: 30,
      staff: [a],
      booked: {},
      now: DateTime(2026, 12, 20, 11, 10),
    );
    expect(s.map((o) => o.start.hour * 60 + o.start.minute).toList(), [690]); // 11:30 only
  });

  test('helpers', () {
    expect(slotsNeeded(30, 30), 1);
    expect(slotsNeeded(45, 30), 2);
    expect(slotsNeeded(0, 30), 1);
    expect(slotIdOf('a', DateTime(2026, 1, 5, 9, 5)), 'a_20260105_0905');
    expect(isHoliday(DateTime(2026, 12, 21), [1]), isTrue); // Monday
    expect(slotIdsFor('a', DateTime(2026, 12, 21, 10), 2, 30).length, 2);
  });
}
