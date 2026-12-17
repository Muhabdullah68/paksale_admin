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
import '../../widgets/app_logo_icon.dart';
import '../../widgets/page_header.dart';
import '../finance/finance_screen.dart';
import '../orders/orders_screen.dart';
import '../products/products_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../users/users_screen.dart';
import 'dashboard_home.dart';

class AdminSection {
  final String label;
  final String subtitle;
  final IconData icon;
  const AdminSection(this.label, this.subtitle, this.icon);
}

/// Sections in the order of the menu. Other screens refer to them by index.
const List<AdminSection> adminSections = [
  AdminSection(
    'Overview',
    'What is happening on PakSale',
    Icons.space_dashboard_rounded,
  ),
  AdminSection(
    'Ads',
    'Approve, feature and manage listings',
    Icons.sell_rounded,
  ),
  AdminSection('Orders', 'Cash-on-delivery orders', Icons.receipt_long_rounded),
  AdminSection('Members', 'Accounts and verification', Icons.group_rounded),
  AdminSection('Reports', 'Reports sent by users', Icons.flag_rounded),
  AdminSection('Finance', 'Value of cash orders', Icons.insights_rounded),
  AdminSection(
    'Settings',
    'Categories, banners, content and access',
    Icons.settings_rounded,
  ),
];

