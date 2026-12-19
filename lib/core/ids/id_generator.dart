import 'package:uuid/uuid.dart';

/// Generates stable identifiers. Production uses UUIDv7, which sorts by time.
abstract interface class IdGenerator {
  String next();
}

final class UuidV7Generator implements IdGenerator {
  UuidV7Generator({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  @override
  String next() => _uuid.v7();
}

/// Deterministic ids for tests.
final class SequenceIdGenerator implements IdGenerator {
  SequenceIdGenerator({this.prefix = 'id'});

  final String prefix;
  int _count = 0;

  @override
  String next() {
    _count += 1;
    return '$prefix-${_count.toString().padLeft(4, '0')}';
  }
}
