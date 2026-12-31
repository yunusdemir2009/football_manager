import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/game_state.dart';
import '../core/squad.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import 'screens.dart' show money, snack;
import 'widgets.dart';

/// 1-20 ozellik izgarasi: sayi + ince gosterge.
class AttributeGrid extends StatelessWidget {
  final Map<String, int> values;
  const AttributeGrid({super.key, required this.values});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    Color tone(int v) => v >= 15 ? scheme.primary : (v >= 10 ? scheme.secondary : scheme.onSurfaceVariant);
    return Column(children: [
      for (final e in values.entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Semantics(
            label: '${e.key}: 20 üzerinden ${e.value}',
            excludeSemantics: true,
            child: Row(children: [
              SizedBox(width: 104, child: Text(e.key, style: tt.bodyMedium)),
              SizedBox(width: 28, child: Text('${e.value}', style: tt.titleMedium?.copyWith(color: tone(e.value)))),
              Expanded(
                child: Row(children: [
                  for (var i = 1; i <= 20; i++)
                    Expanded(
                      child: Container(
                        height: 6,
                        margin: const EdgeInsets.only(right: 1),
                        color: i <= e.value ? tone(e.value) : scheme.outlineVariant,
                      ),
                    ),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }
}

/// Oyuncu profili: kimlik, ozellikler, sezon, sozlesme ve aksiyonlar.
class PlayerScreen extends StatefulWidget {
  final GameState game;
  final Player player;
  const PlayerScreen({super.key, required this.game, required this.player});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  GameState get g => widget.game;
  Player get p => widget.player;
  late final Future<List<Map<String, Object?>>> _history = g.gdb.playerHistory(p.id);

  Widget _section(String title, Widget child) => Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.card),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: AppSpacing.md),
            child,
          ]),
        ),
      );

  Widget _facts(Map<String, String> m) {
    final tt = Theme.of(context).textTheme;
    return Wrap(spacing: AppSpacing.xxl, runSpacing: AppSpacing.md, children: [
      for (final e in m.entries)
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(e.key, style: tt.bodySmall),
          Text(e.value, style: tt.titleMedium),
        ]),
    ]);
  }

  Future<void> _renew() async {
    final err = await g.renewContract(p);
    if (!mounted) return;
    setState(() {});
    snack(context, err ?? 'Sözleşme yenilendi');
  }

  Future<void> _sell() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${p.name} satılsın mı?'),
        content: Text('Kasaya ${money(g.sellPrice(p))} girer. Bu işlem geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sat')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await g.sell(p);
    if (!mounted) return;
    if (err != null) {
      snack(context, err);
      return;
    }
    snack(context, '${p.name} satıldı');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final mine = p.teamId == g.teamId;
    final status = p.injuryWeeks > 0
        ? 'Sakat: ${p.injuryWeeks} hafta'
        : (p.banWeeks > 0 ? 'Cezalı: ${p.banWeeks} maç' : null);
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name, overflow: TextOverflow.ellipsis),
        actions: [
          if (!mine)
            IconButton(
              tooltip: 'İzleme listesi',
              icon: Icon(g.watch.contains(p.id) ? Icons.star : Icons.star_border),
              onPressed: () async {
                await g.toggleWatch(p);
                if (mounted) setState(() {});
              },
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(AppSpacing.screen), children: [
        Row(children: [
          TeamBadge(name: g.teamName(p.teamId), size: 48),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: tt.headlineSmall),
              Text('${p.position} · ${p.age} yaş · ${g.teamName(p.teamId)}${p.isLoan == 1 ? ' (kiralık)' : ''}',
                  style: tt.bodySmall),
              if (status != null)
                Text(status, style: tt.labelMedium?.copyWith(color: p.injuryWeeks > 0 ? AppColors.warning : AppColors.danger)),
            ]),
          ),
          Column(children: [
            Text('${p.ca}', style: tt.displayMedium),
            Text('GÜÇ', style: tt.labelSmall),
          ]),
        ]),
        const SizedBox(height: AppSpacing.lg),
        _section(
          'ÖZELLİKLER',
          AttributeGrid(values: {
            'Bitiricilik': p.finishing,
            'Pas': p.passing,
            'Müdahale': p.tackling,
            'Vizyon': p.vision,
            'Dayanıklılık': p.stamina,
          }),
        ),
        _section(
          'BU SEZON',
          _facts({
            'Maç': '${p.appearances}',
            'Gol': '${p.goalsScored}',
            'Asist': '${p.assists}',
            'Moral': '${moodEmoji(p.morale)} ${p.morale}',
          }),
        ),
        _section(
          'SÖZLEŞME VE DEĞER',
          _facts({
            'Piyasa değeri': money(p.value),
            'Yıllık maaş': money(p.wage),
            'Kalan süre': '${p.contract} yıl',
            if (mine) 'Potansiyel': '${'★' * ((p.pa - 40) ~/ 10).clamp(1, 5).toInt()} (${p.pa})',
          }),
        ),
        if (mine)
          FutureBuilder<List<Map<String, Object?>>>(
            future: _history,
            builder: (ctx, snap) {
              final rows = snap.data ?? const <Map<String, Object?>>[];
              if (rows.isEmpty) return const SizedBox.shrink();
              return _section(
                'SEZON GEÇMİŞİ',
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (rows.length >= 2)
                    SparkLine(
                      values: [for (final r in rows.reversed) ((r['ca'] as int?) ?? 0).toDouble(), p.ca.toDouble()],
                      height: 56,
                    ),
                  for (final r in rows)
                    Text(
                        'Sezon ${r['season']}: ${r['team_name']} · ${r['apps']} maç · ${r['goals']} gol · ${r['assists']} asist · güç ${r['ca']}',
                        style: tt.bodySmall),
                ]),
              );
            },
          ),
        if (mine) ...[
          FilledButton(onPressed: _renew, child: const Text('Sözleşme yenile')),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(onPressed: _sell, child: Text('Sat · ${money(g.sellPrice(p))}')),
        ],
      ]),
    );
  }
}
