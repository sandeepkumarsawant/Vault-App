import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/vault_store.dart';

class ViewerScreen extends StatelessWidget {
  final VaultFile file;
  final Uint8List data;
  const ViewerScreen({super.key, required this.file, required this.data});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(file.name)),
      body: Center(
        child: file.isImage
            ? InteractiveViewer(child: Image.memory(data))
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Is file type ka preview abhi supported nahi hai.\n'
                  '(${data.length} bytes, encrypted storage mein safe hai)',
                  textAlign: TextAlign.center,
                ),
              ),
      ),
    );
  }
}
