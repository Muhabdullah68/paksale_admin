import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market_place_admin/models/user_model.dart';
import 'package:market_place_admin/services/firebase_service.dart';
import 'package:market_place_admin/views/finance/finance_screen.dart';
import 'package:market_place_admin/views/users/user_details_screen.dart';
import 'package:market_place_admin/widgets/page_header.dart';
import 'package:provider/provider.dart';

class _FakeService extends Fake implements FirebaseService {}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final width in [320.0, 390.0, 768.0, 1024.0, 1440.0]) {
    Future<void> show(WidgetTester tester, Widget child) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Provider<FirebaseService>(
          create: (_) => _FakeService(),
          child: MaterialApp(home: Scaffold(body: child)),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }

    testWidgets('Finance fits at $width', (tester) async {
      await show(tester, const FinanceScreen());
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

    testWidgets('header buttons stay on screen at $width', (tester) async {
      await show(
        tester,
        PageHeader(
          title: 'Member Management',
          subtitle: 'Manage platform access',
          actions: [
            for (var i = 0; i < 3; i++)
              SizedBox(key: ValueKey(i), width: 180, height: 40),
          ],
        ),
      );
      for (var i = 0; i < 3; i++) {
        expect(tester.getRect(find.byKey(ValueKey(i))).right,
            lessThanOrEqualTo(width));
      }
    });
  }
}
