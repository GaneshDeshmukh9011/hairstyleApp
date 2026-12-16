import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../models/app_user.dart';
import '../../models/salon.dart';
import '../authentication/auth_providers.dart';
import '../shared/salon_providers.dart';

/// Shows plan status. When [locked] the salon's trial/plan has ended, so this
/// replaces the dashboard until the Super Admin activates a plan.
class SubscriptionScreen extends ConsumerWidget {
  const SubscriptionScreen({super.key, required this.salon, required this.user, this.locked = false});
  final Salon salon;
  final AppUser user;
  final bool locked;

  Future<void> _request(BuildContext context, String plan, double price) async {
    final ok = await confirmDialog(
        context,
        'Request ${plan == 'yearly' ? 'Yearly' : 'Monthly'} plan?',
        'Price: ${money(price)}. Online payment (Razorpay) is not connected yet, so the '
        'TrimPro team will contact you on ${salon.phone} to collect payment and activate the plan.',
        yes: 'Send request');
    if (!ok) return;
    try {
      await FirebaseFirestore.instance.collection('support_requests').add({
        'salonId': salon.id,
        'salonName': salon.name,
        'ownerId': user.uid,
        'type': 'subscription',
        'plan': plan,
        'subject': 'Activate $plan plan',
        'message': 'Please activate the $plan plan (${money(price)}) for ${salon.name}.',
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) toast(context, 'Request sent. We will contact you soon.');
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(plansProvider).value ??
        {'monthly': kDefaultMonthly.toDouble(), 'yearly': kDefaultYearly.toDouble()};
    final history = ref.watch(_historyProvider(salon.id)).value ?? <DocRow>[];
    final exp = salon.expiry;
    final statusText = salon.isUsable
        ? (salon.status == 'trial' ? 'Free trial' : 'Active (${salon.plan})')
        : 'Expired';

    return Scaffold(
      appBar: AppBar(
        title: Text(locked ? 'Subscription ended' : 'Subscription'),
        automaticallyImplyLeading: !locked,
        actions: [
          if (locked)
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (locked)
            Card(
              color: Colors.redAccent.withAlpha(40),
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Your plan has ended. All your data is safe. Choose a plan below to '
                  'continue using the salon tools. Customers cannot book while the plan is inactive.',
                ),
              ),
            ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.workspace_premium, color: AppColors.gold),
              title: Text(statusText),
              subtitle: Text(exp == null
                  ? ''
                  : '${salon.isUsable ? 'Ends' : 'Ended'} on ${dateFmt.format(exp)}'
                      '${salon.isUsable ? ' (${salon.daysLeft} days left)' : ''}'),
            ),
          ),
          const SizedBox(height: 8),
          _planCard(context, 'Monthly plan', plans['monthly']!, '1 month', () => _request(context, 'monthly', plans['monthly']!)),
          _planCard(context, 'Yearly plan', plans['yearly']!, '12 months (save ${money(plans['monthly']! * 12 - plans['yearly']!)})',
              () => _request(context, 'yearly', plans['yearly']!)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'You can change plan any time. Switching takes effect after the TrimPro team confirms your payment.',
              style: TextStyle(color: AppColors.grey, fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Subscription history', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          if (history.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No payments recorded yet.', style: TextStyle(color: AppColors.grey)),
            ),
          for (final h in history)
            Card(
              child: ListTile(
                title: Text('${h['plan']} • ${money(asNum(h['amount']))}'),
                subtitle: Text(
                    '${asDate(h['startsAt']) == null ? '' : dateFmt.format(asDate(h['startsAt'])!)} → '
                    '${asDate(h['endsAt']) == null ? '' : dateFmt.format(asDate(h['endsAt'])!)}'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _planCard(BuildContext context, String title, double price, String note, VoidCallback onTap) {
    return Card(
      child: ListTile(
        title: Text('$title • ${money(price)}'),
        subtitle: Text(note),
        trailing: ElevatedButton(
          style: ElevatedButton.styleFrom(minimumSize: const Size(90, 40)),
          onPressed: onTap,
          child: const Text('Request'),
        ),
      ),
    );
  }
}

final _historyProvider = StreamProvider.autoDispose.family<List<DocRow>, String>((ref, id) {
  return ref
      .watch(firestoreProvider)
      .collection('salons')
      .doc(id)
      .collection('subscription_history')
      .snapshots()
      .map((s) => rowsOf(s)
        ..sort((a, b) => (asDate(b['createdAt']) ?? DateTime(2000))
            .compareTo(asDate(a['createdAt']) ?? DateTime(2000))));
});
