import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:sidebarx/sidebarx.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../services/firebase_service.dart';
import '../../constants/app_colors.dart';
import '../../widgets/app_logo_icon.dart';
import '../../models/product_model.dart';
import '../../models/user_model.dart';
import '../products/products_screen.dart';
import '../users/users_screen.dart';
import '../orders/orders_screen.dart';
import 'dashboard_home.dart';
import '../finance/finance_screen.dart';
import '../settings/settings_screen.dart';
import '../reports/reports_screen.dart';

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  final _controller = SidebarXController(selectedIndex: 0, extended: true);
  final _key = GlobalKey<ScaffoldState>();

  // Filter states
  ProductStatus? _productStatusFilter;
  bool? _productFeaturedFilter;
  SellerTier? _userTierFilter;

  void _navigateToProducts({ProductStatus? status, bool? featured}) {
    setState(() {
      _productStatusFilter = status;
      _productFeaturedFilter = featured;
    });
    _controller.selectIndex(1);
  }

  void _navigateToUsers({SellerTier? tier}) {
    setState(() {
      _userTierFilter = tier;
    });
    _controller.selectIndex(3);
  }

  @override
  Widget build(BuildContext context) {    final isDesktop = Responsive.isDesktop(context);

    return Scaffold(
      key: _key,
      backgroundColor: AppColors.background,
      appBar: isDesktop
          ? null
          : AppBar(
              title: Text(
                'PakSale Admin',
                style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
              ),
              leading: IconButton(
                onPressed: () => _key.currentState?.openDrawer(),
                icon: const Icon(Icons.menu),
              ),
              actions: [
                _NotificationBell(controller: _controller),
                const SizedBox(width: 8),
              ],
            ),
      drawer: isDesktop ? null : _Sidebar(controller: _controller),
      body: Row(
        children: [
          if (isDesktop) _Sidebar(controller: _controller),
          Expanded(
            child: Column(
              children: [
                if (isDesktop) _TopBar(controller: _controller),
                Expanded(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      // IndexedStack keeps every screen alive so switching tabs
                      // no longer destroys state and re-subscribes/refetches.
                      return IndexedStack(
                        index: _controller.selectedIndex.clamp(0, 6),
                        children: [
                          DashboardHome(
                            onNavigateToProducts: _navigateToProducts,
                            onNavigateToUsers: _navigateToUsers,
                            onCardTap: (i) => _controller.selectIndex(i),
                          ),
                          ProductsScreen(
                            key: ValueKey('products_$_productStatusFilter$_productFeaturedFilter'),
                            initialStatus: _productStatusFilter,
                            filterFeatured: _productFeaturedFilter,
                          ),
                          const OrdersScreen(),
                          UsersScreen(
                            key: ValueKey('users_$_userTierFilter'),
                            initialTier: _userTierFilter,
                          ),
                          const ReportsScreen(),
                          const FinanceScreen(),
                          const SettingsScreen(),
                        ],
                      );
                    },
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
  final SidebarXController controller;
  const _TopBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) => Text(
              _getTitle(controller.selectedIndex),
              style: GoogleFonts.playfairDisplay(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const Spacer(),
          _NotificationBell(controller: controller),
          const SizedBox(width: 16),
          const VerticalDivider(indent: 20, endIndent: 20, color: AppColors.divider),
          const SizedBox(width: 16),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Super Admin',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              Text(
                'admin@paksale.com',
                style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(width: 12),
          const CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primary,
            child: Icon(Icons.person, size: 20, color: Colors.white),
          ),
        ],
      ),
    );
  }

  String _getTitle(int index) {
    switch (index) {
      case 0: return 'Dashboard Overview';
      case 1: return 'Inventory Management';
      case 2: return 'COD Orders';
      case 3: return 'User Directory';
      case 4: return 'Moderation Reports';
      case 5: return 'Financial Analytics';
      case 6: return 'System Settings';
      default: return 'PakSale Admin';
    }
  }
}

/// Bell with an unread badge, shown on desktop, tablet and phone.
class _NotificationBell extends StatelessWidget {
  final SidebarXController controller;
  const _NotificationBell({required this.controller});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: Provider.of<FirebaseService>(context, listen: false)
          .getAdminNotifications(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final unread = docs
            .where((d) => (d.data() as Map<String, dynamic>)['isRead'] != true)
            .length;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              tooltip: 'Notifications',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => _AdminNotificationsDialog(
                    controller: controller,
                  ),
                );
              },
              icon: const Icon(Icons.notifications_outlined,
                  color: AppColors.textSecondary),
            ),
            if (unread > 0)
              Positioned(
                right: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: const BoxDecoration(
                    color: AppColors.error,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    unread > 99 ? '99+' : '$unread',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AdminNotificationsDialog extends StatelessWidget {
  final SidebarXController controller;
  const _AdminNotificationsDialog({required this.controller});

  @override
  Widget build(BuildContext context) {
    final service = Provider.of<FirebaseService>(context, listen: false);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.notifications_active_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Admin Notifications', style: TextStyle(fontSize: 16)),
          ),
          TextButton(
            onPressed: () async {
              await service.markAllAdminNotificationsRead();
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width < 600
            ? double.maxFinite
            : 520,
        child: StreamBuilder<QuerySnapshot>(
          stream: service.getAdminNotifications(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Could not load notifications.');
            }
            if (!snapshot.hasData) {
              return const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) {
              return const SizedBox(
                height: 120,
                child: Center(child: Text('No new registrations yet.')),
              );
            }
            return SizedBox(
              height: 420,
              child: ListView.separated(
                itemCount: docs.length,
                separatorBuilder: (_, index) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final doc = docs[i];
                  final data = doc.data() as Map<String, dynamic>;
                  final isRead = data['isRead'] == true;
                  final createdAt = data['createdAt'] as Timestamp?;
                  final when = createdAt != null
                      ? DateFormat('dd MMM yyyy, HH:mm').format(createdAt.toDate())
                      : '';
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      backgroundColor: isRead
                          ? AppColors.background
                          : AppColors.accentGold.withValues(alpha: 0.25),
                      child: Icon(
                        isRead ? Icons.mark_email_read_outlined : Icons.person_add_alt_1,
                        size: 18,
                        color: isRead ? AppColors.textSecondary : AppColors.primary,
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
                      style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                    ),
                    onTap: () async {
                      if (!isRead) {
                        await service.markAdminNotificationRead(doc.id);
                      }
                      if (context.mounted) Navigator.pop(context);
                      controller.selectIndex(3); // Members
                    },
                  );
                },
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.controller});
  final SidebarXController controller;

  @override
  Widget build(BuildContext context) {
    // On phones and tablets the menu is a drawer: close it after a choice.
    void closeDrawer() => Scaffold.maybeOf(context)?.closeDrawer();

    return SidebarX(
      controller: controller,
      theme: SidebarXTheme(
        width: 80,
        decoration: const BoxDecoration(color: AppColors.sidebarBackground),
        iconTheme: const IconThemeData(color: Colors.white54, size: 20),
        selectedIconTheme: const IconThemeData(color: AppColors.accentGold, size: 22),
        textStyle: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
        selectedTextStyle: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
        itemPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        selectedItemDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: AppColors.primary.withValues(alpha: 0.1),
        ),
      ),
      extendedTheme: const SidebarXTheme(
        width: 240,
        decoration: BoxDecoration(color: AppColors.sidebarBackground),
        padding: EdgeInsets.symmetric(horizontal: 16),
      ),
      headerBuilder: (context, extended) {
        return Container(
          height: 120,
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: extended
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const AppLogoIcon(size: 32, color: AppColors.accentGold),
                      const SizedBox(width: 12),
                      Text(
                        'PAKSALE',
                        style: GoogleFonts.playfairDisplay(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  )
                : const AppLogoIcon(size: 32, color: AppColors.accentGold),
          ),
        );
      },
      items: [
        SidebarXItem(icon: Icons.dashboard_rounded, label: 'Overview', onTap: closeDrawer),
        SidebarXItem(icon: Icons.inventory_2_rounded, label: 'Inventory', onTap: closeDrawer),
        SidebarXItem(icon: Icons.receipt_long_rounded, label: 'Orders', onTap: closeDrawer),
        SidebarXItem(icon: Icons.group_rounded, label: 'Members', onTap: closeDrawer),
        SidebarXItem(icon: Icons.gavel_rounded, label: 'Reports', onTap: closeDrawer),
        SidebarXItem(icon: Icons.analytics_rounded, label: 'Finance', onTap: closeDrawer),
        SidebarXItem(icon: Icons.settings_applications_rounded, label: 'Settings', onTap: closeDrawer),
      ],
      footerBuilder: (context, extended) {
        return Padding(
          padding: const EdgeInsets.all(16.0),
          child: InkWell(
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text('Are you sure you want to sign out?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        FirebaseAuth.instance.signOut();
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: extended ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: [
                  const Icon(Icons.logout_rounded, color: AppColors.error, size: 20),
                  if (extended) ...[
                    const SizedBox(width: 12),
                    Text(
                      'Logout',
                      style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w500),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class Responsive {
  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= 1100;

  static bool isTablet(BuildContext context) =>
      MediaQuery.of(context).size.width < 1100 &&
      MediaQuery.of(context).size.width >= 850;

  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < 850;
}
