# ♠ حکم — راهنمای کامل راه‌اندازی (فارسی)

بازی ورق «حکم» با Flutter برای اندروید (مایکت). بازی با بات‌ها **کاملاً آفلاین** کار می‌کند؛ سرور (Supabase رایگان) فقط برای تنظیمات از راه دور، چالش‌ها، تم‌ها، تبلیغات اختصاصی و جدول امتیازات است.

> ⚠️ **مهم‌ترین نکته:** فایل‌های `android/app/release.jks` و `android/key.properties` را **همین حالا** در دو جای امن (مثلاً فلش + گوگل‌درایو/ایمیل شخصی) پشتیبان بگیرید. بدون این دو فایل **هرگز** نمی‌توانید نسخهٔ جدید همین اپ را در مایکت منتشر کنید. این دو فایل عمداً در گیت‌هاب نیستند (`.gitignore`).

---

## فهرست
1. ساختار پروژه
2. ساخت پروژهٔ رایگان Supabase و اجرای اسکیما
3. وارد کردن کلیدها در `lib/backend/backend_config.dart`
4. پنل مدیریت وب
5. کانفیگ پشتیبان روی GitHub Pages
6. Shorebird (اصلاح فوری کد بدون آپدیت)
7. تبلیغات تپسل
8. پرداخت درون‌برنامه‌ای و اعلان مایکت
9. ساخت APK در Android Studio یا Cursor
10. GitHub Actions
11. انتشار نسخهٔ جدید

---

## ۱) ساختار پروژه

| مسیر | توضیح |
|---|---|
| `lib/engine/` | موتور قوانین حکم + هوش مصنوعی (بدون وابستگی به UI؛ قابل استفاده برای نسخهٔ آنلاین) |
| `test/engine_test.dart` | ۲۲ تست واحد موتور و بات‌ها (`flutter test`) |
| `lib/ui/` , `lib/game/` | میز، انیمیشن‌ها، منوها |
| `lib/backend/` | Supabase، کانفیگ پشتیبان، محتوای پیش‌فرض آفلاین |
| `lib/monetization/` | تبلیغات (اختصاصی/تپسل)، پرداخت مایکت، اعلان |
| `supabase/schema.sql` | جدول‌ها، امنیت (RLS)، تابع ثبت امتیاز، دادهٔ اولیه (شامل یلدا) |
| `admin/index.html` | پنل مدیریت (فایل استاتیک؛ روی GitHub Pages هم در `docs/admin/` هست) |
| `docs/config.json` | کانفیگ پشتیبان که از GitHub Pages سرو می‌شود |
| `tools/` | اسکریپت‌های ساخت صدا، آیکون و محتوای پیش‌فرض |

---

## ۲) ساخت پروژهٔ رایگان Supabase

1. به <https://supabase.com> بروید و با GitHub یا ایمیل ثبت‌نام کنید (پلن **Free**؛ کارت بانکی لازم نیست).
   > اگر سایت از ایران باز نشد، از یک اینترنت دیگر فقط برای ساخت حساب استفاده کنید؛ خود بازی بدون Supabase هم کامل کار می‌کند و اگر Supabase در دسترس نباشد کانفیگ را از GitHub Pages می‌خواند.
2. **New project** → یک نام (مثلاً `hokm`)، یک رمز دیتابیس قوی (جایی یادداشت کنید) و نزدیک‌ترین Region (مثلاً Frankfurt).
3. بعد از ساخته‌شدن پروژه: منوی چپ → **SQL Editor** → **New query** → کل محتوای فایل `supabase/schema.sql` را کپی و **Run** کنید. باید پیام `Success` ببینید.
4. **Table Editor** را باز کنید؛ جدول‌های `app_config, cosmetics, daily_challenges, events, house_ads, products, leaderboard, ad_events, admins` باید ساخته شده و پر باشند.
5. ساخت کاربر مدیر: **Authentication → Users → Add user → Create new user** (ایمیل و رمز خودتان، تیک Auto Confirm را بزنید).
6. دوباره در **SQL Editor** این را اجرا کنید (ایمیل را عوض کنید):
   ```sql
   insert into public.admins (user_id, email)
   select id, email from auth.users where email = 'YOUR-EMAIL@example.com';
   ```
