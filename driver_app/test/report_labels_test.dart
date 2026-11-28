import 'package:flutter_test/flutter_test.dart';
import 'package:fleet_driver/report_view.dart';
import 'package:fleet_driver/state.dart';

void main() {
  test('report labels: Arabic in ar, untouched in en', () {
    S.lang = 'ar';
    expect(reportLabel('Customer Statement'), 'كشف حساب عميل');
    expect(reportLabel('Closing (owes you)'), 'الرصيد الختامي (مدين لك)');
    expect(reportLabel('31-60 days'), '٣١-٦٠ يوم');
    expect(reportLabel('Total cost (net)'), 'إجمالي التكلفة (صافي)');
    expect(reportLabel('Some new label'), 'Some new label');
    expect(reportLabel('91-120 days'), '91-120 يوم');
    expect(reportLabel(null), '');
    S.lang = 'en';
    expect(reportLabel('Customer Statement'), 'Customer Statement');
    expect(reportLabel('Closing (owes you)'), 'Closing (owes you)');
  });
}
