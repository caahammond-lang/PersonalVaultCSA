import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/presentation/settings_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables for AI Services
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint("Failed to load .env file: $e");
  }

  runApp(
    const ProviderScope(
      child: PersonalDocVaultApp(),
    ),
  );
}

class PersonalDocVaultApp extends ConsumerStatefulWidget {
  const PersonalDocVaultApp({super.key});

  @override
  ConsumerState<PersonalDocVaultApp> createState() => _PersonalDocVaultAppState();
}

class _PersonalDocVaultAppState extends ConsumerState<PersonalDocVaultApp> with WidgetsBindingObserver {
  DateTime? _pausedTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedTime = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      if (_pausedTime != null) {
        final settings = ref.read(settingsProvider);
        if (settings.isBiometricEnabled) {
          final diff = DateTime.now().difference(_pausedTime!);
          if (diff.inMinutes >= settings.autoLockTimeoutMinutes) {
            // Force re-auth by navigating to /auth
            final router = ref.read(goRouterProvider);
            if (router.routerDelegate.currentConfiguration.uri.path != '/auth') {
               router.go('/auth');
            }
          }
        }
        _pausedTime = null;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final goRouter = ref.watch(goRouterProvider);

    return MaterialApp.router(
      title: 'Personal Doc Vault',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: goRouter,
    );
  }
}
