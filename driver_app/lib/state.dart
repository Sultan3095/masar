import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'api.dart';
import 'tracker.dart';

const _ar = {
  'g_sc': 'وردية وعميل', 'g_s': 'وردية', 'g_d': 'يوم', 'g_dr': 'سائق', 'g_c': 'عميل', 'g_drc': 'سائق وعميل', 'g_dd': 'يوم وسائق',
  'r_today': 'النهارده', 'r_7': '٧ أيام', 'r_month': 'الشهر', 'min': 'دقيقة', 'a_offline': 'أوفلاين', 'a_stopped': 'واقف',
  'team': 'فريق النهاردة', 'routes': 'المسارات والزيارات', 'no_signal': 'مفيش إشارة', 'no_shift': 'لسه مبدأش وردية',
  'shift_open_since': 'وردية مفتوحة من', 'shift_done': 'الوردية اتقفلت', 'on_shift': 'في وردية',
  'offline_banner': 'أوفلاين — شغلك بيتحفظ على الموبايل وهيتبعت لما النت يرجع', 'from_cache': 'آخر بيانات محفوظة على الموبايل',
  'yesterday': 'أمبارح', 'visits_n': 'زيارة', 'pts_n': 'نقطة مسار', 'delivered_of': 'من',
  'plan': 'خطة الزيارات', 'print_receipt': 'اطبع الإيصال', 'refused': 'السيرفر رفض التقرير',
  'no_trips_day': 'مفيش زيارات في اليوم ده', 'receipt': 'إيصال تحصيل', 'thanks': 'شكراً لتعاملكم معنا', 'bio_lock': 'قفل البصمة', 'bio_unlock': 'افتح بالبصمة أو رمز قفل الموبايل', 'bio_unlock_btn': 'فتح', 'bio_none': 'الموبايل ده مفيهوش بصمة أو قفل مفعّل', 'bio_on': 'قفل البصمة اتفعّل', 'bio_off': 'قفل البصمة اتشال',
  'bad_login': 'السيرفر أو بيانات الدخول غلط', 'no_access': 'الحساب ده مش مربوط بسائق أو مدير', 'signin': 'دخول', 'signout': 'خروج',
  'waiting_sync': 'في انتظار المزامنة', 'synced': 'تمت المزامنة', 'saved_offline': 'اتحفظ على الموبايل وهيتبعت لما النت يرجع', 'sync_now': 'زامن دلوقتي',
  'api_key': 'مفتاح API', 'api_secret': 'السر',
  'app': 'مسار', 'tagline': 'تتبع وتسليم بدون تعقيد',
  'server': 'عنوان السيرفر', 'user': 'اسم المستخدم', 'pass': 'كلمة المرور',
  'signin_driver': 'دخول كسائق', 'signin_mgr': 'عرض المدير',
  'today': 'رحلة اليوم', 'hello': 'صباح الخير', 'stops': 'توقفات', 'done': 'تم',
  'start_shift': 'ابدأ الوردية', 'end_shift': 'أنهِ الوردية', 'tracking_on': 'التتبع شغال',
  'tracking_off': 'التتبع متوقف', 'pending': 'في الانتظار', 'arrived': 'وصلت', 'delivered': 'تم التسليم',
  'failed': 'فشل التسليم', 'navigate': 'ملاحة', 'btn_arrived': 'وصلت', 'btn_delivered': 'تم التسليم',
  'btn_failed': 'فشل التسليم', 'amount': 'المبلغ المطلوب', 'signature': 'توقيع العميل',
  'clear': 'مسح', 'photo': 'صورة التسليم', 'photo_ok': 'تم التقاط الصورة', 'cash': 'المبلغ المحصل',
  'confirm': 'تأكيد التسليم', 'reason': 'سبب الفشل', 'r1': 'العميل غير موجود', 'r2': 'رفض الاستلام',
  'r3': 'العنوان غير صحيح', 'r4': 'المحل مقفول', 'confirm_fail': 'تأكيد',
  'summary': 'ملخص الوردية', 'distance': 'المسافة', 'duration': 'المدة', 'collected': 'المحصّل',
  'open_maps': 'افتح في خرائط جوجل', 'eta': 'الوصول', 'route': 'المسار',
  'reports': 'التقارير', 'dash': 'لوحة المؤشرات', 'k_overdue': 'متأخر', 'k_pct': 'نسبة التحصيل', 'k_draft': 'كاش سائقين تحت المراجعة', 'c_trend': 'المبيعات مقابل التحصيل', 'c_driver': 'الكاش حسب السائق', 'c_customer': 'أعلى العملاء', 'c_aging': 'أعمار المتبقي (أيام التأخير)', 'rep_today': 'النهارده', 'rep_sales': 'المبيعات والتحصيل', 'rep_shift': 'إقفال الوردية', 'entries': 'قيود الدفع', 'deliveries_n': 'تسليمات', 'sold': 'المبيعات', 'collected_pe': 'المحصّل', 'deductions': 'خصومات / إشعارات دائنة', 'outstanding': 'المتبقي', 'by_customer': 'بالعميل', 'by_invoice': 'بالفاتورة', 'this_month': 'الشهر ده', 'paid': 'مدفوعة', 'partly': 'مدفوعة جزئياً', 'unpaid': 'غير مدفوعة', 'advances': 'دفعات مقدمة غير مخصصة', 'payments': 'المدفوعات', 'deliveries_h': 'التسليمات', 'driver': 'السائق', 'no_data': 'مفيش بيانات', 'load_err': 'تعذر التحميل',
  'overview': 'نظرة عامة', 'live_map': 'الخريطة الحية', 'drivers': 'السائقين',
  'active': 'سائق شغال', 'deliveries': 'تسليمات اليوم', 'on_time': 'في الميعاد', 'cash_today': 'تحصيل اليوم',
  'alerts': 'تنبيهات', 'moving': 'يتحرك', 'stopped': 'واقف', 'offline': 'أوفلاين',
  'sample': 'بيانات تجريبية', 'lang': 'EN', 'close': 'إغلاق', 'km': 'كم', 'egp': 'ج.م',
  'rep_more': 'تقارير تفصيلية', 'rp_cs': 'كشف حساب عميل', 'rp_ss': 'كشف حساب مورد', 'rp_csx': 'العملاء والموردين', 'rp_mrc': 'الإيراد والتحصيل الشهري', 'rp_od': 'الديون المتأخرة', 'rp_icb': 'تكلفة الأصناف', 'rp_dsc': 'تحصيل السائقين', 'party': 'الطرف', 'run': 'اعرض', 'rows_n': 'صفوف', 'basis_cogs': 'تكلفة البضاعة المباعة', 'basis_purchase': 'سعر الشراء', 'last30': 'آخر ٣٠ يوم', 'this_year': 'السنة', 'lb_date': 'التاريخ', 'lb_voucher': 'المستند', 'lb_debit': 'مدين', 'lb_credit': 'دائن', 'lb_balance': 'الرصيد', 'lb_invoice': 'الفاتورة', 'lb_customer': 'العميل', 'lb_due': 'تاريخ الاستحقاق', 'lb_days_late': 'أيام التأخير', 'lb_item': 'الصنف', 'lb_cc': 'مركز التكلفة', 'lb_qty': 'الكمية', 'lb_cost': 'التكلفة (صافي)', 'lb_day': 'اليوم', 'lb_cash': 'الكاش المحصّل', 'lb_last_posting': 'آخر حركة', 'lb_opening': 'رصيد أول المدة', 'lb_debits': 'إجمالي المدين', 'lb_credits': 'إجمالي الدائن', 'lb_closing': 'الرصيد النهائي', 'lb_overdue_total': 'إجمالي المتأخر', 'lb_late_invoices': 'فواتير متأخرة', 'lb_1_30': '١-٣٠ يوم', 'lb_31_60': '٣١-٦٠ يوم', 'lb_91p': '٩١+ يوم', 'lb_total_cost': 'إجمالي التكلفة (صافي)', 'lb_parties': 'عدد الحسابات', 'lb_total_balance': 'إجمالي الأرصدة',
  'a1': 'أحمد واقف ٢٥ دقيقة', 'a2': 'محمد خرج من المسار', 'a3': 'خالد أوفلاين من ١٠ دقائق',
};
const _en = {
  'g_sc': 'Shift & customer', 'g_s': 'Shift', 'g_d': 'Day', 'g_dr': 'Driver', 'g_c': 'Customer', 'g_drc': 'Driver & customer', 'g_dd': 'Day & driver',
  'r_today': 'Today', 'r_7': '7 days', 'r_month': 'Month', 'min': 'min', 'a_offline': 'offline', 'a_stopped': 'stopped',
  'team': "Today's team", 'routes': 'Routes & visits', 'no_signal': 'No signal', 'no_shift': 'No shift yet',
  'shift_open_since': 'Shift open since', 'shift_done': 'Shift closed', 'on_shift': 'on shift',
  'offline_banner': 'Offline — your work is saved on the phone and will send when the signal is back', 'from_cache': 'Last data saved on the phone',
  'yesterday': 'Yesterday', 'visits_n': 'visits', 'pts_n': 'route points', 'delivered_of': 'of',
  'plan': 'Visit plan', 'print_receipt': 'Print receipt', 'refused': 'The server refused the report',
  'no_trips_day': 'No visits on this day', 'receipt': 'Collection receipt', 'thanks': 'Thank you', 'bio_lock': 'Fingerprint lock', 'bio_unlock': 'Unlock with fingerprint or device PIN', 'bio_unlock_btn': 'Unlock', 'bio_none': 'No fingerprint or lock is set up on this phone', 'bio_on': 'Fingerprint lock is on', 'bio_off': 'Fingerprint lock removed',
  'bad_login': 'Wrong server or sign-in details', 'no_access': 'This account is not linked to a driver or a manager', 'signin': 'Sign in', 'signout': 'Sign out',
  'waiting_sync': 'waiting to sync', 'synced': 'Synced', 'saved_offline': 'Saved on the phone. It will send when the signal is back', 'sync_now': 'Sync now',
  'api_key': 'API key', 'api_secret': 'API secret',
  'app': 'Masar', 'tagline': 'Tracking and delivery, simplified',
  'server': 'Server address', 'user': 'Username', 'pass': 'Password',
  'signin_driver': 'Sign in as driver', 'signin_mgr': 'Manager view',
  'today': "Today's trip", 'hello': 'Good morning', 'stops': 'stops', 'done': 'done',
  'start_shift': 'Start shift', 'end_shift': 'End shift', 'tracking_on': 'Tracking is on',
  'tracking_off': 'Tracking is off', 'pending': 'Pending', 'arrived': 'Arrived', 'delivered': 'Delivered',
  'failed': 'Failed', 'navigate': 'Navigate', 'btn_arrived': 'I have arrived', 'btn_delivered': 'Delivered',
  'btn_failed': 'Failed', 'amount': 'Amount due', 'signature': 'Customer signature',
  'clear': 'Clear', 'photo': 'Delivery photo', 'photo_ok': 'Photo captured', 'cash': 'Cash collected',
  'confirm': 'Confirm delivery', 'reason': 'Failure reason', 'r1': 'Customer not there', 'r2': 'Refused delivery',
  'r3': 'Wrong address', 'r4': 'Shop closed', 'confirm_fail': 'Confirm',
  'summary': 'Shift summary', 'distance': 'Distance', 'duration': 'Duration', 'collected': 'Collected',
  'open_maps': 'Open in Google Maps', 'eta': 'ETA', 'route': 'Route',
  'reports': 'Reports', 'dash': 'Dashboard', 'k_overdue': 'Overdue', 'k_pct': 'Collected %', 'k_draft': 'Driver cash awaiting review', 'c_trend': 'Sold vs collected', 'c_driver': 'Cash by driver', 'c_customer': 'Top customers', 'c_aging': 'Outstanding aging (days overdue)', 'rep_today': 'Today', 'rep_sales': 'Sales vs collected', 'rep_shift': 'Shift close', 'entries': 'Payment entries', 'deliveries_n': 'deliveries', 'sold': 'Sold', 'collected_pe': 'Collected', 'deductions': 'Deductions / credit notes', 'outstanding': 'Outstanding', 'by_customer': 'By customer', 'by_invoice': 'By invoice', 'this_month': 'This month', 'paid': 'Paid', 'partly': 'Partly paid', 'unpaid': 'Unpaid', 'advances': 'Unallocated advances', 'payments': 'Payments', 'deliveries_h': 'Deliveries', 'driver': 'Driver', 'no_data': 'No data', 'load_err': 'Could not load',
  'overview': 'Overview', 'live_map': 'Live map', 'drivers': 'Drivers',
  'active': 'drivers active', 'deliveries': 'Deliveries today', 'on_time': 'On time', 'cash_today': 'Cash today',
  'alerts': 'Alerts', 'moving': 'Moving', 'stopped': 'Stopped', 'offline': 'Offline',
  'sample': 'Sample data', 'lang': 'عربي', 'close': 'Close', 'km': 'km', 'egp': 'EGP',
  'rep_more': 'More reports', 'rp_cs': 'Customer statement', 'rp_ss': 'Supplier statement', 'rp_csx': 'Customers & suppliers', 'rp_mrc': 'Monthly revenue', 'rp_od': 'Overdue debts', 'rp_icb': 'Item cost', 'rp_dsc': 'Driver collection', 'party': 'Party', 'run': 'Show', 'rows_n': 'rows', 'basis_cogs': 'COGS', 'basis_purchase': 'Purchase cost', 'last30': 'Last 30 days', 'this_year': 'Year', 'lb_date': 'Date', 'lb_voucher': 'Voucher', 'lb_debit': 'Debit', 'lb_credit': 'Credit', 'lb_balance': 'Balance', 'lb_invoice': 'Invoice', 'lb_customer': 'Customer', 'lb_due': 'Due date', 'lb_days_late': 'Days late', 'lb_item': 'Item', 'lb_cc': 'Cost center', 'lb_qty': 'Qty', 'lb_cost': 'Cost (net)', 'lb_day': 'Day', 'lb_cash': 'Cash collected', 'lb_last_posting': 'Last posting', 'lb_opening': 'Opening', 'lb_debits': 'Debits', 'lb_credits': 'Credits', 'lb_closing': 'Closing', 'lb_overdue_total': 'Overdue total', 'lb_late_invoices': 'Late invoices', 'lb_1_30': '1-30 days', 'lb_31_60': '31-60 days', 'lb_91p': '91+ days', 'lb_total_cost': 'Total cost (net)', 'lb_parties': 'Parties', 'lb_total_balance': 'Total balance',
  'a1': 'Ahmed stopped for 25 min', 'a2': 'Mohamed left the route', 'a3': 'Khaled offline for 10 min',
};

