import 'package:flutter/material.dart';

Color hexColor(dynamic v, [Color fallback = Colors.black]) {
  if (v is! String) return fallback;
  var s = v.replaceAll('#', '').trim();
  if (s.length == 6) s = 'FF$s';
  final n = int.tryParse(s, radix: 16);
  return n == null ? fallback : Color(n);
}

DateTime? _date(dynamic v) => v is String ? DateTime.tryParse(v) : null;

/// Table theme — fully server-driven (colours + pattern + optional image).
class TableThemeDef {
  final String id;
  final String name;
  final int price; // coins; 0 = free
  final String? sku; // Myket product id for premium themes
  final Color felt1, felt2, rim, accent, glow;
  final String pattern; // velvet | carpet | wood | stars
  final String? imageUrl;
  final String? eventId;
  final int sort;

  const TableThemeDef({
    required this.id,
    required this.name,
    this.price = 0,
    this.sku,
    required this.felt1,
    required this.felt2,
    required this.rim,
    required this.accent,
    required this.glow,
    this.pattern = 'velvet',
    this.imageUrl,
    this.eventId,
    this.sort = 0,
  });

  factory TableThemeDef.fromJson(Map j) {
    final p = (j['params'] as Map?) ?? j;
    return TableThemeDef(
      id: j['id'] as String,
      name: (j['name_fa'] ?? j['name'] ?? j['id']) as String,
      price: (j['price'] as num?)?.toInt() ?? 0,
      sku: j['sku'] as String?,
      felt1: hexColor(p['felt1'], const Color(0xFF145A41)),
      felt2: hexColor(p['felt2'], const Color(0xFF062A1E)),
      rim: hexColor(p['rim'], const Color(0xFF3B2412)),
      accent: hexColor(p['accent'], const Color(0xFFD4AF37)),
      glow: hexColor(p['glow'], const Color(0xFFFFE6A8)),
      pattern: (p['pattern'] as String?) ?? 'velvet',
      imageUrl: j['image_url'] as String?,
      eventId: j['event_id'] as String?,
      sort: (j['sort'] as num?)?.toInt() ?? 0,
    );
  }
}