/// Sections in the phone menu bar; the others are under More.
const int _barSections = 4;

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  int _index = 0;

  /// Sections opened so far. A section is built the first time it is opened
  /// and then kept, so the panel starts without loading all of them.
  final Set<int> _opened = {0};

  // Filter states
  ProductStatus? _productStatusFilter;
  bool? _productFeaturedFilter;
  SellerTier? _userTierFilter;
  int _filterVersion = 0; // a new value opens the list with fresh filters

  void _open(int index) => setState(() {
    _index = index;
    _opened.add(index);
  });

  void _navigateToProducts({ProductStatus? status, bool? featured}) {
    _productStatusFilter = status;
    _productFeaturedFilter = featured;
    _filterVersion++;
    _open(1);
  }

  void _navigateToUsers({SellerTier? tier}) {
    _userTierFilter = tier;
    _filterVersion++;
    _open(3);
  }

  Widget _screen(int index) => switch (index) {
    0 => DashboardHome(
      onNavigateToProducts: _navigateToProducts,
      onNavigateToUsers: _navigateToUsers,
      onCardTap: _open,
    ),
    1 => ProductsScreen(
      key: ValueKey('products_$_filterVersion'),
      initialStatus: _productStatusFilter,
      filterFeatured: _productFeaturedFilter,
    ),
    2 => const OrdersScreen(),
    3 => UsersScreen(
      key: ValueKey('users_$_filterVersion'),
      initialTier: _userTierFilter,
    ),
    4 => const ReportsScreen(),
    5 => const FinanceScreen(),
    _ => const SettingsScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < phoneBreakpoint;
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: phone
          ? AdminBottomBar(index: _index, onSelect: _open)
          : null,
      body: Row(
        children: [
          if (!phone)
            AdminSidebar(
              index: _index,
              extended: width >= 1100,
              onSelect: _open,
            ),
          Expanded(
            child: Column(
              children: [
                _TopBar(
                  section: adminSections[_index],
                  phone: phone,
                  onOpenMembers: () => _open(3),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _index,
                    children: [
                      for (var i = 0; i < adminSections.length; i++)
                        _opened.contains(i)
                            ? _screen(i)
                            : const SizedBox.shrink(),
                    ],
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

class _TopBar extends StatelessWidget {
  final AdminSection section;
  final bool phone;
  final VoidCallback onOpenMembers;
  const _TopBar({
    required this.section,
    required this.phone,
    required this.onOpenMembers,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: SafeArea(
        bottom: false,
        child: Container(
          height: phone ? 60 : 72,
          padding: EdgeInsets.only(left: phone ? 14 : 28, right: phone ? 4 : 20),
          child: Row(
            children: [
              if (phone) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: const AppLogoIcon(size: 34),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.label,
                      style: GoogleFonts.inter(
                        fontSize: phone ? 18 : 21,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (!phone)
                      Text(
                        section.subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              _NotificationBell(onOpenMembers: onOpenMembers),
              const _AccountButton(),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountButton extends StatelessWidget {
  const _AccountButton();

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? 'Admin';
    return PopupMenuButton<String>(
      tooltip: 'Account',
      position: PopupMenuPosition.under,
      onSelected: (_) => confirmSignOut(context),
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Text(
            email,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const PopupMenuItem(
          value: 'out',
          child: Row(
            spacing: 10,
            children: [
              Icon(Icons.logout_rounded, size: 18, color: AppColors.error),
              Text('Sign out'),
            ],
          ),
        ),
      ],
      icon: CircleAvatar(
        radius: 17,
        backgroundColor: AppColors.primary,
        child: Text(
          email[0].toUpperCase(),
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

Future<void> confirmSignOut(BuildContext context) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Sign out?'),
      content: const Text('You will need your password to come back.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
          child: const Text('Sign out'),
        ),
      ],
    ),
  );
  if (yes == true) await FirebaseAuth.instance.signOut();
}

/// Menu on the left: icons and names on wide screens, icons only on tablets.
class AdminSidebar extends StatelessWidget {
  final int index;
  final bool extended;
  final ValueChanged<int> onSelect;
  const AdminSidebar({
    super.key,
    required this.index,
    required this.extended,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.sidebarBackground,
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: extended ? 236 : 76,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                child: Row(
                  spacing: 12,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: const AppLogoIcon(size: 38),
                      ),
                    ),
                    if (extended)
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: 'Pak',
                            children: const [
                              TextSpan(
                                text: 'Sale',
                                style: TextStyle(color: AppColors.goldOnMaroon),
                              ),
                            ],
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (var i = 0; i < adminSections.length; i++) _item(i),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int i) {
    final section = adminSections[i];
    final selected = i == index;
    final color = selected ? AppColors.goldOnMaroon : const Color(0xFFDCC8CE);
    final tile = Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        selected: selected,
        child: Material(
          color: selected
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(i),
            child: SizedBox(
              height: 46,
              child: Row(
                mainAxisAlignment: extended
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  if (extended) const SizedBox(width: 14),
                  Icon(
                    section.icon,
                    size: 21,
                    color: color,
                    semanticLabel: extended ? null : section.label,
                  ),
                  if (extended) ...[
                    const SizedBox(width: 13),
                    Text(
                      section.label,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected ? Colors.white : color,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return extended ? tile : Tooltip(message: section.label, child: tile);
  }
}

/// Phone menu: the four busiest sections and More for the others.
class AdminBottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  const AdminBottomBar({
    super.key,
    required this.index,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return NavigationBarTheme(
      data: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected)
                ? Colors.white
                : AppColors.textSecondary,
          ),
        ),
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: NavigationBar(
          height: 66,
          elevation: 0,
          backgroundColor: Colors.white,
          indicatorColor: AppColors.primary,
          selectedIndex: index < _barSections ? index : _barSections,
          onDestinationSelected: (i) =>
              i < _barSections ? onSelect(i) : _showMore(context),
          destinations: [
            for (final section in adminSections.take(_barSections))
              NavigationDestination(
                icon: Icon(section.icon),
                label: section.label,
              ),
            const NavigationDestination(
              icon: Icon(Icons.more_horiz_rounded),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMore(BuildContext context) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = _barSections; i < adminSections.length; i++)
                ListTile(
                  selected: i == index,
                  selectedColor: AppColors.primary,
                  leading: Icon(adminSections[i].icon),
                  title: Text(
                    adminSections[i].label,
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(adminSections[i].subtitle),
                  onTap: () => Navigator.pop(context, i),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (choice != null) onSelect(choice);
  }
}

/// Bell with an unread badge.
class _NotificationBell extends StatelessWidget {
  final VoidCallback onOpenMembers;
  const _NotificationBell({required this.onOpenMembers});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: Provider.of<FirebaseService>(
        context,
        listen: false,
      ).getAdminNotifications(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final unread = docs
            .where((d) => (d.data() as Map<String, dynamic>)['isRead'] != true)
            .length;
        return IconButton(
          tooltip: 'Notifications',
          onPressed: () => showDialog(
            context: context,
            builder: (_) =>
                _AdminNotificationsDialog(onOpenMembers: onOpenMembers),
          ),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.error,
            label: Text(unread > 99 ? '99+' : '$unread'),
            child: const Icon(
              Icons.notifications_outlined,
              color: AppColors.textSecondary,
            ),
          ),
        );
      },
    );
  }
}

class _AdminNotificationsDialog extends StatelessWidget {
  final VoidCallback onOpenMembers;
  const _AdminNotificationsDialog({required this.onOpenMembers});

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);
    final size = MediaQuery.sizeOf(context);

    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      title: const Text('New registrations'),
      content: SizedBox(
        width: size.width < 600 ? double.maxFinite : 520,
        height: (size.height * 0.6).clamp(160.0, 420.0),
        child: StreamBuilder<QuerySnapshot>(
          stream: service.getAdminNotifications(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Could not load notifications.');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) {
              return const Center(child: Text('No new registrations yet.'));
            }
            return ListView.separated(
              itemCount: docs.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final doc = docs[i];
                final data = doc.data() as Map<String, dynamic>;
                final isRead = data['isRead'] == true;
                final createdAt = data['createdAt'] as Timestamp?;
                final when = createdAt != null
                    ? DateFormat(
                        'dd MMM yyyy, HH:mm',
                      ).format(createdAt.toDate())
                    : '';
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: isRead
                        ? AppColors.background
                        : AppColors.accentGold.withValues(alpha: 0.25),
                    child: Icon(
                      isRead
                          ? Icons.mark_email_read_outlined
                          : Icons.person_add_alt_1,
                      size: 18,
                      color: isRead
                          ? AppColors.textSecondary
                          : AppColors.primary,
                    ),
                  ),
                  title: Text(
                    data['title']?.toString() ?? 'New Registration',
                    style: TextStyle(
                      fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '${data['body'] ?? ''}${when.isNotEmpty ? '\n$when' : ''}',
                    maxLines: 3,
                  ),
                  trailing: Text(
                    (data['platform']?.toString() ?? '').toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  onTap: () async {
                    if (!isRead) {
                      await service.markAdminNotificationRead(doc.id);
                    }
                    if (context.mounted) Navigator.pop(context);
                    onOpenMembers();
                  },
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: service.markAllAdminNotificationsRead,
          child: const Text('Mark all read'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
