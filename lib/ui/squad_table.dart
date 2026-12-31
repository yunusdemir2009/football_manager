import 'package:flutter/material.dart';

import '../core/engine.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import 'screens.dart' show money;

/// Kadro sutunu: baslik, genislik, siralama anahtari ve hucre metni.
class _Col {
  final String title;
  final double width;
  final Comparable<Object> Function(Player) key;
  final String Function(Player) text;
  const _Col(this.title, this.width, this.key, this.text);
}

final List<_Col> _cols = [
  _Col('Güç', 44, (p) => p.ca, (p) => '${p.ca}'),
  _Col('Yaş', 44, (p) => p.age, (p) => '${p.age}'),
  _Col('Moral', 52, (p) => p.morale, (p) => '${p.morale}'),
  _Col('Maç', 44, (p) => p.appearances, (p) => '${p.appearances}'),
  _Col('Gol', 44, (p) => p.goalsScored, (p) => '${p.goalsScored}'),
  _Col('Ast', 44, (p) => p.assists, (p) => '${p.assists}'),
  _Col('Söz.', 44, (p) => p.contract, (p) => '${p.contract}y'),
  _Col('Değer', 72, (p) => p.value, (p) => money(p.value)),
  _Col('Maaş', 72, (p) => p.wage, (p) => money(p.wage)),
];

const Map<String, int> _grpOrder = {'GK': 0, 'DEF': 1, 'MID': 2, 'FWD': 3};
const Map<String, String> kGroupShort = {'GK': 'KL', 'DEF': 'DF', 'MID': 'OS', 'FWD': 'FV'};

/// Yogun, siralanabilir kadro tablosu: isim sutunu sabit, diger sutunlar yatay kayar.
class SquadTable extends StatefulWidget {
  final List<Player> players;
  final Set<int> starters;
  final int captainId;
  final void Function(Player) onTap;
  const SquadTable({super.key, required this.players, required this.starters, required this.captainId, required this.onTap});

  @override
  State<SquadTable> createState() => _SquadTableState();
}

class _SquadTableState extends State<SquadTable> {
  static const double _rowH = 48;
  static const double _nameW = 156;
  String _group = 'ALL';
  int _sort = -1; // -1: mevki
  bool _asc = false;

  List<Player> get _rows {
    final list = widget.players.where((p) => _group == 'ALL' || p.grp == _group).toList();
    list.sort((a, b) {
      if (_sort < 0) {
        final c = (_grpOrder[a.grp] ?? 9).compareTo(_grpOrder[b.grp] ?? 9);
        return c != 0 ? c : b.ca.compareTo(a.ca);
      }
      final c = _cols[_sort].key(a).compareTo(_cols[_sort].key(b));
      return _asc ? c : -c;
    });
    return list;
  }

  void _sortBy(int i) => setState(() {
        if (_sort == i) {
          _asc = !_asc;
        } else {
          _sort = i;
          _asc = false;
        }
      });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final rows = _rows;
    final all = widget.players;
    final n = all.isEmpty ? 1 : all.length;
    final avgAge = all.fold<int>(0, (a, p) => a + p.age) / n;
    final avgCa = all.fold<int>(0, (a, p) => a + p.ca) / n;
    final value = all.fold<int>(0, (a, p) => a + p.value);
    final wages = all.fold<int>(0, (a, p) => a + p.wage);

    Widget line(Widget child, {Color? color, bool stripe = false}) => Container(
          height: _rowH,
          decoration: BoxDecoration(
            color: color,
            border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
          ),
          foregroundDecoration:
              stripe ? BoxDecoration(border: Border(left: BorderSide(color: scheme.primary, width: 3))) : null,
          alignment: Alignment.centerLeft,
          child: child,
        );

    String status(Player p) => p.injuryWeeks > 0 ? 'SAK ${p.injuryWeeks}h' : (p.banWeeks > 0 ? 'CEZ ${p.banWeeks}m' : '');

    final names = Column(children: [
      line(InkWell(
        onTap: () => setState(() => _sort = -1),
        child: SizedBox(
          width: _nameW,
          height: _rowH,
          child: Padding(
            padding: const EdgeInsets.only(left: AppSpacing.md),
            child: Align(alignment: Alignment.centerLeft, child: Text('MV  OYUNCU', style: tt.labelSmall)),
          ),
        ),
      )),
      for (final p in rows)
        InkWell(
          onTap: () => widget.onTap(p),
          child: SizedBox(
            width: _nameW,
            child: line(
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.md),
                child: Row(children: [
                  SizedBox(width: 24, child: Text(kGroupShort[p.grp] ?? p.grp, style: tt.labelSmall)),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.id == widget.captainId ? '${p.name} (K)' : p.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: tt.titleSmall?.copyWith(fontSize: 13)),
                        if (status(p).isNotEmpty)
                          Text(status(p),
                              maxLines: 1,
                              style: tt.labelSmall
                                  ?.copyWith(color: p.injuryWeeks > 0 ? AppColors.warning : AppColors.danger)),
                      ],
                    ),
                  ),
                ]),
              ),
              stripe: widget.starters.contains(p.id),
            ),
          ),
        ),
    ]);

    final data = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        line(Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < _cols.length; i++)
            InkWell(
              onTap: () => _sortBy(i),
              child: SizedBox(
                width: _cols[i].width,
                height: _rowH,
                child: Center(
                  child: Text(
                    '${_cols[i].title}${_sort == i ? (_asc ? ' ↑' : ' ↓') : ''}',
                    maxLines: 1,
                    style: tt.labelSmall?.copyWith(color: _sort == i ? scheme.primary : null),
                  ),
                ),
              ),
            ),
        ])),
        for (final p in rows)
          InkWell(
            onTap: () => widget.onTap(p),
            child: line(Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < _cols.length; i++)
                SizedBox(
                  width: _cols[i].width,
                  child: Text(_cols[i].text(p),
                      maxLines: 1,
                      textAlign: TextAlign.center,
                      style: i == 0 ? tt.titleSmall : tt.bodySmall?.copyWith(color: scheme.onSurface)),
                ),
            ])),
          ),
      ]),
    );

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              '${all.length} OYUNCU · ORT. YAŞ ${avgAge.toStringAsFixed(1)} · ORT. GÜÇ ${avgCa.toStringAsFixed(1)}',
              style: tt.labelMedium),
          const SizedBox(height: AppSpacing.xs),
          Text('Kadro değeri ${money(value)} · Yıllık maaş ${money(wages)}', style: tt.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(spacing: AppSpacing.sm, children: [
            for (final g in ['ALL', 'GK', 'DEF', 'MID', 'FWD'])
              ChoiceChip(
                label: Text(g == 'ALL' ? 'Tümü' : kGroupShort[g]!),
                selected: _group == g,
                onSelected: (_) => setState(() => _group = g),
              ),
          ]),
        ]),
      ),
      Expanded(
        child: SingleChildScrollView(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [names, Expanded(child: data)]),
        ),
      ),
    ]);
  }
}
