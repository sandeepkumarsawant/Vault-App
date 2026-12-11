import 'package:flutter/material.dart';

import '../services/vault_store.dart';

class NotesScreen extends StatefulWidget {
  final VaultStore store;
  const NotesScreen({super.key, required this.store});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  VaultStore get s => widget.store;

  Future<void> _edit([VaultNote? note]) async {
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
    final t = title.text.trim();
    final b = body.text;
    if (save == true) {
      await s.saveNote(note?.id, t, b);
      if (mounted) setState(() {});
    }
  }

  Future<void> _delete(VaultNote n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Note delete karein?'),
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
      await s.deleteNote(n);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notes')),
      body: s.notes.isEmpty
          ? const Center(child: Text('Koi note nahi.'))
          : ListView.builder(
              itemCount: s.notes.length,
              itemBuilder: (_, i) {
                final n = s.notes[i];
                return ListTile(
                  title: Text(n.title.isEmpty ? '(no title)' : n.title),
                  subtitle: Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => _edit(n),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(n),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _edit(),
        child: const Icon(Icons.edit),
      ),
    );
  }
}
