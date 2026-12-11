import 'package:flutter/material.dart';

import '../services/vault_store.dart';

class RecycleScreen extends StatefulWidget {
  final VaultStore store;
  const RecycleScreen({super.key, required this.store});

  @override
  State<RecycleScreen> createState() => _RecycleScreenState();
}

class _RecycleScreenState extends State<RecycleScreen> {
  VaultStore get s => widget.store;

  Future<void> _emptyAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Bin khaali karein?'),
        content: const Text('Sab files hamesha ke liye hat jayengi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Nahi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Khaali karo'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await s.emptyTrash();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = s.trash;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recycle Bin'),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'Bin khaali karo',
              icon: const Icon(Icons.delete_sweep),
              onPressed: _emptyAll,
            ),
        ],
      ),
      body: items.isEmpty
          ? const Center(child: Text('Recycle Bin khaali hai.'))
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (_, i) {
                final f = items[i];
                return ListTile(
                  leading: const Icon(Icons.insert_drive_file),
                  title: Text(f.name, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${(f.size / 1024).toStringAsFixed(1)} KB'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Wapas lao',
                        icon: const Icon(Icons.restore),
                        onPressed: () async {
                          await s.restoreFile(f);
                          if (mounted) setState(() {});
                        },
                      ),
                      IconButton(
                        tooltip: 'Hamesha ke liye delete',
                        icon: const Icon(Icons.delete_forever),
                        onPressed: () async {
                          await s.deleteForever(f);
                          if (mounted) setState(() {});
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
