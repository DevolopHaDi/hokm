import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/remote_content.dart';
import '../backend/remote_models.dart';
import '../core/persian.dart';
import 'storage.dart';

class Achievement {
  final String id;
  final String title;
  final String desc;
  final int reward;
  final String icon;
  const Achievement(this.id, this.title, this.desc, this.reward, this.icon);
}

const achievements = <Achievement>[
  Achievement('first_win', 'اولین پیروزی', 'اولین بازی را ببر', 100, '🏆'),
  Achievement('first_kot', 'کُت‌زن', 'اولین کُت را بزن', 150, '💥'),
  Achievement('hakem_kot', 'حاکم‌کُت', 'تیم حاکم حریف را کُت کن', 300, '👑'),
  Achievement('streak_3', 'سه‌تایی', '۳ بازی پشت سر هم ببر', 200, '🔥'),
  Achievement('wins_10', 'کارکشته', '۱۰ بازی ببر', 250, '⭐'),
  Achievement('wins_50', 'استاد حکم', '۵۰ بازی ببر', 800, '🌟'),
  Achievement('pro_win', 'حریف حرفه‌ای‌ها', 'یک بازی در سطح حرفه‌ای ببر', 300, '🧠'),
  Achievement('cuts_50', 'رعد و برق', '۵۰ بار با حکم ببُر', 250, '⚡'),
  Achievement('level_10', 'سطح ۱۰', 'به سطح ۱۰ برس', 500, '🎖️'),
  Achievement('collector', 'کلکسیونر', '۳ تم یا پشت کارت بخر', 200, '🎨'),
];

class Stats {
  int games = 0, wins = 0, losses = 0;
  int roundsWon = 0, roundsLost = 0;
  int kots = 0, kotted = 0, hakemKots = 0;
  int trumpCuts = 0;
  int curStreak = 0, bestStreak = 0;
  int bestScoreDiff = 0;

  Map<String, dynamic> toJson() => {
        'g': games,
        'w': wins,
        'l': losses,
        'rw': roundsWon,
        'rl': roundsLost,
        'k': kots,
        'kd': kotted,
        'hk': hakemKots,
        'tc': trumpCuts,
        'cs': curStreak,
        'bs': bestStreak,
        'bd': bestScoreDiff,
      };
  static Stats fromJson(Map? j) {
    final s = Stats();
    if (j == null) return s;
    int g(String k) => (j[k] as num?)?.toInt() ?? 0;
    s
      ..games = g('g')
      ..wins = g('w')
      ..losses = g('l')
      ..roundsWon = g('rw')
      ..roundsLost = g('rl')
      ..kots = g('k')
      ..kotted = g('kd')
      ..hakemKots = g('hk')
      ..trumpCuts = g('tc')
      ..curStreak = g('cs')
      ..bestStreak = g('bs')
      ..bestScoreDiff = g('bd');
    return s;
  }
}

class Profile {
  final int coins;
  final int xp;
  final Stats stats;
  final Set<String> ownedThemes;
  final Set<String> ownedBacks;
  final bool noAds;
  final Map<String, String> unlocked; // achievement id -> date
  final String lastLoginDay;
  final int loginStreak;
  final String challengeDay;
  final String challengeId;
  final int challengeProgress;
  final bool challengeClaimed;
  final String weekKeyStr;
  final int weekScore;
  final int roundsSinceAd;
  final Map<String, int> adViews; // "adId|day" -> count

  const Profile({
    this.coins = 300,
    this.xp = 0,
    required this.stats,
    this.ownedThemes = const {'emerald'},
    this.ownedBacks = const {'royal'},
    this.noAds = false,
    this.unlocked = const {},
    this.lastLoginDay = '',
    this.loginStreak = 0,
    this.challengeDay = '',
    this.challengeId = '',
    this.challengeProgress = 0,
    this.challengeClaimed = false,
    this.weekKeyStr = '',
    this.weekScore = 0,
    this.roundsSinceAd = 0,
    this.adViews = const {},
  });

  static int xpForLevel(int level) => 100 * level + 25 * level * (level - 1); // cumulative to reach level+1
  int get level {
    var l = 1;
    while (xp >= xpForLevel(l)) {
      l++;
    }
    return l;
  }

  double get levelProgress {
    final l = level;
    final prev = l == 1 ? 0 : xpForLevel(l - 1);
    final next = xpForLevel(l);
    return ((xp - prev) / (next - prev)).clamp(0, 1).toDouble();
  }

