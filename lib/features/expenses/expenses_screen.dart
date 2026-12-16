import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../models/salon.dart';
import '../shared/salon_providers.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key, required this.salon});
  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return CrudScreen(
      config: CrudConfig(
        title: 'Expenses',
        itemName: 'expense',
        icon: Icons.money_off,
        sortKey: 'date',
        sortDesc: true,
        searchKeys: const ['category', 'note'],
        collection: salonColOf(salon.id, 'expenses'),
        fields: [
          const FieldDef('category', 'Category', FieldType.dropdown, options: kExpenseCategories),
          const FieldDef('amount', 'Amount (₹)', FieldType.number, required: true),
          FieldDef('date', 'Date', FieldType.date, required: true, initial: DateTime.now()),
          const FieldDef('note', 'Note', FieldType.multiline),
        ],
        titleOf: (r) => '${r['category'] ?? 'Expense'} • ${money(asNum(r['amount']))}',
        subtitleOf: (r) {
          final d = asDate(r['date']);
          final note = r['note']?.toString() ?? '';
          return '${d == null ? '' : dateFmt.format(d)}${note.isEmpty ? '' : ' • $note'}';
        },
      ),
    );
  }
}
