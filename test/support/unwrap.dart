import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow/core/result/result.dart';

T unwrapOrFail<T, E>(Result<T, E> result, String Function(E error) describe) {
  return result.when(
    success: (value) => value,
    failure: (error) => fail(describe(error)),
  );
}
