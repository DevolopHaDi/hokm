import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/cards.dart';
import '../../engine/engine.dart';
import '../../engine/game_state.dart';
import '../../game/table_view.dart';
import '../widgets/animated_card.dart';

/// Geometry of the table for a given screen size (landscape).
class TableLayout {
  final Size size;
  late final double w = size.width, h = size.height;
  static const topBar = 54.0;
  late final double handH = (h * 0.36).clamp(92.0, 178.0);
  late final double handW = handH * 0.7;
  late final Offset center = Offset(w / 2, topBar + (h - topBar) * 0.43);
  late final double avatar = (h * 0.15).clamp(48.0, 72.0);

  TableLayout(this.size);

  Size get cardSize => Size(handW, handH);
  static const trickScale = 0.74;
  static const deckScale = 0.58;
  static const botScale = 0.36;

  /// Avatar centre for screen position (0 bottom, 1 right, 2 top, 3 left).
  Offset avatarPos(int p) => switch (p) {
        0 => Offset(w - avatar * 0.9 - 18, h - avatar * 0.95 - 22),
        1 => Offset(w - avatar * 0.9 - 14, center.dy - 10),
        2 => Offset(w / 2, topBar + avatar * 0.55 + 14),
        _ => Offset(avatar * 0.9 + 14, center.dy - 10),
      };

  /// Unit vector from the centre toward the player.
  Offset dir(int p) => const [Offset(0, 1), Offset(1, 0), Offset(0, -1), Offset(-1, 0)][p];

  Offset trickPos(int p) {
    final tw = handW * trickScale, th = handH * trickScale;
    return switch (p) {
      0 => center + Offset(0, th * 0.43),
      1 => center + Offset(tw * 0.98, -th * 0.04),
      2 => center + Offset(0, -th * 0.43),
      _ => center + Offset(-tw * 0.98, -th * 0.04),
    };
  }

  Offset drawSpot(int p, int k) {
    final a = avatarPos(p);
    final base = Offset.lerp(a, center, p == 0 ? 0.62 : 0.5)!;
    return base + Offset(k * 13.0, -k * 3.0);
  }

  /// Mini fan of a bot's (or hidden) hand next to its avatar.
  CardPose botHandPose(int p, int index, int n) {
    final a = avatarPos(p);
    final toCenter = (center - a);
    final d = toCenter / toCenter.distance;
    final anchor = p == 2 ? a + Offset(avatar * 1.25, 4) : a + d * (avatar * 1.05) + Offset(0, avatar * 0.2);
    final t = n <= 1 ? 0.0 : index / (n - 1) - 0.5;
    final spread = math.min(0.9, 0.09 * n);
    final baseAngle = switch (p) { 1 => -math.pi / 2, 3 => math.pi / 2, _ => math.pi };
    final ang = baseAngle + t * spread;
    final perp = Offset(-d.dy, d.dx);
    final pos = (p == 2 ? anchor + Offset(t * n * 5.0, 0) : anchor + perp * (t * n * 4.0));
    return CardPose(pos, angle: ang, scale: botScale, faceUp: false);
  }

  /// The local player's fanned hand along the bottom (right-to-left order).
  CardPose humanHandPose(int index, int n, {bool selected = false}) {
    final maxSpan = w * 0.6;
    final step = n <= 1 ? 0.0 : math.min(handW * 0.62, maxSpan / (n - 1));
    final t = index - (n - 1) / 2;
    final x = w / 2 - t * step; // RTL: first (trump) card on the right
    final droop = (t * t) * 1.35;
    final y = h - handH * 0.40 + droop - (selected ? handH * 0.2 : 0);
    return CardPose(Offset(x, y), angle: -t * 0.032, scale: 1, faceUp: true);
  }

  CardPose deckPose(int i) => CardPose(center + Offset(i * 0.12, -i * 0.22), angle: 0.02, scale: deckScale, faceUp: false);
}

class CardSpec {
  final int id;
  final CardPose pose;
  final CardMotion motion;
  final int z;
  final bool interactive;
  final bool dim;
  final bool glow;
  final bool selected;
  const CardSpec(this.id, this.pose, this.motion, this.z, {this.interactive = false, this.dim = false, this.glow = false, this.selected = false});
}

