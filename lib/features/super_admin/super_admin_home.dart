import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/crud_screen.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/stat_card.dart';
import '../../core/widgets/theme_toggle.dart';
import '../authentication/auth_providers.dart';
import '../shared/salon_providers.dart';

final _salonsProvider = StreamProvider.autoDispose<List<DocRow>>((ref) {
  return ref.watch(firestoreProvider).collection('salons').snapshots().map(rowsOf);
});

final _subsProvider = StreamProvider.autoDispose<List<DocRow>>((ref) {
  return ref.watch(firestoreProvider).collection('subscriptions').snapshots().map(rowsOf);
});

class SuperAdminHome extends ConsumerStatefulWidget {
  const SuperAdminHome({super.key});

  @override
  ConsumerState<SuperAdminHome> createState() => _SuperAdminHomeState();
}

class _SuperAdminHomeState extends ConsumerState<SuperAdminHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _AdminDashboard(),
      const _AdminSalons(),
      const _AdminSupport(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('TrimPro Admin'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Overview'),
          NavigationDestination(icon: Icon(Icons.store), label: 'Salons'),
          NavigationDestination(icon: Icon(Icons.support_agent), label: 'Requests'),
        ],
      ),
    );
  }
}

String _statusOf(DocRow s) {
  // A trial/plan whose end date has passed counts as expired.
  final st = s['status']?.toString() ?? '';
  final end = st == 'active' ? asDate(s['subscriptionEndsAt']) : asDate(s['trialEndsAt']);
  if ((st == 'trial' || st == 'active') && end != null && end.isBefore(DateTime.now())) {
    return 'expired';
  }
  return st;
}

class _AdminDashboard extends ConsumerWidget {
  const _AdminDashboard();

  Future<void> _editPlans(BuildContext context, Map<String, double> plans) async {
    final m = TextEditingController(text: plans['monthly']!.round().toString());
    final y = TextEditingController(text: plans['yearly']!.round().toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Subscription plans'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: m,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monthly price (₹)')),
            const SizedBox(height: 12),
            TextField(
                controller: y,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Yearly price (₹)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    final mv = double.tryParse(m.text.trim());
    final yv = double.tryParse(y.text.trim());
    m.dispose();
    y.dispose();
    if (ok != true) return;
    if (mv == null || yv == null || mv <= 0 || yv <= 0) {
      if (context.mounted) toast(context, 'Enter valid prices.');
      return;
    }
    try {
      await FirebaseFirestore.instance
          .collection('platform_settings')
          .doc('plans')
          .set({'monthly': mv, 'yearly': yv});
      if (context.mounted) toast(context, 'Plans updated');
    } catch (e) {
      if (context.mounted) toast(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salons = ref.watch(_salonsProvider);
    final subs = ref.watch(_subsProvider);
    final plans = ref.watch(plansProvider).value ??
        {'monthly': kDefaultMonthly.toDouble(), 'yearly': kDefaultYearly.toDouble()};
    return salons.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(friendlyError(e))),
      data: (list) {
        int count(String st) => list.where((s) => _statusOf(s) == st).length;
        final subRows = subs.value ?? <DocRow>[];
        final total = subRows.fold(0.0, (s, r) => s + asNum(r['amount']));
        final n = DateTime.now();
        final month = subRows
            .where((r) {
              final d = asDate(r['createdAt']);
              return d != null && d.year == n.year && d.month == n.month;
            })
            .fold(0.0, (s, r) => s + asNum(r['amount']));
        final monthlySubs = list.where((s) => _statusOf(s) == 'active' && s['plan'] == 'monthly').length;
        final yearlySubs = list.where((s) => _statusOf(s) == 'active' && s['plan'] == 'yearly').length;
        final soon = list.where((s) {
          final st = _statusOf(s);
          if (st != 'trial' && st != 'active') return false;
          final end = st == 'active' ? asDate(s['subscriptionEndsAt']) : asDate(s['trialEndsAt']);
          return end != null && end.difference(n).inDays <= 7;
        }).toList();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                StatCard(label: 'Registered salons', icon: Icons.store, value: '${list.length}'),
                StatCard(label: 'On trial', icon: Icons.hourglass_top, value: '${count('trial')}'),
                StatCard(label: 'Active (paid)', icon: Icons.check_circle, value: '${count('active')}'),
                StatCard(label: 'Inactive / expired', icon: Icons.block,
                    value: '${count('inactive') + count('expired')}'),
                StatCard(label: 'Monthly / Yearly', icon: Icons.autorenew, value: '$monthlySubs / $yearlySubs'),
                StatCard(label: 'Revenue this month', icon: Icons.trending_up, value: rupee.format(month)),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.account_balance_wallet, color: AppColors.gold),
                title: Text('Total platform revenue: ${rupee.format(total)}'),
                subtitle: Text('${subRows.length} subscription payments recorded'),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.price_change, color: AppColors.gold),
                title: Text('Monthly ${rupee.format(plans['monthly'])} • Yearly ${rupee.format(plans['yearly'])}'),
                subtitle: const Text('Tap to change plan prices'),
                onTap: () => _editPlans(context, plans),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Expiring within 7 days',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            if (soon.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('None', style: TextStyle(color: AppColors.grey)),
              ),
            for (final s in soon)
              Card(
                child: ListTile(
                  title: Text(s['name']?.toString() ?? ''),
                  subtitle: Text('${s['ownerName'] ?? ''} • ${s['phone'] ?? ''}'),
                ),
              ),
            const SizedBox(height: 16),
            const ThemeToggle(),
          ],
        );
      },
    );
  }
}

