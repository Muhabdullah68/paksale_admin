import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../models/product_model.dart';
import '../../models/user_model.dart';
import '../../services/firebase_service.dart';
import '../../utils/dashboard_stats.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/charts.dart';
import '../../widgets/page_header.dart';

class DashboardHome extends StatelessWidget {
  final void Function(int) onCardTap;
  final void Function({ProductStatus? status, bool? featured})
  onNavigateToProducts;
  final void Function({SellerTier? tier}) onNavigateToUsers;

  const DashboardHome({
    super.key,
    required this.onCardTap,
    required this.onNavigateToProducts,
    required this.onNavigateToUsers,
  });

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    return StreamBuilder<List<ProductModel>>(
      stream: service.getAllProducts(),
      builder: (context, ads) => StreamBuilder<List<UserModel>>(
        stream: service.getUsers(),
        builder: (context, members) => _content(context, service, ads, members),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    FirebaseService service,
    AsyncSnapshot<List<ProductModel>> ads,
    AsyncSnapshot<List<UserModel>> members,
  ) {
    final gap = isPhone(context) ? 12.0 : 18.0;
    final secondary = [
      _SmallStat(
        'Open reports',
        Icons.flag_rounded,
        count: service.watchOpenReports(),
        onTap: () => onCardTap(4),
      ),
      _SmallStat(
        'Verified sellers',
        Icons.verified_rounded,
        live: _liveCount(members, (u) => u.sellerTier != SellerTier.free),
        count: service.watchCount('users', where: service.verifiedSellersQuery),
        onTap: () => onNavigateToUsers(tier: SellerTier.verified),
      ),
      _SmallStat(
        'Premium ads',
        Icons.star_rounded,
        live: _liveCount(ads, (p) => p.isFeatured),
        count: service.watchCount('products', where: service.featuredProductsQuery),
        onTap: () => onNavigateToProducts(featured: true),
      ),
      _SmallStat(
        'Categories',
        Icons.category_rounded,
        count: service.watchCount('categories'),
        onTap: () => onCardTap(6),
      ),
      _SmallStat(
        'Active banners',
        Icons.view_carousel_rounded,
        count: service.watchCount('banners', where: service.activeBannersQuery),
        onTap: () => onCardTap(6),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final stack = width < 900;
        return SingleChildScrollView(
          padding: pagePadding(context),
          child: Column(
            spacing: gap,
            children: [
              _WelcomeBanner(
                ads: ads.data ?? const [],
                members: members.data ?? const [],
                onReviewAds: () => onNavigateToProducts(status: ProductStatus.pending),
                onOpen: onCardTap,
              ),
              TrendsSection(ads: ads, members: members, gap: gap),
              _grid(
                secondary,
                columns: width < 600 ? 2 : width < 1000 ? 3 : 5,
                gap: gap,
              ),
              ResponsiveRow(
                stack: stack,
                spacing: gap,
                children: [_statusCard(ads), _platformCard(ads, members)],
              ),
              ResponsiveRow(
                stack: stack,
                spacing: gap,
                flex: const [1, 2],
                children: [_categoryCard(ads), _logsCard(service)],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _platformCard(
    AsyncSnapshot<List<ProductModel>> ads,
    AsyncSnapshot<List<UserModel>> members,
  ) {
    List<StatusSlice> split(Iterable<String> platforms) {
      var web = 0, app = 0, both = 0;
      for (final p in platforms) {
        switch (p) {
          case 'web':
            web++;
          case 'app':
            app++;
          default:
            both++;
        }
      }
      return [
        StatusSlice('Website', web, AppColors.chartMaroon),
        StatusSlice('App', app, AppColors.chartGold),
        StatusSlice('Both', both, AppColors.textSecondary),
      ];
    }

    final label = GoogleFonts.inter(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AppColors.textPrimary,
    );
    return _ChartCard(
      title: 'Website or app',
      loading: !ads.hasData && !members.hasData && !ads.hasError && !members.hasError,
      failed: ads.hasError && members.hasError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 22,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text('Where members joined', style: label),
              SplitBar(parts: split((members.data ?? const []).map((u) => u.platform))),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text('Who sees the ads', style: label),
              SplitBar(parts: split((ads.data ?? const []).map((p) => p.platform))),
            ],
          ),
        ],
      ),
    );
  }

  /// Count from a loaded list, or null while loading or when the list is cut
  /// off at its limit and so cannot be trusted as a total.
  static int? _liveCount<T>(
    AsyncSnapshot<List<T>> list,
    bool Function(T) test,
  ) {
    final items = list.data;
    if (items == null || items.length >= FirebaseService.listLimit) return null;
    return items.where(test).length;
  }

  Widget _grid(
    List<Widget> tiles, {
    required int columns,
    required double gap,
  }) {
    return Column(
      spacing: gap,
      children: [
        for (var i = 0; i < tiles.length; i += columns)
          Row(
            spacing: gap,
            children: [
              for (var j = i; j < i + columns; j++)
                // A short last row stretches instead of leaving a gap.
                if (j < tiles.length) Expanded(child: tiles[j]),
            ],
          ),
      ],
    );
  }

  Widget _statusCard(AsyncSnapshot<List<ProductModel>> ads) {
    final list = ads.data ?? const <ProductModel>[];
    int count(bool Function(ProductModel) test) => list.where(test).length;
    return _ChartCard(
      title: 'Ads by status',
      loading: !ads.hasData && !ads.hasError,
      failed: ads.hasError,
      child: StatusRing(
        totalLabel: 'ads',
        slices: [
          StatusSlice(
            'Approved',
            count((p) => p.status == ProductStatus.approved),
            AppColors.chartGreen,
          ),
          StatusSlice(
            'Pending',
            count((p) => p.status == ProductStatus.pending),
            AppColors.chartAmber,
          ),
          StatusSlice(
            'Rejected',
            count((p) => p.status == ProductStatus.rejected),
            AppColors.chartRed,
          ),
        ],
      ),
    );
  }

  Widget _categoryCard(AsyncSnapshot<List<ProductModel>> ads) {
    final top = topCounts(
      (ads.data ?? const []).map((p) => p.category),
      top: 8,
    );
    return _ChartCard(
      title: 'Ads by category',
      loading: !ads.hasData && !ads.hasError,
      failed: ads.hasError,
      child: top.isEmpty
          ? const ListMessage(icon: Icons.category_outlined, title: 'No ads yet')
          : RankedBars(entries: top),
    );
  }

  Widget _logsCard(FirebaseService service) {
    return StreamBuilder<QuerySnapshot>(
      stream: service.getSystemLogs(),
      builder: (context, snapshot) {
        final logs = (snapshot.data?.docs ?? const []).take(10).toList();
        return _ChartCard(
          title: 'Recent admin activity',
          loading: !snapshot.hasData && !snapshot.hasError,
          failed: snapshot.hasError,
          child: logs.isEmpty
              ? const ListMessage(
                  icon: Icons.history_rounded,
                  title: 'No activity yet',
                )
              : Column(
                  children: [
                    for (final log in logs)
                      _LogRow(log.data() as Map<String, dynamic>),
                  ],
                ),
        );
      },
    );
  }
}

/// Maroon banner: greeting, the headline numbers, and what needs attention.
class _WelcomeBanner extends StatelessWidget {
  final List<ProductModel> ads;
  final List<UserModel> members;
  final VoidCallback onReviewAds;
  final void Function(int index) onOpen;

  const _WelcomeBanner({
    required this.ads,
    required this.members,
    required this.onReviewAds,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    final phone = isPhone(context);
    final now = DateTime.now();
    final hour = now.hour;
    final greeting = hour < 12 ? 'Good morning' : hour < 17 ? 'Good afternoon' : 'Good evening';
    final live = ads.where((p) => p.status == ProductStatus.approved).length;
    final pending = ads.where((p) => p.status == ProductStatus.pending).toList();
    final feesDue = pending.where((p) => (p.adFee ?? 0) > 0).length;
    final weekAgo = now.subtract(const Duration(days: 7));
    final active = members.where((u) => u.lastActiveAt?.isAfter(weekAgo) ?? false).length;

    Widget figure(num value, String label) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedNumber(
              value,
              style: GoogleFonts.inter(
                fontSize: phone ? 26 : 34,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                height: 1.1,
              ),
            ),
            Text(label,
                style: GoogleFonts.inter(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.75))),
          ],
        );

    Widget chip(IconData icon, String text, VoidCallback onTap, {bool hot = false}) => Material(
          color: hot ? AppColors.goldOnMaroon : Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(icon, size: 16, color: hot ? AppColors.primaryDark : Colors.white),
                  Text(text,
                      style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: hot ? AppColors.primaryDark : Colors.white)),
                ],
              ),
            ),
          ),
        );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(phone ? 18 : 26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.primary, AppColors.primaryLight],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      // Soft gold glow in the top corner, inside the rounded card.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: RadialGradient(
          center: const Alignment(1.0, -1.2),
          radius: 0.9,
          colors: [
            AppColors.goldOnMaroon.withValues(alpha: 0.22),
            AppColors.goldOnMaroon.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$greeting 👋',
                  style: GoogleFonts.inter(
                      fontSize: phone ? 18 : 22, fontWeight: FontWeight.w700, color: Colors.white)),
              Text(DateFormat('EEEE, d MMMM yyyy').format(now),
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.goldOnMaroon)),
              SizedBox(height: phone ? 16 : 22),
              Wrap(
                spacing: phone ? 24 : 48,
                runSpacing: 14,
                children: [
                  figure(live, 'Live ads'),
                  figure(members.length, 'Members'),
                  figure(active, 'Active this week'),
                ],
              ),
              SizedBox(height: phone ? 16 : 22),
              Text('Needs your attention',
                  style: GoogleFonts.inter(
                      fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.75))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  chip(Icons.pending_actions_rounded,
                      '${pending.length} ${pending.length == 1 ? 'ad' : 'ads'} to review', onReviewAds,
                      hot: pending.isNotEmpty),
                  if (feesDue > 0) chip(Icons.payments_rounded, '$feesDue with fee due', onReviewAds, hot: true),
                  StreamBuilder<int?>(
                    stream: service.watchOpenReports(),
                    builder: (context, s) {
                      final n = s.data ?? 0;
                      return chip(Icons.flag_rounded, '$n open ${n == 1 ? 'report' : 'reports'}', () => onOpen(4),
                          hot: n > 0);
                    },
                  ),
                  StreamBuilder<QuerySnapshot>(
                    stream: service.getAllOrders(),
                    builder: (context, s) {
                      final n = (s.data?.docs ?? const []).where((d) {
                        final st = (d.data() as Map<String, dynamic>)['status'];
                        return st != 'delivered' && st != 'cancelled';
                      }).length;
                      return chip(Icons.local_shipping_rounded, '$n open ${n == 1 ? 'order' : 'orders'}',
                          () => onOpen(2),
                          hot: n > 0);
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Headline tiles and the growth chart, sharing one chosen period.
class TrendsSection extends StatefulWidget {
  final AsyncSnapshot<List<ProductModel>> ads;
  final AsyncSnapshot<List<UserModel>> members;
  final double gap;
  const TrendsSection({super.key, required this.ads, required this.members, required this.gap});

  @override
  State<TrendsSection> createState() => _TrendsSectionState();
}

class _TrendsSectionState extends State<TrendsSection> {
  int _days = 30;
  bool _totals = true;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final starts = bucketStarts(now, _days);
    final adDates = (widget.ads.data ?? const <ProductModel>[]).where((p) => p.hasDate).map((p) => p.createdAt).toList();
    final memberDates =
        (widget.members.data ?? const <UserModel>[]).where((u) => u.hasDate).map((u) => u.createdAt).toList();
    final activeDates = (widget.members.data ?? const <UserModel>[])
        .map((u) => u.lastActiveAt)
        .whereType<DateTime>()
        .toList();
    final service = Provider.of<FirebaseService>(context, listen: false);
    final period = switch (_days) { 7 => 'last 7 days', 30 => 'last 30 days', _ => 'last 90 days' };
    final loading = !widget.ads.hasData && !widget.members.hasData && !widget.ads.hasError && !widget.members.hasError;

    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth < 600 ? 2 : 4;
      final tiles = [
        _TrendTile(
          label: 'New ads',
          icon: Icons.sell_rounded,
          color: AppColors.chartMaroon,
          counts: periodCounts(adDates, now, _days),
          spark: countPerBucket(adDates, starts, now),
          period: period,
        ),
        _TrendTile(
          label: 'New members',
          icon: Icons.person_add_alt_1_rounded,
          color: AppColors.chartGold,
          counts: periodCounts(memberDates, now, _days),
          spark: countPerBucket(memberDates, starts, now),
          period: period,
        ),
        StreamBuilder<QuerySnapshot>(
          stream: service.getAllOrders(),
          builder: (context, s) {
            final dates = [
              for (final d in s.data?.docs ?? const <QueryDocumentSnapshot>[])
                if ((d.data() as Map<String, dynamic>)['createdAt'] case final Timestamp t) t.toDate(),
            ];
            return _TrendTile(
              label: 'Cash orders',
              icon: Icons.receipt_long_rounded,
              color: AppColors.chartGreen,
              counts: periodCounts(dates, now, _days),
              spark: countPerBucket(dates, starts, now),
              period: period,
            );
          },
        ),
        _TrendTile(
          label: 'Active members',
          icon: Icons.bolt_rounded,
          color: AppColors.info,
          counts: periodCounts(activeDates, now, _days),
          spark: countPerBucket(activeDates, starts, now),
          period: period,
          note: 'opened the site or app',
        ),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: widget.gap,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Trends',
                    style: GoogleFonts.inter(
                        fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              ),
              ChoicePills<int>(
                value: _days,
                options: const {7: '7 days', 30: '30 days', 90: '90 days'},
                onChanged: (d) => setState(() => _days = d),
              ),
            ],
          ),
          for (var i = 0; i < tiles.length; i += cols)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: widget.gap,
                children: [for (var j = i; j < i + cols && j < tiles.length; j++) Expanded(child: tiles[j])],
              ),
            ),
          _ChartCard(
            title: _totals ? 'Growth: total ads and members' : 'New ads and members',
            trailing: ChoicePills<bool>(
              value: _totals,
              options: const {true: 'Totals', false: 'New'},
              onChanged: (v) => setState(() => _totals = v),
            ),
            loading: loading,
            failed: widget.ads.hasError || widget.members.hasError,
            child: Builder(builder: (context) {
              final series = _totals
                  ? [
                      ChartSeries('Ads', AppColors.chartMaroon, runningTotals(adDates, starts, now)),
                      ChartSeries('Members', AppColors.chartGold, runningTotals(memberDates, starts, now)),
                    ]
                  : [
                      ChartSeries('New ads', AppColors.chartMaroon, countPerBucket(adDates, starts, now)),
                      ChartSeries('New members', AppColors.chartGold, countPerBucket(memberDates, starts, now)),
                    ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      for (final s in series)
                        LegendDot(
                          color: s.color,
                          label: s.label,
                          value: '${_totals ? (s.values.isEmpty ? 0 : s.values.last) : s.total}',
                        ),
                    ],
                  ),
                  SizedBox(
                    height: 240,
                    child: _totals
                        ? GrowthChart(key: ValueKey('g$_days'), starts: starts, series: series)
                        : CountBarChart(starts: starts, series: series, weekly: _days > 31),
                  ),
                ],
              );
            }),
          ),
        ],
      );
    });
  }
}

