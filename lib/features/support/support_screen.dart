import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../models/app_user.dart';
import '../../models/salon.dart';

/// Owner -> TrimPro support requests.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key, required this.salon, required this.user});
  final Salon salon;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final col = FirebaseFirestore.instance.collection('support_requests');
    return CrudScreen(
      config: CrudConfig(
        title: 'Help & support',
        itemName: 'request',
        icon: Icons.support_agent,
        sortKey: 'createdAt',
        sortDesc: true,
        searchKeys: const [],
        canEdit: false,
        canDelete: false,
        collection: col,
        query: col.where('ownerId', isEqualTo: user.uid),
        createExtras: {
          'salonId': salon.id,
          'salonName': salon.name,
          'ownerId': user.uid,
          'type': 'support',
          'status': 'open',
        },
        fields: const [
          FieldDef('subject', 'Subject', FieldType.text, required: true),
          FieldDef('message', 'Message', FieldType.multiline, required: true),
        ],
        titleOf: (r) => '${r['subject'] ?? ''}  [${r['status'] ?? ''}]',
        subtitleOf: (r) {
          final d = asDate(r['createdAt']);
          return '${d == null ? '' : dateFmt.format(d)}\n${r['message'] ?? ''}';
        },
      ),
    );
  }
}
