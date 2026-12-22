import 'package:data_table_2/data_table_2.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../models/product_model.dart';
import '../../services/firebase_service.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/page_header.dart';
import 'product_details_screen.dart';

/// Label for a pending paid ad: the admin should see the payment first.
Widget? _feeDue(ProductModel ad) {
  final fee = ad.adFee;
  if (fee == null || fee <= 0 || ad.status != ProductStatus.pending) return null;
  return StatusPill('Fee due Rs ' + NumberFormat('#,##0').format(fee), AppColors.warning);
}

class ProductsScreen extends StatefulWidget {
  final ProductStatus? initialStatus;
  final bool? filterFeatured;

  const ProductsScreen({super.key, this.initialStatus, this.filterFeatured});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  late ProductStatus? _statusFilter = widget.initialStatus;
  late bool _featuredOnly = widget.filterFeatured ?? false;
  String? _platformFilter; // null | 'web' | 'app' | 'both'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _sortNewestFirst = true;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    return Padding(
      padding: pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          FilterBar(
            search: SearchBox(
              controller: _searchController,
              hint: 'Search title, seller, city…',
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
            children: [
              PillDropdown<ProductStatus?>(
                value: _statusFilter,
                options: const {
                  null: 'All statuses',
                  ProductStatus.pending: 'Pending',
                  ProductStatus.approved: 'Approved',
                  ProductStatus.rejected: 'Rejected',
                },
                onChanged: (v) => setState(() => _statusFilter = v),
              ),
              PillDropdown<String?>(
                value: _platformFilter,
                options: platformOptions,
                onChanged: (v) => setState(() => _platformFilter = v),
              ),
              PillDropdown<bool>(
                value: _sortNewestFirst,
                options: const {true: 'Newest first', false: 'Oldest first'},
                onChanged: (v) => setState(() => _sortNewestFirst = v),
              ),
              _premiumToggle(),
            ],
          ),
          Expanded(
            child: StreamBuilder<List<ProductModel>>(
              stream: service.getAllProducts(),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const ListMessage.error();
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final ads = _filtered(snapshot.data!);
                if (ads.isEmpty) {
                  return const ListMessage(
                    icon: Icons.search_off_rounded,
                    title: 'No ads match',
                    detail: 'Change the search or the filters above.',
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth < 900
                      ? ListView.separated(
                          itemCount: ads.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) => _card(service, ads[i]),
                        )
                      : AppCard(
                          padding: EdgeInsets.zero,
                          child: _table(service, ads),
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _premiumToggle() {
    return SizedBox(
      height: 42,
      child: FilterChip(
        label: const Text('Premium'),
        labelStyle: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary,
        ),
        selected: _featuredOnly,
        onSelected: (v) => setState(() => _featuredOnly = v),
        backgroundColor: Colors.white,
        selectedColor: AppColors.accentGold.withValues(alpha: 0.25),
        checkmarkColor: AppColors.primary,
        side: const BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  List<ProductModel> _filtered(List<ProductModel> all) {
    final query = _searchQuery.trim().toLowerCase();
    bool matches(ProductModel p) =>
        query.isEmpty ||
        [
          p.title,
          p.sellerId,
          p.city,
          p.village,
          p.category,
          p.id,
        ].any((field) => field.toLowerCase().contains(query));
    return all
        .where(
          (p) =>
              matches(p) &&
              (_statusFilter == null || p.status == _statusFilter) &&
              (!_featuredOnly || p.isFeatured) &&
              (_platformFilter == null || p.platform == _platformFilter),
        )
        .toList()
      ..sort(
        (a, b) => _sortNewestFirst
            ? b.createdAt.compareTo(a.createdAt)
            : a.createdAt.compareTo(b.createdAt),
      );
  }

  // Actions, shared by the table and the phone cards.

  void _openDetails(ProductModel ad) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailsScreen(product: ad)),
    );
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('That did not work. Please try again.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _setStatus(
    FirebaseService service,
    ProductModel ad,
    ProductStatus status,
  ) => _run(
    () => service.updateProductStatus(ad.id, status),
    status == ProductStatus.approved ? 'Ad approved' : 'Ad rejected',
  );

  Widget _premiumButton(FirebaseService service, ProductModel ad) {
    return IconButton(
      tooltip: ad.isFeatured ? 'Remove from premium' : 'Make premium',
      icon: Icon(
        ad.isFeatured ? Icons.star_rounded : Icons.star_outline_rounded,
        color: ad.isFeatured ? AppColors.accentGold : AppColors.textSecondary,
      ),
      onPressed: () => _run(
        () =>
            service.updateProductPromotion(ad.id, !ad.isFeatured, ad.isBoosted),
        ad.isFeatured ? 'Removed from premium' : 'Ad is now premium',
      ),
    );
  }

  String _place(ProductModel ad) => [
    ad.village,
    ad.city,
  ].where((s) => s.trim().isNotEmpty).toSet().join(', ');

  Widget _card(FirebaseService service, ProductModel ad) {
    final muted = GoogleFonts.inter(
      fontSize: 12.5,
      color: AppColors.textSecondary,
    );
    final place = _place(ad);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => _openDetails(ad),
      child: Column(
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Thumbnail(ad.images.firstOrNull, size: 76),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      ad.title.isEmpty ? 'Untitled ad' : ad.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      ad.priceLabel,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      [
                        DateFormat('d MMM yyyy').format(ad.createdAt),
                        if (place.isNotEmpty) place,
                      ].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusPill.status(ad.status.name),
                          StatusPill.platform(ad.platform),
                          if (_feeDue(ad) != null) _feeDue(ad)!,
                          if (ad.isSold)
                            const StatusPill('Sold', AppColors.primary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _premiumButton(service, ad),
            ],
          ),
          if (ad.status == ProductStatus.pending)
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _setStatus(service, ad, ProductStatus.rejected),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size(0, 46),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        _setStatus(service, ad, ProductStatus.approved),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.approveButton,
                      minimumSize: const Size(0, 46),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _table(FirebaseService service, List<ProductModel> ads) {
    final cell = GoogleFonts.inter(fontSize: 13, color: AppColors.textPrimary);
    return DataTable2(
      columnSpacing: 14,
      horizontalMargin: 20,
      minWidth: 860,
      dataRowHeight: 68,
      showCheckboxColumn: false,
      headingRowColor: const WidgetStatePropertyAll(AppColors.background),
      headingTextStyle: GoogleFonts.inter(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
      columns: const [
        DataColumn2(label: Text('Ad'), size: ColumnSize.L),
        DataColumn2(label: Text('Price'), size: ColumnSize.S),
        DataColumn2(label: Text('Location'), size: ColumnSize.S),
        DataColumn2(label: Text('Posted'), fixedWidth: 104),
        DataColumn2(label: Text('Shown on'), fixedWidth: 104),
        DataColumn2(label: Text('Status'), fixedWidth: 96),
        DataColumn2(label: Text('Actions'), fixedWidth: 160),
      ],
      rows: [
        for (final ad in ads)
          DataRow(
            onSelectChanged: (_) => _openDetails(ad),
            cells: [
              DataCell(
                Row(
                  spacing: 12,
                  children: [
                    Thumbnail(ad.images.firstOrNull),
                    Expanded(
                      child: Text(
                        ad.title.isEmpty ? 'Untitled ad' : ad.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: cell.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              // The fee label sits under the price, where it has room to show
              // the amount (the status column cut it to "Fee due ...").
              DataCell(
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      ad.priceLabel,
                      style: cell.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (_feeDue(ad) != null) _feeDue(ad)!,
                  ],
                ),
              ),
              DataCell(
                Text(
                  _place(ad),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: cell,
                ),
              ),
              DataCell(
                Text(
                  DateFormat('d MMM yyyy\nHH:mm').format(ad.createdAt),
                  style: cell,
                ),
              ),
              DataCell(StatusPill.platform(ad.platform)),
              DataCell(StatusPill.status(ad.status.name)),
              DataCell(
                Row(
                  children: [
                    _premiumButton(service, ad),
                    if (ad.status == ProductStatus.pending) ...[
                      IconButton(
                        tooltip: 'Approve',
                        icon: const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                        ),
                        onPressed: () =>
                            _setStatus(service, ad, ProductStatus.approved),
                      ),
                      IconButton(
                        tooltip: 'Reject',
                        icon: const Icon(
                          Icons.cancel_rounded,
                          color: AppColors.error,
                        ),
                        onPressed: () =>
                            _setStatus(service, ad, ProductStatus.rejected),
                      ),
                    ] else
                      IconButton(
                        tooltip: 'View details',
                        icon: const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () => _openDetails(ad),
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
