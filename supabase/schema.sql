-- =============================================================================
--  حکم — Supabase schema (free plan).  Run once in: Dashboard → SQL Editor → New query → Run
--  Safe to re-run: tables use IF NOT EXISTS and seeds use ON CONFLICT.
--  Names here match lib/backend/supabase_service.dart and lib/backend/remote_models.dart.
-- =============================================================================

-- ---------- Admins (who may edit content from admin/index.html) ----------
create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- ---------- Remote config: one row per key, value is JSON ----------
create table if not exists public.app_config (
  key text primary key,
  value jsonb not null,
  note text,
  updated_at timestamptz not null default now()
);

-- ---------- Table themes & card backs ----------
create table if not exists public.cosmetics (
  id text not null,
  kind text not null check (kind in ('table', 'back')),
  name_fa text not null,
  price int not null default 0,          -- coin price (0 = free, unless sku is set)
  sku text,                              -- Myket IAP sku when sold for money
  sort int not null default 0,
  event_id text,                         -- only shown while that event is active
  image_url text,
  params jsonb not null default '{}'::jsonb,  -- colours / pattern
  active boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (kind, id)                 -- a table theme and a card back may share an id
);

-- ---------- Daily challenges ----------
-- date = null → part of the rotation pool; date = 'YYYY-MM-DD' → forced for that day.
-- type: win_game, win_rounds, kot, hakem_kot, trump_cuts, play_games, win_pro, win_as_hakem
create table if not exists public.daily_challenges (
  id text primary key,
  type text not null,
  target int not null default 1,
  reward int not null default 50,
  title_fa text not null,
  date date,
  active boolean not null default true,
  updated_at timestamptz not null default now()
);

-- ---------- Seasonal events (Yalda, Nowruz, ...) ----------
create table if not exists public.events (
  id text primary key,
  title_fa text not null,
  subtitle_fa text,
  starts_at timestamptz,
  ends_at timestamptz,
  coin_multiplier numeric not null default 1,
  theme_id text,
  back_id text,
  color text,
  emoji text,
  image_url text,
  active boolean not null default true,
  updated_at timestamptz not null default now()
);

-- ---------- Self-served (house) ads: banner / popup ----------
create table if not exists public.house_ads (
  id text primary key,
  kind text not null default 'banner' check (kind in ('banner', 'popup', 'interstitial')),
  title text not null,
  text text,
  link text,
  cta text,
  image_url text,
  color text,
  weight int not null default 1,
  max_per_day int not null default 2,
  starts_at timestamptz,
  ends_at timestamptz,
  active boolean not null default true,
  updated_at timestamptz not null default now()
);

-- ---------- In-app products (Myket IAP) ----------
create table if not exists public.products (
  sku text primary key,
  title_fa text not null,
  kind text not null check (kind in ('no_ads', 'coins', 'theme', 'back')),
  amount int,
  item_id text,
  price_label text,
  consumable boolean not null default false,
  sort int not null default 0,
  active boolean not null default true,
  updated_at timestamptz not null default now()
);

-- ---------- Weekly leaderboard (one row per device per week) ----------
create table if not exists public.leaderboard (
  device_id text not null,
  week_start text not null,              -- 'YYYY-MM-DD' of the Saturday that starts the week
  nickname text not null default 'بازیکن',
  score int not null default 0,
  wins int not null default 0,
  kots int not null default 0,
  updated_at timestamptz not null default now(),
  primary key (device_id, week_start)
);
create index if not exists leaderboard_week_score on public.leaderboard (week_start, score desc);

-- ---------- House-ad analytics ----------
create table if not exists public.ad_events (
  id bigint generated always as identity primary key,
  ad_id text not null,
  event text not null check (event in ('impression', 'click', 'close')),
  device_id text,
  created_at timestamptz not null default now()
);

