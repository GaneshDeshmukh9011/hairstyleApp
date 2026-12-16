import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';

class CustomersScreen extends StatelessWidget {
  const CustomersScreen({super.key, required this.salon});
  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return CrudScreen(
      config: CrudConfig(
        title: 'Customers',
        itemName: 'customer',
        icon: Icons.people,
        searchKeys: const ['name', 'phone', 'email'],
        collection: salonColOf(salon.id, 'customers'),
        createExtras: const {'source': 'owner'},
        fields: [
          const FieldDef('name', 'Customer name', FieldType.text, required: true),
          const FieldDef('phone', 'Mobile number', FieldType.phone, required: true),
          const FieldDef('email', 'Email address', FieldType.email),
          const FieldDef('birthday', 'Birthday (optional)', FieldType.date),
        ],
        titleOf: (r) => r['name']?.toString() ?? '',
        subtitleOf: (r) => '${r['phone'] ?? ''}'
            '${(r['email']?.toString() ?? '').isEmpty ? '' : ' • ${r['email']}'}',
        onTap: (ctx, id, r) => Navigator.of(ctx).push(MaterialPageRoute(
            builder: (_) => CustomerDetailScreen(salon: salon, customerId: id, customer: r))),
      ),
    );
  }
}

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen(
      {super.key, required this.salon, required this.customerId, required this.customer});
  final Salon salon;
  final String customerId;
  final DocRow customer;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  late final Future<List<List<DocRow>>> _data;

  @override
  void initState() {
    super.initState();
    _data = Future.wait([
      salonColOf(widget.salon.id, 'appointments')
          .where('customerId', isEqualTo: widget.customerId)
          .get()
          .then(rowsOf),
      salonColOf(widget.salon.id, 'bills')
          .where('customerId', isEqualTo: widget.customerId)
          .get()
          .then(rowsOf),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.customer['name']?.toString() ?? 'Customer')),
      body: FutureBuilder<List<List<DocRow>>>(
        future: _data,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final appts = [...snap.data![0]]..sort((a, b) =>
              (asDate(b['startAt']) ?? DateTime(2000)).compareTo(asDate(a['startAt']) ?? DateTime(2000)));
          final bills = [...snap.data![1]]..sort((a, b) =>
              (asDate(b['createdAt']) ?? DateTime(2000)).compareTo(asDate(a['createdAt']) ?? DateTime(2000)));
          final spent = bills.fold(0.0, (s, b) => s + asNum(b['total']));
          final last = bills.isEmpty ? null : asDate(bills.first['createdAt']);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person, color: AppColors.gold),
                  title: Text('${widget.customer['phone'] ?? ''}'),
                  subtitle: Text('${widget.customer['email'] ?? ''}'),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total spending: ${money(spent)}',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('Visits (bills): ${bills.length}'),
                      Text('Last visit: ${last == null ? '-' : dateFmt.format(last)}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text('Appointment history',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              if (appts.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No appointments yet.', style: TextStyle(color: AppColors.grey)),
                ),
              for (final a in appts)
                Card(
                  child: ListTile(
                    title: Text(asStrings(a['serviceNames']).join(', ')),
                    subtitle: Text(asDate(a['startAt']) == null
                        ? ''
                        : dateTimeFmt.format(asDate(a['startAt'])!)),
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
