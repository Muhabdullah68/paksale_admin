import 'dart:async';
import 'package:market_place_admin/views/dashboard/dashboard_home.dart' show readableLogDetails;

import 'package:flutter_test/flutter_test.dart';
import 'package:market_place_admin/utils/dashboard_stats.dart';
import 'package:market_place_admin/utils/replay_stream.dart';
import 'package:market_place_admin/widgets/admin_ui.dart';
import 'package:market_place_admin/widgets/charts.dart';

void main() {
  final now = DateTime(2026, 3, 2, 15);

  test('days are counted up to and including today', () {
    final starts = bucketStarts(now, 7);
    expect(starts, hasLength(7));
    expect(starts.first, DateTime(2026, 2, 24));
    expect(starts.last, DateTime(2026, 3, 2));
    final counts = countPerBucket(
      [
        DateTime(2026, 2, 23, 23, 59), // too old
        DateTime(2026, 2, 24),
        DateTime(2026, 3, 2, 0, 1),
        DateTime(2026, 3, 2, 23, 59),
        DateTime(2026, 3, 3), // in the future
      ],
      starts,
      now,
    );
    expect(counts, [1, 0, 0, 0, 0, 0, 2]);
  });

  test('long ranges are grouped by week without gaps', () {
    final starts = bucketStarts(now, 90);
    expect(starts, hasLength(13));
    expect(starts.last, DateTime(2026, 2, 24));
    expect(countPerBucket([DateTime(2026, 2, 23), now], starts, now).skip(11), [
      1,
      1,
    ]);
  });

  test('small categories are folded into Other', () {
    final top = topCounts(['a', 'a', 'b', 'c', ' '], top: 2);
    expect(top.map((e) => '${e.key}${e.value}'), ['a2', 'No category1', 'Other2']);
  });

  test('order totals keep states and currencies apart', () {
    final totals = OrderTotals.of([
      OrderRecord.fromMap({'price': 100, 'status': 'delivered'}),
      OrderRecord.fromMap({'price': 50, 'currency': 'PKR'}),
      OrderRecord.fromMap({'price': 25.5, 'status': 'shipped'}),
      OrderRecord.fromMap({'price': 10, 'status': 'cancelled'}),
      OrderRecord.fromMap({'price': 999, 'currency': 'Q.R'}),
    ]);
    expect(totals.delivered, 100);
    expect(totals.open, 75.5);
    expect(totals.openCount, 2);
    expect(totals.cancelled, 10);
    expect(totals.otherCurrency, 1);
  });

  test('monthly value leaves out cancelled orders', () {
    final months = monthStarts(now, 6);
    expect(months.first, DateTime(2025, 10));
    OrderRecord order(double price, DateTime date, [String status = 'pending']) =>
        OrderRecord(title: '', price: price, status: status, createdAt: date);
    expect(
      valuePerMonth([
        order(5, DateTime(2025, 10, 31)),
        order(7, DateTime(2026, 3, 1)),
        order(9, DateTime(2026, 3, 1), 'cancelled'),
        order(11, DateTime(2025, 3, 1)),
      ], months),
      [5, 0, 0, 0, 0, 7],
    );
  });

  test('chart axes use round steps', () {
    expect(axisStep(3), 1);
    expect(axisStep(21), 10);
    expect(axisMax(21), 30);
    expect(axisMax(0), 1);
    expect(axisStep(8250000), 5000000);
  });

  test('only Cloudinary photos are resized', () {
    expect(
      thumbnailUrl(
        'https://res.cloudinary.com/x/image/upload/v1/ads/a.jpg',
        96,
      ),
      'https://res.cloudinary.com/x/image/upload/c_fill,w_96,h_96,q_auto/v1/ads/a.jpg',
    );
    expect(thumbnailUrl('https://example.com/a.jpg', 96), 'https://example.com/a.jpg');
  });

  test('a late listener gets the latest value from the same source', () async {
    var opened = 0;
    late StreamController<int> source;
    final shared = ReplayStream<int>(() {
      opened++;
      source = StreamController<int>.broadcast();
      return source.stream;
    });

    final first = <int>[], second = <int>[];
    final a = shared.stream.listen(first.add);
    await pumpEventQueue();
    source.add(1);
    source.add(2);
    await pumpEventQueue();
    final b = shared.stream.listen(second.add);
    await pumpEventQueue();
    expect(second, [2]);
    source.add(3);
    await pumpEventQueue();
    expect(first, [1, 2, 3]);
    expect(second, [2, 3]);
    expect(opened, 1);

    // Signing out and in again: closed, then opened afresh with no old value.
    await a.cancel();
    await b.cancel();
    expect(source.hasListener, isFalse);
    final third = <int>[];
    final c = shared.stream.listen(third.add);
    await pumpEventQueue();
    expect(opened, 2);
    expect(third, isEmpty);
    await c.cancel();
  });

  test('running totals count everything created up to each step', () {
    final now = DateTime(2026, 12, 18, 15);
    final starts = bucketStarts(now, 3);
    final dates = [DateTime(2026, 11, 1), DateTime(2026, 12, 16, 9), DateTime(2026, 12, 18, 8)];
    expect(runningTotals(dates, starts, now), [2, 2, 3]);
  });

  test('period counts compare with the period before', () {
    final now = DateTime(2026, 12, 18, 15);
    final dates = [DateTime(2026, 12, 17), DateTime(2026, 12, 10), DateTime(2026, 12, 5), DateTime(2026, 11, 1)];
    final c = periodCounts(dates, now, 7);
    expect(c.now, 1);
    expect(c.before, 2);
  });

  test('admin activity reads without IDs or code names', () {
    expect(readableLogDetails('PID: KfkpCg4b, Status: ProductStatus.approved'), 'Status: approved');
    expect(readableLogDetails('UID: W093q, Data: {idVerificationStatus: approved}'), 'Data: idVerificationStatus: approved');
    expect(readableLogDetails('UID: jPlG, Data: {isAdminApproved: true}'), 'Data: AdminApproved: true');
  });
}
