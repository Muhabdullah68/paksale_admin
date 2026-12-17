import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:market_place_admin/views/products/product_details_screen.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'ProductImageGallery shows selected image and switches thumbnails',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 900,
              child: ProductImageGallery(
                images: [
                  'https://example.com/1.jpg',
                  'https://example.com/2.jpg',
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('1/2'), findsOneWidget);
      expect(find.bySemanticsLabel('Preview image 2'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Preview image 2'));
      await tester.pump();

      expect(find.text('2/2'), findsOneWidget);
    },
  );
}
