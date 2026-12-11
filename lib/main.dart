import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/lock_screen.dart';
import 'services/auth_service.dart';
import 'services/vault_store.dart';

/// Set to true while a system picker is open, so auto-lock doesn't kill the import.
bool lockSuspended = false;

void main() => runApp(const VaultApp());

class VaultApp extends StatelessWidget {
  const VaultApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vault',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      home: const AppRoot(),
    );
  }
}

/// Holds the unlocked store. Locks automatically when the app goes to background.
class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> with WidgetsBindingObserver {
  final AuthService _auth = AuthService();
  VaultStore? _store;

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
    if (state == AppLifecycleState.paused && !lockSuspended) _lock();
  }

  void _lock() {
    if (_store != null) setState(() => _store = null);
  }

  Future<void> _onUnlocked(UnlockResult r) async {
    final s = await VaultStore.open(r.mode!, r.key!);
    if (mounted) setState(() => _store = s);
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    if (store == null) {
      return LockScreen(auth: _auth, onUnlocked: _onUnlocked);
    }
    return HomeScreen(store: store, onLock: _lock);
  }
}
