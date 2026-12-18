"""Single source of truth for the default server-driven content.

Generates:
  docs/config.json                    (backup config served by GitHub Pages)
  remote/config.json                  (same file, kept for reference)
  lib/backend/default_content.dart    (built-in defaults used offline / first launch)
Run: python3 tools/gen_default_content.py
"""
import json, os

ROOT = os.path.join(os.path.dirname(__file__), '..')
APK_URL = 'https://github.com/DevolopHaDi/hokm/releases/download/v1.0.0/hokm-1.0.0-universal.apk'

content = {
    "version": 1,
    "config": {
        "min_version_code": 1,
        "latest_version_code": 1,
        "force_update_message": "نسخهٔ جدید حکم منتشر شده؛ برای ادامهٔ بازی لطفاً به‌روزرسانی کنید.",
        "update_message": "نسخهٔ تازه با تم‌ها و انیمیشن‌های جدید آماده است!",
        "apk_url": APK_URL,
        "store_url": "https://myket.ir/app/ir.hokm.game",
        "ad_provider": "house",
        "ad_interval_rounds": 3,
        "rewarded_coins": 60,
        "daily_login_rewards": [30, 40, 50, 70, 90, 120, 200],
        "coins_win_game": 120,
        "coins_lose_game": 25,
        "coins_win_round": 10,
        "coins_kot": 50,
        "xp_win_game": 60,
        "xp_lose_game": 20,
        "xp_round": 8,
        "features": {
            "leaderboard": True,
            "shop": True,
            "daily_challenge": True,
            "rewarded_ads": True,
            "house_ads": True,
            "interstitial_ads": True,
            "iap": True,
            "pass_and_play": True,
            "events": True
        },
        "bot_tuning": {
            "easy": {"mistake_rate": 0.45, "min_delay": 0.7, "max_delay": 1.2},
            "medium": {"mistake_rate": 0.12, "min_delay": 0.6, "max_delay": 1.1},
            "pro": {"mistake_rate": 0.0, "min_delay": 0.6, "max_delay": 1.2}
        },
        "announcement": {
            "id": "welcome-1",
            "text": "به حکم خوش آمدید! هر روز سکهٔ رایگان و چالش تازه منتظر شماست.",
            "color": "#9C7A1E"
        }
    },
    "themes": [
        {"id": "emerald", "name_fa": "مخمل زمرد", "price": 0, "sort": 0,
         "params": {"felt1": "#1B6B4C", "felt2": "#05261B", "rim": "#3A2311", "accent": "#D4AF37", "glow": "#FFE6A8", "pattern": "velvet"}},
        {"id": "carpet", "name_fa": "فرش کاشان", "price": 600, "sort": 1,
         "params": {"felt1": "#8E1F2B", "felt2": "#3B0810", "rim": "#2A160B", "accent": "#E8C670", "glow": "#FFD9A0", "pattern": "carpet"}},
        {"id": "turquoise", "name_fa": "فیروزهٔ نیشابور", "price": 900, "sort": 2,
         "params": {"felt1": "#1A8C8C", "felt2": "#06393D", "rim": "#30200F", "accent": "#F3D27A", "glow": "#C9FFF6", "pattern": "stars"}},
        {"id": "night", "name_fa": "شب کویر", "price": 1200, "sort": 3,
         "params": {"felt1": "#22306B", "felt2": "#070B24", "rim": "#1D1408", "accent": "#E5C46B", "glow": "#B8C6FF", "pattern": "stars"}},
        {"id": "walnut", "name_fa": "چوب گردو", "price": 0, "sku": "theme_walnut", "sort": 4,
         "params": {"felt1": "#7A4E2A", "felt2": "#2B160A", "rim": "#170B04", "accent": "#E9C87A", "glow": "#FFD9A8", "pattern": "wood"}},
        {"id": "yalda", "name_fa": "شب یلدا", "price": 400, "sort": 5, "event_id": "yalda",
         "params": {"felt1": "#A3162E", "felt2": "#3D0612", "rim": "#2B0C07", "accent": "#F2C14E", "glow": "#FFB3A0", "pattern": "carpet"}}
    ],
    "card_backs": [
        {"id": "royal", "name_fa": "سلطنتی", "price": 0, "sort": 0,
         "params": {"c1": "#8B1A2B", "c2": "#3A0710", "accent": "#D4AF37", "pattern": "arabesque"}},
        {"id": "emerald", "name_fa": "زمردی", "price": 300, "sort": 1,
         "params": {"c1": "#13684B", "c2": "#04241A", "accent": "#E8C670", "pattern": "lattice"}},
        {"id": "lapis", "name_fa": "لاجورد", "price": 500, "sort": 2,
         "params": {"c1": "#1F3C99", "c2": "#0A1440", "accent": "#F1D27F", "pattern": "star"}},
        {"id": "onyx", "name_fa": "شبق طلایی", "price": 0, "sku": "back_onyx", "sort": 3,
         "params": {"c1": "#2A2A2A", "c2": "#050505", "accent": "#F5D46E", "pattern": "arabesque"}},
        {"id": "pomegranate", "name_fa": "انار یلدا", "price": 350, "sort": 4, "event_id": "yalda",
         "params": {"c1": "#B3122E", "c2": "#4A0613", "accent": "#FFD27A", "pattern": "star"}}
    ],
    "challenges": [
        {"id": "c_win1", "type": "win_game", "target": 1, "reward": 80, "title_fa": "یک بازی را ببر"},
        {"id": "c_kot", "type": "kot", "target": 1, "reward": 150, "title_fa": "یک کُت بزن"},
        {"id": "c_rounds5", "type": "win_rounds", "target": 5, "reward": 90, "title_fa": "۵ دور را ببر"},
        {"id": "c_cuts6", "type": "trump_cuts", "target": 6, "reward": 70, "title_fa": "۶ بار با حکم ببُر"},
        {"id": "c_play3", "type": "play_games", "target": 3, "reward": 90, "title_fa": "۳ بازی کامل انجام بده"},
        {"id": "c_pro", "type": "win_pro", "target": 1, "reward": 200, "title_fa": "یک بازی را در سطح حرفه‌ای ببر"},
        {"id": "c_hakem3", "type": "win_as_hakem", "target": 3, "reward": 100, "title_fa": "۳ دور را وقتی حاکمی ببر"}
    ],
    "events": [
        {"id": "yalda", "title_fa": "جشن شب یلدا 🍉", "subtitle_fa": "سکهٔ دوبرابر + تم و پشت کارت ویژهٔ یلدا",
         "starts_at": "2026-12-15T00:00:00+03:30", "ends_at": "2026-12-25T00:00:00+03:30",
         "coin_multiplier": 2, "theme_id": "yalda", "back_id": "pomegranate", "color": "#A3162E", "emoji": "🍉"},
        {"id": "nowruz", "title_fa": "نوروز مبارک 🌱", "subtitle_fa": "عیدی روزانه دوبرابر",
         "starts_at": "2027-03-18T00:00:00+03:30", "ends_at": "2027-04-03T00:00:00+03:30",
         "coin_multiplier": 2, "color": "#2E8B57", "emoji": "🌱"}
    ],
    "ads": [
        {"id": "house_rate", "kind": "banner", "title": "حکم را دوست دارید؟",
         "text": "با ثبت امتیاز ۵ ستاره در مایکت از ما حمایت کنید.", "link": "https://myket.ir/app/ir.hokm.game",
         "cta": "امتیاز می‌دهم", "weight": 2, "max_per_day": 2, "color": "#0E3B2C"},
        {"id": "house_noads", "kind": "banner", "title": "بدون تبلیغ بازی کن!",
         "text": "بستهٔ «بدون تبلیغ» را از فروشگاه بازی تهیه کنید.", "link": "hokm://shop",
         "cta": "فروشگاه", "weight": 1, "max_per_day": 2, "color": "#3A0710"},
        {"id": "house_yalda_popup", "kind": "popup", "title": "یلدا مبارک 🍉",
         "text": "تا پایان هفته سکه‌ها دوبرابر است. تم «شب یلدا» را از فروشگاه ببینید!", "link": "hokm://shop",
         "cta": "دیدن تم", "starts_at": "2026-12-15T00:00:00+03:30", "ends_at": "2026-12-25T00:00:00+03:30",
         "weight": 1, "max_per_day": 1, "color": "#A3162E"}
    ],
    "products": [
        {"sku": "no_ads", "title_fa": "بستهٔ بدون تبلیغ", "kind": "no_ads", "price_label": "۴۹٬۰۰۰ تومان", "consumable": False},
        {"sku": "coins_1000", "title_fa": "۱۰۰۰ سکه", "kind": "coins", "amount": 1000, "price_label": "۱۹٬۰۰۰ تومان", "consumable": True},
        {"sku": "coins_5000", "title_fa": "۵۰۰۰ سکه", "kind": "coins", "amount": 5000, "price_label": "۶۹٬۰۰۰ تومان", "consumable": True},
        {"sku": "theme_walnut", "title_fa": "تم ویژهٔ چوب گردو", "kind": "theme", "item_id": "walnut", "price_label": "۲۹٬۰۰۰ تومان", "consumable": False},
        {"sku": "back_onyx", "title_fa": "پشت کارت شبق طلایی", "kind": "back", "item_id": "onyx", "price_label": "۲۵٬۰۰۰ تومان", "consumable": False}
    ]
}

js = json.dumps(content, ensure_ascii=False, indent=2)
for p in ['docs/config.json', 'remote/config.json']:
    full = os.path.join(ROOT, p)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    open(full, 'w', encoding='utf-8').write(js + '\n')

dart = ("// GENERATED by tools/gen_default_content.py — do not edit by hand.\n"
        "// Built-in defaults used on first launch and when offline.\n"
        "const String kDefaultContentJson = r'''\n" + json.dumps(content, ensure_ascii=False) + "\n''';\n")
open(os.path.join(ROOT, 'lib/backend/default_content.dart'), 'w', encoding='utf-8').write(dart)
print('ok')
