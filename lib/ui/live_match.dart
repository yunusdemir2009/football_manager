import 'dart:async';

import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/game_state.dart';
import '../core/match.dart';
import '../core/matchday.dart';
import 'widgets.dart';

/// Canli mac: dakika dakika ilerler; duraklatip taktik ve oyuncu degisikligi yapilabilir.
class LiveMatchScreen extends StatefulWidget {
  final GameState game;
  final MatchSession session;
  const LiveMatchScreen({super.key, required this.game, required this.session});

  @override
  State<LiveMatchScreen> createState() => _LiveMatchScreenState();
}

class _LiveMatchScreenState extends State<LiveMatchScreen> {
  Timer? _timer;
  bool playing = false;
  bool saving = false;
  bool showAll = false;
  int speedMs = 130;
  MatchReport? _report;

  MatchSession get s => widget.session;
  MatchSide get mine => s.home.isUser ? s.home : s.away;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _play() {
    if (s.finished) return;
    _timer?.cancel();
    setState(() => playing = true);
    _timer = Timer.periodic(Duration(milliseconds: speedMs), (_) {
      if (!mounted) return;
      s.step();
      if (s.minute == 45 || s.finished) {
        _timer?.cancel();
        playing = false;
      }
      setState(() {});
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => playing = false);
  }

  void _toggleSpeed() {
    speedMs = speedMs == 130 ? 50 : speedMs == 50 ? 300 : 130;
    if (playing) _play();
    setState(() {});
  }

  String get _speedLabel => speedMs == 50 ? 'Hızlı' : speedMs == 300 ? 'Yavaş' : 'Normal';

  void _skipToEnd() {
    _timer?.cancel();
    s.simulateToEnd();
    setState(() => playing = false);
  }

  Future<void> _finish() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await widget.game.finishWeek();
    } catch (e) {
      debugPrint('finishWeek error: $e');
    } finally {
      if (mounted) {
        setState(() => saving = false);
        Navigator.of(context).pop();
      }
    }
  }

  void _openSubs() {
    _pause();
    Player? out;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final list = out == null ? mine.xi : mine.bench.where((p) => p.grp == out!.grp).toList();
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              title: Text(out == null ? 'Çıkacak oyuncuyu seç' : '${out!.name} yerine girecek oyuncu'),
              subtitle: Text('Kalan değişiklik: ${kMaxSubs - mine.subsUsed}'),
            ),
            Flexible(
              child: ListView(physics: const AlwaysScrollableScrollPhysics(), shrinkWrap: true, children: [
                if (list.isEmpty) const ListTile(title: Text('Bu mevkide yedek yok')),
                for (final p in list)
                  ListTile(
                    dense: true,
                    leading: Text(p.grp),
                    title: Text(p.name),
                    trailing: Text('CA ${p.ca} • Kond. ${p.stamina}'),
                    onTap: () {
                      if (out == null) {
                        setSheet(() => out = p);
                      } else {
                        final err = s.substitute(mine, out!, p);
                        Navigator.of(ctx).pop();
                        if (err != null) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                        }
                        setState(() {});
                      }
                    },
                  ),
              ]),
            ),
          ]),
        );
      }),
    );
  }

  Widget _scoreboard() {
    final scheme = Theme.of(context).colorScheme;
    Widget side(MatchSide t) => Expanded(
          child: Column(children: [
            TeamBadge(name: t.teamName, size: 44),
            const SizedBox(height: 6),
            Text(t.teamName, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
            Text(t.formation.name, style: TextStyle(fontSize: 11, color: scheme.outline)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            side(s.home),
            Column(children: [
              Text('${s.hg} - ${s.ag}', style: Theme.of(context).textTheme.displaySmall),
              Text(
                s.finished ? 'Maç bitti' : s.minute == 0 ? 'Başlamadı' : "${s.minute}'",
                style: TextStyle(color: scheme.primary, fontWeight: FontWeight.bold),
              ),
              if (s.minute == 45 && !playing && !s.finished) const Text('Devre arası', style: TextStyle(fontSize: 12)),
            ]),
            side(s.away),
          ]),
          const SizedBox(height: 10),
          LinearProgressIndicator(value: s.minute / 90.0),
        ]),
      ),
    );
  }

  Widget _stats() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        child: Column(children: [
          StatBar(label: 'Topa sahip olma', home: s.possessionHome, away: 100 - s.possessionHome, suffix: '%'),
          StatBar(label: 'Şut', home: s.home.shots, away: s.away.shots),
          StatBar(label: 'İsabetli şut', home: s.home.onTarget, away: s.away.onTarget),
          StatBar(label: 'Sarı kart', home: s.home.yellows, away: s.away.yellows),
          if (s.home.reds + s.away.reds > 0) StatBar(label: 'Kırmızı kart', home: s.home.reds, away: s.away.reds),
        ]),
      ),
    );
  }

  Widget _tactics() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 0, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('Mentalite:', style: TextStyle(fontSize: 12)),
          for (final m in Mentality.values)
            ChoiceChip(
              label: Text(m.label),
              visualDensity: VisualDensity.compact,
              selected: mine.mentality == m,
              onSelected: s.finished
                  ? null
                  : (_) {
                      s.setMentality(mine, m);
                      setState(() {});
                    },
            ),
        ]),
        Wrap(spacing: 6, runSpacing: 0, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('Savunma:', style: TextStyle(fontSize: 12)),
          for (final p in Pressing.values)
            ChoiceChip(
              label: Text(p.label),
              visualDensity: VisualDensity.compact,
              selected: mine.pressing == p,
              onSelected: s.finished
                  ? null
                  : (_) {
                      s.setPressing(mine, p);
                      setState(() {});
                    },
            ),
        ]),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('Kenar Talimatı:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber)),
          ChoiceChip(
            label: const Text('Dengeli'),
            visualDensity: VisualDensity.compact,
            selected: mine.quickOrder == 'normal',
            onSelected: s.finished ? null : (_) => setState(() => s.setQuickOrder(mine, 'normal')),
          ),
          ChoiceChip(
            label: const Text('🔥 Yüklen!'),
            visualDensity: VisualDensity.compact,
            selected: mine.quickOrder == 'attack_all',
            onSelected: s.finished ? null : (_) => setState(() => s.setQuickOrder(mine, 'attack_all')),
          ),
          ChoiceChip(
            label: const Text('🚌 Otobüsü Çek'),
            visualDensity: VisualDensity.compact,
            selected: mine.quickOrder == 'park_bus',
            onSelected: s.finished ? null : (_) => setState(() => s.setQuickOrder(mine, 'park_bus')),
          ),
          ChoiceChip(
            label: const Text('⚡ Kontra Atak'),
            visualDensity: VisualDensity.compact,
            selected: mine.quickOrder == 'counter',
            onSelected: s.finished ? null : (_) => setState(() => s.setQuickOrder(mine, 'counter')),
          ),
        ]),
        if (s.minute == 45 && !playing && !s.finished) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber),
            ),
            child: Row(children: [
              const Icon(Icons.record_voice_over, color: Colors.amber, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Devre Arası Konuşması: Takımını motive et!', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
              FilledButton.tonal(
                onPressed: () {
                  for (final p in mine.xi) {
                    p.morale = (p.morale + 6).clamp(0, 100);
                  }
                  s.events.add(MatchEvent(
                    45,
                    "45' 🗣️ Menajer devre arasında takımı ateşledi! Oyuncuların morali yükseldi.",
                    EventKind.sub,
                    mine.teamId,
                  ));
                  setState(() {});
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Takım motive edildi!')));
                },
                child: const Text('Motive Et (+Moral)'),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  Color? _eventColor(MatchEvent e) {
    switch (e.kind) {
      case EventKind.goal:
        return Theme.of(context).colorScheme.primary;
      case EventKind.red:
        return Colors.redAccent;
      case EventKind.yellow:
        return Colors.amber;
      case EventKind.injury:
        return Colors.orangeAccent;
      default:
        return null;
    }
  }

  Widget _reportCard() {
    _report ??= buildMatchReport(
      rng: s.rng,
      participants: s.participants,
      isHome: s.participantHome,
      goals: s.matchGoals,
      assists: s.matchAssists,
      yellows: s.yellowsGiven,
      bans: s.bans,
      hg: s.hg,
      ag: s.ag,
    );
    final r = _report!;
    final myHome = s.home.isUser;
    final mineRated = r.ratings.where((x) => x.home == myHome).toList();
    final m = r.motm;
    Color rc(double v) => v >= 7.5 ? Colors.greenAccent : (v >= 6.5 ? Colors.white : (v >= 5.5 ? Colors.amber : Colors.redAccent));
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Maç özeti', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          if (m != null)
            Text('⭐ Maçın adamı: ${m.player.name} (${m.rating.toStringAsFixed(1)})'
                '${m.goals > 0 ? ' • ${m.goals} gol' : ''}${m.assists > 0 ? ' • ${m.assists} asist' : ''}'),
          Text('🥅 Şut: ${s.home.shots}-${s.away.shots} • İsabetli: ${s.home.onTarget}-${s.away.onTarget}'),
          if (s.penaltiesAwarded > 0) Text('⚽ Verilen penaltı: ${s.penaltiesAwarded}'),
          const Divider(),
          Text('Oyuncu notları', style: Theme.of(context).textTheme.titleSmall),
          for (final x in mineRated)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Row(children: [
                Expanded(child: Text('${x.player.name}${x.goals > 0 ? ' ⚽' * x.goals : ''}${x.assists > 0 ? ' 🎯' * x.assists : ''}')),
                Text(x.rating.toStringAsFixed(1), style: TextStyle(fontWeight: FontWeight.bold, color: rc(x.rating))),
              ]),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final events = s.events.where((e) => showAll || e.important).toList().reversed.toList();
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Canlı Maç'),
          automaticallyImplyLeading: false,
          actions: [
            if (s.finished)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilledButton.icon(
                  onPressed: saving ? null : _finish,
                  icon: saving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check, size: 18),
                  label: Text(saving ? 'Kaydediliyor...' : 'Maçı Bitir & Çık'),
                ),
              )
            else
              TextButton.icon(
                onPressed: () {
                  _skipToEnd();
                  _finish();
                },
                icon: const Icon(Icons.fast_forward, size: 18),
                label: const Text('Hızlı Bitir'),
              ),
          ],
        ),
        bottomNavigationBar: s.finished
            ? Container(
                padding: const EdgeInsets.all(12),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                  ),
                  onPressed: saving ? null : _finish,
                  icon: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.arrow_forward),
                  label: Text(saving ? 'Kaydediliyor...' : 'Maçı Bitir ve Devam Et', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              )
            : null,
        body: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
          _scoreboard(),
          _stats(),
          _tactics(),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (!s.finished)
                FilledButton.icon(
                  onPressed: playing ? _pause : _play,
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  label: Text(playing ? 'Duraklat' : (s.minute == 0 ? 'Başlat' : 'Devam')),
                ),
              if (!s.finished)
                FilledButton.tonal(
                  onPressed: s.minute == 0 ? null : _openSubs,
                  child: Text('Değişiklik (${kMaxSubs - mine.subsUsed})'),
                ),
              if (!s.finished) OutlinedButton(onPressed: _toggleSpeed, child: Text('Hız: $_speedLabel')),
              if (!s.finished) OutlinedButton(onPressed: _skipToEnd, child: const Text('Sona kadar')),
              if (s.finished)
                FilledButton.icon(
                  onPressed: saving ? null : _finish,
                  icon: const Icon(Icons.check),
                  label: Text(saving ? 'Kaydediliyor...' : 'Maçı Bitir'),
                ),
            ]),
          ),
          if (s.finished) _reportCard(),
          SwitchListTile(
            dense: true,
            title: const Text('Tüm pozisyonları göster'),
            value: showAll,
            onChanged: (v) => setState(() => showAll = v),
          ),
          for (final e in events)
            ListTile(
              dense: true,
              title: Text(
                e.text,
                style: TextStyle(
                  color: _eventColor(e),
                  fontWeight: e.isGoal ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
