class ReviewEngine {
  static int nextIntervalDays({
    required int quality,
    required int repetitions,
  }) {
    if (quality < 3) return 1;
    if (repetitions <= 0) return 1;
    if (repetitions == 1) return 2;
    if (repetitions == 2) return 4;
    if (repetitions == 3) return 7;
    if (repetitions == 4) return 14;
    return (repetitions * 4).clamp(21, 60);
  }

  static DateTime nextReview({
    required DateTime now,
    required int quality,
    required int repetitions,
  }) => now.add(
    Duration(
      days: nextIntervalDays(quality: quality, repetitions: repetitions),
    ),
  );
}
