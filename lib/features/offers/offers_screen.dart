import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';

String describeOffer(DocRow o) {
  final v = asNum(o['value']);
  switch (o['type']) {
    case 'percent':
      return '${v.round()}% off';
    case 'fixedPrice':
      return '${o['serviceName'] ?? 'Service'} at ${money(v)}';
    default:
      return '${money(v)} off';
  }
}

class OffersScreen extends StatelessWidget {
  const OffersScreen({super.key, required this.salon});
  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return CrudScreen(
      config: CrudConfig(
        title: 'Offers',
        itemName: 'offer',
        icon: Icons.local_offer,
        sortKey: 'title',
        searchKeys: const ['title'],
        collection: salonColOf(salon.id, 'offers'),
        fields: [
          const FieldDef('title', 'Offer title', FieldType.text, required: true),
          const FieldDef('category', 'Category', FieldType.dropdown, options: kOfferCategories),
          const FieldDef('type', 'Type (percent / flat / fixedPrice)', FieldType.dropdown,
              options: kOfferTypes),
          const FieldDef('value', 'Value (% or ₹)', FieldType.number, required: true),
          const FieldDef('serviceName', 'Service name (only for fixedPrice, exact name)', FieldType.text),
          const FieldDef('validTill', 'Valid till (optional)', FieldType.date),
          const FieldDef('days', 'Valid on days (none = every day)', FieldType.multiSelect,
              options: kWeekdayNames),
          const FieldDef('active', 'Enabled', FieldType.toggle, initial: true),
        ],
        titleOf: (r) => r['title']?.toString() ?? '',
        subtitleOf: (r) {
          final till = asDate(r['validTill']);
          final days = asStrings(r['days']);
          return '${describeOffer(r)}'
              '${days.isEmpty ? '' : ' • ${days.join(', ')}'}'
              '${till == null ? '' : ' • till ${dateFmt.format(till)}'}';
        },
        badgeOf: (r) => r['active'] == false
            ? const Text('OFF', style: TextStyle(color: AppColors.grey, fontSize: 12))
            : null,
      ),
    );
  }
}