class Stop {
  final int idx;
  final String customer, address, dn;
  final LatLng pos;
  final double amount;
  final String eta;
  String status = 'pending';
  String? reason;
  double cashCollected = 0;
  Stop(this.idx, this.customer, this.address, this.dn, this.pos, this.amount, this.eta);
}

class Drv {
  final String name;
  LatLng pos;
  String state;
  double dx, dy;
  Drv(this.name, this.pos, this.state, this.dx, this.dy);
}

class AppState extends ChangeNotifier {
  final api = Api();
  late final tracker = Tracker(api);
  String lang = 'ar';
  String role = '';
  bool shiftOn = false;
  List<Stop> stops = [];
  final cmd = ValueNotifier<String>('');
  final caption = ValueNotifier<String>('');
  final mgrTab = ValueNotifier<int>(0);
  final repMode = ValueNotifier<int>(0); // 0 dashboard, 1 sales vs collected, 2 shift close (demo scene only)
  final repScroll = ValueNotifier<double>(0);
  final repReport = ValueNotifier<int>(0); // which detailed report the Reports tab shows (demo scene drives it)
  List<Drv> drivers = [];
  Timer? _tick;
  double collected = 0;

  String t(String k) => (lang == 'ar' ? _ar : _en)[k] ?? k;
  Future<void> loadLang() async {
    final p = await SharedPreferences.getInstance();
    lang = p.getString('lang') ?? 'ar';
    queue = (jsonDecode(p.getString('queue') ?? '[]') as List<dynamic>).cast<Map<String, dynamic>>();
  }

