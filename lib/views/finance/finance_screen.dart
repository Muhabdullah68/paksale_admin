import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../services/firebase_service.dart';
import '../../utils/dashboard_stats.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/charts.dart';
import '../../widgets/page_header.dart';

/// Totals of the real cash-on-delivery orders.
class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    return StreamBuilder<QuerySnapshot>(
      stream: service.getAllOrders(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const ListMessage.error();
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return FinanceSummary(
          orders: [
            for (final doc in snapshot.data!.docs)
              OrderRecord.fromMap(doc.data() as Map<String, dynamic>),
          ],
        );
      },
    );
  }
}

class FinanceSummary extends StatefulWidget {
  final List<OrderRecord> orders;
  const FinanceSummary({super.key, required this.orders});

  @override
  State<FinanceSummary> createState() => _FinanceSummaryState();
}

class _FinanceSummaryState extends State<FinanceSummary> {
  /// 'all', 'open', 'delivered' or 'cancelled'.
  String _show = 'all';

  List<OrderRecord> get orders => widget.orders;

  @override
  Widget build(BuildContext context) {
    final totals = OrderTotals.of(orders);
    final gap = isPhone(context) ? 12.0 : 18.0;
    final kept = orders.where((o) => o.isRupees && !o.isCancelled).toList();
    final average = kept.isEmpty
        ? 0.0
        : kept.fold<double>(0, (t, o) => t + o.price) / kept.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack = constraints.maxWidth < 900;
        final now = DateTime.now();
        final months = monthStarts(
          now,
          monthsToShow(orders, now, most: stack ? 6 : 12),
        );
        final series = [
          MoneySeries(
            'Delivered',
            AppColors.chartGreen,
            valuePerMonth(orders, months, where: (o) => o.isDelivered),
          ),
          MoneySeries(
            'Still open',
            AppColors.chartAmber,
            valuePerMonth(orders, months, where: (o) => o.isOpen),
          ),
        ];
        return SingleChildScrollView(
          padding: pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              _note(totals),
              GridOfTiles(
                spacing: gap,
                columns: constraints.maxWidth < 340
                    ? 1
                    : constraints.maxWidth < 1000
                        ? 2
                        : 4,
                children: [
                  _MoneyTile('Delivered', rupees(totals.delivered),
                      _orders(totals.deliveredCount), Icons.task_alt_rounded, AppColors.success),
                  _MoneyTile('Still open', rupees(totals.open),
                      _orders(totals.openCount), Icons.local_shipping_rounded, AppColors.accentGold),
                  _MoneyTile('Cancelled', rupees(totals.cancelled),
                      _orders(totals.cancelledCount), Icons.cancel_rounded, AppColors.error),
                  _MoneyTile('Average order', rupees(average),
                      'not counting cancelled', Icons.functions_rounded, AppColors.primary),
                ],
              ),
              ResponsiveRow(
                stack: stack,
                spacing: gap,
                flex: const [3, 2],
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 16,
                      children: [
                        CardHeading(
                          'Order value by month',
                          subtitle: 'Last ${months.length} months, without cancelled orders',
                        ),
                        Wrap(
                          spacing: 20,
                          runSpacing: 8,
                          children: [
                            for (final s in series)
                              LegendDot(color: s.color, label: s.label, value: rupees(s.total)),
                          ],
                        ),
                        SizedBox(
                          height: 240,
                          child: StackedMonthChart(months: months, series: series),
                        ),
                      ],
                    ),
                  ),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 18,
                      children: [
                        const CardHeading('Orders by status', subtitle: 'Number of orders'),
                        StatusRing(
                          totalLabel: 'orders',
                          slices: [
                            StatusSlice('Delivered', totals.deliveredCount, AppColors.chartGreen),
                            StatusSlice('Still open', totals.openCount, AppColors.chartAmber),
                            StatusSlice('Cancelled', totals.cancelledCount, AppColors.chartRed),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              AppCard(child: _orderList(constraints.maxWidth < 700)),
            ],
          ),
        );
      },
    );
  }

  String _orders(int n) => '$n ${n == 1 ? 'order' : 'orders'}';

  Widget _note(OrderTotals totals) {
    final extra = [
      if (totals.otherCurrency > 0)
        '${totals.otherCurrency} order(s) in another currency are not added.',
      if (orders.length >= FirebaseService.orderLimit)
        'Only the latest ${FirebaseService.orderLimit} orders are included.',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
          Expanded(
            child: Text(
              [
                'These are the prices of cash-on-delivery orders between buyers '
                    'and sellers, not PakSale income.',
                ...extra,
              ].join(' '),
              style: GoogleFonts.inter(fontSize: 13, height: 1.4, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  bool _matches(OrderRecord o) => switch (_show) {
        'open' => o.isOpen,
        'delivered' => o.isDelivered,
        'cancelled' => o.isCancelled,
        _ => true,
      };

  String _price(OrderRecord o) => o.isRupees
      ? rupees(o.price)
      : '${o.currency} ${NumberFormat('#,##0').format(o.price)}';

  Widget _orderList(bool phone) {
    final shown = orders.where(_matches).toList();
    final date = DateFormat('d MMM yyyy');
    final head = GoogleFonts.inter(
        fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary);
    final body = GoogleFonts.inter(fontSize: 13.5, color: AppColors.textPrimary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardHeading(
          'Orders',
          subtitle: '${shown.length} of ${orders.length}',
          trailing: phone
              ? null
              : ChoicePills<String>(
                  value: _show,
                  options: const {
                    'all': 'All',
                    'open': 'Open',
                    'delivered': 'Delivered',
                    'cancelled': 'Cancelled',
                  },
                  onChanged: (v) => setState(() => _show = v),
                ),
        ),
        if (phone) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ChoicePills<String>(
              value: _show,
              options: const {
                'all': 'All',
                'open': 'Open',
                'delivered': 'Delivered',
                'cancelled': 'Cancelled',
              },
              onChanged: (v) => setState(() => _show = v),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (shown.isEmpty)
          const ListMessage(icon: Icons.receipt_long_outlined, title: 'No orders here'),
        if (shown.isNotEmpty && !phone)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Expanded(flex: 5, child: Text('Ad', style: head)),
              Expanded(flex: 3, child: Text('Ordered', style: head)),
              Expanded(flex: 3, child: Text('Price', style: head, textAlign: TextAlign.right)),
              const SizedBox(width: 24),
              SizedBox(width: 96, child: Text('Status', style: head)),
            ]),
          ),
        for (final o in shown)
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.divider)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: phone
                  ? Row(spacing: 10, children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(o.title.isEmpty ? 'Untitled ad' : o.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: body.copyWith(fontWeight: FontWeight.w600)),
                            Text(
                              [if (o.createdAt != null) date.format(o.createdAt!), _price(o)]
                                  .join('  ·  '),
                              style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      StatusPill.status(o.status),
                    ])
                  : Row(children: [
                      Expanded(
                        flex: 5,
                        child: Text(o.title.isEmpty ? 'Untitled ad' : o.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: body.copyWith(fontWeight: FontWeight.w600)),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(o.createdAt == null ? '–' : date.format(o.createdAt!),
                            style: body),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(_price(o),
                            textAlign: TextAlign.right,
                            style: body.copyWith(
                              fontFeatures: const [FontFeature.tabularFigures()],
                            )),
                      ),
                      const SizedBox(width: 24),
                      SizedBox(
                        width: 96,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: StatusPill.status(o.status),
                        ),
                      ),
                    ]),
            ),
          ),
      ],
    );
  }
}

/// Equal tiles in [columns] columns.
class GridOfTiles extends StatelessWidget {
  final int columns;
  final double spacing;
  final List<Widget> children;
  const GridOfTiles({
    super.key,
    required this.columns,
    required this.spacing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: spacing,
      children: [
        for (var i = 0; i < children.length; i += columns)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: spacing,
              children: [
                for (var j = i; j < i + columns; j++)
                  Expanded(
                    child: j < children.length ? children[j] : const SizedBox(),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MoneyTile extends StatelessWidget {
  final String label;
  final String value;
  final String note;
  final IconData icon;
  final Color color;
  const _MoneyTile(this.label, this.value, this.note, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        spacing: 14,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: Color.lerp(color, Colors.black, 0.25)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: GoogleFonts.inter(
                        fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: GoogleFonts.inter(
                        fontSize: 23, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                ),
                Text(note,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
