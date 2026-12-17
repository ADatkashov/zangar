typedef PerformanceMonth = ({String month, int completed, int reviews, double? rating});

class PerformanceReport {
  const PerformanceReport({
    required this.orders,
    required this.completed,
    required this.reviews,
    required this.rating,
    required this.orders30,
    required this.completed30,
    required this.cancelled30,
    required this.punctual,
    required this.quality,
    required this.tidy,
    required this.stars,
    required this.months,
  });
  final int orders30, completed30, cancelled30, punctual, quality, tidy;
  final int orders;
  final int completed;
  final int reviews;
  final double? rating;
  final List<int> stars;
  final List<PerformanceMonth> months;

  factory PerformanceReport.fromJson(Map<String, dynamic> data) {
    final stars = (data['stars'] as List).cast<int>();
    final months = (data['months'] as List).cast<Map<String, dynamic>>();
    if (stars.length != 5 ||
        months.length != 6 ||
        stars.any((n) => n < 0) ||
        stars.reduce((a, b) => a + b) != data['reviews']) {
      throw const FormatException('Invalid performance report');
    }
    return PerformanceReport(
      orders: data['orders'] as int,
      completed: data['completed'] as int,
      reviews: data['reviews'] as int,
      rating: (data['rating'] as num?)?.toDouble(),
      orders30: data['orders30'] as int,
      completed30: data['completed30'] as int,
      cancelled30: data['cancelled30'] as int,
      punctual: data['punctual'] as int,
      quality: data['quality'] as int,
      tidy: data['tidy'] as int,
      stars: stars,
      months: [
        for (final m in months)
          (
            month: m['month'] as String,
            completed: m['completed'] as int,
            reviews: m['reviews'] as int,
            rating: (m['rating'] as num?)?.toDouble(),
          ),
      ],
    );
  }
}

abstract interface class PerformanceApi {
  Future<PerformanceReport> performance({required String id, required bool specialist});
}
