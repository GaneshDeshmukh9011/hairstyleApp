import 'package:flutter/material.dart';

import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';

class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key, required this.salon});
  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return CrudScreen(
      config: CrudConfig(
        title: 'Services',
        itemName: 'service',
        icon: Icons.design_services,
        collection: salonColOf(salon.id, 'services'),
        fields: [
          const FieldDef('name', 'Service name', FieldType.text, required: true),
          const FieldDef('price', 'Price (₹)', FieldType.number, required: true),
          const FieldDef('durationMin', 'Duration (minutes)', FieldType.number, initial: 30),
          const FieldDef('active', 'Available for booking', FieldType.toggle, initial: true),
        ],
        titleOf: (r) => r['name']?.toString() ?? '',
        subtitleOf: (r) =>
            '${money(asNum(r['price']))} • ${asNum(r['durationMin']).round()} min'
            '${r['active'] == false ? ' • hidden' : ''}',
      ),
    );
  }
}
