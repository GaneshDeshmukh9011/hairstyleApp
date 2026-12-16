import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../customer_booking/customer_home.dart';
import '../owner_dashboard/owner_dashboard_screen.dart';
import '../super_admin/super_admin_home.dart';
import 'auth_providers.dart';
import 'login_screen.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    return auth.when(
      loading: () => const _Loading(),
      error: (e, _) => _Message(text: 'Startup error: $e'),
      data: (user) {
        if (user == null) return const LoginScreen();

        final isAdmin = ref.watch(isAdminProvider(user.uid));
        return isAdmin.when(
          loading: () => const _Loading(),
          error: (e, _) => _Message(text: 'Could not check access: $e', showSignOut: true),
          data: (admin) {
            if (admin) return const SuperAdminHome();

            final profile = ref.watch(appUserProvider(user.uid));
            return profile.when(
              loading: () => const _Loading(),
              error: (e, _) => _Message(text: 'Could not load profile: $e', showSignOut: true),
              data: (appUser) {
                if (appUser == null) {
                  // Right after registration the profile is written a moment later.
                  return const _Loading(label: 'Setting up your account…', showSignOut: true);
                }
                switch (appUser.role) {
                  case AppRoles.owner:
                    return OwnerDashboardScreen(user: appUser);
                  case AppRoles.customer:
                    return CustomerHome(user: appUser);
                  default:
                    return const _Message(text: 'Unknown account type.', showSignOut: true);
                }
              },
            );
          },
        );
      },
    );
  }
}

class _Loading extends ConsumerWidget {
  const _Loading({this.label, this.showSignOut = false});
  final String? label;
  final bool showSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (label != null) ...[const SizedBox(height: 16), Text(label!)],
            if (showSignOut)
              TextButton(
                onPressed: () => ref.read(authRepositoryProvider).signOut(),
                child: const Text('Sign out'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Message extends ConsumerWidget {
  const _Message({required this.text, this.showSignOut = false});
  final String text;
  final bool showSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center),
              if (showSignOut)
                TextButton(
                  onPressed: () => ref.read(authRepositoryProvider).signOut(),
                  child: const Text('Sign out'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