class _AdminSalons extends ConsumerWidget {
  const _AdminSalons();

  Future<void> _activate(BuildContext context, String id, DocRow salon, String plan) async {
    final db = FirebaseFirestore.instance;
    final pd = await db.collection('platform_settings').doc('plans').get();
    final monthly = (pd.data()?['monthly'] as num?)?.toDouble() ?? kDefaultMonthly.toDouble();
    final yearly = (pd.data()?['yearly'] as num?)?.toDouble() ?? kDefaultYearly.toDouble();
    final amount = plan == 'yearly' ? yearly : monthly;
    final days = plan == 'yearly' ? 365 : 30;
    if (!context.mounted) return;
    final ok = await confirmDialog(
        context,
        'Activate $plan plan?',
        '${salon['name']}\nRecord payment of ${money(amount)} and extend access by $days days.',
        yes: 'Activate');
    if (!ok) return;
    final now = DateTime.now();
    final curEnd = asDate(salon['subscriptionEndsAt']);
    final base = (salon['status'] == 'active' && curEnd != null && curEnd.isAfter(now)) ? curEnd : now;
    final ends = base.add(Duration(days: days));
    final batch = db.batch();
    batch.update(db.collection('salons').doc(id), {
      'status': 'active',
      'plan': plan,
      'subscriptionEndsAt': Timestamp.fromDate(ends),
    });
    final record = {
      'salonId': id,
      'salonName': salon['name'],
      'plan': plan,
      'amount': amount,
      'startsAt': Timestamp.fromDate(base),
      'endsAt': Timestamp.fromDate(ends),
      'createdAt': FieldValue.serverTimestamp(),
    };
    batch.set(db.collection('subscriptions').doc(), record);
    batch.set(db.collection('salons').doc(id).collection('subscription_history').doc(), record);
    await batch.commit();
    if (context.mounted) toast(context, 'Plan activated until ${dateFmt.format(ends)}');
  }

  Future<void> _setStatus(BuildContext context, String id, DocRow salon, String status) async {
    final ok = await confirmDialog(
        context,
        status == 'inactive' ? 'Deactivate salon?' : 'Reactivate salon?',
        status == 'inactive'
            ? '${salon['name']} will lose access. Data is kept.'
            : '${salon['name']} will get access until its previous end date.',
        yes: 'Confirm');
    if (!ok) return;
    final update = <String, dynamic>{'status': status};
    if (status != 'inactive') {
      // Restore to active if a paid period is still running, otherwise trial.
      final end = asDate(salon['subscriptionEndsAt']);
      update['status'] = (end != null && end.isAfter(DateTime.now())) ? 'active' : 'trial';
    }
    await FirebaseFirestore.instance.collection('salons').doc(id).update(update);
    if (context.mounted) toast(context, 'Updated');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CrudScreen(
      embedded: true,
      config: CrudConfig(
        title: 'Salons',
        itemName: 'salon',
        icon: Icons.store,
        collection: FirebaseFirestore.instance.collection('salons'),
        searchKeys: const ['name', 'ownerName', 'phone'],
        canAdd: false,
        canEdit: false,
        canDelete: false,
        fields: const [],
        titleOf: (r) => r['name']?.toString() ?? '',
        subtitleOf: (r) {
          final st = _statusOf(r);
          final end = st == 'active' ? asDate(r['subscriptionEndsAt']) : asDate(r['trialEndsAt']);
          return '${r['ownerName'] ?? ''} • ${r['phone'] ?? ''}\n'
              '$st (${r['plan'] ?? ''})${end == null ? '' : ' • ends ${dateFmt.format(end)}'}';
        },
        badgeOf: (r) {
          final st = _statusOf(r);
          final color = st == 'active'
              ? Colors.green
              : (st == 'trial' ? AppColors.gold : Colors.redAccent);
          return Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(Icons.circle, size: 12, color: color),
          );
        },
        actions: [
          CrudAction('Activate monthly plan', (c, id, d) => _activate(c, id, d, 'monthly')),
          CrudAction('Activate yearly plan', (c, id, d) => _activate(c, id, d, 'yearly')),
          CrudAction('Deactivate', (c, id, d) => _setStatus(c, id, d, 'inactive')),
          CrudAction('Reactivate', (c, id, d) => _setStatus(c, id, d, 'trial')),
        ],
      ),
    );
  }
}

class _AdminSupport extends StatelessWidget {
  const _AdminSupport();

  @override
  Widget build(BuildContext context) {
    final col = FirebaseFirestore.instance.collection('support_requests');
    return CrudScreen(
      embedded: true,
      config: CrudConfig(
        title: 'Requests',
        itemName: 'request',
        icon: Icons.support_agent,
        collection: col,
        sortKey: 'createdAt',
        sortDesc: true,
        searchKeys: const ['salonName', 'subject'],
        canAdd: false,
        canEdit: false,
        canDelete: false,
        fields: const [],
        titleOf: (r) => '${r['salonName'] ?? ''} • ${r['subject'] ?? ''}',
        subtitleOf: (r) => '${r['status'] ?? ''}'
            '${r['type'] == 'subscription' ? ' • plan: ${r['plan']}' : ''}\n${r['message'] ?? ''}',
        actions: [
          CrudAction('Mark resolved', (c, id, d) async {
            await col.doc(id).update({'status': 'resolved'});
          }),
          CrudAction('Re-open', (c, id, d) async {
            await col.doc(id).update({'status': 'open'});
          }),
        ],
      ),
    );
  }
}
