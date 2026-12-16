import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/mini_bars.dart';
import '../../core/widgets/stat_card.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/app_user.dart';
import '../../models/salon.dart';
import '../appointments/appointments_screen.dart';
import '../authentication/auth_providers.dart';
import '../billing/bills_screen.dart';
import '../customers/customers_screen.dart';
import '../expenses/expenses_screen.dart';
import '../inventory/inventory_screen.dart';
import '../offers/offers_screen.dart';
import '../reports/reports_screen.dart';
import '../services/services_screen.dart';
import '../settings/settings_screen.dart';
import '../shared/salon_providers.dart';
import '../staff/staff_screen.dart';
import '../subscriptions/subscription_screen.dart';
import '../support/support_screen.dart';
import 'dashboard_providers.dart';

class OwnerDashboardScreen extends ConsumerWidget {
  const OwnerDashboardScreen({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salonId = user.salonId;
    if (salonId == null) {
      return const Scaffold(body: Center(child: Text('No salon linked to this account.')));
    }
    final salon = ref.watch(salonProvider(salonId));
    return salon.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Could not load salon: $e'))),
      data: (s) {
        if (s == null) return const Scaffold(body: Center(child: Text('Salon not found.')));
        if (!s.isUsable) return SubscriptionScreen(salon: s, user: user, locked: true);
        return _DashboardBody(salon: s, user: user);
      },
    );
  }
}