-- =============================================================================
--  Row Level Security
--  Players (anon key): read active content, read leaderboard, insert ad_events.
--  Leaderboard writes go ONLY through submit_score() (validated, rate-limited).
--  Admins (signed-in users listed in public.admins): full write on content.
-- =============================================================================
alter table public.admins enable row level security;
alter table public.app_config enable row level security;
alter table public.cosmetics enable row level security;
alter table public.daily_challenges enable row level security;
alter table public.events enable row level security;
alter table public.house_ads enable row level security;
alter table public.products enable row level security;
alter table public.leaderboard enable row level security;
alter table public.ad_events enable row level security;

do $$
declare t text;
begin
  foreach t in array array['app_config','cosmetics','daily_challenges','events','house_ads','products'] loop
    execute format('drop policy if exists "public read" on public.%I', t);
    execute format('drop policy if exists "admin write" on public.%I', t);
    execute format('create policy "public read" on public.%I for select using (true)', t);
    execute format('create policy "admin write" on public.%I for all to authenticated using (public.is_admin()) with check (public.is_admin())', t);
  end loop;
end $$;

drop policy if exists "public read" on public.leaderboard;
create policy "public read" on public.leaderboard for select using (true);
drop policy if exists "admin write" on public.leaderboard;
create policy "admin write" on public.leaderboard for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "anyone insert" on public.ad_events;
create policy "anyone insert" on public.ad_events for insert with check (char_length(ad_id) < 80);
drop policy if exists "admin read" on public.ad_events;
create policy "admin read" on public.ad_events for select to authenticated using (public.is_admin());

drop policy if exists "admin read self" on public.admins;
create policy "admin read self" on public.admins for select to authenticated using (user_id = auth.uid());

-- =============================================================================
--  submit_score: adds points to this device's row for the current week.
--  Called by the app: rpc('submit_score', {p_device, p_nickname, p_points, p_wins, p_kots})
--  Simple anti-abuse: caps per call and per week, at most one call per 20 seconds.
-- =============================================================================
create or replace function public.submit_score(
  p_device text, p_nickname text, p_points int, p_wins int default 0, p_kots int default 0
) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_week text;
  v_dow int;
  v_last timestamptz;
  v_nick text;
begin
  if p_device is null or char_length(p_device) < 8 or char_length(p_device) > 64 then
    raise exception 'bad device';
  end if;
  -- week starts on Saturday (Asia/Tehran), same as the app's weekKey()
  v_dow := extract(dow from (now() at time zone 'Asia/Tehran'))::int;  -- 0=Sun..6=Sat
  v_week := to_char((now() at time zone 'Asia/Tehran')::date - ((v_dow + 1) % 7), 'YYYY-MM-DD');
  v_nick := left(coalesce(nullif(trim(p_nickname), ''), 'بازیکن'), 20);

  select updated_at into v_last from leaderboard where device_id = p_device and week_start = v_week;
  if v_last is not null and v_last > now() - interval '20 seconds' then
    return; -- too frequent, ignore silently
  end if;

  insert into leaderboard as l (device_id, week_start, nickname, score, wins, kots, updated_at)
  values (p_device, v_week, v_nick,
          greatest(0, least(coalesce(p_points, 0), 50)),
          greatest(0, least(coalesce(p_wins, 0), 1)),
          greatest(0, least(coalesce(p_kots, 0), 7)), now())
  on conflict (device_id, week_start) do update set
    nickname = excluded.nickname,
    score = least(l.score + excluded.score, 100000),
    wins = l.wins + excluded.wins,
    kots = l.kots + excluded.kots,
    updated_at = now();
end $$;

revoke all on function public.submit_score(text, text, int, int, int) from public;
grant execute on function public.submit_score(text, text, int, int, int) to anon, authenticated;

