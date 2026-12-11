import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// True while a system dialog/picker is open, so auto-lock doesn't fire.
bool lockSuspended = false;

/// Talks to MainActivity.kt (screenshot blocking).
class NativeBridge {
  static const MethodChannel _ch = MethodChannel('vault/native');

  static Future<void> setSecure(bool on) async {
    try {
      await _ch.invokeMethod('setSecure', {'on': on});
    } catch (_) {
      // Not available (e.g. non-Android build). Ignore.
    }
  }
}

/// Non-secret app settings, stored as plain JSON in the app's private folder.
class AppSettings extends ChangeNotifier {
  bool recycleBin = true;
  bool blockScreenshots = false;
  bool biometric = true;
  bool intruderSelfie = false;

  /// Seconds after leaving the app before it locks. 0 = immediately, -1 = never.
  int lockDelaySeconds = 0;

  /// 'pin' (6 digits) or 'password'.
  String lockType = 'pin';

  static Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/settings.json');
  }

  static Future<AppSettings> load() async {
    final s = AppSettings();
    try {
      final f = await _file();
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        s.recycleBin = j['recycleBin'] as bool? ?? true;
        s.blockScreenshots = j['blockScreenshots'] as bool? ?? false;
        s.biometric = j['biometric'] as bool? ?? true;
        s.intruderSelfie = j['intruderSelfie'] as bool? ?? false;
        s.lockDelaySeconds = j['lockDelaySeconds'] as int? ?? 0;
        s.lockType = j['lockType'] as String? ?? 'pin';
      }
    } catch (_) {
      // Corrupt or missing file: fall back to defaults.
    }
    return s;
  }

  Future<void> update(void Function() change) async {
    change();
    notifyListeners();
    await NativeBridge.setSecure(blockScreenshots);
    try {
      final f = await _file();
      await f.writeAsString(jsonEncode({
        'recycleBin': recycleBin,
        'blockScreenshots': blockScreenshots,
        'biometric': biometric,
        'intruderSelfie': intruderSelfie,
        'lockDelaySeconds': lockDelaySeconds,
        'lockType': lockType,
      }));
    } catch (_) {}
  }
}
