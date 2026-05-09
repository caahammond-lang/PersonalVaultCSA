import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  final bool isBiometricEnabled;
  final int autoLockTimeoutMinutes; // 0 means immediately
  final bool hasPromptedBiometric;

  const SettingsState({
    required this.isBiometricEnabled,
    required this.autoLockTimeoutMinutes,
    required this.hasPromptedBiometric,
  });

  SettingsState copyWith({
    bool? isBiometricEnabled,
    int? autoLockTimeoutMinutes,
    bool? hasPromptedBiometric,
  }) {
    return SettingsState(
      isBiometricEnabled: isBiometricEnabled ?? this.isBiometricEnabled,
      autoLockTimeoutMinutes: autoLockTimeoutMinutes ?? this.autoLockTimeoutMinutes,
      hasPromptedBiometric: hasPromptedBiometric ?? this.hasPromptedBiometric,
    );
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier();
});

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier()
      : super(const SettingsState(
            isBiometricEnabled: false, 
            autoLockTimeoutMinutes: 5,
            hasPromptedBiometric: false)) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    state = SettingsState(
      isBiometricEnabled: prefs.getBool('isBiometricEnabled') ?? false,
      autoLockTimeoutMinutes: prefs.getInt('autoLockTimeoutMinutes') ?? 5,
      hasPromptedBiometric: prefs.getBool('hasPromptedBiometric') ?? false,
    );
  }

  Future<void> setBiometricEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isBiometricEnabled', value);
    state = state.copyWith(isBiometricEnabled: value);
  }

  Future<void> setAutoLockTimeout(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('autoLockTimeoutMinutes', minutes);
    state = state.copyWith(autoLockTimeoutMinutes: minutes);
  }

  Future<void> setHasPromptedBiometric(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasPromptedBiometric', value);
    state = state.copyWith(hasPromptedBiometric: value);
  }

  Future<void> clearSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('isBiometricEnabled');
    await prefs.remove('autoLockTimeoutMinutes');
    await prefs.remove('hasPromptedBiometric');
    state = const SettingsState(
        isBiometricEnabled: false, 
        autoLockTimeoutMinutes: 5,
        hasPromptedBiometric: false);
  }
}
