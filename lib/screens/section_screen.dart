import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../services/vault_store.dart';
import 'viewer_screen.dart';

/// Lists one kind of file (Pictures, Videos or Files) and lets you add/delete.
class SectionScreen extends StatefulWidget {
  final VaultStore store;
  final AppSettings settings;
  final FileKind kind;
  final String title;
  final bool autoImport;
  const SectionScreen({
    super.key,
    required this.store,
    required this.settings,
    required this.kind,
    required this.title,
    this.autoImport = false,
  });

  @override
  State<SectionScreen> createState() => _SectionScreenState();
}

class _SectionScreenState extends State<SectionScreen> {
  bool _busy = false;

  List<VaultFile> get _items => widget.store.ofKind(widget.kind);

  @override
  void initState() {
    super.initState();
    if (widget.autoImport) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _import());
    }
  }

  FileType get _pickerType => switch (widget.kind) {
        FileKind.image => FileType.image,
        FileKind.video => FileType.video,
        FileKind.other => FileType.any,
      };

  Future<void> _import() async {
    lockSuspended = true;
    FilePickerResult? res;
    try {
      res = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: _pickerType,
      );
    } finally {
      lockSuspended = false;
    }
    if (res == null || !mounted) return;
    setState(() => _busy = true);
    for (final f in res.files) {
      if (f.path != null) await widget.store.addFile(f.path!, f.name);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _remove(VaultFile f) async {
    final useBin = widget.settings.recycleBin;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete karein?'),
        content: Text(useBin
            ? '${f.name} Recycle Bin mein chali jayegi.'
            : '${f.name} hamesha ke liye hat jayegi.'),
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
      await widget.store.removeFile(f, useBin: useBin);
      if (mounted) setState(() {});
    }
  }

  Future<void> _open(VaultFile f) async {
    final data = await widget.store.readFile(f);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ViewerScreen(file: f, data: data)),
    );
  }

  IconData get _icon => switch (widget.kind) {
        FileKind.image => Icons.image,
        FileKind.video => Icons.movie,
        FileKind.other => Icons.insert_drive_file,
      };

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          items.isEmpty
              ? const Center(child: Text('Yahan kuch nahi hai. + dabakar add karein.'))
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final f = items[i];
                    return ListTile(
                      leading: Icon(_icon),
                      title: Text(f.name, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${(f.size / 1024).toStringAsFixed(1)} KB'),
                      onTap: () => _open(f),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _remove(f),
                      ),
                    );
                  },
                ),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _import,
        child: const Icon(Icons.add),
      ),
    );
  }
}
