import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/slots.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/gold_button.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/salon.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.salon});
  final Salon salon;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _logo;
  late String _open;
  late String _close;
  late Set<int> _holidays;
  late int _slot;
  late bool _booking;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final s = widget.salon;
    _name = TextEditingController(text: s.name);
    _phone = TextEditingController(text: s.phone);
    _address = TextEditingController(text: s.address);
    _logo = TextEditingController(text: s.logoUrl);
    _open = s.openTime;
    _close = s.closeTime;
    _holidays = s.holidays.toSet();
    _slot = [15, 30, 45, 60].contains(s.slotMinutes) ? s.slotMinutes : 30;
    _booking = s.bookingEnabled;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _logo.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool open) async {
    final cur = atTime(DateTime.now(), open ? _open : _close);
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay(hour: cur.hour, minute: cur.minute));
    if (t == null) return;
    setState(() {
      final v = hhmm(t.hour, t.minute);
      if (open) {
        _open = v;
      } else {
        _close = v;
      }
    });
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    if (!atTime(DateTime.now(), _close).isAfter(atTime(DateTime.now(), _open))) {
      toast(context, 'Closing time must be after opening time.');
      return;
    }
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('salons').doc(widget.salon.id).update({
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'address': _address.text.trim(),
        'logoUrl': _logo.text.trim(),
        'openTime': _open,
        'closeTime': _close,
        'holidays': _holidays.toList()..sort(),
        'slotMinutes': _slot,
        'bookingEnabled': _booking,
      });
      if (mounted) toast(context, 'Settings saved');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Salon settings')),
      body: Form(
        key: _key,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Salon name'),
              validator: (v) => Validators.required(v, 'Salon name'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Contact number'),
              validator: Validators.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Address'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _logo,
              decoration: const InputDecoration(labelText: 'Logo image link (optional)'),
            ),
            const SizedBox(height: 20),
            const Text('Opening hours', style: TextStyle(fontWeight: FontWeight.bold)),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                      onPressed: () => _pickTime(true), child: Text('Opens $_open')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                      onPressed: () => _pickTime(false), child: Text('Closes $_close')),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('Weekly holidays', style: TextStyle(fontWeight: FontWeight.bold)),
            Wrap(
              spacing: 8,
              children: [
                for (var i = 0; i < 7; i++)
                  FilterChip(
                    label: Text(kWeekdayNames[i]),
                    selected: _holidays.contains(i + 1),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _holidays.add(i + 1);
                      } else {
                        _holidays.remove(i + 1);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('Booking settings', style: TextStyle(fontWeight: FontWeight.bold)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Accept online bookings'),
              value: _booking,
              onChanged: (v) => setState(() => _booking = v),
            ),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Time slot length:'),
                for (final m in const [15, 30, 45, 60])
                  ChoiceChip(
                    label: Text('$m min'),
                    selected: _slot == m,
                    onSelected: (_) => setState(() => _slot = m),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const Text('App theme', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const ThemeToggle(),
            const SizedBox(height: 8),
            const Text('Services and staff are managed from the menu.',
                style: TextStyle(color: AppColors.grey, fontSize: 12)),
            const SizedBox(height: 20),
            GoldButton(label: 'Save settings', loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

