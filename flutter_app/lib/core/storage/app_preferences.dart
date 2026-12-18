import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted local preferences for ALLABORT (base URL, active device, theme, locale, auto-reconnect).
@immutable
class AppPreferencesState {
  const AppPreferencesState({
    this.baseUrl = defaultBaseUrl,
    this.activeDeviceId,
    this.themeMode = ThemeMode.dark,
    this.localeCode = 'en',
    this.autoReconnect = true,
  });

  static const String defaultBaseUrl = 'http://127.0.0.1:8000';

  final String baseUrl;
  final String? activeDeviceId;
  final ThemeMode themeMode;
  final String localeCode;
  final bool autoReconnect;

  Locale get locale => Locale(localeCode);

  String get normalizedBaseUrl {
    var trimmed = baseUrl.trim();
    if (trimmed.isEmpty) return defaultBaseUrl;
    trimmed = trimmed.replaceAll(RegExp(r'/+$'), '');
    if (trimmed.endsWith('/api/v1')) {
      trimmed = trimmed.substring(0, trimmed.length - '/api/v1'.length);
    } else if (trimmed.endsWith('/api')) {
      trimmed = trimmed.substring(0, trimmed.length - '/api'.length);
    }
    return trimmed;
  }

  /// Normalizes relative `/media/...` URLs against the configured backend origin.
  String resolveMediaUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return Uri.parse('$normalizedBaseUrl/').resolve(trimmed).toString();
  }

  /// Derives ws:// or wss:// origin from the configured HTTP(S) base URL.
  String get wsOrigin {
    final uri = Uri.tryParse(normalizedBaseUrl);
    if (uri == null || uri.host.isEmpty) {
      return 'ws://127.0.0.1:8000';
    }
    final scheme = uri.scheme == 'https' ? 'wss' : 'ws';
    final portPart = uri.hasPort ? ':${uri.port}' : '';
    return '$scheme://${uri.host}$portPart';
  }

  AppPreferencesState copyWith({
    String? baseUrl,
    String? activeDeviceId,
    bool clearActiveDevice = false,
    ThemeMode? themeMode,
    String? localeCode,
    bool? autoReconnect,
  }) {
    return AppPreferencesState(
      baseUrl: baseUrl ?? this.baseUrl,
      activeDeviceId: clearActiveDevice
          ? null
          : (activeDeviceId ?? this.activeDeviceId),
      themeMode: themeMode ?? this.themeMode,
      localeCode: localeCode ?? this.localeCode,
      autoReconnect: autoReconnect ?? this.autoReconnect,
    );
  }
}

/// Override in main.dart (and in tests) with an initialized SharedPreferences instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

class AppPreferencesNotifier extends StateNotifier<AppPreferencesState> {
  AppPreferencesNotifier(this._prefs) : super(_load(_prefs));

  static const _kBaseUrl = 'allabort_base_url';
  static const _kActiveDeviceId = 'allabort_active_device_id';
  static const _kThemeMode = 'allabort_theme_mode';
  static const _kLocaleCode = 'allabort_locale_code';
  static const _kAutoReconnect = 'allabort_auto_reconnect';

  final SharedPreferences _prefs;

  static AppPreferencesState _load(SharedPreferences prefs) {
    final themeStr = prefs.getString(_kThemeMode) ?? 'dark';
    final themeMode = switch (themeStr) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };

    return AppPreferencesState(
      baseUrl: prefs.getString(_kBaseUrl) ?? AppPreferencesState.defaultBaseUrl,
      activeDeviceId: prefs.getString(_kActiveDeviceId),
      themeMode: themeMode,
      localeCode: prefs.getString(_kLocaleCode) ?? 'en',
      autoReconnect: prefs.getBool(_kAutoReconnect) ?? true,
    );
  }

  Future<void> setBaseUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    await _prefs.setString(_kBaseUrl, normalized);
    state = state.copyWith(baseUrl: normalized);
  }

  Future<void> setActiveDeviceId(String? deviceId) async {
    if (deviceId == null || deviceId.isEmpty) {
      await _prefs.remove(_kActiveDeviceId);
      state = state.copyWith(clearActiveDevice: true);
    } else {
      await _prefs.setString(_kActiveDeviceId, deviceId);
      state = state.copyWith(activeDeviceId: deviceId);
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final str = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _prefs.setString(_kThemeMode, str);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setLocaleCode(String code) async {
    final normalized = code == 'ar' ? 'ar' : 'en';
    await _prefs.setString(_kLocaleCode, normalized);
    state = state.copyWith(localeCode: normalized);
  }

  Future<void> setAutoReconnect(bool value) async {
    await _prefs.setBool(_kAutoReconnect, value);
    state = state.copyWith(autoReconnect: value);
  }

  Future<void> saveAll({
    required String baseUrl,
    required ThemeMode themeMode,
    required String localeCode,
    required bool autoReconnect,
  }) async {
    await setBaseUrl(baseUrl);
    await setThemeMode(themeMode);
    await setLocaleCode(localeCode);
    await setAutoReconnect(autoReconnect);
  }
}

final appPreferencesProvider =
    StateNotifierProvider<AppPreferencesNotifier, AppPreferencesState>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return AppPreferencesNotifier(prefs);
});
