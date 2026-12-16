import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/utils/billing.dart';
import '../../core/utils/doc_row.dart';
import '../../core/utils/error_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/gold_button.dart';
import '../../core/widgets/theme_toggle.dart';
import '../../models/app_user.dart';
import '../../models/salon.dart';
import '../appointments/booking_flow_screen.dart';
import '../appointments/reschedule_screen.dart';
import '../authentication/auth_providers.dart';
import '../offers/offers_screen.dart';
import '../shared/salon_providers.dart';

// ---------------- Discover ----------------

class DiscoverTab extends ConsumerWidget {
  const DiscoverTab({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salons = ref.watch(openSalonsProvider);
    return salons.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(friendlyError(e))),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyState(icon: Icons.storefront, text: 'No salons are open for booking yet.');
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: list.length,
          itemBuilder: (ctx, i) {
            final s = list[i];
            return Card(
              child: ListTile(
                leading: _Logo(salon: s),
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    '${s.address.isEmpty ? 'Address not added' : s.address}\n${s.openTime} - ${s.closeTime}'),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(ctx).push(MaterialPageRoute(
                    builder: (_) => SalonDetailScreen(salon: s, user: user))),
              ),
            );
          },
        );
      },
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.salon});
  final Salon salon;

  @override
  Widget build(BuildContext context) {
    const fallback = CircleAvatar(
      backgroundColor: AppColors.gold,
      child: Icon(Icons.content_cut, color: Colors.black),
    );
    if (salon.logoUrl.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        salon.logoUrl,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

class SalonDetailScreen extends ConsumerWidget {
  const SalonDetailScreen({super.key, required this.salon, required this.user});
  final Salon salon;
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(servicesProvider(salon.id)).value ?? <DocRow>[];
    final offers = (ref.watch(offersProvider(salon.id)).value ?? <DocRow>[])
        .where((o) => offerIsActive(o, DateTime.now(), validTill: asDate(o['validTill'])))
        .toList();
    final svcs = services.where((s) => s['active'] != false).toList()
      ..sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));
    return Scaffold(
      appBar: AppBar(title: Text(salon.name)),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: SafeArea(
          child: GoldButton(
            label: salon.bookingEnabled ? 'Book an appointment' : 'Booking is closed',
            onPressed: salon.bookingEnabled
                ? () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => BookingFlowScreen(salon: salon, customer: user)))
                : null,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [_Logo(salon: salon), const SizedBox(width: 12),
            Expanded(child: Text(salon.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)))]),
          const SizedBox(height: 12),
          if (salon.address.isNotEmpty) Text('📍 ${salon.address}'),
          if (salon.phone.isNotEmpty) Text('📞 ${salon.phone}'),
          Text('🕒 ${salon.openTime} - ${salon.closeTime}'),
          if (salon.holidays.isNotEmpty)
            Text('Closed on: ${salon.holidays.map((d) => ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d - 1]).join(', ')}'),
          if (offers.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Offers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            for (final o in offers)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.local_offer, color: AppColors.gold),
                  title: Text(o['title'].toString()),
                  subtitle: Text(describeOffer(o)),
                ),
              ),
          ],
          const SizedBox(height: 16),
          const Text('Services', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          if (svcs.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('No services listed yet.', style: TextStyle(color: AppColors.grey)),
            ),
          for (final s in svcs)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(s['name'].toString()),
              subtitle: Text('${asNum(s['durationMin']).round()} min'),
              trailing: Text(money(asNum(s['price'])),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }
}

// ---------------- My bookings ----------------

final _bookingRefsProvider = StreamProvider.autoDispose.family<List<DocRow>, String>((ref, uid) {
  return ref
      .watch(firestoreProvider)
      .collection('users')
      .doc(uid)
      .collection('bookingRefs')
      .snapshots()
      .map(rowsOf);
});