  Profile copyWith({
    int? coins,
    int? xp,
    Stats? stats,
    Set<String>? ownedThemes,
    Set<String>? ownedBacks,
    bool? noAds,
    Map<String, String>? unlocked,
    String? lastLoginDay,
    int? loginStreak,
    String? challengeDay,
    String? challengeId,
    int? challengeProgress,
    bool? challengeClaimed,
    String? weekKeyStr,
    int? weekScore,
    int? roundsSinceAd,
    Map<String, int>? adViews,
  }) =>
      Profile(
        coins: coins ?? this.coins,
        xp: xp ?? this.xp,
        stats: stats ?? this.stats,
        ownedThemes: ownedThemes ?? this.ownedThemes,
        ownedBacks: ownedBacks ?? this.ownedBacks,
        noAds: noAds ?? this.noAds,
        unlocked: unlocked ?? this.unlocked,
        lastLoginDay: lastLoginDay ?? this.lastLoginDay,
        loginStreak: loginStreak ?? this.loginStreak,
        challengeDay: challengeDay ?? this.challengeDay,
        challengeId: challengeId ?? this.challengeId,
        challengeProgress: challengeProgress ?? this.challengeProgress,
        challengeClaimed: challengeClaimed ?? this.challengeClaimed,
        weekKeyStr: weekKeyStr ?? this.weekKeyStr,
        weekScore: weekScore ?? this.weekScore,
        roundsSinceAd: roundsSinceAd ?? this.roundsSinceAd,
        adViews: adViews ?? this.adViews,
      );

  Map<String, dynamic> toJson() => {
        'coins': coins,
        'xp': xp,
        'stats': stats.toJson(),
        'themes': ownedThemes.toList(),
        'backs': ownedBacks.toList(),
        'noAds': noAds,
        'ach': unlocked,
        'login': lastLoginDay,
        'streak': loginStreak,
        'chDay': challengeDay,
        'chId': challengeId,
        'chProg': challengeProgress,
        'chClaim': challengeClaimed,
        'week': weekKeyStr,
        'weekScore': weekScore,
        'rsa': roundsSinceAd,
        'adv': adViews,
      };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        coins: (j['coins'] as num?)?.toInt() ?? 300,
        xp: (j['xp'] as num?)?.toInt() ?? 0,
        stats: Stats.fromJson(j['stats'] as Map?),
        ownedThemes: {...((j['themes'] as List?) ?? ['emerald']).cast<String>(), 'emerald'},
        ownedBacks: {...((j['backs'] as List?) ?? ['royal']).cast<String>(), 'royal'},
        noAds: j['noAds'] as bool? ?? false,
        unlocked: ((j['ach'] as Map?) ?? {}).map((k, v) => MapEntry('$k', '$v')),
        lastLoginDay: j['login'] as String? ?? '',
        loginStreak: (j['streak'] as num?)?.toInt() ?? 0,
        challengeDay: j['chDay'] as String? ?? '',
        challengeId: j['chId'] as String? ?? '',
        challengeProgress: (j['chProg'] as num?)?.toInt() ?? 0,
        challengeClaimed: j['chClaim'] as bool? ?? false,
        weekKeyStr: j['week'] as String? ?? '',
        weekScore: (j['weekScore'] as num?)?.toInt() ?? 0,
        roundsSinceAd: (j['rsa'] as num?)?.toInt() ?? 0,
        adViews: ((j['adv'] as Map?) ?? {}).map((k, v) => MapEntry('$k', (v as num).toInt())),
      );
}

/// What happened in one finished round (for stats/challenges).
class RoundReport {
  final bool won;
  final bool kot;
  final bool kotted;
  final bool hakemKot; // we kot-ed the opponents' hakem team
  final bool wasHakem; // our team was hakem
  final int trumpCuts; // human trump cuts this round
  const RoundReport({required this.won, required this.kot, required this.kotted, required this.hakemKot, required this.wasHakem, required this.trumpCuts});
}

class GameReport {
  final bool won;
  final bool vsPro;
  final int ourScore;
  final int theirScore;
  final int kots;
  const GameReport({required this.won, required this.vsPro, required this.ourScore, required this.theirScore, required this.kots});
}