/// Maps the whole game state to a pose for each of the 52 cards.
List<CardSpec> computeCardSpecs(TableView v, TableLayout L, {int? dragging}) {
  final g = v.game;
  final specs = <int, CardSpec>{};
  final dealIndex = <int, int>{for (var i = 0; i < g.dealOrder.length; i++) g.dealOrder[i]: i};
  final legal = v.legalForViewer.map((c) => c.id).toSet();
  final humanTurn = v.humanTurn;

  // 1. hakem draw (selection phase)
  if (v.stage == Stage.hakemDraw || (v.stage == Stage.gather && g.phase == Phase.selectingHakem)) {
    final shown = v.stage == Stage.hakemDraw ? v.drawShown : 0;
    final drawn = <int, int>{};
    final perSeat = [0, 0, 0, 0];
    for (var i = 0; i < g.hakemDraw.length; i++) {
      final tp = g.hakemDraw[i];
      if (i < shown) {
        final p = v.pos(tp.seat);
        final isAceReveal = tp.card.isAce;
        final k = perSeat[p]++;
        specs[tp.card.id] = CardSpec(
          tp.card.id,
          CardPose(L.drawSpot(p, k), angle: (p == 1 ? -0.1 : 0.1) * (k.isOdd ? 1 : -1), scale: isAceReveal ? 0.95 : 0.62, faceUp: true),
          isAceReveal
              ? const CardMotion(durationMs: 1300, arc: 0.3, spin: math.pi * 2, curve: Curves.easeOutQuart, scaleCurve: Curves.easeOutBack)
              : const CardMotion(durationMs: 380, arc: 0.2, spin: math.pi),
          120 + i,
          glow: isAceReveal,
        );
        drawn[tp.card.id] = i;
      }
    }
    var di = 0;
    for (var id = 0; id < 52; id++) {
      if (specs.containsKey(id)) continue;
      specs[id] = CardSpec(id, L.deckPose(di), CardMotion(durationMs: 500, delayMs: (di % 12) * 18, arc: 0.1), di);
      di++;
    }
    return specs.values.toList()..sort((a, b) => a.z.compareTo(b.z));
  }

  // 2. regular dealing / play
  final dealt = v.dealt;
  final inTrick = {for (var i = 0; i < g.trick.length; i++) g.trick[i].card.id: i};
  final collecting = v.stage == Stage.collecting;
  var deckI = 0;
  final handOrder = <int, List<PlayingCard>>{};
  for (var s = 0; s < 4; s++) {
    final visible = g.hands[s].where((c) => (dealIndex[c.id] ?? 999) < dealt).toList();
    handOrder[s] = s == v.viewSeat && v.isHuman(s) && !v.hider ? HokmEngine.sortHand(visible, g.trump) : visible;
  }
  for (var id = 0; id < 52; id++) {
    final card = PlayingCard.fromId(id);
    if (v.stage == Stage.gather) {
      specs[id] = CardSpec(id, L.deckPose(deckI).copyWithOpacity(1), CardMotion(durationMs: 620, delayMs: (deckI % 13) * 25, arc: 0.18, spin: 0.8), deckI);
      deckI++;
      continue;
    }
    // on the table (current trick)
    if (inTrick.containsKey(id)) {
      final order = inTrick[id]!;
      final seat = g.trick[order].seat;
      final p = v.pos(seat);
      if (collecting) {
        final winner = v.wonBy[id] ?? seat;
        final wp = v.pos(winner);
        specs[id] = CardSpec(
          id,
          CardPose(Offset.lerp(L.center, L.avatarPos(wp), 0.92)!, angle: 0, scale: 0.3, faceUp: true, opacity: 0),
          CardMotion(durationMs: 560, delayMs: order * 35, arc: 0.05, curve: Curves.easeInCubic),
          300 + order,
        );
      } else {
        final jitter = (((id * 37) % 11) - 5) * 0.022;
        final baseAngle = const [0.0, -0.12, 0.05, 0.12][p];
        specs[id] = CardSpec(
          id,
          CardPose(L.trickPos(p), angle: baseAngle + jitter, scale: TableLayout.trickScale, faceUp: true),
          const CardMotion(durationMs: 430, arc: 0.12, curve: Curves.easeOutCubic, scaleCurve: Curves.easeOutBack),
          300 + order,
        );
      }
      continue;
    }
    // already collected this round
    if (g.played.contains(card)) {
      final winner = v.wonBy[id] ?? 0;
      final wp = v.pos(winner);
      specs[id] = CardSpec(id, CardPose(Offset.lerp(L.center, L.avatarPos(wp), 0.92)!, scale: 0.3, faceUp: true, opacity: 0), CardMotion.instant, 1);
      continue;
    }
    // in a hand
    int? owner;
    for (var s = 0; s < 4; s++) {
      if (g.hands[s].contains(card)) owner = s;
    }
    final di = dealIndex[id];
    if (owner != null && di != null && di < dealt && v.stage != Stage.gather) {
      final list = handOrder[owner]!;
      final idx = list.indexOf(card);
      final p = v.pos(owner);
      final isViewerHand = owner == v.viewSeat && v.isHuman(owner) && !v.hider;
      final dealMotion = CardMotion(durationMs: isViewerHand ? 480 : 420, arc: 0.22, spin: isViewerHand ? math.pi : math.pi * 2);
      if (isViewerHand) {
        final sel = v.selected == id || dragging == id;
        final pose = L.humanHandPose(idx, list.length, selected: sel);
        specs[id] = CardSpec(
          id,
          pose,
          dealMotion,
          150 + idx + (sel ? 40 : 0),
          interactive: humanTurn && legal.contains(id),
          dim: humanTurn && !legal.contains(id),
          glow: v.hint == id && humanTurn,
          selected: sel,
        );
      } else {
        specs[id] = CardSpec(id, L.botHandPose(p, idx, list.length), dealMotion, 60 + idx + p * 14);
      }
      continue;
    }
    // still in the deck
    specs[id] = CardSpec(id, L.deckPose(deckI), CardMotion(durationMs: 560, delayMs: (deckI % 13) * 22, arc: 0.15, spin: 0.6), deckI);
    deckI++;
  }
  return specs.values.toList()..sort((a, b) => a.z.compareTo(b.z));
}
