import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/settings_service.dart';
import '../services/vault_store.dart';
import 'notes_screen.dart';
import 'recycle_screen.dart';
import 'section_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final VaultStore store;
  final AppSettings settings;
  final AuthService auth;
  final VoidCallback onLock;
  const HomeScreen({
    super.key,
    required this.store,
    required this.settings,
    required this.auth,
    required this.onLock,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  VaultStore get s => widget.store;

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  void _soon(String what) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$what agle update mein aayega')),
    );
  }

  void _openSection(FileKind kind, String title, {bool autoImport = false}) {
    _push(SectionScreen(
      store: s,
      settings: widget.settings,
      kind: kind,
      title: title,
      autoImport: autoImport,
    ));
  }

  void _openNotes() => _push(NotesScreen(store: s));

  void _openRecycle() => _push(RecycleScreen(store: s));

  void _openSettings() => _push(SettingsScreen(
        settings: widget.settings,
        auth: widget.auth,
        store: s,
      ));

  void _addMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text('Pictures add karein'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openSection(FileKind.image, 'Pictures', autoImport: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.movie),
              title: const Text('Videos add karein'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openSection(FileKind.video, 'Videos', autoImport: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder),
              title: const Text('Files add karein'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openSection(FileKind.other, 'Files', autoImport: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lockbox'),
        actions: [
          IconButton(
            tooltip: 'Lock',
            icon: const Icon(Icons.lock),
            onPressed: widget.onLock,
          ),
        ],
      ),
      drawer: _drawer(),
      body: GridView.count(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        padding: const EdgeInsets.all(16),
        childAspectRatio: 1.15,
        children: [
          _tile(Icons.image, const Color(0xFF3F6FE0),
              'Pictures (${s.ofKind(FileKind.image).length})',
              () => _openSection(FileKind.image, 'Pictures')),
          _tile(Icons.movie, const Color(0xFFD98A1F),
              'Videos (${s.ofKind(FileKind.video).length})',
              () => _openSection(FileKind.video, 'Videos')),
          _tile(Icons.folder, const Color(0xFF1FA6A0),
              'Files (${s.ofKind(FileKind.other).length})',
              () => _openSection(FileKind.other, 'Files')),
          _tile(Icons.note_alt, const Color(0xFF8A5BD6),
              'Notes (${s.notes.length})', _openNotes),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addMenu,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _tile(IconData icon, Color color, String label, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF1C2026),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                color: color,
                child: Icon(icon, size: 40, color: Colors.white),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawer() {
    Widget item(IconData icon, String title, VoidCallback onTap,
        {bool selected = false}) {
      return ListTile(
        leading: Icon(icon),
        title: Text(title),
        selected: selected,
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
      );
    }

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 24,
                  child: Icon(Icons.lock_person),
                ),
                const SizedBox(width: 12),
                Text('Lockbox', style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
          ),
          item(Icons.inventory_2, 'Vault', () {}, selected: true),
          item(Icons.public, 'Private Browser', () => _soon('Private Browser')),
          item(Icons.note_alt, 'Notes', _openNotes),
          item(Icons.delete, 'Recycle Bin', _openRecycle),
          item(Icons.photo_camera, 'Private Camera',
              () => _soon('Private Camera')),
          const Divider(),
          item(Icons.settings, 'Settings', _openSettings),
          item(Icons.info_outline, 'About', () {
            showAboutDialog(
              context: context,
              applicationName: 'Lockbox',
              applicationVersion: '0.2.0',
              children: const [
                Text('Personal encrypted vault. Original code, open source.'),
              ],
            );
          }),
        ],
      ),
    );
  }
}
