import 'dart:io';
import 'dart:typed_data';

import 'package:studyflow/application/services/backup_file_gateway.dart';

/// Writes backup bytes into a local directory. Sharing and picking a file
/// through the operating system wait on plugins that are not installed yet.
final class DirectoryBackupGateway implements BackupFileGateway {
  DirectoryBackupGateway(this.directory);

  final Directory directory;

  @override
  Future<Uint8List?> pick() async => null;

  @override
  Future<void> share(Uint8List bytes, {required String filename}) async {
    await directory.create(recursive: true);
    final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    final file = File('${directory.path}/$stamp-$filename');
    await file.writeAsBytes(bytes, flush: true);
  }
}

/// Keeps the newest automatic copies made before a restore.
final class DirectoryBackupVault implements BackupVault {
  DirectoryBackupVault(this.directory, {this.keepCount = 5});

  final Directory directory;
  final int keepCount;

  @override
  Future<void> keep(Uint8List bytes, {required String label}) async {
    await directory.create(recursive: true);
    final stamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    final file = File('${directory.path}/$label-$stamp.zip');
    await file.writeAsBytes(bytes, flush: true);
    final saved = directory
        .listSync()
        .whereType<File>()
        .where(
          (item) => item.path.contains('$label-') && item.path.endsWith('.zip'),
        )
        .toList();
    saved.sort(
      (left, right) =>
          left.lastModifiedSync().compareTo(right.lastModifiedSync()),
    );
    final extra = saved.length - keepCount;
    for (var index = 0; index < extra; index += 1) {
      await saved[index].delete();
    }
  }
}
