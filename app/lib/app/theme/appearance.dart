import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final initialAppearance = Provider<ThemeMode>((ref) => ThemeMode.system);
final appearance = NotifierProvider<Appearance, ThemeMode>(Appearance.new);

class Appearance extends Notifier<ThemeMode> {
  static const key = 'appearance';
  static final _preferences = SharedPreferencesAsync();

  static Future<ThemeMode> restore() async {
    final value = await _preferences.getString(key);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.system,
    );
  }

  @override
  ThemeMode build() => ref.watch(initialAppearance);

  Future<void> choose(ThemeMode mode) async {
    await _preferences.setString(key, mode.name);
    state = mode;
  }
}
