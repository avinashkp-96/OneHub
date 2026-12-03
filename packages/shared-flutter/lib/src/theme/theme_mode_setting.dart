import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The app's light/dark choice, saved on this device (not the account), so
/// it applies before anyone logs in. Each app's MaterialApp listens to it, and
/// the Appearance card on Settings changes it. Starts on dark, the style
/// guide's own mode, until someone picks another.
class ThemeModeSetting extends ValueNotifier<ThemeMode> {
  final FlutterSecureStorage _storage;
  static const _key = 'theme_mode';

  ThemeModeSetting({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(),
        super(ThemeMode.dark);

  /// Reads the saved choice. Anything missing or unreadable keeps dark.
  Future<void> load() async {
    try {
      value = parse(await _storage.read(key: _key));
    } catch (_) {
      // Storage unavailable: keep the current mode.
    }
  }

  /// Applies [mode] at once and saves it; a failed save keeps it for this run.
  Future<void> choose(ThemeMode mode) async {
    value = mode;
    try {
      await _storage.write(key: _key, value: mode.name);
    } catch (_) {
      // Not saved; it still applies until the app restarts.
    }
  }

  @visibleForTesting
  static ThemeMode parse(String? saved) => ThemeMode.values
      .firstWhere((m) => m.name == saved, orElse: () => ThemeMode.dark);
}

/// The one setting both apps read.
final appThemeMode = ThemeModeSetting();
