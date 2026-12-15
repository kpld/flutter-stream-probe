import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

class SettingsStore extends ChangeNotifier {
  SettingsStore({AppSettings? initialSettings})
      : _settings = initialSettings ?? const AppSettings();

  static const String _prefsKey = 'streamprobe_settings_v1';

  AppSettings _settings;
  AppSettings get settings => _settings;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _settings = AppSettings.fromJson(decoded);
          notifyListeners();
        }
      } catch (_) {
        // Fallback to defaults if stored settings are malformed.
      }
    }
  }

  Future<void> update(AppSettings next) async {
    _settings = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(next.toJson()));
  }
}
