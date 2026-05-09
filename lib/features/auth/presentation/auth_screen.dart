import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/services/local_auth_service.dart';
import '../../settings/presentation/settings_provider.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _isAuthenticating = true;
  bool _authFailed = false;

  @override
  void initState() {
    super.initState();
    _authenticate();
  }

  Future<void> _authenticate() async {
    setState(() {
      _isAuthenticating = true;
      _authFailed = false;
    });

    final authService = ref.read(localAuthServiceProvider);
    final isBiometricEnabled = ref.read(settingsProvider).isBiometricEnabled;
    final success = await authService.authenticate(isBiometricEnabled: isBiometricEnabled);

    if (mounted) {
      if (success) {
        context.go('/dashboard');
      } else {
        setState(() {
          _isAuthenticating = false;
          _authFailed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundBlack,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.cardDarkGrey,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _authFailed
                      ? AppTheme.errorRed.withOpacity(0.5)
                      : AppTheme.jamaicanGreen.withOpacity(0.3),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (_authFailed
                            ? AppTheme.errorRed
                            : AppTheme.jamaicanGreen)
                        .withOpacity(0.1),
                    blurRadius: 20,
                    spreadRadius: 5,
                  ),
                ],
              ),
              child: Icon(
                _authFailed ? Icons.lock_outline : Icons.security,
                color: _authFailed ? AppTheme.errorRed : AppTheme.jamaicanGreen,
                size: 64,
              ),
            ).animate().scale(duration: 400.ms, curve: Curves.easeOutBack),

            const SizedBox(height: 32),

            Text(
              'PERSONAL DOC VAULT',
              style: GoogleFonts.inter(
                color: AppTheme.textGrey,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 4.0,
              ),
            ).animate().fadeIn(delay: 200.ms),

            const SizedBox(height: 16),

            if (_isAuthenticating)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  color: AppTheme.jamaicanGreen,
                  strokeWidth: 2,
                ),
              ).animate().fadeIn(delay: 400.ms)
            else if (_authFailed)
              Column(
                children: [
                  Text(
                    'Authentication required to access your vault',
                    style: GoogleFonts.inter(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ).animate().fadeIn(),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _authenticate,
                    icon: const Icon(Icons.refresh, color: Colors.black),
                    label: Text(
                      'Retry',
                      style: GoogleFonts.inter(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.jamaicanGreen,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2, end: 0),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
