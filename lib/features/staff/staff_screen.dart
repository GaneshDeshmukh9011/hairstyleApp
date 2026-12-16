import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';

class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key, required this.salon});
  final Salon salon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(servicesProvider(salon.id)).value ?? <DocRow>[];
    final names = services.map((s) => s['name'].toString()).toList();
    return CrudScreen(
      config: CrudConfig(
        title: 'Staff',
        itemName: 'staff member',
        icon: Icons.badge,
        searchKeys: const ['name', 'designation'],
        collection: salonColOf(salon.id, 'staff'),
        fields: [
          const FieldDef('name', 'Staff name', FieldType.text, required: true),
          const FieldDef('phone', 'Mobile number', FieldType.phone, required: true),
          const FieldDef('designation', 'Designation', FieldType.text),
          FieldDef('services', 'Services they perform (none = all)', FieldType.multiSelect,
              options: names),
          const FieldDef('available', 'Available for bookings', FieldType.toggle, initial: true),
        ],
        titleOf: (r) => r['name']?.toString() ?? '',
        subtitleOf: (r) {
          final s = asStrings(r['services']);
          return '${r['designation'] ?? ''} • ${r['phone'] ?? ''}'
              '${s.isEmpty ? '' : '\n${s.join(', ')}'}';
        },
        badgeOf: (r) => r['available'] == false
            ? const Text('Off', style: TextStyle(color: AppColors.grey, fontSize: 12))
            : null,
        onTap: (ctx, id, r) => Navigator.of(ctx).push(MaterialPageRoute(
            builder: (_) => StaffDetailScreen(salon: salon, staffId: id, staff: r))),
      ),
    );
  }
}

class StaffDetailScreen extends StatefulWidget {
  const StaffDetailScreen({super.key, required this.salon, required this.staffId, required this.staff});
  final Salon salon;
  final String staffId;
  final DocRow staff;

  @override
  State<StaffDetailScreen> createState() => _StaffDetailScreenState();
}

class _StaffDetailScreenState extends State<StaffDetailScreen> {
  late final Future<List<List<DocRow>>> _data;

  @override
  void initState() {
    super.initState();
    _data = Future.wait([
      salonColOf(widget.salon.id, 'appointments')
          .where('staffId', isEqualTo: widget.staffId)
          .get()
          .then(rowsOf),
      salonColOf(widget.salon.id, 'bills')
          .where('staffId', isEqualTo: widget.staffId)
          .get()
          .then(rowsOf),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.staff['name']?.toString() ?? 'Staff')),
      body: FutureBuilder<List<List<DocRow>>>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final appts = snap.data![0];
          final bills = snap.data![1];
          final now = DateTime.now();
          final upcoming = appts.where((a) {
            final d = asDate(a['startAt']);
            return d != null &&
                d.isAfter(now) &&
                (a['status'] == 'pending' || a['status'] == 'confirmed');
          }).toList()
            ..sort((a, b) => asDate(a['startAt'])!.compareTo(asDate(b['startAt'])!));
          final done = appts.where((a) => a['status'] == 'completed').length;
          final revenue = bills.fold(0.0, (s, b) => s + asNum(b['total']));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  title: Text('${widget.staff['designation'] ?? ''}'),
                  subtitle: Text('${widget.staff['phone'] ?? ''}'),
                  trailing: Text(widget.staff['available'] == false ? 'Unavailable' : 'Available'),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Performance',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 8),
                      Text('Completed appointments: $done'),
                      Text('Bills served: ${bills.length}'),
                      Text('Revenue generated: ${money(revenue)}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text('Upcoming schedule',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              if (upcoming.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No upcoming appointments.', style: TextStyle(color: AppColors.grey)),
                ),
              for (final a in upcoming)
                Card(
                  child: ListTile(
                    title: Text(a['customerName']?.toString() ?? 'Customer'),
                    subtitle: Text(
                        '${asStrings(a['serviceNames']).join(', ')}\n${dateTimeFmt.format(asDate(a['startAt'])!)}'),
                    isThreeLine: true,
                    trailing: Text(a['status']?.toString() ?? ''),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
