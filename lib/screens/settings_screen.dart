import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/settings_service.dart';
import '../services/vault_store.dart';

String _delayLabel(int s) {
  if (s == 0) return 'Turant';
  if (s < 0) return 'Kabhi nahi';
  if (s < 60) return '$s sec';
  return '${s ~/ 60} min';
}

void _snack(BuildContext c, String msg) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(msg)));
}

// ---------------------------------------------------------------- Main list

class SettingsScreen extends StatelessWidget {
  final AppSettings settings;
  final AuthService auth;
  final VaultStore store;
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.auth,
    required this.store,
  });

  Widget _tile(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: color,
        child: Icon(icon, size: 18, color: Colors.white),
      ),
      title: Text(title),
      subtitle: Text(sub),
      onTap: onTap,
    );
  }

  void _push(BuildContext context, Widget w) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
  }

  @override
  Widget build(BuildContext context) {
    final isReal = store.mode == VaultMode.real;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _tile(context,
              icon: Icons.shield,
              color: const Color(0xFF2E8B57),
              title: 'Safe',
              sub: 'Lock type, auto-lock, fingerprint',
              onTap: () => _push(
                  context, SafeScreen(settings: settings, auth: auth, store: store))),
          _tile(context,
              icon: Icons.settings,
              color: Colors.grey.shade700,
              title: 'General',
              sub: 'Recycle Bin',
              onTap: () => _push(context, GeneralScreen(settings: settings))),
          if (isReal)
            _tile(context,
                icon: Icons.build,
                color: const Color(0xFF6A4FB3),
                title: 'Advanced',
                sub: 'Intruder selfie, block screenshots',
                onTap: () => _push(
                    context, AdvancedScreen(settings: settings, store: store))),
          _tile(context,
              icon: Icons.theater_comedy,
              color: const Color(0xFF1D8FD1),
              title: 'Disguise icon',
              sub: 'Agle update mein',
              onTap: () => _snack(context, 'Disguise icon agle update mein aayega')),
          _tile(context,
              icon: Icons.cloud,
              color: const Color(0xFF2A7DE1),
              title: 'Backup / Restore',
              sub: 'Agle update mein',
              onTap: () => _snack(context, 'Backup agle update mein aayega')),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------- Safe

class SafeScreen extends StatelessWidget {
  final AppSettings settings;
  final AuthService auth;
  final VaultStore store;
  const SafeScreen({
    super.key,
    required this.settings,
    required this.auth,
    required this.store,
  });

  Future<void> _pickDelay(BuildContext context) async {
    const options = [0, 15, 30, 60, 300, -1];
    final v = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('App chhodne ke baad lock'),
        children: [
          for (final o in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, o),
              child: Text(_delayLabel(o)),
            ),
        ],
      ),
    );
    if (v != null) await settings.update(() => settings.lockDelaySeconds = v);
  }

  @override
  Widget build(BuildContext context) {
    final isReal = store.mode == VaultMode.real;
    return Scaffold(
      appBar: AppBar(title: const Text('Safe')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          children: [
            if (isReal)
              ListTile(
                title: const Text('Lock type / PIN badlein'),
                subtitle: Text(settings.lockType == 'pin'
                    ? 'PIN (6 digit)'
                    : 'Password'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      ChangeCredentialsScreen(settings: settings, auth: auth),
                )),
              ),
            if (isReal)
              SwitchListTile(
                title: const Text('Fingerprint unlock'),
                subtitle: const Text('Registered fingerprint se app kholein'),
                value: settings.biometric,
                onChanged: (v) => settings.update(() => settings.biometric = v),
              ),
            ListTile(
              title: const Text('Auto-lock'),
              subtitle: Text(
                  'App chhodne ke baad: ${_delayLabel(settings.lockDelaySeconds)}'),
              onTap: () => _pickDelay(context),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ General

class GeneralScreen extends StatelessWidget {
  final AppSettings settings;
  const GeneralScreen({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('General')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          children: [
            SwitchListTile(
              title: const Text('Recycle Bin'),
              subtitle: const Text(
                  'Delete karne par file pehle Recycle Bin mein jaaye'),
              value: settings.recycleBin,
              onChanged: (v) => settings.update(() => settings.recycleBin = v),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- Advanced

class AdvancedScreen extends StatelessWidget {
  final AppSettings settings;
  final VaultStore store;
  const AdvancedScreen({super.key, required this.settings, required this.store});

  Future<void> _toggleIntruder(BuildContext context, bool on) async {
    if (on) {
      // Test the camera once so the permission prompt appears now, not later.
      lockSuspended = true;
      try {
        final cams = await availableCameras();
        final c = CameraController(
          cams.first,
          ResolutionPreset.low,
          enableAudio: false,
        );
        await c.initialize();
        await c.dispose();
      } catch (_) {
        if (context.mounted) {
          _snack(context,
              'Camera permission chahiye. Phone settings mein allow karein.');
        }
        return;
      } finally {
        lockSuspended = false;
      }
    }
    await settings.update(() => settings.intruderSelfie = on);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Advanced')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          children: [
            SwitchListTile(
              title: const Text('Intruder selfie'),
              subtitle: const Text(
                  'Galat PIN par front camera se photo (encrypted save hoti hai)'),
              value: settings.intruderSelfie,
              onChanged: (v) => _toggleIntruder(context, v),
            ),
            ListTile(
              title: const Text('Intruder log'),
              subtitle: const Text('Khinchi hui photos dekhein'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => IntruderLogScreen(store: store),
              )),
            ),
            SwitchListTile(
              title: const Text('Screenshots block karein'),
              subtitle: const Text(
                  'Screenshot aur recent-apps preview band (poori app mein)'),
              value: settings.blockScreenshots,
              onChanged: (v) =>
                  settings.update(() => settings.blockScreenshots = v),
            ),
            const ListTile(
              title: Text('Fake PIN'),
              subtitle: Text(
                  'Safe > Lock type / PIN badlein mein real aur fake dono set hote hain'),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------- Change credentials

class ChangeCredentialsScreen extends StatefulWidget {
  final AppSettings settings;
  final AuthService auth;
  const ChangeCredentialsScreen({
    super.key,
    required this.settings,
    required this.auth,
  });

  @override
  State<ChangeCredentialsScreen> createState() =>
      _ChangeCredentialsScreenState();
}

class _ChangeCredentialsScreenState extends State<ChangeCredentialsScreen> {
  late String _type = widget.settings.lockType;
  final _real = TextEditingController();
  final _real2 = TextEditingController();
  final _decoy = TextEditingController();
  final _decoy2 = TextEditingController();
  String _error = '';
  bool _saving = false;

  @override
  void dispose() {
    _real.dispose();
    _real2.dispose();
    _decoy.dispose();
    _decoy2.dispose();
    super.dispose();
  }

  bool _valid(String v) =>
      _type == 'pin' ? RegExp(r'^\d{6}$').hasMatch(v) : v.length >= 6;

  Future<void> _save() async {
    final what = _type == 'pin' ? 'PIN (6 digit)' : 'Password (kam se kam 6 akshar)';
    if (!_valid(_real.text) || !_valid(_decoy.text)) {
      setState(() => _error = 'Dono mein valid $what daalein');
      return;
    }
    if (_real.text != _real2.text || _decoy.text != _decoy2.text) {
      setState(() => _error = 'Confirm wala match nahi kar raha');
      return;
    }
    if (_real.text == _decoy.text) {
      setState(() => _error = 'Fake aur asli alag hone chahiye');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    await widget.auth.changeCredentials(real: _real.text, decoy: _decoy.text);
    await widget.settings.update(() => widget.settings.lockType = _type);
    if (!mounted) return;
    _snack(context, 'Lock badal gaya');
    Navigator.of(context).pop();
  }

  Widget _field(TextEditingController c, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: true,
        keyboardType:
            _type == 'pin' ? TextInputType.number : TextInputType.visiblePassword,
        maxLength: _type == 'pin' ? 6 : null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          counterText: '',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lock type / PIN badlein')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'pin', label: Text('PIN (6 digit)')),
              ButtonSegment(value: 'password', label: Text('Password')),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 20),
          _field(_real, 'Naya asli ${_type == 'pin' ? 'PIN' : 'password'}'),
          _field(_real2, 'Asli dobara'),
          _field(_decoy, 'Naya fake ${_type == 'pin' ? 'PIN' : 'password'}'),
          _field(_decoy2, 'Fake dobara'),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ Intruder log

class IntruderLogScreen extends StatefulWidget {
  final VaultStore store;
  const IntruderLogScreen({super.key, required this.store});

  @override
  State<IntruderLogScreen> createState() => _IntruderLogScreenState();
}

class _IntruderLogScreenState extends State<IntruderLogScreen> {
  List<File> _files = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final f = await widget.store.intruderFiles();
    if (mounted) {
      setState(() {
        _files = f;
        _loading = false;
      });
    }
  }

  String _when(File f) {
    final name = f.path.split('/').last.replaceAll('.enc', '');
    final ms = int.tryParse(name);
    if (ms == null) return name;
    return DateTime.fromMillisecondsSinceEpoch(ms).toString().split('.').first;
  }

  Future<void> _show(File f) async {
    final bytes = await widget.store.readIntruder(f);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(_when(f)),
        content: Image.memory(bytes),
      ),
    );
  }

  Future<void> _delete(File f) async {
    await f.delete();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Intruder log')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _files.isEmpty
              ? const Center(child: Text('Abhi koi photo nahi.'))
              : ListView.builder(
                  itemCount: _files.length,
                  itemBuilder: (_, i) {
                    final f = _files[i];
                    return ListTile(
                      leading: const Icon(Icons.person_search),
                      title: Text(_when(f)),
                      onTap: () => _show(f),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(f),
                      ),
                    );
                  },
                ),
    );
  }
}
