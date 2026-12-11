import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/lock_screen.dart';
import 'services/auth_service.dart';
import 'services/settings_service.dart';
import 'services/vault_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await AppSettings.load();
  await NativeBridge.setSecure(settings.blockScreenshots);
  runApp(VaultApp(settings: settings));
}

class VaultApp extends StatelessWidget {
  final AppSettings settings;
  const VaultApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lockbox',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF5B8CFF),
        scaffoldBackgroundColor: const Color(0xFF121417),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF181B20)),
      ),
      home: AppRoot(settings: settings),
    );
  }
}

/// Holds the unlocked store and applies the auto-lock rules.
class AppRoot extends StatefulWidget {
  final AppSettings settings;
  const AppRoot({super.key, required this.settings});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> with WidgetsBindingObserver {
  final AuthService _auth = AuthService();
  VaultStore? _store;
  DateTime? _pausedAt;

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
    if (_store == null) return;
    final delay = widget.settings.lockDelaySeconds;
    if (state == AppLifecycleState.paused) {
      if (lockSuspended) return;
      _pausedAt = DateTime.now();
      if (delay == 0) _lock();
    } else if (state == AppLifecycleState.resumed) {
      final p = _pausedAt;
      _pausedAt = null;
      if (p != null &&
          delay > 0 &&
          DateTime.now().difference(p).inSeconds >= delay) {
        _lock();
      }
    }
  }

  void _lock() {
    if (_store == null) return;
    // Close every pushed screen/dialog so nothing stays visible over the lock.
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() => _store = null);
  }

  Future<void> _onUnlocked(UnlockResult r) async {
    final s = await VaultStore.open(r.mode!, r.key!);
    if (mounted) setState(() => _store = s);
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    if (store == null) {
      return LockScreen(
        auth: _auth,
        settings: widget.settings,
        onUnlocked: _onUnlocked,
      );
    }
    return HomeScreen(
      store: store,
      settings: widget.settings,
      auth: _auth,
      onLock: _lock,
    );
  }
}
