import 'package:flutter/material.dart';
import 'state.dart';
import 'manager_screens.dart';
import 'plan_screen.dart';
import 'driver_screens.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();
const String kScene = String.fromEnvironment('SCENE');

Future<void> _w(double s) => Future.delayed(Duration(milliseconds: (s * 1000).round()));
void _cap(String ar, String en) => S.caption.value = S.lang == 'ar' ? ar : en;

/// Scripted walkthrough used only in the demo build (--dart-define=DEMO=true).
/// It drives the real screens with sample data.
Future<void> runDemo() async {
  await _w(4);
  _cap('١. تسجيل الدخول للسائق', '1. Driver signs in');
  S.cmd.value = 'fill_login';
  await _w(4);
  S.role = 'driver';
  S.loadSample();
  navKey.currentState!.pushReplacement(softRoute(const DriverHome()));
  _cap('٢. رحلة اليوم: أربع توقفات والتقدم', "2. Today's trip: four stops and progress");
  await _w(5);
  _cap('٣. بدء الوردية يشغّل التتبع', '3. Starting the shift turns tracking on');
  await S.toggleShift();
  await _w(4);
  final s1 = S.stops[0];
  _cap('٤. السائق يفتح أول توقف', '4. Driver opens the first stop');
  navKey.currentState!.push(softRoute(StopDetail(s1)));
  await _w(4);
  _cap('٥. زرار الملاحة يفتح المسار على الخريطة', '5. Navigate shows the route on the map');
  S.cmd.value = 'navigate';
  await _w(6);
  navKey.currentState!.pop();
  await _w(1.5);
  _cap('٦. السائق يضغط "وصلت"', '6. Driver taps "Arrived"');
  S.cmd.value = 'arrived';
  await _w(3);
  _cap('٧. تسليم: توقيع العميل وصورة وتحصيل', '7. Delivery: signature, photo and cash');
  S.cmd.value = 'delivered';
  await _w(10);
  _cap('٨. التقدم اتحدث: توقف اتسلم', '8. Progress updated: one stop done');
  await _w(3);
  _cap('٨-أ. إيصال التحصيل: زرار الطباعة بعد التسليم', '8a. Collection receipt: print button after delivery');
  navKey.currentState!.push(softRoute(StopDetail(s1)));
  await _w(5);
  navKey.currentState!.pop();
  await _w(1);
  _cap('٨-ب. خطة الزيارات: المسار مرسوم بالترتيب الأقرب', '8b. Visit plan: the route drawn nearest-first');
  navKey.currentState!.push(softRoute(const PlanScreen()));
  await _w(7);
  navKey.currentState!.pop();
  await _w(1);
  final s2 = S.stops[1];
  _cap('٩. التوقف التاني: العميل مش موجود', '9. Second stop: delivery fails');
  navKey.currentState!.push(softRoute(StopDetail(s2)));
  await _w(3);
  S.cmd.value = 'arrived';
  await _w(2.5);
  S.cmd.value = 'failed';
  _cap('١٠. السائق يختار سبب الفشل', '10. Driver picks a failure reason');
  await _w(6);
  _cap('١١. إنهاء الوردية وملخص اليوم', '11. End shift and summary');
  await _w(2);
  await S.toggleShift();
  showModalBottomSheet(context: navKey.currentState!.overlay!.context, backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const ShiftSummary());
  await _w(6);
  navKey.currentState!.pop();
  await _w(1);
  _cap('١٢. شاشة المدير: مؤشرات اليوم', "12. Manager screen: today's KPIs");
  S.role = 'manager';
  S.loadDrivers();
  navKey.currentState!.pushAndRemoveUntil(softRoute(const ManagerHome()), (_) => false);
  await _w(7);
  _cap('١٣. الخريطة الحية: كل السائقين وحالتهم', '13. Live map: every driver and status');
  S.mgrTab.value = 1;
  await _w(9);
  _cap('١٤. فريق النهاردة: مين في وردية ومين أوفلاين', "14. Today's team: who's on shift, who's offline");
  S.mgrTab.value = 2;
  await _w(5);
  _cap('١٥. المسارات والزيارات: خط السير ونتيجة كل زيارة', '15. Routes & visits: the route and the result of every visit');
  S.mgrTab.value = 3;
  await _w(7);
  S.mgrTab.value = 2;
  await _w(1);
  _cap('نفس التطبيق بالإنجليزي', 'Same app in English');
  S.toggleLang();
  S.loadDrivers();
  await _w(4);
  S.caption.value = '';
}

/// Demo scene that only shows the manager Reports tab (dashboard, sales vs collected, shift close), in Arabic and English.
/// Each screen stays still long enough that the screenshots taken every few seconds catch it cleanly.
Future<void> runReportsScene() async {
  await _w(8); // login screen
  S.role = 'manager';
  S.loadDrivers();
  S.mgrTab.value = 4;
  S.repMode.value = 0;
  S.repScroll.value = 0;
  navKey.currentState!.pushAndRemoveUntil(softRoute(const ManagerHome()), (_) => false);
  _cap('لوحة المؤشرات: مبيعات، تحصيل، متبقي', 'Dashboard: sold, collected, outstanding');
  await _w(14);
  S.repScroll.value = 520;
  await _w(6);
  S.repScroll.value = 1100;
  await _w(6);
  S.repScroll.value = 0;
  await _w(2);
  _cap('المبيعات مقابل التحصيل لكل عميل', 'Sales vs collected per customer');
  S.repMode.value = 1;
  await _w(8);
  _cap('إقفال الوردية لكل سائق وعميل', 'Shift close per driver and customer');
  S.repMode.value = 2;
  await _w(8);
  S.repMode.value = 3;
  S.repReport.value = 0;
  _cap('تقارير تفصيلية: كشف حساب عميل', 'More reports: customer statement');
  await _w(12);
  S.repReport.value = 4;
  _cap('الديون المتأخرة بأعمار التأخير', 'Overdue debts with aging');
  await _w(10);
  S.repReport.value = 5;
  _cap('تكلفة الأصناف حسب مركز التكلفة', 'Item cost by cost center');
  await _w(10);
  S.repReport.value = 0;
  S.repMode.value = 0;
  S.toggleLang();
  _cap('نفس الشاشة بالإنجليزي', 'Same screen in English');
  await _w(14);
  S.repMode.value = 1;
  await _w(8);
  S.repMode.value = 2;
  await _w(8);
  S.repMode.value = 3;
  S.repReport.value = 0;
  await _w(12);
  S.repReport.value = 4;
  await _w(10);
  S.repReport.value = 0;
  S.caption.value = '';
}
