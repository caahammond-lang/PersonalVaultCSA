import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../profile/presentation/profile_provider.dart';
import '../../settings/presentation/settings_provider.dart';
import '../../documents/presentation/document_provider.dart';
import '../../documents/data/document_model.dart';
import '../../documents/presentation/document_list_screen.dart';
import '../../documents/presentation/presentation_screen.dart';
import '../../scanner/presentation/add_document_screen.dart';
import 'package:intl/intl.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userName = ref.watch(profileProvider);
    final displayUser = userName.isNotEmpty ? userName.split(' ').first : 'Driver';
    final allDocs = ref.watch(documentListProvider);
    final documents = allDocs.where((d) => !d.isArchived).toList();

    String _expiryCountdown(DateTime? expiry) {
      if (expiry == null) return 'No expiry';
      final now = DateTime.now();
      final diff =
          expiry.difference(DateTime(now.year, now.month, now.day)).inDays;
      if (diff == 0) return 'Expires today';
      if (diff < 0) return 'Expired ${diff.abs()}d ago';
      if (diff <= 30) return 'Expires in ${diff}d';
      return DateFormat('MMM dd, yyyy').format(expiry);
    }

    Color _expiryColor(VehicleDocument doc) {
      if (doc.isExpired) return AppTheme.errorRed;
      if (doc.isExpiringSoon) return AppTheme.jamaicanGold;
      return AppTheme.jamaicanGreen;
    }

    final settings = ref.watch(settingsProvider);
    if (!settings.hasPromptedBiometric) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!ref.read(settingsProvider).hasPromptedBiometric) {
          ref.read(settingsProvider.notifier).setHasPromptedBiometric(true);
          
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              backgroundColor: AppTheme.cardDarkGrey,
              title: const Text('Enable Biometric Security?', style: TextStyle(color: Colors.white)),
              content: const Text(
                'Would you like to secure your vault with FaceID or Fingerprint?',
                style: TextStyle(color: AppTheme.textGrey),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    ref.read(settingsProvider.notifier).setBiometricEnabled(false);
                    Navigator.pop(context);
                  },
                  child: const Text('No Thanks', style: TextStyle(color: Colors.white70)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppTheme.jamaicanGreen),
                  onPressed: () {
                    ref.read(settingsProvider.notifier).setBiometricEnabled(true);
                    Navigator.pop(context);
                  },
                  child: const Text('Enable', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        }
      });
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundBlack,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                // ── Header ──────────────────────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PERSONAL DOC VAULT',
                          style: GoogleFonts.inter(
                            color: AppTheme.textGrey,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2.0,
                          ),
                        ).animate().fadeIn(duration: 600.ms),
                        const SizedBox(height: 8),
                        Text(
                          'Welcome Back,\n$displayUser',
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            height: 1.1,
                          ),
                        ).animate().fadeIn(delay: 200.ms).slideX(),
                      ],
                    ),

                    // Top Right Action Buttons
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PresentationScreen(),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.cardDarkGrey,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.1),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.branding_watermark_outlined,
                              color: Colors.white70,
                              size: 28,
                            ),
                          ),
                        ).animate().fadeIn(delay: 250.ms).scale(),
                        const SizedBox(width: 16),
                        GestureDetector(
                          onTap: () {
                            context.push('/profile');
                          },
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.cardDarkGrey,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.jamaicanGreen.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: const Icon(
                              Icons.person_outline,
                              color: AppTheme.jamaicanGreen,
                              size: 28,
                            ),
                          ),
                        ).animate().fadeIn(delay: 300.ms).scale(),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 48),

                // ── Menu Cards ──────────────────────────────────────────
                Column(
                  children: [
                    _MenuCard(
                      title: 'Motor Vehicle',
                      icon: Icons.directions_car_filled_outlined,
                      color: AppTheme.jamaicanGreen,
                      delay: 300,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const DigitalVaultScreen(filter: 'vehicle'),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _MenuCard(
                      title: 'Identity',
                      icon: Icons.badge_outlined,
                      color: AppTheme.jamaicanGold,
                      delay: 400,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const DigitalVaultScreen(filter: 'identity'),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    _MenuCard(
                      title: 'Scan New',
                      icon: Icons.qr_code_scanner_rounded,
                      color: Colors.white,
                      isDark: true,
                      delay: 500,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AddDocumentScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 40),

                // ── Document Status Dashboard ───────────────────────────
                Row(
                  children: [
                    Text(
                      'DOCUMENT STATUS',
                      style: GoogleFonts.inter(
                        color: AppTheme.textGrey,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 1,
                        color: Colors.white.withOpacity(0.06),
                      ),
                    ),
                  ],
                ).animate().fadeIn(delay: 600.ms),
                const SizedBox(height: 12),
                if (documents.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: Text(
                      'No documents stored yet. Tap Scan New to add one.',
                      style: GoogleFonts.inter(
                        color: AppTheme.textGrey,
                        fontSize: 13,
                      ),
                    ),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      color: AppTheme.cardDarkGrey,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.05),
                      ),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < documents.length; i++) ...[
                          _StatusRow(
                            doc: documents[i],
                            expiryText: _expiryCountdown(
                                documents[i].authorityInfo.expiryDate),
                            expiryColor: _expiryColor(documents[i]),
                          ),
                          if (i < documents.length - 1)
                            Container(
                              height: 1,
                              margin: const EdgeInsets.symmetric(horizontal: 16),
                              color: Colors.white.withOpacity(0.04),
                            ),
                        ],
                      ],
                    ),
                  ).animate().fadeIn(delay: 650.ms).slideY(begin: 0.05, end: 0),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.cardDarkGrey,
        onPressed: () {
          context.push('/settings');
        },
        child: const Icon(Icons.settings_outlined, color: Colors.white70),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final VehicleDocument doc;
  final String expiryText;
  final Color expiryColor;

  const _StatusRow({
    required this.doc,
    required this.expiryText,
    required this.expiryColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: expiryColor,
              boxShadow: [
                BoxShadow(
                  color: expiryColor.withOpacity(0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              doc.type.displayName,
              style: GoogleFonts.inter(
                color: Colors.white.withOpacity(0.85),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            expiryText,
            style: GoogleFonts.inter(
              color: expiryColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Menu Card Widget ──────────────────────────────────────────────────────────
class _MenuCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final bool isDark;
  final int delay;
  final VoidCallback onTap;

  const _MenuCard({
    required this.title,
    required this.icon,
    required this.color,
    this.isDark = false,
    required this.delay,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.cardDarkGrey,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withOpacity(0.05),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white : color.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isDark ? Colors.black : color,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: Colors.white.withOpacity(0.3),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    ).animate().fadeIn(delay: delay.ms).slideX(begin: 0.1, end: 0);
  }
}
