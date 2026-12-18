import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market_place_admin/services/firebase_service.dart';
import 'package:market_place_admin/views/auth/admin_gate.dart';
import 'package:provider/provider.dart';

class _Service extends Fake implements FirebaseService {
  final Object answer;
  _Service(this.answer);

  @override
  Future<bool> isAdmin(String uid) async {
    if (answer is bool) return answer as bool;
    throw answer;
  }
}

Future<void> _show(WidgetTester tester, Object answer) async {
  await tester.pumpWidget(Provider<FirebaseService>.value(
    value: _Service(answer),
    child: const MaterialApp(home: AdminGate(uid: 'u1')),
  ));
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('a member who is not an admin is kept out', (tester) async {
    await _show(tester, false);
    expect(find.text('This account is not an admin'), findsOneWidget);
  });

  testWidgets('a failed check keeps the panel closed', (tester) async {
    await _show(tester, Exception('permission-denied'));
    expect(find.text('This account is not an admin'), findsOneWidget);
  });
}
