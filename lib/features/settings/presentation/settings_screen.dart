import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import 'settings_provider.dart';
import '../../documents/presentation/document_provider.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/presentation/document_list_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {

  void _exportData() async {
    final docs = await ref.read(documentRepositoryProvider).getAllDocuments();
    final jsonStr = jsonEncode(docs.map((d) => d.toMap()).toList());
    
    // Using XFile for share_plus >= 10.0.0
    await Share.share(jsonStr, subject: 'Personal Doc Vault Export');
  }

  void _confirmWipeData() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.cardDarkGrey,
        title: const Text('⚠️ DANGER ZONE', style: TextStyle(color: AppTheme.errorRed, fontWeight: FontWeight.bold)),
        content: const Text(
          'Are you absolutely sure you want to erase ALL documents, encrypted images, and settings? This action cannot be undone.',
          style: TextStyle(color: AppTheme.textGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.errorRed),
            onPressed: () async {
              Navigator.pop(context);
              await ref.read(documentRepositoryProvider).wipeAllData();
              await ref.read(settingsProvider.notifier).clearSettings();
              await ref.read(documentListProvider.notifier).loadDocuments();
              if (mounted) {
                context.go('/auth');
              }
            },
            child: const Text('ERASE ALL DATA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Vault Settings',
          style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _SectionHeader('SECURITY'),
          _SettingsTile(
            title: 'Biometric Lock',
            subtitle: 'Require authentication when opening the app',
            trailing: Switch(
              value: settings.isBiometricEnabled,
              activeColor: AppTheme.jamaicanGreen,
              onChanged: (val) {
                ref.read(settingsProvider.notifier).setBiometricEnabled(val);
              },
            ),
          ),
          _SettingsTile(
            title: 'Auto-Lock Timeout',
            subtitle: 'Lock app when backgrounded for this long',
            trailing: DropdownButton<int>(
              value: settings.autoLockTimeoutMinutes,
              dropdownColor: AppTheme.cardDarkGrey,
              style: GoogleFonts.inter(color: Colors.white),
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: 0, child: Text('Immediately')),
                DropdownMenuItem(value: 1, child: Text('1 minute')),
                DropdownMenuItem(value: 5, child: Text('5 minutes')),
                DropdownMenuItem(value: 15, child: Text('15 minutes')),
              ],
              onChanged: (val) {
                if (val != null) {
                  ref.read(settingsProvider.notifier).setAutoLockTimeout(val);
                }
              },
            ),
          ),
          const SizedBox(height: 32),
          
          _SectionHeader('DATA MANAGEMENT'),
          _SettingsTile(
            title: 'Archived Documents',
            subtitle: 'View historical/replaced documents',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const DigitalVaultScreen(isArchiveView: true),
                ),
              );
            },
            trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 16),
          ),
          _SettingsTile(
            title: 'Export Vault Data',
            subtitle: 'Share an encrypted JSON backup',
            onTap: _exportData,
            trailing: const Icon(Icons.file_download_outlined, color: Colors.white38),
          ),
          
          const SizedBox(height: 48),
          _SectionHeader('DANGER ZONE', color: AppTheme.errorRed),
          _SettingsTile(
            title: 'Erase All Data',
            subtitle: 'Permanently delete all documents and keys',
            onTap: _confirmWipeData,
            titleColor: AppTheme.errorRed,
            trailing: const Icon(Icons.warning_amber_rounded, color: AppTheme.errorRed),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color? color;

  const _SectionHeader(this.title, {this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Text(
        title,
        style: GoogleFonts.inter(
          color: color ?? AppTheme.textGrey,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 2,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;
  final Color titleColor;

  const _SettingsTile({
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
    this.titleColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: GoogleFonts.inter(color: titleColor, fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle, style: GoogleFonts.inter(color: AppTheme.textGrey, fontSize: 13)),
      trailing: trailing,
      onTap: onTap,
    );
  }
}
