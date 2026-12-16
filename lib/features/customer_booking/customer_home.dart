import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/app_user.dart';
import 'customer_tabs.dart';

class CustomerHome extends ConsumerStatefulWidget {
  const CustomerHome({super.key, required this.user});
  final AppUser user;

  @override
  ConsumerState<CustomerHome> createState() => _CustomerHomeState();
}

class _CustomerHomeState extends ConsumerState<CustomerHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      DiscoverTab(user: widget.user),
      MyBookingsTab(user: widget.user),
      ProfileTab(user: widget.user),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Rebel Hairstyle')),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.storefront), label: 'Salons'),
          NavigationDestination(icon: Icon(Icons.event), label: 'My bookings'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
