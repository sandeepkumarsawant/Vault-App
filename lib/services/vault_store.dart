import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'auth_service.dart';
import 'crypto_service.dart';

enum FileKind { image, video, other }

class VaultFile {
  final String id;
  final String name;
  final int size;
  final DateTime addedAt;
  DateTime? deletedAt;

  VaultFile(this.id, this.name, this.size, this.addedAt, {this.deletedAt});

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'addedAt': addedAt.toIso8601String(),
        'deletedAt': deletedAt?.toIso8601String(),
      };

  factory VaultFile.fromJson(Map<String, dynamic> j) => VaultFile(
        j['id'] as String,
        j['name'] as String,
        j['size'] as int,
        DateTime.parse(j['addedAt'] as String),
        deletedAt: j['deletedAt'] == null
            ? null
            : DateTime.parse(j['deletedAt'] as String),
      );

  static const _imageExt = ['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic'];
  static const _videoExt = ['mp4', 'mkv', 'mov', '3gp', 'webm', 'avi'];

  FileKind get kind {
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (_imageExt.contains(ext)) return FileKind.image;
    if (_videoExt.contains(ext)) return FileKind.video;
    return FileKind.other;
  }

  bool get isImage => kind == FileKind.image;
}

class VaultNote {
  final String id;
  String title;
  String body;
  VaultNote(this.id, this.title, this.body);

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'body': body};
  factory VaultNote.fromJson(Map<String, dynamic> j) =>
      VaultNote(j['id'] as String, j['title'] as String, j['body'] as String);
}

/// Encrypted storage for one vault (real or decoy).
/// Files, the file index and notes are all AES-256-GCM encrypted on disk.
class VaultStore {
  final VaultMode mode;
  final Uint8List _key;
  final Directory _dir;
  List<VaultFile> files = [];
  List<VaultNote> notes = [];

  VaultStore._(this.mode, this._key, this._dir);

  static Future<VaultStore> open(VaultMode mode, Uint8List key) async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/vault_${mode.name}');
    await dir.create(recursive: true);
    final s = VaultStore._(mode, key, dir);
    await s._load();
    return s;
  }

  File get _indexFile => File('${_dir.path}/index.enc');
  File get _notesFile => File('${_dir.path}/notes.enc');

  Future<void> _load() async {
    if (await _indexFile.exists()) {
      final raw = await CryptoService.decrypt(
        await _indexFile.readAsBytes(),
        _key,
      );
      files = (jsonDecode(utf8.decode(raw)) as List)
          .map((e) => VaultFile.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (await _notesFile.exists()) {
      final raw = await CryptoService.decrypt(
        await _notesFile.readAsBytes(),
        _key,
      );
      notes = (jsonDecode(utf8.decode(raw)) as List)
          .map((e) => VaultNote.fromJson(e as Map<String, dynamic>))
          .toList();
    }
  }

  Future<void> _saveIndex() async {
    final data = utf8.encode(jsonEncode(files.map((f) => f.toJson()).toList()));
    await _indexFile.writeAsBytes(
      await CryptoService.encrypt(Uint8List.fromList(data), _key),
      flush: true,
    );
  }

  Future<void> _saveNotes() async {
    final data = utf8.encode(jsonEncode(notes.map((n) => n.toJson()).toList()));
    await _notesFile.writeAsBytes(
      await CryptoService.encrypt(Uint8List.fromList(data), _key),
      flush: true,
    );
  }

  String _newId() => CryptoService.randomBytes(12)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  // ---- Files ----

  List<VaultFile> ofKind(FileKind k) =>
      files.where((f) => f.kind == k && f.deletedAt == null).toList();

  List<VaultFile> get trash => files.where((f) => f.deletedAt != null).toList();

  Future<void> addFile(String path, String name) async {
    final plain = await File(path).readAsBytes();
    final id = _newId();
    await File('${_dir.path}/$id.bin').writeAsBytes(
      await CryptoService.encrypt(plain, _key),
      flush: true,
    );
    files.insert(0, VaultFile(id, name, plain.length, DateTime.now()));
    await _saveIndex();
  }

  Future<Uint8List> readFile(VaultFile f) async => CryptoService.decrypt(
        await File('${_dir.path}/${f.id}.bin').readAsBytes(),
        _key,
      );

  /// Moves to the Recycle Bin, or deletes for good when [useBin] is false.
  Future<void> removeFile(VaultFile f, {required bool useBin}) async {
    if (useBin) {
      f.deletedAt = DateTime.now();
      await _saveIndex();
    } else {
      await deleteForever(f);
    }
  }

  Future<void> restoreFile(VaultFile f) async {
    f.deletedAt = null;
    await _saveIndex();
  }

  Future<void> deleteForever(VaultFile f) async {
    final file = File('${_dir.path}/${f.id}.bin');
    if (await file.exists()) await file.delete();
    files.removeWhere((x) => x.id == f.id);
    await _saveIndex();
  }

  Future<void> emptyTrash() async {
    for (final f in trash) {
      final file = File('${_dir.path}/${f.id}.bin');
      if (await file.exists()) await file.delete();
    }
    files.removeWhere((f) => f.deletedAt != null);
    await _saveIndex();
  }

  // ---- Notes ----

  Future<void> saveNote(String? id, String title, String body) async {
    if (id == null) {
      notes.insert(0, VaultNote(_newId(), title, body));
    } else {
      final n = notes.firstWhere((x) => x.id == id);
      n.title = title;
      n.body = body;
    }
    await _saveNotes();
  }

  Future<void> deleteNote(VaultNote n) async {
    notes.removeWhere((x) => x.id == n.id);
    await _saveNotes();
  }

  // ---- Intruder selfies (always stored in the real vault, encrypted) ----

  static Future<Directory> _intruderDir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/vault_real/intruders');
    await d.create(recursive: true);
    return d;
  }

  static Future<void> saveIntruder(Uint8List jpeg, Uint8List key) async {
    final d = await _intruderDir();
    final name = '${DateTime.now().millisecondsSinceEpoch}.enc';
    await File('${d.path}/$name').writeAsBytes(
      await CryptoService.encrypt(jpeg, key),
      flush: true,
    );
  }

  Future<List<File>> intruderFiles() async {
    final d = await _intruderDir();
    final list = await d.list().where((e) => e is File).cast<File>().toList();
    list.sort((a, b) => b.path.compareTo(a.path));
    return list;
  }

  Future<Uint8List> readIntruder(File f) async =>
      CryptoService.decrypt(await f.readAsBytes(), _key);
}