/// One headline number for the period, its change, and a small trend line.
class _TrendTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final ({int now, int before}) counts;
  final List<int> spark;
  final String period;
  final String? note;

  const _TrendTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.counts,
    required this.spark,
    required this.period,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final phone = isPhone(context);
    final diff = counts.now - counts.before;
    final up = diff > 0, down = diff < 0;
    final trendColor = up ? AppColors.approveButton : down ? AppColors.error : AppColors.textSecondary;
    return AppCard(
      padding: EdgeInsets.all(phone ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 8,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedNumber(
            counts.now,
            style: GoogleFonts.inter(
                fontSize: phone ? 26 : 30, fontWeight: FontWeight.w800, color: AppColors.textPrimary, height: 1.1),
          ),
          const SizedBox(height: 4),
          Row(
            spacing: 4,
            children: [
              Icon(
                up ? Icons.trending_up_rounded : down ? Icons.trending_down_rounded : Icons.trending_flat_rounded,
                size: 16,
                color: trendColor,
              ),
              Flexible(
                child: Text(
                  diff == 0 ? 'Same as before' : '${up ? '+' : ''}$diff vs previous',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: trendColor),
                ),
              ),
            ],
          ),
          Text(note ?? period,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          SizedBox(height: 42, child: Sparkline(values: spark, color: color)),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final bool loading;
  final bool failed;
  final Widget child;

  const _ChartCard({
    required this.title,
    this.trailing,
    required this.loading,
    required this.failed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 18,
          children: [
            CardHeading(title, trailing: trailing),
            if (failed)
              const ListMessage.error()
            else if (loading)
              const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              )
            else
              child,
          ],
        ),
      ),
    );
  }
}

