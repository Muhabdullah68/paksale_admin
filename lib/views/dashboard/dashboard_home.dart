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
    final primary = [
      _StatTile(
        title: 'Ads to review',
        icon: Icons.pending_actions_rounded,
        color: AppColors.warning,
        // The loaded list is live; the server count covers longer lists.
        live: _liveCount(ads, (p) => p.status == ProductStatus.pending),
        count: service.watchCount(
          'products',
          where: service.pendingProductsQuery,
        ),
        onTap: () => onNavigateToProducts(status: ProductStatus.pending),
      ),
      _StatTile(
        title: 'All ads',
        icon: Icons.sell_rounded,
        color: AppColors.primary,
        live: _liveCount(ads, (_) => true),
        count: service.watchCount('products'),
        onTap: () => onNavigateToProducts(),
      ),
      _StatTile(
        title: 'Members',
        icon: Icons.group_rounded,
        color: AppColors.accentGold,
        live: _liveCount(members, (_) => true),
        count: service.watchCount('users'),
        onTap: () => onNavigateToUsers(),
      ),
      _StatTile(
        title: 'Cash orders',
        icon: Icons.receipt_long_rounded,
        color: AppColors.success,
        count: service.watchCount('cod_orders'),
        onTap: () => onCardTap(2),
      ),
    ];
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
        count: service.watchCount(
          'products',
          where: service.featuredProductsQuery,
        ),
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
              _grid(primary, columns: width < 900 ? 2 : 4, gap: gap),
              _grid(
                secondary,
                columns: width < 600
                    ? 2
                    : width < 1000
                    ? 3
                    : 5,
                gap: gap,
              ),
              ResponsiveRow(
                stack: stack,
                spacing: gap,
                flex: const [2, 1],
                children: [
                  ActivityCard(ads: ads, members: members),
                  _statusCard(ads),
                ],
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
      top: 14,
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

/// New ads and new members over the chosen time.
class ActivityCard extends StatefulWidget {
  final AsyncSnapshot<List<ProductModel>> ads;
  final AsyncSnapshot<List<UserModel>> members;
  const ActivityCard({super.key, required this.ads, required this.members});

  @override
  State<ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends State<ActivityCard> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final starts = bucketStarts(now, _days);
    final series = [
      ChartSeries(
        'New ads',
        AppColors.chartMaroon,
        countPerBucket(
          (widget.ads.data ?? const [])
              .where((p) => p.hasDate)
              .map((p) => p.createdAt),
          starts,
          now,
        ),
      ),
      ChartSeries(
        'New members',
        AppColors.chartGold,
        countPerBucket(
          (widget.members.data ?? const [])
              .where((u) => u.hasDate)
              .map((u) => u.createdAt),
          starts,
          now,
        ),
      ),
    ];
    return _ChartCard(
      title: 'New ads and members',
      trailing: ChoicePills<int>(
        value: _days,
        options: const {7: '7 days', 30: '30 days', 90: '90 days'},
        onChanged: (days) => setState(() => _days = days),
      ),
      loading:
          !widget.ads.hasData &&
          !widget.members.hasData &&
          !widget.ads.hasError &&
          !widget.members.hasError,
      failed: widget.ads.hasError || widget.members.hasError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              for (final s in series)
                LegendDot(color: s.color, label: s.label, value: '${s.total}'),
            ],
          ),
          SizedBox(
            height: 220,
            child: CountLineChart(
              starts: starts,
              series: series,
              weekly: _days > 31,
            ),
          ),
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

class _StatTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final int? live;
  final Stream<int?> count;
  final VoidCallback onTap;

  const _StatTile({
    required this.title,
    required this.icon,
    required this.color,
    this.live,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final phone = isPhone(context);
    final badge = Container(
      width: phone ? 36 : 46,
      height: phone ? 36 : 46,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        icon,
        size: phone ? 19 : 23,
        color: Color.lerp(color, Colors.black, 0.25),
      ),
    );
    final number = _Count(
      live: live,
      count: count,
      style: GoogleFonts.inter(
        fontSize: phone ? 24 : 28,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
    final label = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      ),
    );
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.all(phone ? 14 : 20),
      child: phone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    badge,
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                label,
              ],
            )
          : Row(
              spacing: 16,
              children: [
                badge,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [number, label],
                  ),
                ),
              ],
            ),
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
                    '${data['details'] ?? ''}',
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
