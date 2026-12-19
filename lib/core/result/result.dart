/// A success or a typed failure. The pure layers use this instead of throwing
/// for expected validation and decode errors.
sealed class Result<T, E> {
  const Result();

  R when<R>({
    required R Function(T value) success,
    required R Function(E error) failure,
  }) {
    final self = this;
    return switch (self) {
      Success<T, E>(:final value) => success(value),
      Failure<T, E>(:final error) => failure(error),
    };
  }

  Result<R, E> map<R>(R Function(T value) transform) {
    return when(
      success: (value) => Success(transform(value)),
      failure: Failure.new,
    );
  }

  Result<R, E> flatMap<R>(Result<R, E> Function(T value) transform) {
    return when(success: transform, failure: Failure.new);
  }
}

final class Success<T, E> extends Result<T, E> {
  const Success(this.value);

  final T value;
}

final class Failure<T, E> extends Result<T, E> {
  const Failure(this.error);

  final E error;
}