class CardBackDef {
  final String id;
  final String name;
  final int price;
  final String? sku;
  final Color c1, c2, accent;
  final String pattern; // arabesque | lattice | star | plain
  final String? imageUrl;
  final String? eventId;
  final int sort;
  const CardBackDef({
    required this.id,
    required this.name,
    this.price = 0,
    this.sku,
    required this.c1,
    required this.c2,
    required this.accent,
    this.pattern = 'arabesque',
    this.imageUrl,
    this.eventId,
    this.sort = 0,
  });
  factory CardBackDef.fromJson(Map j) {
    final p = (j['params'] as Map?) ?? j;
    return CardBackDef(
      id: j['id'] as String,
      name: (j['name_fa'] ?? j['name'] ?? j['id']) as String,
      price: (j['price'] as num?)?.toInt() ?? 0,
      sku: j['sku'] as String?,
      c1: hexColor(p['c1'], const Color(0xFF7A1424)),
      c2: hexColor(p['c2'], const Color(0xFF3A0710)),
      accent: hexColor(p['accent'], const Color(0xFFD4AF37)),
      pattern: (p['pattern'] as String?) ?? 'arabesque',
      imageUrl: j['image_url'] as String?,
      eventId: j['event_id'] as String?,
      sort: (j['sort'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Challenge types understood by the client:
/// win_game, win_rounds, kot, hakem_kot, trump_cuts, play_games, win_pro, win_as_hakem
class ChallengeDef {
  final String id;
  final String type;
  final int target;
  final int reward;
  final String title;
  final String? date; // YYYY-MM-DD; null → in the rotation pool
  const ChallengeDef({required this.id, required this.type, required this.target, required this.reward, required this.title, this.date});
  factory ChallengeDef.fromJson(Map j) => ChallengeDef(
        id: '${j['id']}',
        type: j['type'] as String,
        target: (j['target'] as num?)?.toInt() ?? 1,
        reward: (j['reward'] as num?)?.toInt() ?? 50,
        title: (j['title_fa'] ?? j['title'] ?? '') as String,
        date: j['date'] as String?,
      );
}

class EventDef {
  final String id;
  final String title;
  final String subtitle;
  final DateTime? starts;
  final DateTime? ends;
  final double coinMultiplier;
  final String? themeId;
  final String? backId;
  final Color color;
  final String? emoji;
  const EventDef({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.starts,
    this.ends,
    this.coinMultiplier = 1,
    this.themeId,
    this.backId,
    this.color = const Color(0xFFC62E3A),
    this.emoji,
  });
  bool activeAt(DateTime now) => (starts == null || !now.isBefore(starts!)) && (ends == null || now.isBefore(ends!));
  factory EventDef.fromJson(Map j) => EventDef(
        id: '${j['id']}',
        title: (j['title_fa'] ?? j['title'] ?? '') as String,
        subtitle: (j['subtitle_fa'] ?? j['subtitle'] ?? '') as String,
        starts: _date(j['starts_at']),
        ends: _date(j['ends_at']),
        coinMultiplier: (j['coin_multiplier'] as num?)?.toDouble() ?? 1,
        themeId: j['theme_id'] as String?,
        backId: j['back_id'] as String?,
        color: hexColor(j['color'], const Color(0xFFC62E3A)),
        emoji: j['emoji'] as String?,
      );
}

/// House (self-served) ad: banner shown between rounds or popup on home.
class HouseAd {
  final String id;
  final String kind; // banner | popup
  final String title;
  final String text;
  final String? imageUrl;
  final String? link;
  final String? cta;
  final DateTime? starts;
  final DateTime? ends;
  final int weight;
  final int maxPerDay;
  final Color color;
  const HouseAd({
    required this.id,
    required this.kind,
    required this.title,
    required this.text,
    this.imageUrl,
    this.link,
    this.cta,
    this.starts,
    this.ends,
    this.weight = 1,
    this.maxPerDay = 3,
    this.color = const Color(0xFF0E3B2C),
  });
  bool activeAt(DateTime now) => (starts == null || !now.isBefore(starts!)) && (ends == null || now.isBefore(ends!));
  factory HouseAd.fromJson(Map j) => HouseAd(
        id: '${j['id']}',
        kind: (j['kind'] as String?) ?? 'banner',
        title: (j['title'] as String?) ?? '',
        text: (j['text'] as String?) ?? '',
        imageUrl: j['image_url'] as String?,
        link: j['link'] as String?,
        cta: j['cta'] as String?,
        starts: _date(j['starts_at']),
        ends: _date(j['ends_at']),
        weight: (j['weight'] as num?)?.toInt() ?? 1,
        maxPerDay: (j['max_per_day'] as num?)?.toInt() ?? 3,
        color: hexColor(j['color'], const Color(0xFF0E3B2C)),
      );
}

class ProductDef {
  final String sku;
  final String title;
  final String kind; // coins | no_ads | theme | back
  final int amount; // coins amount
  final String? itemId; // theme/back id unlocked
  final String priceLabel;
  final bool consumable;
  const ProductDef({
    required this.sku,
    required this.title,
    required this.kind,
    this.amount = 0,
    this.itemId,
    this.priceLabel = '',
    this.consumable = false,
  });
  factory ProductDef.fromJson(Map j) => ProductDef(
        sku: j['sku'] as String,
        title: (j['title_fa'] ?? j['title'] ?? '') as String,
        kind: (j['kind'] as String?) ?? 'coins',
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        itemId: j['item_id'] as String?,
        priceLabel: (j['price_label'] as String?) ?? '',
        consumable: (j['consumable'] as bool?) ?? ((j['kind'] as String?) == 'coins'),
      );
}

class Announcement {
  final String id;
  final String text;
  final String? link;
  final Color color;
  const Announcement({required this.id, required this.text, this.link, this.color = const Color(0xFF9C7A1E)});
  static Announcement? fromJson(dynamic j) {
    if (j is! Map) return null;
    final t = j['text'] as String?;
    if (t == null || t.trim().isEmpty) return null;
    return Announcement(id: '${j['id'] ?? t.hashCode}', text: t, link: j['link'] as String?, color: hexColor(j['color'], const Color(0xFF9C7A1E)));
  }
}