  void dismissRefusal() {
    lastRefusal = '';
    notifyListeners();
  }

  void toggleLang() {
    lang = lang == 'ar' ? 'en' : 'ar';
    SharedPreferences.getInstance().then((p) => p.setString('lang', lang));
    notifyListeners();
  }

  // ---- who is signed in
  String userName = '';
  bool isDriver = false, isManager = false, canReports = false;

  void applyWho(Map<String, dynamic> w) {
    userName = '${w['full_name'] ?? w['user'] ?? ''}';
    isDriver = w['is_driver'] == true;
    isManager = w['is_manager'] == true;
    canReports = w['can_see_reports'] == true;
  }

  Future<void> signOut() async {
    _tick?.cancel();
    _syncTimer?.cancel();
    await tracker.stop();
    await api.signOut();
    queue = [];
    online = true; lastSyncAt = null; tripsFromCache = false; teamRows = []; routesByDay = {}; lastRefusal = ''; trips = [];
    shiftOn = false; stops = []; userName = ''; isDriver = isManager = canReports = false;
    notifyListeners();
  }

  // ---- offline mode: the last known connection state and the trip cache that keeps the driver working offline
  bool online = true;
  DateTime? lastSyncAt;
  bool tripsFromCache = false;
  String lastRefusal = '';
  /// Fingerprint lock: when on, the app asks for the phone's unlock on start. Default off.
  bool bioLock = false;

