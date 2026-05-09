import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final profileProvider = StateNotifierProvider<ProfileNotifier, String>((ref) {
  return ProfileNotifier();
});

class ProfileNotifier extends StateNotifier<String> {
  ProfileNotifier() : super('') {
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getString('userName') ?? '';
  }

  Future<void> saveProfile(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('userName', name.trim());
    state = name.trim();
  }
}
