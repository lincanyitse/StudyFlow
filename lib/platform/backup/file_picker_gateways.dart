import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:studyflow/application/services/backup_file_gateway.dart';
import 'package:studyflow/application/services/plan_file_gateway.dart';
import 'package:studyflow/platform/backup/directory_backup.dart';

final class FilePickerPlanGateway implements PlanFileGateway {
  const FilePickerPlanGateway();

  @override
  Future<PickedPlanFile?> pickPlan() async {
    final file = await FilePicker.pickFile(
      dialogTitle: '选择学习计划',
      type: FileType.custom,
      allowedExtensions: const ['md', 'csv', 'zip'],
    );
    if (file == null) {
      return null;
    }
    final Uint8List bytes = await file.readAsBytes();
    return PickedPlanFile(name: file.name, bytes: bytes);
  }
}

/// Uses the system picker for restore while keeping directory exports.
final class FilePickerBackupGateway implements BackupFileGateway {
  FilePickerBackupGateway(this._exports);

  final DirectoryBackupGateway _exports;

  @override
  Future<Uint8List?> pick() async {
    final file = await FilePicker.pickFile(
      dialogTitle: '选择 StudyFlow 备份',
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (file == null) {
      return null;
    }
    return file.readAsBytes();
  }

  @override
  Future<void> share(Uint8List bytes, {required String filename}) {
    return _exports.share(bytes, filename: filename);
  }
}