  Future<void> loadBio() async {
    final p = await SharedPreferences.getInstance();
    bioLock = p.getBool('bio_lock') ?? false;
  }

  Future<void> setBioLock(bool v) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('bio_lock', v);
    bioLock = v;
    notifyListeners();
  }

  /// Receipt branding, cached on the phone so receipts print offline too.
  String receiptCompany = '', receiptLogo = '';
  List<dynamic> trips = [];

  // ---- offline queue: reports that could not reach the server wait here and are sent again, once each
  List<Map<String, dynamic>> queue = [];
  bool _flushing = false;
  Timer? _syncTimer;

  Future<void> _saveQueue() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('queue', jsonEncode(queue));
  }

  void startSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 30), (_) => flushQueue());
    flushQueue();
  }

  Future<void> flushQueue() async {
    if (_flushing || queue.isEmpty || kDemo) return;
    _flushing = true;
    try {
      while (queue.isNotEmpty) {
        final q = queue.first;
        try {
          final proof = await api.reportStop(q['dn'], q['status'],
              lat: (q['lat'] as num?)?.toDouble(), lng: (q['lng'] as num?)?.toDouble(),
              reason: q['reason'], cash: (q['cash'] as num).toDouble(), clientRef: q['ref']);
          if (proof != null) {
            if (q['photo'] != null) await api.attachProof(proof, 'photo', 'photo.jpg', base64Decode(q['photo']));
            if (q['signature'] != null) await api.attachProof(proof, 'signature', 'signature.png', base64Decode(q['signature']));
          }
          queue.removeAt(0);
        } on RefusedError catch (e) {
          // the server refused it for good (for example: too far from the customer): drop it and tell the driver
          queue.removeAt(0);
          lastRefusal = e.message;
        }
        await _saveQueue();
        notifyListeners();
      }
      online = true;
      lastSyncAt = DateTime.now();
    } catch (_) {
      // still offline or the server is down: keep everything, try again later
      online = false;
    }
    _flushing = false;
    notifyListeners();
  }

  // ---- today's team and routes & visits (manager)
  List<dynamic> teamRows = [];
  Map<String, List<dynamic>> routesByDay = {};

  Future<void> loadTeamToday() async {
    if (kDemo) { teamRows = demoTeamRows(); notifyListeners(); return; }
    try {
      teamRows = await api.teamToday();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> loadRoutesVisits(String day) async {
    if (kDemo) { routesByDay[day] = demoRoutes(); notifyListeners(); return; }
    try {
      routesByDay[day] = await api.routesVisits(day);
    } catch (_) {}
    notifyListeners();
  }

  int get doneCount => stops.where((s) => s.status == 'delivered' || s.status == 'failed').length;

  void loadSample() {
    stops = [
      Stop(1, lang == 'ar' ? 'سوبر ماركت النور' : 'Al-Nour Supermarket', lang == 'ar' ? 'مدينة نصر، القاهرة' : 'Nasr City, Cairo', 'DN-0231', const LatLng(30.0626, 31.3300), 4500, '10:45'),
      Stop(2, lang == 'ar' ? 'مخزن الأمل' : 'Al-Amal Store', lang == 'ar' ? 'مصر الجديدة، القاهرة' : 'Heliopolis, Cairo', 'DN-0232', const LatLng(30.0900, 31.3200), 2800, '11:20'),
      Stop(3, lang == 'ar' ? 'بقالة السلام' : 'Al-Salam Grocery', lang == 'ar' ? 'المعادي، القاهرة' : 'Maadi, Cairo', 'DN-0233', const LatLng(29.9600, 31.2500), 3200, '11:50'),
      Stop(4, lang == 'ar' ? 'ماركت الفجر' : 'Al-Fajr Market', lang == 'ar' ? 'الجيزة' : 'Giza', 'DN-0234', const LatLng(30.0100, 31.2100), 1900, '12:30'),
    ];
    notifyListeners();
  }

  void loadDrivers() {
    final r = Random(7);
    final names = lang == 'ar'
        ? ['أحمد', 'محمد', 'خالد', 'محمود', 'يوسف', 'عمر', 'حسن', 'إبراهيم']
        : ['Ahmed', 'Mohamed', 'Khaled', 'Mahmoud', 'Youssef', 'Omar', 'Hassan', 'Ibrahim'];
    drivers = [
      for (var i = 0; i < names.length; i++)
        Drv(names[i], LatLng(30.0 + r.nextDouble() * 0.12, 31.2 + r.nextDouble() * 0.2),
            i == 1 ? 'stopped' : (i == 2 ? 'offline' : 'moving'),
            (r.nextDouble() - 0.5) * 0.0012, (r.nextDouble() - 0.5) * 0.0012)
    ];
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 800), (_) {
      for (final d in drivers) {
        if (d.state == 'moving') d.pos = LatLng(d.pos.latitude + d.dx, d.pos.longitude + d.dy);
      }
      notifyListeners();
    });
  }

  Map<String, dynamic> kpi = {};
  List<dynamic> alertList = [];
  String mgrError = '';

  /// Real manager data from the ERPNext server, refreshed every 15 s.
  Future<void> loadManagerReal() async {
    Future<void> once() async {
      try {
        final pos = await api.livePositions();
        drivers = [
          for (final p in pos)
            Drv('${p['driver']}', LatLng((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble()), '${p['state']}', 0, 0)
        ];
        kpi = await api.kpis();
        alertList = await api.alerts();
        teamRows = await api.teamToday();
        mgrError = '';
      } catch (e) {
        mgrError = '$e';
      }
      notifyListeners();
    }
    _tick?.cancel();
    await once();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => once());
  }

  void stopTick() { _tick?.cancel(); }

  static List<Stop> stopsFromTrips(List<dynamic> trips) {
    final out = <Stop>[];
    for (final tr in trips) {
      for (final s in (tr['stops'] as List<dynamic>)) {
        out.add(Stop(out.length + 1, '${s['customer'] ?? ''}', '${s['address'] ?? ''}', '${s['delivery_note'] ?? ''}',
            LatLng((s['lat'] ?? 30.0).toDouble(), (s['lng'] ?? 31.2).toDouble()), 0, '${s['estimated_arrival'] ?? ''}'));
      }
    }
    return out;
  }

  /// Today's trips. Online: fresh from the server and cached on the phone. Offline: the last saved copy,
  /// so the driver still sees the route and can report stops (the reports queue until the signal is back).
  Future<void> loadReal() async {
    try {
      final trips = await api.myTrips();
      final p = await SharedPreferences.getInstance();
      await p.setString('trips_cache', jsonEncode(trips));
      online = true;
      tripsFromCache = false;
      this.trips = trips;
      stops = stopsFromTrips(trips);
      try {
        final rs = await api.receiptSettings();
        receiptCompany = '${rs['company'] ?? ''}';
        receiptLogo = '${rs['logo'] ?? ''}';
        await p.setString('receipt_company', receiptCompany);
        await p.setString('receipt_logo', receiptLogo);
      } catch (_) {}
    } catch (_) {
      final p = await SharedPreferences.getInstance();
      receiptCompany = p.getString('receipt_company') ?? receiptCompany;
      receiptLogo = p.getString('receipt_logo') ?? receiptLogo;
      final cached = p.getString('trips_cache');
      if (cached != null) {
        trips = jsonDecode(cached) as List<dynamic>;
        stops = stopsFromTrips(trips);
        tripsFromCache = true;
      }
      online = false;
    }
    notifyListeners();
  }

  Map<String, dynamic>? lastShift;
  String shiftError = '';

  /// Opens or closes the shift on the server (a Driver Shift record) and starts or stops tracking.
  /// If the server call fails the shift is NOT changed, so the app never shows a shift the server doesn't have.
  Future<void> toggleShift() async {
    shiftError = '';
    final opening = !shiftOn;
    if (!kDemo) {
      try {
        if (opening) {
          await api.shiftOpen();
          await tracker.start(null);
        } else {
          await tracker.stop();
          lastShift = await api.shiftEnd();
        }
      } catch (e) {
        shiftError = '$e';
        notifyListeners();
        return;
      }
    }
    shiftOn = opening;
    notifyListeners();
  }

  Future<void> setStatus(Stop s, String st, {String? reason, double cash = 0, double? lat, double? lng, List<int>? photo, List<int>? signature}) async {
    s.status = st;
    s.reason = reason;
    if (st == 'delivered') s.cashCollected = cash;
    if (st == 'delivered') collected += cash;
    notifyListeners();
    if (!kDemo && s.dn.isNotEmpty) {
      final m = {'arrived': 'Arrived', 'delivered': 'Delivered', 'failed': 'Failed'}[st]!;
      queue.add({
        'ref': '${DateTime.now().microsecondsSinceEpoch}-${s.dn}-$m', 'dn': s.dn, 'status': m, 'reason': reason, 'cash': cash,
        'lat': lat, 'lng': lng,
        'photo': photo == null ? null : base64Encode(photo), 'signature': signature == null ? null : base64Encode(signature),
      });
      await _saveQueue(); // saved first: nothing is lost if the app closes or the signal drops
      notifyListeners();
      await flushQueue();
    }
  }
}


