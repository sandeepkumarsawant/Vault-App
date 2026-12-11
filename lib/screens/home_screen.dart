import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../main.dart' show lockSuspended;
import '../services/vault_store.dart';

class HomeScreen extends StatefulWidget {
  final VaultStore store;
  final VoidCallback onLock;
  const HomeScreen({super.key, required this.store, required this.onLock});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _busy = false;

  VaultStore get s => widget.store;

  Future<void> _importFiles() async {
    lockSuspended = true;
    final FilePickerResult? res;
    try {
      res = await FilePicker.platform.pickFiles(allowMultiple: true);
    } finally {
      lockSuspended = false;
    }
    if (res == null) return;
    setState(() => _busy = true);
    for (final f in res.files) {
      if (f.path != null) await s.addFile(f.path!, f.name);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _editNote([VaultNote? note]) async {
    final title = TextEditingController(text: note?.title ?? '');
    final body = TextEditingController(text: note?.body ?? '');
    final save = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(note == null ? 'Naya note' : 'Note edit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: body,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Note'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == true) {
      await s.saveNote(note?.id, title.text.trim(), body.text);
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirmDelete(String what, Future<void> Function() action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete karein?'),
        content: Text('$what vault se hamesha ke liye hat jayega.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Nahi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await action();
      if (mounted) setState(() {});
    }
  }

  Future<void> _open(VaultFile f) async {
    final data = await s.readFile(f);
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _ViewerScreen(file: f, data: data)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vault'),
        actions: [
          IconButton(
            tooltip: 'Lock',
            icon: const Icon(Icons.lock),
            onPressed: widget.onLock,
          ),
        ],
      ),
      body: Stack(
        children: [
          _tab == 0 ? _filesList() : _notesList(),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _tab == 0 ? _importFiles : () => _editNote(),
        child: Icon(_tab == 0 ? Icons.add : Icons.edit),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.folder), label: 'Files'),
          NavigationDestination(icon: Icon(Icons.note), label: 'Notes'),
        ],
      ),
    );
  }

  Widget _filesList() {
    if (s.files.isEmpty) {
      return const Center(child: Text('Koi file nahi. + dabakar add karein.'));
    }
    return ListView.builder(
      itemCount: s.files.length,
      itemBuilder: (_, i) {
        final f = s.files[i];
        return ListTile(
          leading: Icon(f.isImage ? Icons.image : Icons.insert_drive_file),
          title: Text(f.name, overflow: TextOverflow.ellipsis),
          subtitle: Text('${(f.size / 1024).toStringAsFixed(1)} KB'),
          onTap: () => _open(f),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(f.name, () => s.deleteFile(f)),
          ),
        );
      },
    );
  }

  Widget _notesList() {
    if (s.notes.isEmpty) {
      return const Center(child: Text('Koi note nahi.'));
    }
    return ListView.builder(
      itemCount: s.notes.length,
      itemBuilder: (_, i) {
        final n = s.notes[i];
        return ListTile(
          title: Text(n.title.isEmpty ? '(no title)' : n.title),
          subtitle: Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: () => _editNote(n),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete('Ye note', () => s.deleteNote(n)),
          ),
        );
      },
    );
  }
}

class _ViewerScreen extends StatelessWidget {
  final VaultFile file;
  final Uint8List data;
  const _ViewerScreen({required this.file, required this.data});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(file.name)),
      body: Center(
        child: file.isImage
            ? InteractiveViewer(child: Image.memory(data))
            : Text('Is file type ka preview abhi supported nahi hai\n'
                '(${data.length} bytes, encrypted storage mein safe hai)'),
      ),
    );
  }
}