String _val<T>(AsyncValue<T> v, String Function(T) f) =>
    v.when(data: f, loading: () => '…', error: (_, __) => '!');

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({required this.salon, required this.user});
  final Salon salon;
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = salon.id;
    final today = ref.watch(todayAppointmentsProvider(id));
    final pending = ref.watch(pendingAppointmentsProvider(id));
    final todayBills = ref.watch(todayBillsProvider(id));
    final monthBills = ref.watch(monthBillsProvider(id));
    final customers = ref.watch(customersProvider(id));
    final upcoming = ref.watch(upcomingAppointmentsProvider(id));
    final week = ref.watch(weekBillsProvider(id));
    final recent = ref.watch(recentBillsProvider(id));
    final inventory = ref.watch(inventoryProvider(id));

    final pendingCount = pending.value?.length ?? 0;
    final lowStock = (inventory.value ?? <DocRow>[])
        .where((r) => asNum(r['stock']) <= asNum(r['lowStockLevel']))
        .length;

    return Scaffold(
      appBar: AppBar(title: Text(salon.name)),
      drawer: _OwnerDrawer(salon: salon, user: user),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (salon.status == 'trial' || salon.daysLeft <= 7)
            _Banner(
              icon: Icons.workspace_premium,
              text: salon.status == 'trial'
                  ? 'Free trial: ${salon.daysLeft} day${salon.daysLeft == 1 ? '' : 's'} left'
                  : 'Your plan ends in ${salon.daysLeft} day${salon.daysLeft == 1 ? '' : 's'}. Renew soon.',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => SubscriptionScreen(salon: salon, user: user))),
            ),
          if (pendingCount > 0)
            _Banner(
              icon: Icons.notifications_active,
              text: '$pendingCount booking request${pendingCount == 1 ? '' : 's'} waiting for you',
              onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => AppointmentsScreen(salon: salon))),
            ),
          if (lowStock > 0)
            _Banner(
              icon: Icons.warning_amber,
              text: '$lowStock product${lowStock == 1 ? ' is' : 's are'} running low on stock',
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => InventoryScreen(salon: salon))),
            ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.35,
            children: [
              StatCard(
                label: "Today's revenue",
                icon: Icons.currency_rupee,
                value: _val(todayBills, (r) => rupee.format(sumTotal(r))),
              ),
              StatCard(
                label: "Today's appointments",
                icon: Icons.event,
                value: _val(today, (r) => '${r.length}'),
              ),
              StatCard(
                label: 'Total customers',
                icon: Icons.people,
                value: _val(customers, (c) => '${c.length}'),
              ),
              StatCard(
                label: 'Pending appointments',
                icon: Icons.hourglass_bottom,
                value: _val(pending, (r) => '${r.length}'),
              ),
              StatCard(
                label: 'Completed today',
                icon: Icons.check_circle_outline,
                value: _val(today, (r) => '${r.where((a) => a['status'] == 'completed').length}'),
              ),
              StatCard(
                label: 'Monthly revenue',
                icon: Icons.trending_up,
                value: _val(monthBills, (r) => rupee.format(sumTotal(r))),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text('Last 7 days revenue (₹)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          week.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load chart: $e'),
            data: (rows) {
              final start = startOfDay(DateTime.now()).subtract(const Duration(days: 6));
              final values = List<double>.filled(7, 0);
              final labels = <String>[];
              for (var i = 0; i < 7; i++) {
                final d = start.add(Duration(days: i));
                labels.add(['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]);
              }
              for (final b in rows) {
                final d = asDate(b['createdAt']);
                if (d == null) continue;
                final idx = startOfDay(d).difference(start).inDays;
                if (idx >= 0 && idx < 7) values[idx] += asNum(b['total']);
              }
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: MiniBars(values: values, labels: labels),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          const Text('Upcoming appointments',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          upcoming.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load appointments: $e'),
            data: (rows) {
              final list = rows
                  .where((a) => a['status'] == 'pending' || a['status'] == 'confirmed')
                  .take(5)
                  .toList();
              if (list.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text('No upcoming appointments yet.',
                        style: TextStyle(color: AppColors.grey)),
                  ),
                );
              }
              return Column(
                children: [
                  for (final a in list)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.content_cut, color: AppColors.gold),
                        title: Text(a['customerName'] as String? ?? 'Customer'),
                        subtitle: Text(
                          '${asStrings(a['serviceNames']).join(', ')}\n'
                          '${asDate(a['startAt']) == null ? '' : dateTimeFmt.format(asDate(a['startAt'])!)}',
                        ),
                        isThreeLine: true,
                        trailing: Text(a['status'] as String? ?? ''),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          const Text('Recent transactions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          recent.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Could not load bills: $e'),
            data: (rows) {
              if (rows.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text('No bills yet.', style: TextStyle(color: AppColors.grey)),
                  ),
                );
              }
              return Column(
                children: [
                  for (final b in rows)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.receipt, color: AppColors.gold),
                        title: Text('${b['customerName'] ?? 'Walk-in'}'),
                        subtitle: Text(
                            '${asDate(b['createdAt']) == null ? '' : dateTimeFmt.format(asDate(b['createdAt'])!)} • ${b['paymentMethod'] ?? ''}'),
                        trailing: Text(money(asNum(b['total'])),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.gold.withAlpha(35),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.gold),
              const SizedBox(width: 10),
              Expanded(child: Text(text)),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnerDrawer extends ConsumerWidget {
  const _OwnerDrawer({required this.salon, required this.user});
  final Salon salon;
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = <(IconData, String, Widget Function()?)>[
      (Icons.dashboard, 'Dashboard', null),
      (Icons.event, 'Appointments', () => AppointmentsScreen(salon: salon)),
      (Icons.people, 'Customers', () => CustomersScreen(salon: salon)),
      (Icons.design_services, 'Services', () => ServicesScreen(salon: salon)),
      (Icons.badge, 'Staff', () => StaffScreen(salon: salon)),
      (Icons.receipt_long, 'Billing', () => BillsScreen(salon: salon)),
      (Icons.local_offer, 'Offers', () => OffersScreen(salon: salon)),
      (Icons.inventory_2, 'Inventory', () => InventoryScreen(salon: salon)),
      (Icons.money_off, 'Expenses', () => ExpensesScreen(salon: salon)),
      (Icons.bar_chart, 'Reports', () => ReportsScreen(salon: salon)),
      (Icons.workspace_premium, 'Subscription', () => SubscriptionScreen(salon: salon, user: user)),
      (Icons.support_agent, 'Help & support', () => SupportScreen(salon: salon, user: user)),
      (Icons.settings, 'Settings', () => SettingsScreen(salon: salon)),
    ];
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(color: AppColors.black),
              accountName: Text(salon.name,
                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
              accountEmail: Text(user.email),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: AppColors.gold,
                child: Icon(Icons.content_cut, color: Colors.black),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final it in items)
                    ListTile(
                      leading: Icon(it.$1),
                      title: Text(it.$2),
                      onTap: () {
                        Navigator.of(context).pop();
                        final build = it.$3;
                        if (build != null) {
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => build()));
                        }
                      },
                    ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: ThemeToggle(),
            ),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () async {
                final ok = await confirmDialog(
                    context, 'Sign out?', 'You will need to log in again.',
                    yes: 'Sign out');
                if (ok) await ref.read(authRepositoryProvider).signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}