/// Demo rows for the today's-team screen (demo build and unit tests): the same shape the server sends.
List<Map<String, dynamic>> demoTeamRows() {
  final ar = S.lang == 'ar';
  final names = ar ? ['أحمد', 'محمد', 'خالد', 'محمود', 'يوسف'] : ['Ahmed', 'Mohamed', 'Khaled', 'Mahmoud', 'Youssef'];
  final states = ['moving', 'moving', 'stopped', 'offline', 'no_signal'];
  final shifts = ['Open', 'Open', 'Open', 'Open', 'None'];
  final starts = ['08:30', '09:05', '08:45', '09:20', null];
  final planned = [5, 4, 4, 6, 3];
  final delivered = [3, 2, 1, 2, 0];
  final failed = [0, 1, 0, 0, 0];
  final cash = [12400, 8200, 3100, 5600, 0];
  return [
    for (var i = 0; i < names.length; i++)
      {
        'driver': 'DEMO-$i', 'driver_name': names[i], 'state': states[i],
        'last_seen': states[i] == 'no_signal' ? null : '2026-01-01 1$i:1$i:00',
        'shift': shifts[i] == 'None' ? null : 'SHIFT-DEMO-$i', 'shift_status': shifts[i],
        'shift_start': starts[i] == null ? null : '2026-01-01 ${starts[i]}:00',
        'planned': planned[i], 'delivered': delivered[i], 'failed': failed[i], 'arrived': 0, 'cash': cash[i],
      }
  ];
}