7. **Project Settings → API**: مقدار `Project URL` و کلید `anon public` را کپی کنید (کلید `service_role` را **هرگز** در اپ یا گیت‌هاب نگذارید).

> پروژه‌های رایگان Supabase اگر یک هفته هیچ درخواستی نگیرند «Pause» می‌شوند؛ با یک کلیک Restore برمی‌گردند. در این مدت بازی از کش و GitHub Pages کار می‌کند.

---

## ۳) وارد کردن کلیدها

فایل `lib/backend/backend_config.dart` را باز کنید — **همهٔ** آدرس‌ها و کلیدها فقط در همین فایل است:

```dart
const String kSupabaseUrl = 'https://abcd1234.supabase.co';     // Project URL
const String kSupabaseAnonKey = 'eyJhbGciOi...';                  // anon public key
const String kBackupConfigUrl = 'https://devolophadi.github.io/hokm/config.json';
const String kTapsellAppKey = '...';          // بخش ۷
const String kMyketRsaKey = '...';            // بخش ۸
```

تا وقتی مقدار `YOUR-...` باقی بماند، اپ Supabase را صدا نمی‌زند و فقط از کانفیگ پشتیبان و محتوای داخلی استفاده می‌کند.

---

## ۴) پنل مدیریت وب

- آنلاین: <https://devolophadi.github.io/hokm/admin/> (یا فایل `admin/index.html` را مستقیم در مرورگر باز کنید).
- بار اول `Supabase URL` و `anon key` را وارد کنید (در همان مرورگر ذخیره می‌شود) و با ایمیل/رمز مدیر وارد شوید.
- امکانات: ویرایش Remote Config (آپدیت اجباری، فاصلهٔ تبلیغ، سختی بات‌ها، روشن/خاموش قابلیت‌ها، بنر اعلان)، چالش‌های روزانه، تم‌ها و پشت کارت، تبلیغات اختصاصی (بنر/پاپ‌آپ با زمان‌بندی)، رویدادها (یلدا، نوروز)، محصولات مایکت، مشاهده/حذف رکوردهای جدول امتیاز هفتگی، آمار نمایش و کلیک تبلیغات.
- امنیت: فقط کاربرانی که در جدول `admins` هستند می‌توانند چیزی را تغییر دهند (RLS). کلید anon عمومی است و مشکلی ندارد.

**آپدیت اجباری:** `min_version_code` را از `1` به عدد بالاتر ببرید؛ کاربران نسخه‌های قدیمی‌تر پیام `force_update_message` و دکمهٔ دانلود (`apk_url` / `store_url`) را می‌بینند.

---

## ۵) کانفیگ پشتیبان روی GitHub Pages

اپ به این ترتیب محتوا را می‌خواند: Supabase ← `kBackupConfigUrl` (GitHub Pages) ← `kRemoteConfigUrl` (raw.githubusercontent) ← آخرین کش ← محتوای داخلی اپ.

1. مخزن: <https://github.com/DevolopHaDi/hokm> → **Settings → Pages** → Source: `Deploy from a branch`، Branch: `main`، پوشه: `/docs` (از قبل فعال شده).
2. فایل `docs/config.json` را (مستقیم در سایت گیت‌هاب با آیکون ✏️) ویرایش و Commit کنید؛ ظرف چند دقیقه روی <https://devolophadi.github.io/hokm/config.json> اعمال می‌شود.
3. ساختار این فایل دقیقاً همان ساختار جدول‌های Supabase است. اگر محتوای پیش‌فرض داخل اپ را هم عوض کردید: `python3 tools/gen_default_content.py`.
4. اگر روزی Supabase را عوض کردید یا آدرس سرور تغییر کرد، کافی است `kBackupConfigUrl` در نسخهٔ بعدی به آدرس جدید اشاره کند.

