import 'package:flutter_test/flutter_test.dart';
import 'package:kilo_taxi_mobile/design/kilo_locale.dart';

void main() {
  test('meter actions are translated in Burmese', () {
    expect(KiloLocale.translateFor('my', 'Arrival'), 'ရောက်ရှိပြီ');
    expect(KiloLocale.translateFor('my', 'Departure'), 'ထွက်ခွာရန်');
    expect(KiloLocale.translateFor('my', 'OneDrop'), 'လူချ');
    expect(
      KiloLocale.translateFor('my', 'OneDrop added'),
      'လူချ ထည့်ပြီးပါပြီ',
    );
    expect(KiloLocale.translateFor('en', 'OneDrop'), 'OneDrop');
  });
}
