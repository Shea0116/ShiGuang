import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/services/almanac_service.dart';

void main() {
  test('converts Spring Festival 2026 to lunar New Year', () {
    final day = AlmanacService.day(DateTime(2026, 2, 17));

    expect(AlmanacService.lunarDate(day), '正月初一');
    expect(day.festivals, contains('春节'));
    expect(AlmanacService.zodiac(day), '马');
  });
}
