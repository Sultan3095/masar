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
    shiftOn = false; stops = []; userName = ''; isDriver = isManager = canReports = false;
    notifyListeners();
  }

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
        final proof = await api.reportStop(q['dn'], q['status'],
            lat: (q['lat'] as num?)?.toDouble(), lng: (q['lng'] as num?)?.toDouble(),
            reason: q['reason'], cash: (q['cash'] as num).toDouble(), clientRef: q['ref']);
        if (proof != null) {
          if (q['photo'] != null) await api.attachProof(proof, 'photo', 'photo.jpg', base64Decode(q['photo']));
          if (q['signature'] != null) await api.attachProof(proof, 'signature', 'signature.png', base64Decode(q['signature']));
        }
        queue.removeAt(0);
        await _saveQueue();
        notifyListeners();
      }
    } catch (_) {
      // still offline or the server is down: keep everything, try again later
    }
    _flushing = false;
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

  Future<void> loadReal() async {
    try {
      final trips = await api.myTrips();
      final out = <Stop>[];
      for (final tr in trips) {
        for (final s in (tr['stops'] as List<dynamic>)) {
          out.add(Stop(out.length + 1, '${s['customer'] ?? ''}', '${s['address'] ?? ''}', '${s['delivery_note'] ?? ''}',
              LatLng((s['lat'] ?? 30.0).toDouble(), (s['lng'] ?? 31.2).toDouble()), 0, '${s['estimated_arrival'] ?? ''}'));
        }
      }
      stops = out;
    } catch (_) {}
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

final S = AppState();
