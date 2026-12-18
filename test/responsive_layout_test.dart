import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market_place_admin/models/product_model.dart';
import 'package:market_place_admin/models/user_model.dart';
import 'package:market_place_admin/services/firebase_service.dart';
import 'package:market_place_admin/utils/app_theme.dart';
import 'package:market_place_admin/utils/dashboard_stats.dart';
import 'package:market_place_admin/views/dashboard/dashboard_home.dart';
import 'package:market_place_admin/views/dashboard/main_dashboard.dart';
import 'package:market_place_admin/views/finance/finance_screen.dart';
import 'package:market_place_admin/views/products/products_screen.dart';
import 'package:market_place_admin/utils/theme_provider.dart';
import 'package:market_place_admin/views/settings/settings_screen.dart';
import 'package:market_place_admin/views/users/user_details_screen.dart';
import 'package:market_place_admin/views/users/users_screen.dart';
import 'package:market_place_admin/widgets/page_header.dart';
import 'package:provider/provider.dart';

// ignore: subtype_of_sealed_class
class _FakeQuery extends Fake implements Query<Map<String, dynamic>> {}

final _ads = [
  for (final (i, status) in ['pending', 'approved', 'rejected'].indexed)
    ProductModel.fromMap({
      'title': 'A rather long advertisement title for a used car number $i',
      'price': 8250000,
      'status': status,
      'category': 'Outdoor & Leisure',
      'city': 'Rahim Yar Khan',
      'village': 'Sadiqabad',
      'createdAt': Timestamp.now(),
    }, '$i'),
];

final _members = [
  UserModel.fromMap({
    'name': 'Muhammad Abdullah Farooq Khan',
    'email': 'a.very.long.address.for.testing@example.com',
    'phone': '+923001234567',
    'isBusinessSeller': true,
    'createdAt': Timestamp.now(),
  }, '1'),
];

class _FakeService extends Fake implements FirebaseService {
  final List<String> calls = [];

  @override
  Stream<List<ProductModel>> getAllProducts() => Stream.value(_ads);
  @override
  Stream<List<UserModel>> getUsers() => Stream.value(_members);
  @override
  Stream<int?> watchCount(
    String collection, {
    Query<Map<String, dynamic>>? where,
  }) => Stream.value(12345);
  @override
  Stream<int?> watchOpenReports() => Stream.value(1);
  @override
  Stream<QuerySnapshot> getSystemLogs() => Stream.error('offline');
  @override
  Stream<QuerySnapshot> getAllOrders() => const Stream.empty();
  @override
  Stream<QuerySnapshot> getReports() => const Stream.empty();
  @override
  Stream<QuerySnapshot> getAdmins() => const Stream.empty();
  @override
  Stream<QuerySnapshot> getBanners() => const Stream.empty();
  @override
  Stream<QuerySnapshot> getCategories() => const Stream.empty();
  @override
  Stream<QuerySnapshot> getCollectionStream(String name) =>
      const Stream.empty();
  @override
  Stream<DocumentSnapshot> getGeneralSettings() => const Stream.empty();
  @override
  Stream<DocumentSnapshot> getCMSContent(String id) => const Stream.empty();
  @override
  Query<Map<String, dynamic>> get pendingProductsQuery => _FakeQuery();
  @override
  Query<Map<String, dynamic>> get featuredProductsQuery => _FakeQuery();
  @override
  Query<Map<String, dynamic>> get verifiedSellersQuery => _FakeQuery();
  @override
  Query<Map<String, dynamic>> get activeBannersQuery => _FakeQuery();
  @override
  Future<void> updateProductStatus(String id, ProductStatus status) async =>
      calls.add('$id ${status.name}');
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final width in [320.0, 390.0, 768.0, 1024.0, 1440.0]) {
    Future<_FakeService> show(WidgetTester tester, Widget child) async {
      final service = _FakeService();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Provider<FirebaseService>.value(
          value: service,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(body: child),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      return service;
    }

    testWidgets('Overview fits at $width', (tester) async {
      await show(
        tester,
        DashboardHome(
          onCardTap: (_) {},
          onNavigateToProducts: ({status, featured}) {},
          onNavigateToUsers: ({tier}) {},
        ),
      );
      expect(find.textContaining('to review'), findsOneWidget);
      expect(find.text('Trends'), findsOneWidget);
      await tester.tap(find.text('7 days'));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Ads fit at $width and can be approved', (tester) async {
      final service = await show(tester, const ProductsScreen());
      await tester.tap(
        width < 900 ? find.text('Approve') : find.byTooltip('Approve'),
      );
      await tester.pump();
      expect(service.calls, ['0 approved']);
    });

    testWidgets('Members fit at $width', (tester) async {
      await show(tester, const UsersScreen());
      expect(find.text('Muhammad Abdullah Farooq Khan'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'nobody');
      await tester.pump();
      expect(find.text('No members match'), findsOneWidget);
    });

    testWidgets('Finance fits at $width', (tester) async {
      await show(
        tester,
        FinanceSummary(
          orders: [
            OrderRecord(
              title: 'Toyota Corolla',
              price: 8250000,
              status: 'delivered',
              createdAt: DateTime.now(),
            ),
            const OrderRecord(title: '', price: 500, status: 'pending'),
          ],
        ),
      );
      expect(find.text('Rs. 8,250,000'), findsWidgets);
      expect(find.text('Toyota Corolla'), findsOneWidget);
    });

    testWidgets('Member details fit at $width', (tester) async {
      await show(
        tester,
        UserDetailsScreen(
          user: UserModel.fromMap({
            'name': 'Muhammad Abdullah Farooq Khan',
            'email': 'a.very.long.address@example.com',
          }, '1'),
        ),
      );
      expect(find.text('Not provided'), findsOneWidget);
    });

    testWidgets('Settings and its pop-ups fit at $width', (tester) async {
      await show(
        tester,
        ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
          child: const SettingsScreen(),
        ),
      );
      for (final card in [
        'Promotional Banners',
        'Global Categories',
        'Push Notifications',
        'Safe Meeting Locations',
        'Terms of Service',
        'Audit Logs',
      ]) {
        await tester.ensureVisible(find.text(card));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text(card));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: card);
        Navigator.of(tester.element(find.byType(Dialog))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
    });

    testWidgets('filters can all be reached at $width', (tester) async {
      await show(
        tester,
        FilterBar(
          children: [
            for (var i = 0; i < 4; i++)
              SizedBox(key: ValueKey(i), width: 150, height: 40),
          ],
        ),
      );
      await tester.ensureVisible(find.byKey(const ValueKey(3)));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey(3))).right,
        lessThanOrEqualTo(width),
      );
    });
  }

  testWidgets('the phone menu reaches every section', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    final opened = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AdminBottomBar(index: 0, onSelect: opened.add),
        ),
      ),
    );
    await tester.tap(find.text('Members'));
    for (final name in ['Reports', 'Finance', 'Settings']) {
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }
    expect(opened, [3, 4, 5, 6]);
    expect(tester.takeException(), isNull);
  });
}