/// Demo routes for the routes & visits screen (demo build and unit tests): the same shape the server sends.
List<Map<String, dynamic>> demoRoutes() {
  final ar = S.lang == 'ar';
  List<Map<String, dynamic>> mk(String id, String name, double lat0, double lng0, List<List<dynamic>> visits, double km) {
    final pts = <Map<String, dynamic>>[
      for (var i = 0; i < 40; i++)
        {
          'recorded_at': '2026-01-01 ${8 + i ~/ 8}:${(i * 7) % 60 < 10 ? '0' : ''}${(i * 7) % 60}:00',
          'latitude': lat0 + 0.0022 * i + 0.004 * (i % 5 == 0 ? 1 : 0) - (i > 25 ? 0.003 * (i - 25) : 0),
          'longitude': lng0 + 0.0031 * i - (i > 18 ? 0.0028 * (i - 18) : 0),
          'speed_mps': 8.0,
        }
    ];
    return [
      {
        'driver': id, 'driver_name': name, 'points': pts, 'distance_km': km,
        'visits': [
          for (var i = 0; i < visits.length; i++)
            {
              'name': 'DP-DEMO-$id-$i', 'status': visits[i][0], 'creation': '2026-01-01 ${visits[i][1]}',
              'latitude': pts[(6 + i * 9).clamp(0, 39)]['latitude'], 'longitude': pts[(6 + i * 9).clamp(0, 39)]['longitude'],
              'delivery_note': 'DN-DEMO-$i', 'customer': 'C$i', 'customer_name': visits[i][2],
              'cash_collected': visits[i][3], 'failure_reason': visits[i][4],
            }
        ],
      }
    ];
  }
  final rows = <Map<String, dynamic>>[];
  rows.addAll(mk('DEMO-0', ar ? 'أحمد' : 'Ahmed', 30.020, 31.230, [
    ['Delivered', '09:40:12', ar ? 'سوبر ماركت النور' : 'Al-Nour Supermarket', 4500, null],
    ['Delivered', '11:05:44', ar ? 'مخزن الأمل' : 'Al-Amal Store', 2800, null],
    ['Failed', '12:15:03', ar ? 'بقالة السلام' : 'Al-Salam Grocery', 0, ar ? 'المحل مقفول' : 'Shop closed'],
    ['Delivered', '13:30:27', ar ? 'ماركت الفجر' : 'Al-Fajr Market', 1900, null],
  ], 46.8));
  rows.addAll(mk('DEMO-1', ar ? 'محمد' : 'Mohamed', 30.065, 31.300, [
    ['Delivered', '10:05:19', ar ? 'ماركت الزمالك' : 'Zamalek Market', 5200, null],
    ['Arrived', '12:50:41', ar ? 'بقالة روضة' : 'Rawda Grocery', 0, null],
  ], 38.2));
  return rows;
}


