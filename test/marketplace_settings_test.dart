import 'package:flutter_test/flutter_test.dart';
import 'package:market_place_admin/views/settings/marketplace_settings_cards.dart';

void main() {
  test('admin WhatsApp number is kept as 03XXXXXXXXX', () {
    expect(normalizePkMobile('03359441774'), '03359441774');
    expect(normalizePkMobile('+92 335 9441774'), '03359441774');
    expect(normalizePkMobile('923359441774'), '03359441774');
    expect(normalizePkMobile('3359441774'), '03359441774');
    expect(normalizePkMobile('0335944177'), isNull);
    expect(normalizePkMobile('04235941774'), isNull);
  });

  test('page links must point at a page, not a home page', () {
    expect(normalizePageLink(''), '');
    expect(normalizePageLink('https://www.facebook.com/'), isNull);
    expect(normalizePageLink('facebook.com'), isNull);
    expect(normalizePageLink('facebook.com/paksale'), 'https://facebook.com/paksale');
    expect(normalizePageLink('https://www.tiktok.com/@paksale'), 'https://www.tiktok.com/@paksale');
    expect(normalizePageLink('not a link'), isNull);
  });
}
