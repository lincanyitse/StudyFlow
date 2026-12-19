import 'dart:async';
import 'dart:io';

/// Serializes async writes so they finish in call order.
final class SerialQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> enqueue<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then((_) {}, onError: (_, _) {});
    return result;
  }
}

/// Writes [text] through `<target>.tmp` and renames it over [target].
///
/// When [rotate] is given it runs after the temporary file is flushed and
/// before the rename, so a caller can move the previous file aside first.
Future<void> writeTextAtomically(
  File target,
  String text, {
  Future<void> Function()? rotate,
}) async {
  await target.parent.create(recursive: true);
  final temporary = File('${target.path}.tmp');
  final sink = temporary.openWrite();
  sink.write(text);
  await sink.flush();
  await sink.close();
  await rotate?.call();
  if (target.existsSync()) {
    await target.delete();
  }
  await temporary.rename(target.path);
}
