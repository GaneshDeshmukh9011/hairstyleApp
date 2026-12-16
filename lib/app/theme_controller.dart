import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider must be overridden'),
);

class ThemeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final s = ref.read(sharedPrefsProvider).getString('theme');
    return s == 'light' ? ThemeMode.light : ThemeMode.dark;
  }

  void set(ThemeMode m) {
    state = m;
    ref.read(sharedPrefsProvider).setString('theme', m == ThemeMode.light ? 'light' : 'dark');
  }
}

final themeModeProvider = NotifierProvider<ThemeController, ThemeMode>(ThemeController.new);
