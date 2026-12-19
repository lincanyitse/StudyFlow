import 'dart:io';

import 'package:studyflow/core/result/result.dart';
import 'package:studyflow/data/repositories/atomic_file.dart';
import 'package:studyflow/data/repositories/study_snapshot.dart';
import 'package:studyflow/data/repositories/study_snapshot_codec.dart';

final class SnapshotRead {
  const SnapshotRead._({this.snapshot, this.failure});

  const SnapshotRead.empty() : this._();

  const SnapshotRead.loaded(StudySnapshot snapshot)
    : this._(snapshot: snapshot);

  const SnapshotRead.failed(SnapshotDecodeFailure failure)
    : this._(failure: failure);

  final StudySnapshot? snapshot;
  final SnapshotDecodeFailure? failure;
}

/// Durable canonical snapshot. Implementations must not delete a file they
/// cannot read.
abstract interface class SnapshotStore {
  Future<SnapshotRead> read();

  Future<void> write(String canonical);
}

/// Recovery operations for files that could not be decoded.
abstract interface class SnapshotRecovery {
  Future<int> copySnapshotFiles(Directory destination);

  Future<SnapshotDecodeFailure?> promoteBackup();

  Future<void> quarantine();
}

final class FileSnapshotStore implements SnapshotStore, SnapshotRecovery {
  FileSnapshotStore(this.directory);

  final Directory directory;
  final SerialQueue _queue = SerialQueue();

  File get _primary => File('${directory.path}/snapshot.json');

  File get _temporary => File('${directory.path}/snapshot.json.tmp');

  File get _backup => File('${directory.path}/snapshot.json.bak');

  @override
  Future<SnapshotRead> read() async {
    SnapshotDecodeFailure? failure;
    for (final file in [_primary, _temporary, _backup]) {
      if (!file.existsSync()) {
        continue;
      }
      final decoded = decodeStudySnapshot(await file.readAsString());
      if (decoded is Success<StudySnapshot, SnapshotDecodeFailure>) {
        return SnapshotRead.loaded(decoded.value);
      }
      final reason =
          (decoded as Failure<StudySnapshot, SnapshotDecodeFailure>).error;
      failure = failure == SnapshotDecodeFailure.newerVersion
          ? failure
          : reason;
    }
    if (failure == null) {
      return const SnapshotRead.empty();
    }
    return SnapshotRead.failed(failure);
  }

  @override
  Future<void> write(String canonical) {
    return _queue.enqueue(
      () => writeTextAtomically(
        _primary,
        canonical,
        rotate: () async {
          if (_primary.existsSync()) {
            if (_backup.existsSync()) {
              await _backup.delete();
            }
            await _primary.rename(_backup.path);
          }
        },
      ),
    );
  }

  /// Copies the raw snapshot files without deleting or rewriting them.
  @override
  Future<int> copySnapshotFiles(Directory destination) async {
    await destination.create(recursive: true);
    var copied = 0;
    for (final file in [_primary, _temporary, _backup]) {
      if (!file.existsSync()) {
        continue;
      }
      final name = file.uri.pathSegments.last;
      await file.copy('${destination.path}/$name');
      copied += 1;
    }
    return copied;
  }

  /// Replaces the primary file with a readable backup. Corrupt files stay put.
  @override
  Future<SnapshotDecodeFailure?> promoteBackup() async {
    if (!_backup.existsSync()) {
      return SnapshotDecodeFailure.corrupt;
    }
    final decoded = decodeStudySnapshot(await _backup.readAsString());
    if (decoded is Failure<StudySnapshot, SnapshotDecodeFailure>) {
      return decoded.error;
    }
    final stamp = DateTime.now().microsecondsSinceEpoch;
    if (_primary.existsSync()) {
      await _primary.rename('${_primary.path}.replaced-$stamp');
    }
    await _backup.copy(_primary.path);
    return null;
  }

  /// Renames every snapshot file so a new empty store can open beside them.
  @override
  Future<void> quarantine() async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    for (final file in [_primary, _temporary, _backup]) {
      if (file.existsSync()) {
        await file.rename('${file.path}.kept-$stamp');
      }
    }
  }
}