/// Rewards granted (for UI celebration).
class Reward {
  final int coins;
  final int xp;
  final List<Achievement> newAchievements;
  final bool levelUp;
  final bool challengeDone;
  const Reward({this.coins = 0, this.xp = 0, this.newAchievements = const [], this.levelUp = false, this.challengeDone = false});
}

class ProfileNotifier extends Notifier<Profile> {
  @override
  Profile build() {
    final m = Storage.readMap(StoreKeys.profile);
    return m == null ? Profile(stats: Stats()) : Profile.fromJson(m);
  }

  RemoteContent get _remote => ref.read(remoteProvider);

  void _save(Profile p) {
    state = p;
    Storage.writeMap(StoreKeys.profile, p.toJson());
  }

  void addCoins(int n) => _save(state.copyWith(coins: state.coins + n));

  bool spend(int n) {
    if (state.coins < n) return false;
    _save(state.copyWith(coins: state.coins - n));
    return true;
  }

  void own({String? theme, String? back}) {
    _save(state.copyWith(
      ownedThemes: theme == null ? null : {...state.ownedThemes, theme},
      ownedBacks: back == null ? null : {...state.ownedBacks, back},
    ));
    _checkAchievements();
  }

  void setNoAds() => _save(state.copyWith(noAds: true));

  // ---------------------------------------------------------- daily login
  /// Returns the coins granted today (null if already claimed).
  int? claimDailyLogin() {
    final today = dayKey(DateTime.now());
    if (state.lastLoginDay == today) return null;
    final yesterday = dayKey(DateTime.now().subtract(const Duration(days: 1)));
    final streak = state.lastLoginDay == yesterday ? state.loginStreak + 1 : 1;
    final rewards = _remote.dailyLoginRewards;
    final base = rewards[(streak - 1) % rewards.length];
    final coins = (base * _remote.coinMultiplier).round();
    _save(state.copyWith(lastLoginDay: today, loginStreak: streak, coins: state.coins + coins));
    return coins;
  }

  bool get canClaimDaily => state.lastLoginDay != dayKey(DateTime.now());

  // ---------------------------------------------------------- challenge
  ChallengeDef? todayChallenge() {
    final today = dayKey(DateTime.now());
    final c = _remote.challengeFor(today);
    if (c == null) return null;
    if (state.challengeDay != today || state.challengeId != c.id) {
      // new day → reset progress (deferred write to avoid build-time state changes)
      Future.microtask(() => _save(state.copyWith(challengeDay: today, challengeId: c.id, challengeProgress: 0, challengeClaimed: false)));
    }
    return c;
  }

  int challengeProgressFor(ChallengeDef c) {
    final today = dayKey(DateTime.now());
    if (state.challengeDay != today || state.challengeId != c.id) return 0;
    return state.challengeProgress;
  }

  bool _bumpChallenge(String type, int amount) {
    if (!_remote.feature('daily_challenge')) return false;
    final today = dayKey(DateTime.now());
    final c = _remote.challengeFor(today);
    if (c == null || c.type != type || amount <= 0) return false;
    var p = state;
    if (p.challengeDay != today || p.challengeId != c.id) {
      p = p.copyWith(challengeDay: today, challengeId: c.id, challengeProgress: 0, challengeClaimed: false);
    }
    if (p.challengeClaimed) return false;
    final before = p.challengeProgress;
    final after = (before + amount).clamp(0, c.target);
    p = p.copyWith(challengeProgress: after);
    var done = false;
    if (after >= c.target && before < c.target) {
      p = p.copyWith(challengeClaimed: true, coins: p.coins + (c.reward * _remote.coinMultiplier).round());
      done = true;
    }
    _save(p);
    return done;
  }

  // ---------------------------------------------------------- reports
  Reward onRoundEnd(RoundReport r) {
    final s = Stats.fromJson(state.stats.toJson());
    if (r.won) {
      s.roundsWon++;
    } else {
      s.roundsLost++;
    }
    if (r.kot) s.kots++;
    if (r.kotted) s.kotted++;
    if (r.hakemKot) s.hakemKots++;
    s.trumpCuts += r.trumpCuts;
    final mult = _remote.coinMultiplier;
    var coins = 0;
    if (r.won) coins += _remote.cfg('coins_win_round', 10);
    if (r.kot) coins += _remote.cfg('coins_kot', 50);
    coins = (coins * mult).round();
    final xp = r.won ? _remote.cfg('xp_round', 8) : 2;
    final lvl = state.level;
    _save(state.copyWith(stats: s, coins: state.coins + coins, roundsSinceAd: state.roundsSinceAd + 1, xp: state.xp + xp));
    var done = false;
    if (r.won) done |= _bumpChallenge('win_rounds', 1);
    if (r.kot) done |= _bumpChallenge('kot', 1);
    if (r.hakemKot) done |= _bumpChallenge('hakem_kot', 1);
    if (r.won && r.wasHakem) done |= _bumpChallenge('win_as_hakem', 1);
    done |= _bumpChallenge('trump_cuts', r.trumpCuts);
    final ach = _checkAchievements();
    return Reward(coins: coins, xp: xp, newAchievements: ach, levelUp: state.level > lvl, challengeDone: done);
  }