/// Nearest-neighbor order for a day's stops, starting from the driver's position
/// (or the first stop when no position is known). Pure and unit-tested.
List<Stop> orderStops(List<Stop> stops, LatLng? start) {
  final rest = List<Stop>.from(stops);
  final out = <Stop>[];
  var cur = start;
  while (rest.isNotEmpty) {
    var best = 0;
    if (cur != null) {
      var bestD = double.infinity;
      for (var i = 0; i < rest.length; i++) {
        final d = Distance().as(LengthUnit.Meter, cur, rest[i].pos);
        if (d < bestD) { bestD = d; best = i; }
      }
    }
    cur = rest[best].pos;
    out.add(rest.removeAt(best));
  }
  return out;
}

/// The day (yyyy-mm-dd) a trip belongs to, from its departure_time.
String tripDay(dynamic trip) => '${trip['departure_time'] ?? ''}'.split(' ').first;

/// Stops of the trips of one day, with their original order.
List<Stop> stopsForDay(List<dynamic> trips, String day) {
  final out = <Stop>[];
  for (final tr in trips) {
    if (tripDay(tr) != day) continue;
    for (final s in (tr['stops'] as List<dynamic>)) {
      out.add(Stop(out.length + 1, '${s['customer'] ?? ''}', '${s['address'] ?? ''}', '${s['delivery_note'] ?? ''}',
          LatLng((s['lat'] ?? 30.0).toDouble(), (s['lng'] ?? 31.2).toDouble()), 0, '${s['estimated_arrival'] ?? ''}'));
    }
  }
  return out;
}

final S = AppState();
