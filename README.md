# Masar (مسار)

**English** | [العربية](#العربية)

Driver and field-force tracking for ERPNext (v15 and v16). It has two parts:

- The repo root is the Frappe app (`fleet_track`), and bench installs it as `fleet_track`. It adds Driver Shift, Delivery Proof and Driver Location Log, a live map, and the reports below.
- `driver_app/` is the Flutter app. Drivers see their trips and report stops. Managers see a dashboard, a live map and the reports. Arabic and English, switchable in the app.

New on top of that:

- **Offline mode with sync**: the driver keeps working without a signal. Today's trips are cached on the phone, delivery reports and GPS points queue locally and are sent when the signal is back (an offline banner shows what is waiting). Retries never duplicate a delivery report.
- **Today's team**: a manager screen with every driver who has a trace today — shift state, live signal (moving / stopped / offline / no signal), planned stops, deliveries and collected cash.
- **Routes & visits**: a manager screen per driver per day — the driven route as a polyline on the map, the distance, and every visit with its time, customer, result and cash.

CI is in `.github/workflows` (install on ERPNext v15 and v16, APK build, desk screenshots, app screenshots).

## Reports

Plain ERPNext script reports. They open from the desk and from the manager app (Reports tab, "More reports").

| Report | What it shows |
|---|---|
| Customer Statement / Supplier Statement | Opening balance, every ledger entry, running balance, closing balance for one party |
| Customers and Suppliers | Every customer or supplier with billed, settled and balance |
| Monthly Revenue and Collection | Net sales vs collected per month |
| Overdue Debts | Unpaid past-due sales invoices with days late and buckets 1-30, 31-60, 61-90, 91+ |
| Item Cost Breakdown | Item cost by cost center, project and accounting dimension. Cost Basis: COGS (default) or Purchase Cost |
| Driver Shift Close | Cash per shift, driver, customer or day |
| Sales vs Collected | Sold, collected and outstanding per customer or invoice |
| Lease Liability Schedule | Lease liability, interest and right-of-use depreciation |

All amounts are in the company currency. Report names, labels and notes are translated to Arabic in `fleet_track/translations/ar.csv`.

## Install

```
bench get-app https://github.com/Sultan3095/masar
bench --site your.site install-app fleet_track
```

For the app: `cd driver_app && ./setup_platforms.sh && flutter pub get && flutter build apk --release`.

## Status

Tested in CI on a clean ERPNext v15 and v16 site (install, report logic, desk screenshots). The app is built and screenshotted in CI with sample data. A real-device check and COGS figures on real delivered stock are not done yet.

---

<a id="العربية"></a>

# مسار

[English](#masar-مسار) | **العربية**

نظام تتبّع السائقين والعمل الميداني لـ ERPNext (الإصدار 15 و16). يتكوّن من جزأين:

- جذر الريبو هو تطبيق Frappe باسم `fleet_track`، وbench بيسطّبه بالاسم `fleet_track`. يضيف وردية السائق وإثبات التسليم وسجل موقع السائق وخريطة حية والتقارير المذكورة أدناه.
- `driver_app/` هو تطبيق Flutter. السائق يرى رحلاته ويسجّل التسليمات، والمدير يرى لوحة المؤشرات والخريطة الحية والتقارير. التطبيق بالعربية والإنجليزية ويمكن التبديل بينهما.

جديد فوق ذلك:

- **وضع أوفلاين بمزامنة**: السائق يكمل شغل من غير شبكة. رحلات اليوم محفوظة على الموبايل، وتقارير التسليم ونقاط الـ GPS بتتخزن محليًا وتتبعت لما الشبكة ترجع (شريط الأوفلاين يوضح المستني). إعادة الإرسال لا تكرر تقرير التسليم أبدًا.
- **فريق النهاردة**: شاشة للمدير بكل سائق له أثر النهاردة — حالة الوردية، حالة الإشارة (يتحرك / واقف / أوفلاين / مفيش إشارة)، التوقفات المخططة، التسليمات والكاش المحصّل.
- **المسارات والزيارات**: شاشة للمدير لكل سائق في اليوم — المسار كخط على الخريطة، المسافة، وكل زيارة بوقتها وعميلها ونتيجتها وتحصيلها.

اختبارات CI موجودة في `.github/workflows` (تثبيت على ERPNext 15 و16، بناء APK، لقطات شاشة المكتب، لقطات شاشة التطبيق).

## التقارير

تقارير ERPNext عادية (Script Report). تُفتح من المكتب ومن تطبيق المدير (تبويب التقارير، "تقارير تفصيلية").

| التقرير | ما يعرضه |
|---|---|
| كشف حساب عميل / كشف حساب مورد | رصيد أول المدة وكل القيود والرصيد الجاري والرصيد الختامي لطرف واحد |
| العملاء والموردين | كل عميل أو مورد مع المفوتر والمسوّى والرصيد |
| الإيراد والتحصيل الشهري | صافي المبيعات مقابل المحصّل لكل شهر |
| الديون المتأخرة | فواتير البيع غير المدفوعة المتأخرة مع أيام التأخير والفئات 1-30 و31-60 و61-90 و91+ |
| تكلفة الأصناف | تكلفة الصنف حسب مركز التكلفة والمشروع والبُعد المحاسبي. أساس التكلفة: تكلفة البضاعة المباعة (الافتراضي) أو سعر الشراء |
| إقفال وردية السائق | النقد لكل وردية أو سائق أو عميل أو يوم |
| المبيعات مقابل التحصيل | المبيعات والمحصّل والمتبقي لكل عميل أو فاتورة |
| جدول التزام الإيجار | التزام الإيجار والفائدة وإهلاك أصل حق الاستخدام |

كل المبالغ بعملة الشركة. أسماء التقارير والعناوين والملاحظات مترجمة للعربية في الملف `fleet_track/translations/ar.csv`.

## التثبيت

```
bench get-app https://github.com/Sultan3095/masar
bench --site your.site install-app fleet_track
```

للتطبيق: `cd driver_app && ./setup_platforms.sh && flutter pub get && flutter build apk --release`.

## الحالة

جُرّب في CI على موقع ERPNext نظيف بالإصدارين 15 و16 (التثبيت ومنطق التقارير ولقطات المكتب). التطبيق يُبنى ويُصوَّر في CI ببيانات تجريبية. لم تتم بعد تجربة على جهاز حقيقي ولا أرقام تكلفة البضاعة المباعة على مخزون مُسلَّم فعلياً.
