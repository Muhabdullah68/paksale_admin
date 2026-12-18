import 'package:cloud_firestore/cloud_firestore.dart';

/// Start of each chart step, oldest first, ending with the step that contains
/// [now]. Up to 31 days are shown by day, longer ranges by week.
List<DateTime> bucketStarts(DateTime now, int days) {
  final step = days > 31 ? 7 : 1;
  final count = (days / step).ceil();
  return [
    for (var i = count - 1; i >= 0; i--)
      DateTime(now.year, now.month, now.day - i * step - (step - 1)),
  ];
}

/// How many of [dates] fall in each step. Dates outside the range are ignored.
List<int> countPerBucket(
  Iterable<DateTime> dates,
  List<DateTime> starts,
  DateTime now,
) {
  final counts = List<int>.filled(starts.length, 0);
  final end = DateTime(now.year, now.month, now.day + 1);
  for (final date in dates) {
    if (!date.isBefore(end)) continue;
    for (var i = starts.length - 1; i >= 0; i--) {
      if (!date.isBefore(starts[i])) {
        counts[i]++;
        break;
      }
    }
  }
  return counts;
}

/// The [top] most common labels with their counts; the rest become "Other".
List<MapEntry<String, int>> topCounts(Iterable<String> labels, {int top = 6}) {
  final counts = <String, int>{};
  for (final raw in labels) {
    final label = raw.trim().isEmpty ? 'No category' : raw.trim();
    counts[label] = (counts[label] ?? 0) + 1;
  }
  final sorted = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
  if (sorted.length <= top) return sorted;
  final rest = sorted.skip(top).fold<int>(0, (total, e) => total + e.value);
  return [...sorted.take(top), MapEntry('Other', rest)];
}

/// One cash-on-delivery order, as far as the money totals need it.
class OrderRecord {
  final String title;
  final double price;
  final String currency;
  final String status;
  final DateTime? createdAt;

  const OrderRecord({
    required this.title,
    required this.price,
    this.currency = 'Rs.',
    required this.status,
    this.createdAt,
  });

  factory OrderRecord.fromMap(Map<String, dynamic> map) => OrderRecord(
    title: map['productTitle']?.toString() ?? '',
    price: (map['price'] as num?)?.toDouble() ?? 0,
    currency: map['currency']?.toString() ?? 'Rs.',
    status: map['status']?.toString() ?? 'pending',
    createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
  );

  bool get isRupees => const {
    '',
    'rs',
    'pkr',
  }.contains(currency.toLowerCase().replaceAll('.', '').trim());
  bool get isDelivered => status == 'delivered';
  bool get isCancelled => status == 'cancelled';
  bool get isOpen => !isDelivered && !isCancelled;
}

/// Totals of the rupee orders. Orders in another currency are only counted in
/// [otherCurrency], because adding them up would give a meaningless figure.
class OrderTotals {
  final double delivered;
  final double open;
  final double cancelled;
  final int deliveredCount;
  final int openCount;
  final int cancelledCount;
  final int otherCurrency;

  const OrderTotals({
    this.delivered = 0,
    this.open = 0,
    this.cancelled = 0,
    this.deliveredCount = 0,
    this.openCount = 0,
    this.cancelledCount = 0,
    this.otherCurrency = 0,
  });

  factory OrderTotals.of(Iterable<OrderRecord> orders) {
    double sum(Iterable<OrderRecord> list) =>
        list.fold(0, (total, o) => total + o.price);
    final rupees = orders.where((o) => o.isRupees).toList();
    final delivered = rupees.where((o) => o.isDelivered);
    final open = rupees.where((o) => o.isOpen);
    final cancelled = rupees.where((o) => o.isCancelled);
    return OrderTotals(
      delivered: sum(delivered),
      open: sum(open),
      cancelled: sum(cancelled),
      deliveredCount: delivered.length,
      openCount: open.length,
      cancelledCount: cancelled.length,
      otherCurrency: orders.length - rupees.length,
    );
  }
}

/// First day of each of the last [months] months, oldest first.
List<DateTime> monthStarts(DateTime now, int months) => [
  for (var i = months - 1; i >= 0; i--) DateTime(now.year, now.month - i),
];

/// Value of the orders placed in each month, leaving out cancelled ones.
/// With [where], only the orders it accepts are added.
List<double> valuePerMonth(
  Iterable<OrderRecord> orders,
  List<DateTime> months, {
  bool Function(OrderRecord order)? where,
}) {
  final totals = List<double>.filled(months.length, 0);
  for (final order in orders) {
    final date = order.createdAt;
    if (date == null || order.isCancelled || !order.isRupees) continue;
    if (where != null && !where(order)) continue;
    final i = months.indexWhere(
      (m) => m.year == date.year && m.month == date.month,
    );
    if (i >= 0) totals[i] += order.price;
  }
  return totals;
}

/// How many months the chart shows: back to the oldest order, at least
/// [least] and at most [most].
int monthsToShow(Iterable<OrderRecord> orders, DateTime now,
    {int least = 6, int most = 12}) {
  final dates = orders.map((o) => o.createdAt).whereType<DateTime>();
  if (dates.isEmpty) return least;
  final oldest = dates.reduce((a, b) => a.isBefore(b) ? a : b);
  final span = (now.year - oldest.year) * 12 + now.month - oldest.month + 1;
  return span.clamp(least, most);
}

/// The running total at the end of each step: everything created up to then.
List<int> runningTotals(Iterable<DateTime> dates, List<DateTime> starts, DateTime now) {
  final list = dates.toList()..sort();
  final totals = <int>[];
  var i = 0;
  for (var s = 0; s < starts.length; s++) {
    final end = s + 1 < starts.length ? starts[s + 1] : DateTime(now.year, now.month, now.day + 1);
    while (i < list.length && list[i].isBefore(end)) {
      i++;
    }
    totals.add(i);
  }
  return totals;
}

/// How many [dates] fall in the last [days] days, and in the [days] before.
({int now, int before}) periodCounts(Iterable<DateTime> dates, DateTime now, int days) {
  final end = DateTime(now.year, now.month, now.day + 1);
  final start = end.subtract(Duration(days: days));
  final earlier = start.subtract(Duration(days: days));
  var current = 0, previous = 0;
  for (final d in dates) {
    if (!d.isBefore(start) && d.isBefore(end)) {
      current++;
    } else if (!d.isBefore(earlier) && d.isBefore(start)) {
      previous++;
    }
  }
  return (now: current, before: previous);
}