final _myBookingsProvider =
    FutureProvider.autoDispose.family<List<DocRow>, String>((ref, uid) async {
  final refs = await ref.watch(_bookingRefsProvider(uid).future);
  final db = ref.watch(firestoreProvider);
  final out = <DocRow>[];
  await Future.wait(refs.map((r) async {
    try {
      final d = await db
          .collection('salons')
          .doc(r['salonId'].toString())
          .collection('appointments')
          .doc(r['id'].toString())
          .get();
      final data = d.data();
      if (d.exists && data != null) {
        out.add(<String, dynamic>{...data, 'id': d.id, 'salonId': r['salonId']});
      }
    } catch (_) {}
  }));
  out.sort((a, b) => (asDate(b['startAt']) ?? DateTime(2000))
      .compareTo(asDate(a['startAt']) ?? DateTime(2000)));
  return out;
});

class MyBookingsTab extends ConsumerWidget {
  const MyBookingsTab({super.key, required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(_myBookingsProvider(user.uid));
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(tabs: [Tab(text: 'Upcoming'), Tab(text: 'Previous')]),
          Expanded(
            child: bookings.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(friendlyError(e))),
              data: (all) {
                final now = DateTime.now();
                bool isUpcoming(DocRow a) {
                  final d = asDate(a['startAt']);
                  final st = a['status'];
                  return d != null && d.isAfter(now) && (st == 'pending' || st == 'confirmed');
                }
                final upcoming = all.where(isUpcoming).toList().reversed.toList();
                final previous = all.where((a) => !isUpcoming(a)).toList();
                Future<void> refresh() async {
                  ref.invalidate(_myBookingsProvider(user.uid));
                  await ref.read(_myBookingsProvider(user.uid).future);
                }
                Widget list(List<DocRow> rows, bool canAct) {
                  return RefreshIndicator(
                    onRefresh: refresh,
                    child: rows.isEmpty
                        ? ListView(children: const [
                            SizedBox(height: 120),
                            EmptyState(icon: Icons.event_busy, text: 'Nothing here yet.\nPull down to refresh.'),
                          ])
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: rows.length,
                            itemBuilder: (ctx, i) => _BookingCard(
                              a: rows[i],
                              canAct: canAct,
                              onChanged: refresh,
                            ),
                          ),
                  );
                }
                return TabBarView(children: [list(upcoming, true), list(previous, false)]);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.a, required this.canAct, required this.onChanged});
  final DocRow a;
  final bool canAct;
  final Future<void> Function() onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final when = asDate(a['startAt']);
    final status = a['status']?.toString() ?? '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(a['salonName']?.toString() ?? 'Salon',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                Text(status, style: const TextStyle(color: AppColors.gold)),
              ],
            ),
            Text(asStrings(a['serviceNames']).join(', ')),
            Text(when == null ? '' : dateTimeFmt.format(when)),
            Text('With ${a['staffName'] ?? '-'} • ${money(asNum(a['total']))}',
                style: const TextStyle(color: AppColors.grey, fontSize: 12)),
            if (canAct)
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => RescheduleScreen(
                              salonId: a['salonId'].toString(), appointment: a, isOwner: false)));
                      await onChanged();
                    },
                    child: const Text('Reschedule'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final ok = await confirmDialog(
                          context, 'Cancel booking?', 'This frees your time slot.');
                      if (!ok) return;
                      try {
                        await ref.read(bookingRepositoryProvider).cancel(
                            a['salonId'].toString(),
                            a['id'].toString(),
                            asStrings(a['slotIds']),
                            'cancelled');
                        await onChanged();
                      } catch (e) {
                        if (context.mounted) toast(context, friendlyError(e));
                      }
                    },
                    child: const Text('Cancel booking'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------- Profile ----------------

class ProfileTab extends ConsumerStatefulWidget {
  const ProfileTab({super.key, required this.user});
  final AppUser user;

  @override
  ConsumerState<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends ConsumerState<ProfileTab> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.user.name);
    _phone = TextEditingController(text: widget.user.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .updateProfile(widget.user.uid, name: _name.text, phone: _phone.text);
      if (mounted) toast(context, 'Profile updated');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _key,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(widget.user.email, style: const TextStyle(color: AppColors.grey)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Name'),
            validator: (v) => Validators.required(v, 'Name'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Mobile number'),
            validator: Validators.phone,
          ),
          const SizedBox(height: 20),
          GoldButton(label: 'Save profile', loading: _busy, onPressed: _save),
          const SizedBox(height: 24),
          const Text('App theme', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const ThemeToggle(),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
    );
  }
}