  Reward onGameEnd(GameReport g) {
    final s = Stats.fromJson(state.stats.toJson());
    s.games++;
    if (g.won) {
      s.wins++;
      s.curStreak++;
      if (s.curStreak > s.bestStreak) s.bestStreak = s.curStreak;
      final diff = g.ourScore - g.theirScore;
      if (diff > s.bestScoreDiff) s.bestScoreDiff = diff;
    } else {
      s.losses++;
      s.curStreak = 0;
    }
    final mult = _remote.coinMultiplier;
    final coins = ((g.won ? _remote.cfg('coins_win_game', 120) : _remote.cfg('coins_lose_game', 25)) * mult).round();
    final xp = g.won ? _remote.cfg('xp_win_game', 60) : _remote.cfg('xp_lose_game', 20);
    final lvl = state.level;
    // weekly leaderboard points: win 10 + 3/kot, lose 2
    final wk = weekKey(DateTime.now());
    final pts = g.won ? 10 + g.kots * 3 : 2;
    final weekScore = (state.weekKeyStr == wk ? state.weekScore : 0) + pts;
    _save(state.copyWith(stats: s, coins: state.coins + coins, xp: state.xp + xp, weekKeyStr: wk, weekScore: weekScore));
    var done = _bumpChallenge('play_games', 1);
    if (g.won) done |= _bumpChallenge('win_game', 1);
    if (g.won && g.vsPro) done |= _bumpChallenge('win_pro', 1);
    final ach = _checkAchievements(vsProWin: g.won && g.vsPro);
    return Reward(coins: coins, xp: xp, newAchievements: ach, levelUp: state.level > lvl, challengeDone: done);
  }

  int lastWeekPoints(GameReport g) => g.won ? 10 + g.kots * 3 : 2;

  List<Achievement> _checkAchievements({bool vsProWin = false}) {
    final s = state.stats;
    final have = Map<String, String>.from(state.unlocked);
    final out = <Achievement>[];
    void check(String id, bool cond) {
      if (cond && !have.containsKey(id)) {
        have[id] = dayKey(DateTime.now());
        out.add(achievements.firstWhere((a) => a.id == id));
      }
    }

    check('first_win', s.wins >= 1);
    check('first_kot', s.kots >= 1);
    check('hakem_kot', s.hakemKots >= 1);
    check('streak_3', s.bestStreak >= 3);
    check('wins_10', s.wins >= 10);
    check('wins_50', s.wins >= 50);
    check('pro_win', vsProWin || have.containsKey('pro_win'));
    check('cuts_50', s.trumpCuts >= 50);
    check('level_10', state.level >= 10);
    check('collector', state.ownedThemes.length + state.ownedBacks.length >= 5);
    if (out.isNotEmpty) {
      final bonus = out.fold<int>(0, (a, b) => a + b.reward);
      _save(state.copyWith(unlocked: have, coins: state.coins + bonus));
    }
    return out;
  }

  // ---------------------------------------------------------- ads bookkeeping
  void resetAdCounter() => _save(state.copyWith(roundsSinceAd: 0));

  void countAdView(String adId) {
    final k = '$adId|${dayKey(DateTime.now())}';
    final m = Map<String, int>.from(state.adViews)..removeWhere((key, _) => !key.endsWith(dayKey(DateTime.now())));
    m[k] = (m[k] ?? 0) + 1;
    _save(state.copyWith(adViews: m));
  }

  int adViewsToday(String adId) => state.adViews['$adId|${dayKey(DateTime.now())}'] ?? 0;
}

final profileProvider = NotifierProvider<ProfileNotifier, Profile>(ProfileNotifier.new);