---

## ۶) Shorebird (اصلاح فوری کد Dart بدون انتشار دوباره)

1. نصب (لینوکس/مک): `curl --proto '=https' --tlsv1.2 https://raw.githubusercontent.com/shorebirdtech/install/main/install.sh -sSf | bash` — ویندوز: دستور PowerShell سایت <https://docs.shorebird.dev>.
2. `shorebird login` (حساب رایگان) → داخل پوشهٔ پروژه: `shorebird init` (مقدار `app_id` در `shorebird.yaml` خودکار پر می‌شود).
3. انتشار نسخه: `shorebird release android --artifact apk` → همان APK/AAB را در مایکت بگذارید.
4. اصلاح فوری: کد Dart را درست کنید و `shorebird patch android` بزنید؛ کاربران در اجرای بعدی پچ را می‌گیرند.
   > پچ فقط کد Dart را عوض می‌کند (نه کد اندروید/پلاگین جدید). پلن رایگان Shorebird محدودیت تعداد نصب ماهانه دارد.

---

## ۷) تبلیغات تپسل (Tapsell Plus)

1. در <https://tapsell.ir> ثبت‌نام کنید → اپلیکیشن جدید (پکیج `ir.hokm.game`) → کلید اپ و دو «تبلیغ‌گاه»: **میان‌صفحه‌ای (Interstitial)** و **جایزه‌دار (Rewarded)** بسازید.
2. `pubspec.yaml` → زیر `dependencies` اضافه کنید: `tapsell_plus: ^2.2.0` و `flutter pub get`.
3. `android/build.gradle.kts` → در `allprojects { repositories { ... } }` اضافه کنید: `maven("https://jitpack.io")`.
4. کلیدها را در `backend_config.dart` بگذارید (`kTapsellAppKey`, `kTapsellInterstitialZone`, `kTapsellRewardedZone`).
5. در `lib/monetization/tapsell_ad_service.dart` خطوط کامنت‌شده را از کامنت خارج کنید.
6. در پنل مدیریت `ad_provider` را `"tapsell"` کنید. (هر وقت خواستید بدون آپدیت به `"house"` برگردید.)
- میان‌صفحه‌ای **فقط بین دورها** نمایش داده می‌شود (هرگز وسط دست) و فاصله‌اش با `ad_interval_rounds` تنظیم می‌شود. خریداران «بستهٔ بدون تبلیغ» هیچ میان‌صفحه‌ای نمی‌بینند.

---

## ۸) مایکت: پرداخت درون‌برنامه‌ای و اعلان

**ثبت‌نام توسعه‌دهنده:** <https://developer.myket.ir> (ثبت‌نام رایگان، احراز هویت با کارت ملی).

**پرداخت درون‌برنامه‌ای (IAP):**
1. اپ را در پنل بسازید (پکیج `ir.hokm.game`) و یک APK امضاشده آپلود کنید.
2. بخش «پرداخت درون‌برنامه‌ای» → کلید **RSA** را کپی و در `kMyketRsaKey` بگذارید.
3. محصولات را با همین SKUها تعریف کنید: `no_ads` (غیرمصرفی)، `coins_1000` و `coins_5000` (مصرفی)، `theme_walnut` و `back_onyx` (غیرمصرفی). قیمت‌ها را در پنل مایکت تعیین کنید؛ برچسب قیمت داخل بازی از جدول `products` می‌آید.
4. افزونهٔ `myket_iap` از قبل در پروژه است و مجوزها/placeholderهای مانیفست تنظیم شده‌اند.

**اعلان (Push) بدون FCM:**
- ساده‌ترین: در پنل مایکت بخش «ارسال اعلان» برای کاربران اپ پیام بفرستید.
- داخل اپ: بنر `announcement` و پاپ‌آپ‌های `house_ads` (زمان‌بندی‌شده از پنل) هنگام باز شدن اپ نمایش داده می‌شوند.
- برای Push واقعی رایگان ایرانی: پوشه (pushe.co) یا نجوا — اسکلت آن در `lib/monetization/push_service.dart` (`PushePushService`) آماده است.

