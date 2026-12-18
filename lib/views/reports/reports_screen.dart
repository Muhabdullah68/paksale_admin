import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../services/firebase_service.dart';
import '../../models/product_model.dart';
import '../../constants/app_colors.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/charts.dart';
import '../../widgets/page_header.dart';
import '../finance/finance_screen.dart' show GridOfTiles;

/// Plain words for the reasons the apps save.
String reportReasonLabel(String? reason) => switch (reason) {
      'scam' => 'Scam or fraud',
      'inappropriateContent' => 'Inappropriate content',
      'misleadingInfo' => 'Misleading information',
      'spam' => 'Spam',
      'harassment' => 'Harassment',
      'other' => 'Other',
      null || '' => 'No reason given',
      _ => reason[0].toUpperCase() + reason.substring(1),
    };

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String? _platformFilter; // null | 'web' | 'app' | 'both'
  String _status = 'pending'; // 'pending' | 'resolved' | 'all'

  /// Lookups kept across rebuilds so names do not flicker.
  final Map<String, Future<DocumentSnapshot>> _lookups = {};

  Future<DocumentSnapshot> _lookup(FirebaseService service, bool user, String id) =>
      _lookups.putIfAbsent('${user ? 'u' : 'p'}:$id',
          () => user ? service.getUser(id) : service.getProduct(id));

  static Map<String, dynamic> _data(QueryDocumentSnapshot d) => d.data() as Map<String, dynamic>;
  static bool _isUser(Map<String, dynamic> d) => d['targetType']?.toString().toLowerCase() == 'user';
  static DateTime? _date(Map<String, dynamic> d) {
    final t = d['timestamp'] ?? d['createdAt'];
    return t is Timestamp ? t.toDate() : null;
  }

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    final gap = isPhone(context) ? 12.0 : 18.0;
    return Container(
      color: AppColors.background,
      child: StreamBuilder<QuerySnapshot>(
        stream: service.getReports(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const ListMessage.error();
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final all = snapshot.data!.docs
              .where((d) => _platformFilter == null || (_data(d)['platform'] ?? 'both') == _platformFilter)
              .toList()
            ..sort((a, b) {
              final x = _date(_data(a)), y = _date(_data(b));
              if (x == null) return 1;
              if (y == null) return -1;
              return y.compareTo(x);
            });
          bool open(QueryDocumentSnapshot d) => (_data(d)['status'] ?? 'pending') != 'resolved';
          final openCount = all.where(open).length;
          final shown = all
              .where((d) => _status == 'all' || (_status == 'pending') == open(d))
              .toList();
          final reasons = <String, int>{};
          for (final d in all) {
            final r = reportReasonLabel(_data(d)['reason']?.toString());
            reasons[r] = (reasons[r] ?? 0) + 1;
          }
          final topReasons = reasons.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

          return LayoutBuilder(builder: (context, c) {
            final wide = c.maxWidth >= 1000;
            final list = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (shown.isEmpty)
                  AppCard(
                    child: ListMessage(
                      icon: Icons.check_circle_outline_rounded,
                      title: _status == 'pending' ? 'All clear' : 'No reports here',
                      detail: _status == 'pending' ? 'No open reports need attention.' : null,
                    ),
                  ),
                for (final d in shown) _reportCard(context, service, d),
              ],
            );
            final side = AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  const CardHeading('Why people report', subtitle: 'All reports'),
                  if (topReasons.isEmpty)
                    const ListMessage(icon: Icons.flag_outlined, title: 'No reports yet')
                  else
                    RankedBars(entries: topReasons),
                ],
              ),
            );
            return SingleChildScrollView(
              padding: pagePadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: gap,
                children: [
                  GridOfTiles(
                    spacing: gap,
                    columns: c.maxWidth < 560 ? 2 : 4,
                    children: [
                      _CountTile('Open', openCount, Icons.flag_rounded, AppColors.warning),
                      _CountTile('Resolved', all.length - openCount, Icons.task_alt_rounded, AppColors.success),
                      _CountTile('On ads', all.where((d) => !_isUser(_data(d))).length,
                          Icons.sell_outlined, AppColors.primary),
                      _CountTile('On members', all.where((d) => _isUser(_data(d))).length,
                          Icons.person_outline_rounded, AppColors.info),
                    ],
                  ),
                  FilterBar(
                    children: [
                      ChoicePills<String>(
                        value: _status,
                        options: {
                          'pending': 'Open ($openCount)',
                          'resolved': 'Resolved',
                          'all': 'All',
                        },
                        onChanged: (v) => setState(() => _status = v),
                      ),
                      PillDropdown<String?>(
                        value: _platformFilter,
                        options: platformOptions,
                        onChanged: (v) => setState(() => _platformFilter = v),
                      ),
                    ],
                  ),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: gap,
                      children: [Expanded(flex: 5, child: list), Expanded(flex: 2, child: side)],
                    )
                  else ...[list, side],
                ],
              ),
            );
          });
        },
      ),
    );
  }

  Widget _reportCard(BuildContext context, FirebaseService service, QueryDocumentSnapshot report) {
    final data = _data(report);
    final user = _isUser(data);
    final resolved = (data['status'] ?? 'pending') == 'resolved';
    final targetId = '${data['targetId'] ?? ''}';
    final reporterId = '${data['reporterId'] ?? ''}';
    final description = '${data['description'] ?? ''}'.trim();
    final date = _date(data);
    final phone = isPhone(context);
    final muted = GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary);

    final actions = Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: () => _viewReportTarget(context, service, user ? 'user' : 'product', targetId),
          icon: const Icon(Icons.visibility_outlined, size: 18),
          label: Text(user ? 'View member' : 'View ad'),
        ),
        if (!resolved)
          ElevatedButton.icon(
            onPressed: () => _showResolveDialog(context, service, report.id),
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Mark resolved'),
          ),
      ],
    );

    return AppCard(
      padding: EdgeInsets.all(phone ? 14 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (resolved ? AppColors.success : AppColors.warning).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(user ? Icons.person_outline_rounded : Icons.sell_outlined,
                    size: 20, color: resolved ? AppColors.approveButton : AppColors.primary),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(user ? 'Reported member' : 'Reported ad', style: muted),
                    FutureBuilder<DocumentSnapshot>(
                      future: targetId.isEmpty ? null : _lookup(service, user, targetId),
                      builder: (context, s) {
                        var name = '…';
                        if (targetId.isEmpty || s.hasError) {
                          name = 'Unknown';
                        } else if (s.connectionState == ConnectionState.done) {
                          final t = s.data?.data() as Map<String, dynamic>?;
                          name = t == null
                              ? 'No longer exists'
                              : '${(user ? (t['name'] ?? t['fullName'] ?? t['email']) : t['title']) ?? 'Untitled'}';
                        }
                        return Text(name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                                fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary));
                      },
                    ),
                  ],
                ),
              ),
              StatusPill(resolved ? 'Resolved' : 'Open', resolved ? AppColors.success : AppColors.warning),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(reportReasonLabel(data['reason']?.toString()),
                    style: GoogleFonts.inter(
                        fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                if (description.isNotEmpty)
                  Text(description,
                      style: GoogleFonts.inter(fontSize: 13, height: 1.4, color: AppColors.textPrimary)),
              ],
            ),
          ),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FutureBuilder<DocumentSnapshot>(
                future: reporterId.isEmpty ? null : _lookup(service, true, reporterId),
                builder: (context, s) {
                  final t = s.data?.data() as Map<String, dynamic>?;
                  final who = '${data['reporterName'] ?? t?['name'] ?? t?['email'] ?? (reporterId.isEmpty ? 'Anonymous' : 'A member')}';
                  return Text('Reported by $who', style: muted);
                },
              ),
              StatusPill.platform('${data['platform'] ?? 'both'}'),
              if (date != null) Text(DateFormat('d MMM yyyy, h:mm a').format(date), style: muted),
            ],
          ),
          actions,
        ],
      ),
    );
  }

  void _viewReportTarget(BuildContext context, FirebaseService service, String type, String id) async {
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Target ID is missing')));
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      DocumentSnapshot doc;
      if (type.toLowerCase() == 'product') {
        doc = await service.getProduct(id);
      } else {
        doc = await service.getUser(id);
      }

      if (context.mounted) {
        Navigator.pop(context); // Close loading
        if (!doc.exists) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Target content no longer exists')));
          return;
        }

        final data = doc.data() as Map<String, dynamic>;
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Reported ${type.capitalize()} Details'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (type.toLowerCase() == 'product') ...[
                    if (((data['imageUrls'] ?? data['images'] ?? []) as List).isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: '${((data['imageUrls'] ?? data['images']) as List).first}',
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          height: 200,
                          color: Colors.grey[200],
                          child: const Center(child: CircularProgressIndicator()),
                        ),
                        errorWidget: (context, url, error) => Container(
                          height: 200,
                          color: Colors.grey[200],
                          child: const Icon(Icons.broken_image, size: 50),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Text('Title: ${data['title'] ?? 'N/A'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('Price: ${data['currency'] ?? 'Rs.'} ${data['price'] ?? '0'}'),
                    Text('Description: ${data['description'] ?? 'No description'}'),
                  ] else ...[
                    Text('Name: ${data['name'] ?? data['fullName'] ?? 'N/A'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('Email: ${data['email'] ?? 'N/A'}'),
                    Text('Phone: ${data['phone'] ?? data['phoneNumber'] ?? 'N/A'}'),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
              if (type.toLowerCase() == 'product')
                ElevatedButton(
                  onPressed: () async {
                    await service.updateProductStatus(id, ProductStatus.rejected);
                    if (context.mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Product blocked')));
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                  child: const Text('Block Product', style: TextStyle(color: Colors.white)),
                )
              else
                ElevatedButton(
                  onPressed: () async {
                    await service.updateUserStatus(id, {'isAdminApproved': false});
                    if (context.mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User suspended')));
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                  child: const Text('Suspend User', style: TextStyle(color: Colors.white)),
                ),
            ],
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error loading target: $e')));
      }
    }
  }

  void _showResolveDialog(BuildContext context, FirebaseService service, String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolve Report'),
        content: const Text('Mark this report as resolved? Make sure you have taken appropriate action (e.g., warned or banned the user).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              await service.updateReportStatus(id, 'resolved');
              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Report marked as resolved')),
                );
              }
            },
            child: const Text('Mark Resolved'),
          ),
        ],
      ),
    );
  }
}

extension StringExtension on String {
  String capitalize() {
    if (isEmpty) return this;
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }
}

class _CountTile extends StatelessWidget {
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  const _CountTile(this.label, this.value, this.icon, this.color);

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: Color.lerp(color, Colors.black, 0.3)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$value',
                    style: GoogleFonts.inter(
                        fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
