import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';

import 'vault_store.dart';

/// Takes a front-camera photo after a wrong PIN and stores it encrypted.
class IntruderService {
  static Future<void> capture(Uint8List realKey) async {
    CameraController? controller;
    try {
      final cams = await availableCameras();
      final cam = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cams.first,
      );
      controller = CameraController(
        cam,
        ResolutionPreset.low,
        enableAudio: false,
      );
      await controller.initialize();
      final shot = await controller.takePicture();
      final bytes = await shot.readAsBytes();
      await VaultStore.saveIntruder(bytes, realKey);
      try {
        await File(shot.path).delete();
      } catch (_) {}
    } catch (_) {
      // No camera or no permission: silently skip.
    } finally {
      await controller?.dispose();
    }
  }
}