---

## ۹) ساخت APK در Android Studio یا Cursor

پیش‌نیازها: Flutter پایدار (۳.۳۵ یا جدیدتر)، Android Studio (یا فقط Android SDK + JDK 17)، و در Cursor/VS Code افزونه‌های Flutter و Dart.

```bash
git clone https://github.com/DevolopHaDi/hokm.git
cd hokm
flutter pub get
flutter test                 # ۲۲ تست موتور باید پاس شوند
flutter run                  # اجرا روی گوشی/شبیه‌ساز
```

**امضای نسخهٔ انتشار:** فایل‌های پشتیبان `release.jks` را در `android/app/` و `key.properties` را در `android/` بگذارید. محتوای `key.properties`:
```
storePassword=...
keyPassword=...
keyAlias=hokm
storeFile=release.jks
```
(اگر کلید ندارید و اپ هنوز منتشر نشده، با این دستور بسازید و **پشتیبان بگیرید**:
`keytool -genkey -v -keystore android/app/release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias hokm`)

```bash
flutter build apk --release --split-per-abi   # APKهای جدا برای هر پردازنده (کم‌حجم‌تر)
flutter build apk --release                   # یک APK همگانی (universal)
flutter build appbundle --release             # AAB در صورت نیاز
```
خروجی‌ها: `build/app/outputs/flutter-apk/`. برای مایکت فایل universal یا arm64/armeabi جدا را آپلود کنید.

- **Android Studio:** File → Open → پوشهٔ `hokm` → Build → Flutter → Build APK.
- **Cursor:** پوشه را باز کنید، ترمینال داخلی را باز کرده و دستورهای بالا را بزنید.
- قبل از هر انتشار: `version: 1.0.0+1` در `pubspec.yaml` و `kAppVersionCode` در `backend_config.dart` را با هم یکی بالا ببرید.

---

## ۱۰) GitHub Actions

فایل `.github/workflows/build.yml` با هر Push تست‌ها را اجرا و یک APK می‌سازد (بخش Actions → آخرین اجرا → Artifacts).
برای اینکه APK امضاشده بسازد، در **Settings → Secrets and variables → Actions** این‌ها را اضافه کنید:
- `KEYSTORE_BASE64` ← خروجی `base64 -w0 android/app/release.jks`
- `KEY_PROPERTIES` ← کل متن فایل `key.properties`

بدون این Secretها APK با کلید دیباگ ساخته می‌شود (فقط برای تست، نه انتشار).

---

## ۱۱) انتشار نسخهٔ جدید (چک‌لیست)

1. شمارهٔ نسخه را بالا ببرید (pubspec + `kAppVersionCode`).
2. `flutter test` و `flutter build apk --release`.
3. آپلود در مایکت + (اختیاری) GitHub Release.
4. در پنل مدیریت `latest_version_code` و در صورت لزوم `apk_url` را به‌روز کنید؛ برای اجبار `min_version_code` را بالا ببرید.

**لینک‌ها:** مخزن <https://github.com/DevolopHaDi/hokm> · کانفیگ پشتیبان <https://devolophadi.github.io/hokm/config.json> · پنل <https://devolophadi.github.io/hokm/admin/>

**دانلود نسخهٔ ۱٫۰٫۰ (امضاشده):** <https://github.com/DevolopHaDi/hokm/releases/tag/v1.0.0> — مستقیم: <https://github.com/DevolopHaDi/hokm/releases/download/v1.0.0/hokm-1.0.0-universal.apk> · صفحهٔ معرفی: <https://devolophadi.github.io/hokm/>

> دربارهٔ `dependency_overrides` در `pubspec.yaml`: نسخهٔ قدیمی‌تر (بدون JNI) افزونه‌های `path_provider_android` و `shared_preferences_android` قفل شده تا ساخت به CMake/NDK نیاز نداشته باشد. اگر روی سیستم خودتان NDK کامل دارید می‌توانید این بخش را حذف کنید.
