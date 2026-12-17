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

class FinanceSummary extends StatelessWidget {
  final List<OrderRecord> orders;
  const FinanceSummary({super.key, required this.orders});

  @override
  Widget build(BuildContext context) {
    final totals = OrderTotals.of(orders);
    final gap = isPhone(context) ? 12.0 : 18.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack = constraints.maxWidth < 900;
        final months = monthStarts(DateTime.now(), stack ? 6 : 12);
        return SingleChildScrollView(
          padding: pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              _note(totals),
              ResponsiveRow(
                stack: constraints.maxWidth < 700,
                spacing: gap,
                children: [
                  _MoneyTile(
                    'Delivered',
                    totals.delivered,
                    totals.deliveredCount,
                    Icons.task_alt_rounded,
                    AppColors.success,
                  ),
                  _MoneyTile(
                    'Still open',
                    totals.open,
                    totals.openCount,
                    Icons.local_shipping_rounded,
                    AppColors.accentGold,
                  ),
                  _MoneyTile(
                    'Cancelled',
                    totals.cancelled,
                    totals.cancelledCount,
                    Icons.cancel_rounded,
                    AppColors.error,
                  ),
                ],
              ),
              ResponsiveRow(
                stack: stack,
                spacing: gap,
                flex: const [3, 2],
                children: [
                  AppCard(
                    child: Column(
                      spacing: 18,
                      children: [
                        CardHeading(
                          'Order value by month',
                          subtitle:
                              'Last ${months.length} months, without cancelled orders',
                        ),
                        SizedBox(
                          height: 240,
                          child: MonthlyValueChart(
                            months: months,
                            values: valuePerMonth(orders, months),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppCard(child: _recent()),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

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
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.primary,
          ),
          Expanded(
            child: Text(
              [
                'These are the prices of cash-on-delivery orders between buyers '
                    'and sellers, not PakSale income.',
                ...extra,
              ].join(' '),
              style: GoogleFonts.inter(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CardHeading('Latest orders'),
        const SizedBox(height: 10),
        if (orders.isEmpty)
          const ListMessage(
            icon: Icons.receipt_long_outlined,
            title: 'No orders yet',
          ),
        for (final order in orders.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        order.title.isEmpty ? 'Untitled ad' : order.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        [
                          if (order.createdAt != null)
                            DateFormat('d MMM yyyy').format(order.createdAt!),
                          order.isRupees
                              ? rupees(order.price)
                              : '${order.currency} ${NumberFormat('#,##0').format(order.price)}',
                        ].join('  ·  '),
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill.status(order.status),
              ],
            ),
          ),
      ],
    );
  }
}

class _MoneyTile extends StatelessWidget {
  final String label;
  final double value;
  final int count;
  final IconData icon;
  final Color color;
  const _MoneyTile(this.label, this.value, this.count, this.icon, this.color);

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
            child: Icon(
              icon,
              size: 22,
              color: Color.lerp(color, Colors.black, 0.25),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$label  ·  $count ${count == 1 ? 'order' : 'orders'}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rupees(value),
                    style: GoogleFonts.inter(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
