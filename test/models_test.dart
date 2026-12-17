import 'package:flutter_test/flutter_test.dart';
import 'package:market_place_admin/models/product_model.dart';
import 'package:market_place_admin/models/user_model.dart';

void main() {
  test('reads the names the website and app save', () {
    final user = UserModel.fromMap({
      'name': 'Ali',
      'phone': '+923001234567',
      'photoUrl': 'https://example.com/a.jpg',
    }, '1');
    expect(user.fullName, 'Ali');
    expect(user.phoneNumber, '+923001234567');
    expect(user.profileImage, 'https://example.com/a.jpg');
  });

  test('still reads members added from this panel', () {
    final user = UserModel.fromMap({
      'name': '',
      'fullName': 'Sara',
      'phoneNumber': '+923007654321',
    }, '1');
    expect(user.fullName, 'Sara');
    expect(user.phoneNumber, '+923007654321');
    expect(user.profileImage, isNull);
    expect(user.toMap()['name'], 'Sara');
    expect(user.toMap()['phone'], '+923007654321');
  });

  test('a price is shown in the currency saved with the ad', () {
    expect(
      ProductModel.fromMap({'price': 4000, 'currency': 'Rs.'}, '1').priceLabel,
      'Rs. 4,000',
    );
    expect(
      ProductModel.fromMap({'price': 50, 'currency': 'Q.R'}, '1').priceLabel,
      'Q.R 50',
    );
  });
}
