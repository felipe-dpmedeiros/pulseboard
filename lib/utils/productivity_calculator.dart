class ProductivityCalculator {
  const ProductivityCalculator._();

  static double fromCounts({
    required int completed,
    required int total,
  }) {
    if (total == 0) {
      return 0;
    }
    return (completed / total) * 100;
  }
}