/// [live] when known, otherwise the latest server count.
class _Count extends StatelessWidget {
  final int? live;
  final Stream<int?> count;
  final TextStyle style;
  const _Count({required this.live, required this.count, required this.style});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int?>(
      stream: count,
      builder: (context, snapshot) {
        final value = live ?? snapshot.data;
        return Text(
          value == null
              ? (snapshot.hasError ? '–' : '…')
              : NumberFormat.decimalPattern().format(value),
          style: style,
        );
      },
    );
  }
}

class _SmallStat extends StatelessWidget {
  final String title;
  final IconData icon;
  final int? live;
  final Stream<int?> count;
  final VoidCallback onTap;

  const _SmallStat(
    this.title,
    this.icon, {
    this.live,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        spacing: 8,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          _Count(
            live: live,
            count: count,
            style: GoogleFonts.inter(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Log details without record IDs or code names, e.g.
/// "PID: x1, Status: ProductStatus.approved" -> "Status: approved".
String readableLogDetails(String details) => details
    .replaceAll(RegExp(r'\b(PID|UID|DocID|ID|Id):\s*[^,]+,?\s*'), '')
    .replaceAll(RegExp(r'\b[A-Z][A-Za-z]*(Status|Tier)\.'), '')
    .replaceAll(RegExp(r'[{}]'), '')
    .replaceAllMapped(RegExp(r'\bis([A-Z])'), (m) => m[1]!)
    .trim();

class _LogRow extends StatelessWidget {
  final Map<String, dynamic> data;
  const _LogRow(this.data);

  @override
  Widget build(BuildContext context) {
    final time = (data['timestamp'] as Timestamp?)?.toDate();
    final when = time == null ? '' : DateFormat('d MMM, HH:mm').format(time);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _showDetail(context, time),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          spacing: 12,
          children: [
            const CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.background,
              child: Icon(
                Icons.history_rounded,
                size: 17,
                color: AppColors.primary,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${data['action'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    readableLogDetails('${data['details'] ?? ''}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              when,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetail(BuildContext context, DateTime? time) {
    Widget row(String label, Object? value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: '${value ?? 'Unknown'}'),
          ],
        ),
        style: GoogleFonts.inter(color: AppColors.textPrimary),
      ),
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Activity details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              row('Action', data['action']),
              row('Admin', data['adminEmail']),
              row('Details', data['details']),
              row(
                'Time',
                time == null
                    ? null
                    : DateFormat('d MMM yyyy, HH:mm').format(time),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