-- =============================================================================
--  Seed data (same as docs/config.json — the offline/backup copy)
-- =============================================================================
insert into public.app_config (key, value) values
  ('min_version_code', '1'),
  ('latest_version_code', '1'),
  ('force_update_message', '"نسخهٔ جدید حکم منتشر شده؛ برای ادامهٔ بازی لطفاً به‌روزرسانی کنید."'),
  ('update_message', '"نسخهٔ تازه با تم‌ها و انیمیشن‌های جدید آماده است!"'),
  ('apk_url', '"https://github.com/DevolopHaDi/hokm/releases/download/v1.0.0/hokm-1.0.0-universal.apk"'),
  ('store_url', '"https://myket.ir/app/ir.hokm.game"'),
  ('ad_provider', '"house"'),
  ('ad_interval_rounds', '3'),
  ('rewarded_coins', '60'),
  ('daily_login_rewards', '[30,40,50,70,90,120,200]'),
  ('coins_win_game', '120'),
  ('coins_lose_game', '25'),
  ('coins_win_round', '10'),
  ('coins_kot', '50'),
  ('xp_win_game', '60'),
  ('xp_lose_game', '20'),
  ('xp_round', '8'),
  ('features', '{"leaderboard":true,"shop":true,"daily_challenge":true,"rewarded_ads":true,"house_ads":true,"interstitial_ads":true,"iap":true,"pass_and_play":true,"events":true}'),
  ('bot_tuning', '{"easy":{"mistake_rate":0.45,"min_delay":0.7,"max_delay":1.2},"medium":{"mistake_rate":0.12,"min_delay":0.6,"max_delay":1.1},"pro":{"mistake_rate":0.0,"min_delay":0.6,"max_delay":1.2}}'),
  ('announcement', '{"id":"welcome-1","text":"به حکم خوش آمدید! هر روز سکهٔ رایگان و چالش تازه منتظر شماست.","color":"#9C7A1E"}')
on conflict (key) do nothing;

insert into public.cosmetics (id, kind, name_fa, price, sku, sort, event_id, params) values
  ('emerald',   'table', 'مخمل زمرد',        0,    null,           0, null,    '{"felt1":"#1B6B4C","felt2":"#05261B","rim":"#3A2311","accent":"#D4AF37","glow":"#FFE6A8","pattern":"velvet"}'),
  ('carpet',    'table', 'فرش کاشان',        600,  null,           1, null,    '{"felt1":"#8E1F2B","felt2":"#3B0810","rim":"#2A160B","accent":"#E8C670","glow":"#FFD9A0","pattern":"carpet"}'),
  ('turquoise', 'table', 'فیروزهٔ نیشابور',  900,  null,           2, null,    '{"felt1":"#1A8C8C","felt2":"#06393D","rim":"#30200F","accent":"#F3D27A","glow":"#C9FFF6","pattern":"stars"}'),
  ('night',     'table', 'شب کویر',          1200, null,           3, null,    '{"felt1":"#22306B","felt2":"#070B24","rim":"#1D1408","accent":"#E5C46B","glow":"#B8C6FF","pattern":"stars"}'),
  ('walnut',    'table', 'چوب گردو',         0,    'theme_walnut', 4, null,    '{"felt1":"#7A4E2A","felt2":"#2B160A","rim":"#170B04","accent":"#E9C87A","glow":"#FFD9A8","pattern":"wood"}'),
  ('yalda',     'table', 'شب یلدا',          400,  null,           5, 'yalda', '{"felt1":"#A3162E","felt2":"#3D0612","rim":"#2B0C07","accent":"#F2C14E","glow":"#FFB3A0","pattern":"carpet"}'),
  ('royal',       'back', 'سلطنتی',     0,   null,        0, null,    '{"c1":"#8B1A2B","c2":"#3A0710","accent":"#D4AF37","pattern":"arabesque"}'),
  ('emerald',     'back', 'زمردی',      300, null,        1, null,    '{"c1":"#13684B","c2":"#04241A","accent":"#E8C670","pattern":"lattice"}'),
  ('lapis',       'back', 'لاجورد',     500, null,        2, null,    '{"c1":"#1F3C99","c2":"#0A1440","accent":"#F1D27F","pattern":"star"}'),
  ('onyx',        'back', 'شبق طلایی',  0,   'back_onyx', 3, null,    '{"c1":"#2A2A2A","c2":"#050505","accent":"#F5D46E","pattern":"arabesque"}'),
  ('pomegranate', 'back', 'انار یلدا',  350, null,        4, 'yalda', '{"c1":"#B3122E","c2":"#4A0613","accent":"#FFD27A","pattern":"star"}')
on conflict (kind, id) do nothing;

