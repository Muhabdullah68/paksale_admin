import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../constants/app_colors.dart';
import '../../models/product_model.dart';
import '../../models/user_model.dart';
import '../../services/firebase_service.dart';
import '../reports/reports_screen.dart' show reportReasonLabel;

/// What a notification is about, and where tapping it goes.
enum FeedKind { member, ad, report, order }

class FeedItem {
  final FeedKind kind;
  final String title;
  final String detail;
  final DateTime at;
  const FeedItem(this.kind, this.title, this.detail, this.at);
}

/// The admin's notifications, newest first: new members, ads waiting for
/// review, open reports and new orders, from the last [days] days.
List<FeedItem> buildFeed({
  required List<UserModel> members,
  required List<ProductModel> ads,
  required List<Map<String, dynamic>> reports,
  required List<Map<String, dynamic>> orders,
  required DateTime now,
  int days = 30,
}) {
  final since = now.subtract(Duration(days: days));
  final money = NumberFormat('#,##0');
  DateTime? stamp(Object? v) => v is Timestamp ? v.toDate() : null;
  final items = <FeedItem>[
    for (final m in members)
      if (m.hasDate && m.createdAt.isAfter(since))
        FeedItem(
          FeedKind.member,
          'New member: ${m.fullName.trim().isNotEmpty ? m.fullName.trim() : (m.email?.trim().isNotEmpty ?? false) ? m.email!.trim() : 'no name given'}',
          'Joined on the ${switch (m.platform) { 'web' => 'website', 'app' => 'app', _ => 'website or app' }}',
          m.createdAt,
        ),
    for (final a in ads)
      if (a.status == ProductStatus.pending && a.hasDate && a.createdAt.isAfter(since))
        FeedItem(
          FeedKind.ad,
          'Ad to review: ${a.title.isEmpty ? 'Untitled' : a.title}',
          [
            a.category,
            if ((a.adFee ?? 0) > 0) 'fee due Rs ${money.format(a.adFee)}',
          ].where((s) => s.isNotEmpty).join(' · '),
          a.createdAt,
        ),
    for (final r in reports)
      if ((r['status'] ?? 'pending') != 'resolved')
        if (stamp(r['timestamp'] ?? r['createdAt']) case final at? when at.isAfter(since))
          FeedItem(
            FeedKind.report,
            'New report about ${r['targetType']?.toString().toLowerCase() == 'user' ? 'a member' : 'an ad'}',
            reportReasonLabel(r['reason']?.toString()),
            at,
          ),
    for (final o in orders)
      if (stamp(o['createdAt']) case final at? when at.isAfter(since))
        FeedItem(
          FeedKind.order,
          'New order: ${o['productTitle'] ?? 'an ad'}',
          'Rs ${money.format((o['price'] as num?) ?? 0)} · ${o['status'] ?? 'pending'}',
          at,
        ),
  ]..sort((a, b) => b.at.compareTo(a.at));
  return items.take(60).toList();
}

