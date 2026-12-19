import 'package:studyflow/core/time/local_date.dart';
import 'package:studyflow/core/time/zone_id.dart';
import 'package:studyflow/domain/review/review_event.dart';

/// Parameters for `sm2-inspired-v1`. Unknown algorithm versions are kept in
/// the event log and skipped here, with [ReviewState.unsupportedAlgorithm].
const reviewAlgorithmVersion = 'sm2-inspired-v1';

const initialEase = 2.5;
const minimumEase = 1.3;
const maximumEase = 3.0;

final class ReviewState {
  const ReviewState({
    required this.ease,
    required this.intervalDays,
    required this.streak,
    required this.dueOn,
    required this.unsupportedAlgorithm,
  });

  final double ease;
  final int intervalDays;
  final int streak;
  final LocalDate? dueOn;
  final bool unsupportedAlgorithm;

  static const initial = ReviewState(
    ease: initialEase,
    intervalDays: 0,
    streak: 0,
    dueOn: null,
    unsupportedAlgorithm: false,
  );

  bool isDueOn(LocalDate today) =>
      dueOn == null || dueOn!.compareTo(today) <= 0;
}

ReviewState projectReviewState(Iterable<ReviewEvent> events, ZoneId zone) {
  final sorted = [...events]..sort(compareReviewEvents);
  var state = ReviewState.initial;
  for (final event in sorted) {
    state = applyReview(state, event, zone);
  }
  return state;
}

ReviewState applyReview(ReviewState state, ReviewEvent event, ZoneId zone) {
  if (event.algorithmVersion != reviewAlgorithmVersion) {
    return ReviewState(
      ease: state.ease,
      intervalDays: state.intervalDays,
      streak: state.streak,
      dueOn: state.dueOn,
      unsupportedAlgorithm: true,
    );
  }
  final ease = switch (event.rating) {
    ReviewRating.again => _clampEase(state.ease - 0.20),
    ReviewRating.hard => _clampEase(state.ease - 0.15),
    ReviewRating.good => state.ease,
    ReviewRating.easy => _clampEase(state.ease + 0.15),
  };
  final goodInterval = _goodInterval(state);
  final interval = switch (event.rating) {
    ReviewRating.again => 1,
    ReviewRating.hard => _atLeastOne((state.intervalDays * 1.2).round()),
    ReviewRating.good => goodInterval,
    ReviewRating.easy => _atLeastOne((goodInterval * 1.3).round()),
  };
  final streak = switch (event.rating) {
    ReviewRating.again => 0,
    ReviewRating.hard => state.streak,
    ReviewRating.good || ReviewRating.easy => state.streak + 1,
  };
  return ReviewState(
    ease: ease,
    intervalDays: interval,
    streak: streak,
    dueOn: zone.localDate(event.reviewedAt).addDays(interval),
    unsupportedAlgorithm: state.unsupportedAlgorithm,
  );
}

int _goodInterval(ReviewState state) {
  if (state.streak <= 0) {
    return 1;
  }
  if (state.streak == 1) {
    return 6;
  }
  return _atLeastOne((state.intervalDays * state.ease).round());
}

int _atLeastOne(int days) => days < 1 ? 1 : days;

double _clampEase(double ease) {
  final clamped = ease.clamp(minimumEase, maximumEase);
  return (clamped * 100).round() / 100;
}