insert into public.daily_challenges (id, type, target, reward, title_fa) values
  ('c_win1',    'win_game',     1, 80,  'یک بازی را ببر'),
  ('c_kot',     'kot',          1, 150, 'یک کُت بزن'),
  ('c_rounds5', 'win_rounds',   5, 90,  '۵ دور را ببر'),
  ('c_cuts6',   'trump_cuts',   6, 70,  '۶ بار با حکم ببُر'),
  ('c_play3',   'play_games',   3, 90,  '۳ بازی کامل انجام بده'),
  ('c_pro',     'win_pro',      1, 200, 'یک بازی را در سطح حرفه‌ای ببر'),
  ('c_hakem3',  'win_as_hakem', 3, 100, '۳ دور را وقتی حاکمی ببر')
on conflict (id) do nothing;

insert into public.daily_challenges (id, type, target, reward, title_fa, date) values
  ('c_yalda_kot', 'kot', 1, 300, 'چالش ویژهٔ شب یلدا: یک کُت بزن 🍉', '2026-12-21')
on conflict (id) do nothing;

insert into public.events (id, title_fa, subtitle_fa, starts_at, ends_at, coin_multiplier, theme_id, back_id, color, emoji) values
  ('yalda',  'جشن شب یلدا 🍉', 'سکهٔ دوبرابر + تم و پشت کارت ویژهٔ یلدا', '2026-12-15T00:00:00+03:30', '2026-12-25T00:00:00+03:30', 2, 'yalda', 'pomegranate', '#A3162E', '🍉'),
  ('nowruz', 'نوروز مبارک 🌱',  'عیدی روزانه دوبرابر',                       '2027-03-18T00:00:00+03:30', '2027-04-03T00:00:00+03:30', 2, null,    null,          '#2E8B57', '🌱')
on conflict (id) do nothing;

insert into public.house_ads (id, kind, title, text, link, cta, weight, max_per_day, color, starts_at, ends_at) values
  ('house_rate',  'banner', 'حکم را دوست دارید؟', 'با ثبت امتیاز ۵ ستاره در مایکت از ما حمایت کنید.', 'https://myket.ir/app/ir.hokm.game', 'امتیاز می‌دهم', 2, 2, '#0E3B2C', null, null),
  ('house_noads', 'banner', 'بدون تبلیغ بازی کن!', 'بستهٔ «بدون تبلیغ» را از فروشگاه بازی تهیه کنید.', 'hokm://shop', 'فروشگاه', 1, 2, '#3A0710', null, null),
  ('house_yalda_popup', 'popup', 'یلدا مبارک 🍉', 'تا پایان هفته سکه‌ها دوبرابر است. تم «شب یلدا» را از فروشگاه ببینید!', 'hokm://shop', 'دیدن تم', 1, 1, '#A3162E', '2026-12-15T00:00:00+03:30', '2026-12-25T00:00:00+03:30')
on conflict (id) do nothing;

insert into public.products (sku, title_fa, kind, amount, item_id, price_label, consumable, sort) values
  ('no_ads',       'بستهٔ بدون تبلیغ',     'no_ads', null, null,     '۴۹٬۰۰۰ تومان', false, 0),
  ('coins_1000',   '۱۰۰۰ سکه',              'coins',  1000, null,     '۱۹٬۰۰۰ تومان', true,  1),
  ('coins_5000',   '۵۰۰۰ سکه',              'coins',  5000, null,     '۶۹٬۰۰۰ تومان', true,  2),
  ('theme_walnut', 'تم ویژهٔ چوب گردو',     'theme',  null, 'walnut', '۲۹٬۰۰۰ تومان', false, 3),
  ('back_onyx',    'پشت کارت شبق طلایی',    'back',   null, 'onyx',   '۲۵٬۰۰۰ تومان', false, 4)
on conflict (sku) do nothing;

-- =============================================================================
--  Make yourself admin (after creating your user in Authentication → Users):
--    insert into public.admins (user_id, email)
--    select id, email from auth.users where email = 'YOUR-EMAIL@example.com';
-- =============================================================================
