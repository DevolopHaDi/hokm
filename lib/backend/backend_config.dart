/// ============================================================================
///  همهٔ آدرس‌ها و کلیدهای سرور فقط در همین فایل است.
///  All server addresses/keys live ONLY in this file.
/// ============================================================================
library;

/// GitHub account that hosts the backup config (GitHub Pages) and releases.
const String kGithubOwner = 'DevolopHaDi';
const String kGithubRepo = 'hokm';

/// Supabase project URL & anon (public) key: Supabase dashboard → Project Settings → API.
/// Leave the placeholders as-is to run fully offline / backup-only.
const String kSupabaseUrl = 'https://YOUR-PROJECT-REF.supabase.co';
const String kSupabaseAnonKey = 'YOUR-SUPABASE-ANON-KEY';

/// Backup config (static JSON on GitHub Pages) used when Supabase is unreachable.
const String kBackupConfigUrl = 'https://devolophadi.github.io/hokm/config.json';

/// Secondary backup: the same file served raw from the repository.
const String kRemoteConfigUrl = 'https://raw.githubusercontent.com/$kGithubOwner/$kGithubRepo/main/docs/config.json';

/// Network timeout for every remote call (the game never waits on it).
const Duration kRemoteTimeout = Duration(seconds: 6);

bool get kSupabaseConfigured =>
    !kSupabaseUrl.contains('YOUR-PROJECT-REF') && !kSupabaseAnonKey.startsWith('YOUR-');

/// App version code — keep in sync with `version: x.y.z+CODE` in pubspec.yaml.
const int kAppVersionCode = 1;
const String kAppVersionName = '1.0.0';

/// Ad network keys (Tapsell / Adad). Fill when you integrate the SDK.
const String kTapsellAppKey = 'YOUR-TAPSELL-APP-KEY';
const String kTapsellInterstitialZone = 'YOUR-INTERSTITIAL-ZONE-ID';
const String kTapsellRewardedZone = 'YOUR-REWARDED-ZONE-ID';

/// Myket in-app billing RSA key (Myket developer panel → your app → In-app billing).
const String kMyketRsaKey = 'YOUR-MYKET-RSA-PUBLIC-KEY';

/// Myket page of the app (for update / rate links).
const String kMyketAppUrl = 'myket://details?id=ir.hokm.game';
const String kMyketWebUrl = 'https://myket.ir/app/ir.hokm.game';
