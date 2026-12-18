import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/persian.dart';
import '../../core/theme.dart';
import '../../engine/cards.dart';
import '../../engine/game_state.dart';
import '../../game/game_controller.dart';
import '../../game/table_view.dart';
import '../widgets/avatar.dart';
import '../widgets/card_painter.dart';

/// Fixed status bar: trump, hakem, tricks this round, total score + actions.
class TopBar extends StatelessWidget {
  final TableView v;
  final VoidCallback onMenu;
  final VoidCallback onLastTrick;
  final VoidCallback onSound;
  final bool soundOn;
  const TopBar({super.key, required this.v, required this.onMenu, required this.onLastTrick, required this.onSound, required this.soundOn});

  @override
  Widget build(BuildContext context) {
    final g = v.game;
    final us = v.usTeam;
    final them = 1 - us;
    final trump = g.trump;
    final showTrump = trump != null && v.stage != Stage.trumpReveal;
    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.black.withValues(alpha: 0.72), Colors.black.withValues(alpha: 0.35)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(bottom: BorderSide(color: AppColors.gold.withValues(alpha: 0.35))),
      ),
      child: Row(children: [
        // trump
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
          child: Container(
            key: ValueKey(showTrump ? trump.index : -1),
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: showTrump ? const RadialGradient(colors: [Color(0xFFFFFDF2), Color(0xFFEBD9A3)]) : null,
              color: showTrump ? null : Colors.white10,
              border: Border.all(color: AppColors.gold, width: 2),
              boxShadow: showTrump ? [BoxShadow(color: AppColors.goldLight.withValues(alpha: 0.5), blurRadius: 12)] : null,
            ),
            padding: const EdgeInsets.all(9),
            child: showTrump
                ? SuitIcon(trump)
                : const Center(child: Text('؟', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.goldLight))),
          ),
        ),
        const SizedBox(width: 8),
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(showTrump ? 'حکم: ${trump.faName}' : 'حکم: —', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
          Row(children: [
            CustomPaint(size: const Size(14, 10), painter: CrownPainter()),
            const SizedBox(width: 4),
            Text(g.hakem >= 0 ? seatName(v, g.hakem) : '...', style: const TextStyle(fontSize: 11.5, color: AppColors.goldLight)),
          ]),
        ]),
        const SizedBox(width: 14),
        _divider(),
        // tricks this round
        Expanded(
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _TrickPips(label: 'ما', count: g.tricksWon[us], color: AppColors.turquoise),
            const SizedBox(width: 14),
            _TrickPips(label: 'حریف', count: g.tricksWon[them], color: AppColors.ruby),
          ]),
        ),
        _divider(),
        const SizedBox(width: 10),
        // total score
        Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Row(children: [
            _ScoreNum(value: g.scores[us], color: AppColors.turquoise),
            const Text('  :  ', style: TextStyle(color: AppColors.muted)),
            _ScoreNum(value: g.scores[them], color: AppColors.ruby),
          ]),
          Text('تا ${fa(g.targetScore)} امتیاز', style: const TextStyle(fontSize: 10, color: AppColors.muted)),
        ]),
        const SizedBox(width: 10),
        _IconBtn(icon: Icons.history_rounded, onTap: g.lastTrick.isEmpty ? null : onLastTrick, tip: 'دست قبلی'),
        _IconBtn(icon: soundOn ? Icons.volume_up_rounded : Icons.volume_off_rounded, onTap: onSound, tip: 'صدا'),
        _IconBtn(icon: Icons.pause_rounded, onTap: onMenu, tip: 'منو'),
      ]),
    );
  }

  Widget _divider() => Container(width: 1, height: 30, color: AppColors.gold.withValues(alpha: 0.25));
}

class _ScoreNum extends StatelessWidget {
  final int value;
  final Color color;
  const _ScoreNum({required this.value, required this.color});
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        transitionBuilder: (c, a) => SlideTransition(
          position: Tween(begin: const Offset(0, -0.8), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
          child: FadeTransition(opacity: a, child: c),
        ),
        child: Text(fa(value), key: ValueKey(value), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color)),
      );
}

class _TrickPips extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _TrickPips({required this.label, required this.count, required this.color});
  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
      const SizedBox(width: 6),
      ...List.generate(7, (i) {
        final on = i < count;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOutBack,
          margin: const EdgeInsets.symmetric(horizontal: 1.6),
          width: on ? 11 : 8,
          height: on ? 11 : 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? color : Colors.white12,
            boxShadow: on ? [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 6)] : null,
          ),
        );
      }),
    ]);
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String tip;
  const _IconBtn({required this.icon, required this.onTap, required this.tip});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: onTap == null ? 0.35 : 1,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
              ),
              child: Icon(icon, size: 20, color: AppColors.goldLight),
            ),
          ),
        ),
      );
}

/// Shows the last completed trick in a small animated panel.
class LastTrickView extends StatelessWidget {
  final TableView v;
  final CardBackPainter? backPainter;
  const LastTrickView({super.key, required this.v, this.backPainter});
  @override
  Widget build(BuildContext context) {
    final g = v.game;
    final winner = g.lastTrickWinner;
    Widget cardFor(int pos) {
      final tp = g.lastTrick.where((t) => v.pos(t.seat) == pos).toList();
      if (tp.isEmpty) return const SizedBox(width: 64, height: 91);
      final t = tp.first;
      final isWin = t.seat == winner;
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 64,
          height: 91,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(color: isWin ? AppColors.goldLight : Colors.black54, blurRadius: isWin ? 16 : 6),
            ],
          ),
          child: CustomPaint(painter: CardFacePainter(t.card)),
        ).animate().scale(begin: const Offset(0.6, 0.6), duration: 350.ms, delay: (pos * 70).ms, curve: Curves.easeOutBack).fadeIn(),
        const SizedBox(height: 3),
        Text(seatName(v, t.seat), style: TextStyle(fontSize: 11, color: isWin ? AppColors.goldLight : AppColors.muted, fontWeight: FontWeight.w700)),
      ]);
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('دست قبلی', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.goldLight)),
      const SizedBox(height: 10),
      cardFor(2),
      Row(mainAxisSize: MainAxisSize.min, children: [cardFor(3), const SizedBox(width: 70), cardFor(1)]),
      cardFor(0),
      const SizedBox(height: 8),
      if (winner >= 0)
        Text('برنده: ${seatName(v, winner)}${g.lastTrick.any((t) => t.card.suit == g.trump && t.seat == winner && g.lastTrick.first.card.suit != g.trump) ? ' (با حکم ⚡)' : ''}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
    ]);
  }
}

String suitTitle(Suit s) => '${s.faName} ${s.symbol}';
bool isPlayingPhase(Phase p) => p == Phase.playing || p == Phase.trickComplete;
