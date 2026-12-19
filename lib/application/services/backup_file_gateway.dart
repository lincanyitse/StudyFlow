import 'dart:typed_data';

/// How a shell exports or imports a backup file. The plugin implementation
/// stays in the platform layer.
abstract interface class BackupFileGateway {
  Future<void> share(Uint8List bytes, {required String filename});

  Future<Uint8List?> pick();
}

abstract interface class BackupVault {
  Future<void> keep(Uint8List bytes, {required String label});
}

final class MemoryBackupFileGateway implements BackupFileGateway {
  Uint8List? shared;
  Uint8List? nextPick;

  @override
  Future<Uint8List?> pick() async => nextPick;

  @override
  Future<void> share(Uint8List bytes, {required String filename}) async {
    shared = bytes;
  }
}

final class MemoryBackupVault implements BackupVault {
  final List<Uint8List> kept = [];

  @override
  Future<void> keep(Uint8List bytes, {required String label}) async {
    kept.add(bytes);
  }
}