/// Gathers the live lists the feed needs, then calls [builder].
class _FeedData extends StatelessWidget {
  final Widget Function(List<FeedItem> items, DateTime? seenAt) builder;
  const _FeedData({required this.builder});

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    List<Map<String, dynamic>> maps(AsyncSnapshot<QuerySnapshot> s) => [
          for (final d in s.data?.docs ?? const <QueryDocumentSnapshot>[])
            d.data() as Map<String, dynamic>,
        ];
    return StreamBuilder<List<UserModel>>(
      stream: service.getUsers(),
      builder: (context, members) => StreamBuilder<List<ProductModel>>(
        stream: service.getAllProducts(),
        builder: (context, ads) => StreamBuilder<QuerySnapshot>(
          stream: service.getReports(),
          builder: (context, reports) => StreamBuilder<QuerySnapshot>(
            stream: service.getAllOrders(),
            builder: (context, orders) => StreamBuilder<DateTime?>(
              stream: uid.isEmpty ? Stream.value(null) : service.watchFeedSeen(uid),
              builder: (context, seen) => builder(
                buildFeed(
                  members: members.data ?? const [],
                  ads: ads.data ?? const [],
                  reports: maps(reports),
                  orders: maps(orders),
                  now: DateTime.now(),
                ),
                seen.data,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bell with the number of notifications since this admin last looked.
class AdminFeedBell extends StatelessWidget {
  /// Opens the page for a kind of notification.
  final void Function(FeedKind kind) onOpen;
  const AdminFeedBell({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return _FeedData(
      builder: (items, seenAt) {
        final unread = items.where((i) => seenAt == null || i.at.isAfter(seenAt)).length;
        return IconButton(
          tooltip: 'Notifications',
          onPressed: () {
            final service = Provider.of<FirebaseService>(context, listen: false);
            final uid = FirebaseAuth.instance.currentUser?.uid;
            showDialog(
              context: context,
              builder: (_) => _FeedDialog(seenAt: seenAt, onOpen: onOpen),
            );
            // Opening the list marks everything in it as seen.
            if (uid != null && unread > 0) service.markFeedSeen(uid);
          },
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.error,
            label: Text(unread > 99 ? '99+' : '$unread'),
            child: const Icon(Icons.notifications_outlined, color: AppColors.textSecondary),
          ),
        );
      },
    );
  }
}

class _FeedDialog extends StatefulWidget {
  /// What was new when the list was opened.
  final DateTime? seenAt;
  final void Function(FeedKind kind) onOpen;
  const _FeedDialog({required this.seenAt, required this.onOpen});

  @override
  State<_FeedDialog> createState() => _FeedDialogState();
}

class _FeedDialogState extends State<_FeedDialog> {
  FeedKind? _only;

  static const _look = {
    FeedKind.member: (Icons.person_add_alt_1_rounded, AppColors.accentGold, 'Members'),
    FeedKind.ad: (Icons.pending_actions_rounded, AppColors.primary, 'Ads'),
    FeedKind.report: (Icons.flag_rounded, AppColors.error, 'Reports'),
    FeedKind.order: (Icons.receipt_long_rounded, AppColors.success, 'Orders'),
  };

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 6),
      title: Text('Notifications',
          style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w700)),
      content: SizedBox(
        width: size.width < 600 ? double.maxFinite : 540,
        height: (size.height * 0.65).clamp(200.0, 520.0),
        child: _FeedData(
          builder: (all, _) {
            final items = _only == null ? all : all.where((i) => i.kind == _only).toList();
            final fresh = all.where((i) => widget.seenAt == null || i.at.isAfter(widget.seenAt!)).length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  fresh == 0 ? 'Nothing new since you last looked' : '$fresh new since you last looked',
                  style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text('All (${all.length})'),
                        selected: _only == null,
                        onSelected: (_) => setState(() => _only = null),
                      ),
                      for (final k in FeedKind.values)
                        ChoiceChip(
                          label: Text('${_look[k]!.$3} (${all.where((i) => i.kind == k).length})'),
                          selected: _only == k,
                          onSelected: (_) => setState(() => _only = k),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Text('Nothing in the last 30 days',
                              style: GoogleFonts.inter(color: AppColors.textSecondary)),
                        )
                      : ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final item = items[i];
                            final (icon, color, _) = _look[item.kind]!;
                            final isNew = widget.seenAt == null || item.at.isAfter(widget.seenAt!);
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                              leading: CircleAvatar(
                                backgroundColor: color.withValues(alpha: 0.15),
                                child: Icon(icon, size: 19, color: Color.lerp(color, Colors.black, 0.2)),
                              ),
                              title: Text(item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                      fontSize: 13.5,
                                      fontWeight: isNew ? FontWeight.w700 : FontWeight.w500)),
                              subtitle: Text(
                                '${item.detail.isEmpty ? '' : '${item.detail}\n'}${_ago(item.at)}',
                                style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
                              ),
                              isThreeLine: item.detail.isNotEmpty,
                              trailing: isNew
                                  ? Container(
                                      width: 9,
                                      height: 9,
                                      decoration: const BoxDecoration(
                                          color: AppColors.error, shape: BoxShape.circle),
                                    )
                                  : null,
                              onTap: () {
                                Navigator.pop(context);
                                widget.onOpen(item.kind);
                              },
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    if (d.inDays < 7) return d.inDays == 1 ? '1 day ago' : '${d.inDays} days ago';
    return DateFormat('d MMM yyyy').format(at);
  }
}
