import 'package:flutter/material.dart';

import '../core/career.dart';
import '../core/engine.dart';
import '../core/game_state.dart';
import '../core/match.dart';
import '../core/squad.dart';
import '../data/game_db.dart';
import 'live_match.dart';
import 'widgets.dart';

String money(int v) {
  final a = v.abs();
  final s = a >= 1000000
      ? '${(a / 1000000).toStringAsFixed(a >= 10000000 ? 0 : 1)}M €'
      : a >= 1000
          ? '${(a / 1000).round()}K €'
          : '$a €';
  return v < 0 ? '-$s' : s;
}

void snack(BuildContext c, String m) =>
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));

class StartScreen extends StatefulWidget {
  final GameDb gdb;
  final GameState? saved;
  const StartScreen({super.key, required this.gdb, this.saved});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  List<Map<String, Object?>?> slots = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    setState(() => loading = true);
    final list = <Map<String, Object?>?>[];
    for (int i = 1; i <= 5; i++) {
      final summary = await GameDb.getSlotSummary(i);
      list.add(summary);
    }
    if (mounted) {
      setState(() {
        slots = list;
        loading = false;
      });
    }
  }

  Future<void> _resumeSlot(int slot) async {
    try {
      final g = await GameDb.open(slot: slot);
      final s = await GameState.resume(g);
      if (s != null && mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => HomeScreen(game: s, slot: slot)));
      }
    } catch (e) {
      if (mounted) snack(context, 'Kayıt yüklenemedi: $e');
    }
  }

  Future<void> _deleteSlot(int slot) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Slot $slot Silinsin mi?'),
        content: const Text('Bu kayıt kalıcı olarak silinecek.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('İptal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sil')),
        ],
      ),
    );
    if (ok == true) {
      await GameDb.deleteSlot(slot);
      await _loadSlots();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              shrinkWrap: true,
              children: [
                const Icon(Icons.sports_soccer, size: 72, color: Colors.green),
                const SizedBox(height: 12),
                const Center(
                  child: Text('⚽ Futbol Menajer', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text('Kariyerini yönet, kupalara uzan',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
                ),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => SlotSelectForNewGameScreen(slots: slots)),
                    );
                    _loadSlots();
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Yeni Oyun Başlat', style: TextStyle(fontSize: 16)),
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    const Icon(Icons.save, size: 20),
                    const SizedBox(width: 8),
                    Text('Kayıtlı Oyunlar (5 Slot)', style: Theme.of(context).textTheme.titleMedium),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 20),
                      onPressed: _loadSlots,
                      tooltip: 'Yenile',
                    ),
                  ],
                ),
                const Divider(),
                if (loading)
                  const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
                else
                  for (int i = 0; i < 5; i++) _buildSlotCard(i + 1, slots[i]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlotCard(int slotNum, Map<String, Object?>? summary) {
    if (summary == null) {
      return Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        color: Colors.white.withValues(alpha: 0.04),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.white10,
            child: Text('$slotNum', style: const TextStyle(color: Colors.white54)),
          ),
          title: Text('Slot $slotNum (Boş)', style: const TextStyle(color: Colors.white54)),
          subtitle: const Text('Kayıtlı oyun yok', style: TextStyle(color: Colors.white38)),
          trailing: OutlinedButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => LeagueSelectScreen(slot: slotNum)),
              );
              _loadSlots();
            },
            child: const Text('Yeni Başla'),
          ),
        ),
      );
    }

    final teamName = summary['team_name'] as String? ?? 'Takım';
    final leagueName = summary['league_name'] as String? ?? 'Lig';
    final season = summary['season'] ?? 1;
    final week = summary['week'] ?? 1;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        leading: TeamBadge(name: teamName, size: 40),
        title: Text(teamName, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('$leagueName • Sezon $season • Hf $week'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton.tonal(
              onPressed: () => _resumeSlot(slotNum),
              child: const Text('Oyna'),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
              onPressed: () => _deleteSlot(slotNum),
              tooltip: 'Kaydı Sil',
            ),
          ],
        ),
        onTap: () => _resumeSlot(slotNum),
      ),
    );
  }
}

class SlotSelectForNewGameScreen extends StatelessWidget {
  final List<Map<String, Object?>?> slots;
  const SlotSelectForNewGameScreen({super.key, required this.slots});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt Slotu Seç')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 5,
        itemBuilder: (context, i) {
          final slotNum = i + 1;
          final s = i < slots.length ? slots[i] : null;
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: ListTile(
              leading: CircleAvatar(child: Text('$slotNum')),
              title: Text(s == null ? 'Slot $slotNum (Boş)' : 'Slot $slotNum: ${s['team_name']}'),
              subtitle: Text(s == null ? 'Yeni kayıt için uygun' : 'Mevcut oyunun üzerine yazılır'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () async {
                if (s != null) {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('Slot $slotNum Dolu'),
                      content: Text('${s['team_name']} kariyerinin üzerine yazılacak. Emin misiniz?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('İptal')),
                        FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Üzerine Yaz')),
                      ],
                    ),
                  );
                  if (ok != true) return;
                }
                if (!context.mounted) return;
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => LeagueSelectScreen(slot: slotNum)),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class LeagueSelectScreen extends StatelessWidget {
  final int slot;
  const LeagueSelectScreen({super.key, this.slot = 1});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Lig Seç (Slot $slot)')),
      body: FutureBuilder<GameDb>(
        future: GameDb.open(slot: slot),
        builder: (c, dbSnap) {
          if (!dbSnap.hasData) return const Center(child: CircularProgressIndicator());
          final gdb = dbSnap.data!;
          return FutureBuilder<List<Map<String, Object?>>>(
            future: gdb.leagues(),
            builder: (c, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final l = snap.data!;
              return ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: l.length,
                itemBuilder: (c, i) => ListTile(
                  title: Text('${l[i]['country']} – ${l[i]['name']}'),
                  subtitle: Text('${l[i]['teams']} takım'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TeamSelectScreen(gdb: gdb, leagueId: l[i]['id'] as int, slot: slot))),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class TeamSelectScreen extends StatefulWidget {
  final GameDb gdb;
  final int leagueId;
  final int slot;
  const TeamSelectScreen({super.key, required this.gdb, required this.leagueId, this.slot = 1});

  @override
  State<TeamSelectScreen> createState() => _TeamSelectScreenState();
}

class _TeamSelectScreenState extends State<TeamSelectScreen> {
  bool busy = false;

  Future<void> _start(int teamId) async {
    setState(() => busy = true);
    final g = await GameState.create(widget.gdb, widget.leagueId, teamId);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => HomeScreen(game: g, slot: widget.slot)), (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Takım Seç')),
      body: busy
          ? const Center(child: CircularProgressIndicator())
          : FutureBuilder<List<Map<String, Object?>>>(
              future: widget.gdb.teamsOf(widget.leagueId),
              builder: (c, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final t = snap.data!;
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: t.length,
                  itemBuilder: (c, i) => ListTile(
                    title: Text(t[i]['name'] as String),
                    trailing: Text(money(t[i]['budget'] as int)),
                    onTap: () => _start(t[i]['id'] as int),
                  ),
                );
              },
            ),
    );
  }
}

// ---------------- Ana ekran ----------------
class HomeScreen extends StatefulWidget {
  final GameState game;
  final int slot;
  const HomeScreen({super.key, required this.game, this.slot = 1});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}


class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;
  bool busy = false;
  GameState get g => widget.game;

  Future<void> _run(Future<void> Function() f) async {
    setState(() => busy = true);
    await f();
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (g.sacked) return _dismissedScreen();
    final pages = [_matchTab(), _tableTab(), _tacticTab(), _newsTab(), _transferTab(), _clubTab()];
    return Scaffold(
      appBar: AppBar(
        title: Text('${g.myTeam.name} • Sezon ${g.season}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.home_outlined),
            tooltip: 'Ana Menüye Dön',
            onPressed: () => _confirmExitToMainMenu(),
          ),
        ],
        bottom: busy ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator()) : null,
      ),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.sports_soccer), label: 'Maç'),
          NavigationDestination(icon: Icon(Icons.leaderboard), label: 'Tablo'),
          NavigationDestination(icon: Icon(Icons.dashboard_customize), label: 'Taktik'),
          NavigationDestination(icon: Icon(Icons.newspaper), label: 'Haberler'),
          NavigationDestination(icon: Icon(Icons.swap_horiz), label: 'Transfer'),
          NavigationDestination(icon: Icon(Icons.business), label: 'Kulüp'),
        ],
      ),
    );
  }

  Future<void> _confirmExitToMainMenu() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ana Menüye Dön'),
        content: const Text('Oyun durumunuz otomatik olarak bu slota kaydedildi. Ana menüye dönmek istiyor musunuz?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('İptal')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Ana Menü')),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => StartScreen(gdb: g.gdb)),
        (route) => false,
      );
    }
  }

  Future<void> _playLive() async {
    final session = g.beginWeek();
    if (session == null) {
      await _run(g.finishWeek);
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => LiveMatchScreen(game: g, session: session)));
    if (mounted) setState(() {});
  }

  // ---- Mac ----
  Widget _matchTab() {
    if (g.seasonOver) {
      final st = g.standings();
      final champ = g.teamName(st.first.teamId);
      final pos = g.myPos;
      final ok = pos <= g.target;
      return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
        const Center(child: Icon(Icons.emoji_events, size: 64)),
        Center(child: Text('Sezon bitti', style: Theme.of(context).textTheme.headlineSmall)),
        const SizedBox(height: 8),
        Center(child: Text('Şampiyon: $champ')),
        Center(child: Text('Sizin sıranız: $pos.  •  Hedef: ${g.targetText} (${g.target}.)')),
        const SizedBox(height: 4),
        Center(
          child: Text(ok ? '✅ Yönetim hedefe ulaşıldığı için memnun.' : '❌ Hedef kaçırıldı.',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 12),
        _boardCard(),
        const SizedBox(height: 12),
        if (g.offers.isNotEmpty) ...[
          Text('Gelen teklifler', style: Theme.of(context).textTheme.titleMedium),
          const Divider(),
          _offersList(),
          const SizedBox(height: 8),
        ],
        FilledButton(
          onPressed: busy ? null : () => _run(g.newSeason),
          child: Text('${g.myTeam.name} ile yeni sezon'),
        ),
      ]);
    }
    final next = g.myFixture(g.week);
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      Text('Hafta ${g.week} / ${g.totalWeeks}', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      _boardCard(compact: true),
      const SizedBox(height: 8),
      if (next == null)
        const Text('Bu hafta maçınız yok (bay).')
      else
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Expanded(
                child: Column(children: [
                  TeamBadge(name: g.teamName(next.home), size: 44),
                  const SizedBox(height: 6),
                  Text(g.teamName(next.home), textAlign: TextAlign.center),
                  FormDots(form: g.formOf(next.home)),
                ]),
              ),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('VS')),
              Expanded(
                child: Column(children: [
                  TeamBadge(name: g.teamName(next.away), size: 44),
                  const SizedBox(height: 6),
                  Text(g.teamName(next.away), textAlign: TextAlign.center),
                  FormDots(form: g.formOf(next.away)),
                ]),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: busy ? null : _playLive,
        icon: const Icon(Icons.play_arrow),
        label: Text(next == null ? 'Haftayı Geç' : 'Maça Çık (canlı)'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: busy ? null : () => _run(g.quickPlayWeek),
        icon: const Icon(Icons.fast_forward),
        label: const Text('Hızlı Simüle'),
      ),
      const SizedBox(height: 20),
      if (g.news.isNotEmpty) ...[
        Text('Haberler', style: Theme.of(context).textTheme.titleMedium),
        const Divider(),
        ...g.news.map((n) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(n))),
        const SizedBox(height: 16),
      ],
      if (g.marketNews.isNotEmpty) ...[
        Text('Transfer piyasası', style: Theme.of(context).textTheme.titleMedium),
        const Divider(),
        ...g.marketNews.take(5).map((n) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(n))),
        const SizedBox(height: 16),
      ],
      Builder(builder: (context) {
        final up = g.upcoming(6);
        if (up.length <= 1) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Yaklaşan maçlar', style: Theme.of(context).textTheme.titleMedium),
          const Divider(),
          for (final f in up.skip(1))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('Hafta ${f.week}:  ${g.teamName(f.home)} – ${g.teamName(f.away)}'),
            ),
          const SizedBox(height: 16),
        ]);
      }),
      if (g.lastResults.isNotEmpty) ...[
        Text('Son hafta sonuçları', style: Theme.of(context).textTheme.titleMedium),
        const Divider(),
        ...g.lastResults.map((r) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(r))),
      ],
    ]);
  }

  // ---- Tablo & Istatistikler ----
  int _tableSubTab = 0; // 0: Puan Tablosu, 1: Gol Krallığı, 2: Asist Krallığı, 3: Haftanın 11'i

  Widget _tableTab() {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Lig Tablosu')),
            ButtonSegment(value: 1, label: Text('Gol Krallığı')),
            ButtonSegment(value: 2, label: Text('Asist')),
            ButtonSegment(value: 3, label: Text('Haftanın 11\'i')),
          ],
          selected: {_tableSubTab},
          onSelectionChanged: (v) => setState(() => _tableSubTab = v.first),
        ),
      ),
      Expanded(
        child: _tableSubTab == 0
            ? _standingsList()
            : _tableSubTab == 1
                ? _topScorersList()
                : _tableSubTab == 2
                    ? _topAssistersList()
                    : _teamOfTheWeekView(),
      ),
    ]);
  }

  Widget _standingsList() {
    final st = g.standings();
    return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          SizedBox(width: 24, child: Text('#')),
          SizedBox(width: 32),
          Expanded(child: Text('Takım')),
          SizedBox(width: 28, child: Text('O')),
          SizedBox(width: 38, child: Text('AV')),
          SizedBox(width: 32, child: Text('P')),
        ]),
      ),
      const Divider(),
      for (int i = 0; i < st.length; i++)
        Container(
          color: st[i].teamId == g.teamId ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.35) : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            SizedBox(width: 24, child: Text('${i + 1}')),
            TeamBadge(name: g.teamName(st[i].teamId), size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.teamName(st[i].teamId), overflow: TextOverflow.ellipsis),
                FormDots(form: g.formOf(st[i].teamId)),
              ]),
            ),
            SizedBox(width: 28, child: Text('${st[i].played}')),
            SizedBox(width: 38, child: Text('${st[i].gd}')),
            SizedBox(width: 32, child: Text('${st[i].points}', style: const TextStyle(fontWeight: FontWeight.bold))),
          ]),
        ),
    ]);
  }

  Widget _topScorersList() {
    final scorers = g.topScorers(count: 15);
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: scorers.length,
      itemBuilder: (c, i) {
        final p = scorers[i];
        final isMine = p.teamId == g.teamId;
        return ListTile(
          dense: true,
          leading: CircleAvatar(
            backgroundColor: i == 0 ? Colors.amber.shade700 : (i < 3 ? Colors.grey.shade700 : Colors.white10),
            child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          ),
          title: Text(p.name, style: TextStyle(fontWeight: isMine ? FontWeight.bold : FontWeight.normal)),
          subtitle: Text('${p.position} • ${g.teamName(p.teamId)} • ${p.appearances} maç'),
          trailing: Text('⚽ ${p.goalsScored}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          onTap: () => _showPlayerProfile(p),
        );
      },
    );
  }

  Widget _topAssistersList() {
    final assisters = g.topAssisters(count: 15);
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: assisters.length,
      itemBuilder: (c, i) {
        final p = assisters[i];
        final isMine = p.teamId == g.teamId;
        return ListTile(
          dense: true,
          leading: CircleAvatar(
            backgroundColor: i == 0 ? Colors.blue.shade700 : (i < 3 ? Colors.grey.shade700 : Colors.white10),
            child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          ),
          title: Text(p.name, style: TextStyle(fontWeight: isMine ? FontWeight.bold : FontWeight.normal)),
          subtitle: Text('${p.position} • ${g.teamName(p.teamId)} • ${p.appearances} maç'),
          trailing: Text('🎯 ${p.assists}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          onTap: () => _showPlayerProfile(p),
        );
      },
    );
  }

  Widget _teamOfTheWeekView() {
    final totw = g.teamOfTheWeek();
    return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
      const Padding(
        padding: EdgeInsets.all(12),
        child: Center(
          child: Text('🌟 Ligde Haftanın En İyi 11\'i', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ),
      TacticalPitchView(
        formation: g.formation,
        xiPlayers: totw,
        captainId: 0,
        onSwap: (_, __) {},
        onTapPlayer: (p) => _showPlayerProfile(p),
      ),
      for (final p in totw)
        ListTile(
          dense: true,
          leading: Text(p.grp, style: const TextStyle(fontWeight: FontWeight.bold)),
          title: Text(p.name),
          subtitle: Text('${g.teamName(p.teamId)} • CA ${p.ca} • ⚽ ${p.goalsScored} Gol • 🎯 ${p.assists} Asist'),
          onTap: () => _showPlayerProfile(p),
        ),
    ]);
  }

  void _showPlayerProfile(Player p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                  child: Text(p.grp, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    Text('${p.position} • ${g.teamName(p.teamId)}${p.isLoan == 1 ? ' (Kiralık)' : ''}'),
                  ]),
                ),
                Text('CA: ${p.ca}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.greenAccent)),
              ]),
              const Divider(height: 24),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _profileStat('Maç', '${p.appearances}'),
                _profileStat('Gol', '${p.goalsScored}'),
                _profileStat('Asist', '${p.assists}'),
                _profileStat('Moral', '${moodEmoji(p.morale)} ${p.morale}'),
              ]),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _profileStat('Bitiricilik', '${p.finishing}'),
                _profileStat('Pas', '${p.passing}'),
                _profileStat('Müdahale', '${p.tackling}'),
                _profileStat('Vizyon', '${p.vision}'),
              ]),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                _profileStat('Yaş', '${p.age}'),
                _profileStat('Piyasa Değeri', money(p.value)),
                _profileStat('Yıllık Maaş', money(p.wage)),
                _profileStat('Sözleşme', '${p.contract} Yıl'),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileStat(String title, String val) {
    return Column(children: [
      Text(val, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(height: 2),
      Text(title, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]);
  }

  // ---- Taktik / Kadro ----
  Future<void> _pickStarter(Player out) async {
    final xiIds = g.myXI.map((p) => p.id).toSet();
    final cands = g.squad(g.teamId).where((p) => p.grp == out.grp && !xiIds.contains(p.id)).toList()
      ..sort((a, b) {
        final c = (b.available ? 1 : 0).compareTo(a.available ? 1 : 0);
        return c != 0 ? c : b.ca.compareTo(a.ca);
      });
    final picked = await showModalBottomSheet<Player>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), shrinkWrap: true, children: [
          ListTile(title: Text('${out.name} yerine'), subtitle: const Text('Aynı mevkiden bir oyuncu seçin')),
          if (cands.isEmpty) const ListTile(title: Text('Başka oyuncu yok')),
          for (final p in cands)
            ListTile(
              dense: true,
              title: Text(p.name),
              subtitle: Text('${p.position} • ${p.age} yaş • Kond. ${p.stamina}${_statusText(p)}'),
              trailing: Text('${p.ca}', style: const TextStyle(fontWeight: FontWeight.bold)),
              onTap: () => Navigator.of(ctx).pop(p),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    final err = await g.swapStarter(out, picked);
    if (!mounted) return;
    if (err != null) snack(context, err);
    setState(() {});
  }

  Future<void> _onTacticalSwap(int draggedId, int targetId) async {
    final err = await g.swapAnyXI(draggedId, targetId);
    if (!mounted) return;
    if (err != null) {
      snack(context, err);
    } else {
      snack(context, 'Oyuncular yer değiştirdi');
    }
    setState(() {});
  }

  String _statusText(Player p) {
    if (p.injuryWeeks > 0) return '  🩹 sakat (${p.injuryWeeks} hf)';
    if (p.banWeeks > 0) return '  🟥 cezalı (${p.banWeeks} maç)';
    if (p.yellows > 0) return '  🟨 ${p.yellows}';
    return '';
  }

  Widget _tacticTab() {
    final xi = g.myXI;
    final xiIds = xi.map((p) => p.id).toSet();
    final bench = g.myBench;
    final benchIds = bench.map((p) => p.id).toSet();
    final reserves = g.squad(g.teamId).where((p) => !xiIds.contains(p.id) && !benchIds.contains(p.id)).toList()
      ..sort((a, b) => b.ca.compareTo(a.ca));
    const order = {'GK': 0, 'DEF': 1, 'MID': 2, 'FWD': 3};
    final xiSorted = [...xi]..sort((a, b) => (order[a.grp] ?? 9).compareTo(order[b.grp] ?? 9));

    Widget playerTile(Player p, {bool inXI = false}) {
      final isCap = p.id == g.captainId;
      final tile = ListTile(
        dense: true,
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: inXI ? Colors.green.shade800 : Colors.blueGrey.shade800,
          child: Text(p.grp, style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        title: Text(isCap ? '${p.name} ©' : p.name, style: TextStyle(fontWeight: inXI ? FontWeight.bold : FontWeight.normal)),
        subtitle: Text(
            '${p.position} • ${p.age} yaş • ⚽ ${p.goalsScored} • ${moodEmoji(p.morale)} ${p.morale} • S:${p.contract}y${_statusText(p)}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${p.ca}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(width: 8),
            const Icon(Icons.drag_indicator, size: 20, color: Colors.white38),
          ],
        ),
        onTap: () => inXI ? _pickStarter(p) : _showPlayerProfile(p),
        onLongPress: () => _showPlayerProfile(p),
      );

      return DragTarget<int>(
        onAcceptWithDetails: (details) {
          if (details.data != p.id) {
            _onTacticalSwap(details.data, p.id);
          }
        },
        builder: (context, candidateData, rejectedData) {
          final isHovered = candidateData.isNotEmpty;
          return Container(
            color: isHovered ? Colors.amber.withValues(alpha: 0.2) : null,
            child: Draggable<int>(
              data: p.id,
              feedback: Material(
                color: Colors.transparent,
                child: Container(
                  width: MediaQuery.of(context).size.width * 0.8,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 10, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Text('${p.name} (${p.grp} • ${p.ca})', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              childWhenDragging: Opacity(opacity: 0.3, child: tile),
              child: tile,
            ),
          );
        },
      );
    }

    return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(children: [
          const Text('Diziliş: ', style: TextStyle(fontWeight: FontWeight.bold)),
          DropdownButton<String>(
            value: g.formation.name,
            items: [for (final f in kFormations) DropdownMenuItem(value: f.name, child: Text(f.name))],
            onChanged: (v) async {
              if (v == null) return;
              await g.setFormation(formationByName(v));
              if (mounted) setState(() {});
            },
          ),
          const Spacer(),
          TextButton.icon(
            icon: const Icon(Icons.auto_fix_high, size: 16),
            onPressed: () async {
              await g.autoPickLineup();
              if (mounted) setState(() {});
            },
            label: const Text('Otomatik seç'),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SegmentedButton<Mentality>(
          segments: [for (final m in Mentality.values) ButtonSegment(value: m, label: Text(m.label))],
          selected: {g.mentality},
          onSelectionChanged: (v) async {
            await g.setMentality(v.first);
            if (mounted) setState(() {});
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: SegmentedButton<Pressing>(
          segments: [for (final p in Pressing.values) ButtonSegment(value: p, label: Text(p.label))],
          selected: {g.pressing},
          onSelectionChanged: (v) async {
            await g.setPressing(v.first);
            if (mounted) setState(() {});
          },
        ),
      ),
      const SizedBox(height: 12),
      // Sahada görsel dizilim ve sürükle bırak
      TacticalPitchView(
        formation: g.formation,
        xiPlayers: xi,
        captainId: g.captainId,
        onSwap: _onTacticalSwap,
        onTapPlayer: (Player p) => _pickStarter(p),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(
          children: [
            Icon(Icons.touch_app, size: 16, color: Colors.amber),
            SizedBox(width: 6),
            Text(
              'İpucu: Sahadaki veya listedeki oyuncuları sürükleyip bırakarak takas edin.',
              style: TextStyle(fontSize: 12, color: Colors.amber),
            ),
          ],
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Text('İlk 11', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      for (final p in xiSorted) playerTile(p, inXI: true),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Text('Yedekler', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      for (final p in bench) playerTile(p),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Text('Kadro dışı', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      for (final p in reserves) playerTile(p),
    ]);
  }

  // ---- Haberler Sayfasi ----
  Widget _newsTab() {
    final hasClubNews = g.news.isNotEmpty;
    final hasMarketNews = g.marketNews.isNotEmpty;
    final hasResults = g.lastResults.isNotEmpty;

    if (!hasClubNews && !hasMarketNews && !hasResults) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.feed_outlined, size: 64, color: Colors.white24),
              SizedBox(height: 12),
              Text('Henüz yeni bir haber veya gelişme yok.', style: TextStyle(color: Colors.white54)),
              SizedBox(height: 6),
              Text('Haftalık maçlar oynandıkça transfer ve kulüp haberleri burada yer alacaktır.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 12)),
            ],
          ),
        ),
      );
    }

    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      if (hasClubNews) ...[
        Row(children: [
          const Icon(Icons.notifications_active, color: Colors.amber, size: 20),
          const SizedBox(width: 8),
          Text('Kulüp & Kadro Gelişmeleri', style: Theme.of(context).textTheme.titleMedium),
        ]),
        const Divider(),
        for (final n in g.news)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.blueAccent),
              title: Text(n),
            ),
          ),
        const SizedBox(height: 16),
      ],
      if (hasMarketNews) ...[
        Row(children: [
          const Icon(Icons.swap_horizontal_circle, color: Colors.greenAccent, size: 20),
          const SizedBox(width: 8),
          Text('Transfer Piyasası & Lig Haberleri', style: Theme.of(context).textTheme.titleMedium),
        ]),
        const Divider(),
        for (final m in g.marketNews)
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.paid_outlined, color: Colors.green),
              title: Text(m),
            ),
          ),
        const SizedBox(height: 16),
      ],
      if (hasResults) ...[
        Row(children: [
          const Icon(Icons.scoreboard, color: Colors.lightBlue, size: 20),
          const SizedBox(width: 8),
          Text('Geçen Hafta Sonuçları', style: Theme.of(context).textTheme.titleMedium),
        ]),
        const Divider(),
        for (final r in g.lastResults)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(r, style: const TextStyle(fontSize: 14)),
          ),
      ],
    ]);
  }


  // ---- Transfer ----
  String filter = 'ALL';
  String transferMode = 'BUY'; // 'BUY', 'LOAN', 'FREE'

  Widget _transferTab() {
    final others = g.players.where((p) {
      if (p.teamId == g.teamId) return false;
      if (filter != 'ALL' && p.grp != filter) return false;
      if (transferMode == 'FREE') return p.contract <= 1;
      if (transferMode == 'LOAN') return p.age <= 23 && p.ca >= 50;
      return true;
    }).toList()
      ..sort((a, b) => b.ca.compareTo(a.ca));
    final list = others.take(60).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'BUY', label: Text('Satın Al')),
            ButtonSegment(value: 'LOAN', label: Text('Kirala (Gençler)')),
            ButtonSegment(value: 'FREE', label: Text('Sözleşmesi Bitenler')),
          ],
          selected: {transferMode},
          onSelectionChanged: (v) => setState(() => transferMode = v.first),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Wrap(spacing: 6, children: [
          for (final f in ['ALL', 'GK', 'DEF', 'MID', 'FWD'])
            ChoiceChip(label: Text(f), selected: filter == f, onSelected: (_) => setState(() => filter = f)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Align(alignment: Alignment.centerLeft, child: Text('Kulüp Bütçesi: ${money(g.myTeam.budget)}', style: const TextStyle(fontWeight: FontWeight.bold))),
      ),
      Expanded(
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: list.length,
          itemBuilder: (c, i) {
            final p = list[i];
            return ListTile(
              dense: true,
              title: Text('${p.name}  (${p.ca})'),
              subtitle: Text('${p.grp} • ${p.age} yaş • ${g.teamName(p.teamId)}${p.contract <= 1 ? ' • ⚠️ 1 yıl sözleşme' : ''}'),
              trailing: transferMode == 'LOAN'
                  ? FilledButton.tonal(
                      onPressed: () async {
                        final err = await g.loanPlayer(p);
                        if (!mounted) return;
                        setState(() {});
                        snack(context, err ?? '${p.name} kiralandı');
                      },
                      child: Text('Kirala: ${money(g.loanFee(p))}'),
                    )
                  : FilledButton.tonal(
                      onPressed: () async {
                        final err = await g.buy(p);
                        if (!mounted) return;
                        setState(() {});
                        snack(context, err ?? '${p.name} transfer edildi');
                      },
                      child: Text(money(g.buyPrice(p))),
                    ),
              onTap: () => _showPlayerProfile(p),
            );
          },
        ),
      ),
    ]);
  }

  // ---- Yonetim (Faz 2) ----
  Widget _boardCard({bool compact = false}) {
    final s = g.satisfaction;
    final color = s >= 60 ? Colors.green : (s >= 35 ? Colors.orange : Colors.red);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.groups, size: 18),
            const SizedBox(width: 6),
            Text('Yönetim: ${satisfactionLabel(s)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const Spacer(),
            Text('${s.round()}/100'),
          ]),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: s / 100, color: color, minHeight: 8),
          const SizedBox(height: 6),
          Text('Hedef: ${g.targetText} (${g.target}. veya daha iyi) • şu an ${g.myPos}. sıra'),
          if (!compact) ...[
            const SizedBox(height: 10),
            for (final o in g.objectives) _objectiveTile(o),
          ],
        ]),
      ),
    );
  }

  Widget _objectiveTile(Objective o) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(o.done ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 16, color: o.done ? Colors.green : null),
            const SizedBox(width: 6),
            Expanded(child: Text(o.title)),
          ]),
          const SizedBox(height: 3),
          LinearProgressIndicator(value: o.progress, minHeight: 5),
          Text(o.detail, style: Theme.of(context).textTheme.bodySmall),
        ]),
      );

  Widget _offersList() => Column(children: [
        for (final o in g.offers)
          Card(
            child: ListTile(
              leading: TeamBadge(name: o.club.name, size: 36),
              title: Text(o.club.name),
              subtitle: Text('${o.club.country} – ${o.club.leagueName}\n${o.reason} • itibar ${o.prestige.round()}'),
              isThreeLine: true,
              trailing: FilledButton.tonal(
                onPressed: busy ? null : () => _confirmOffer(o),
                child: const Text('Kabul'),
              ),
            ),
          ),
      ]);

  Future<void> _confirmOffer(Offer o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${o.club.name} teklifi'),
        content: Text('${o.club.country} – ${o.club.leagueName}\nYeni kulüple yeni sezon başlar; mevcut kadronuzdan ayrılırsınız.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Kabul et')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => g.acceptOffer(o));
    if (mounted) setState(() => tab = 0);
  }

  Widget _dismissedScreen() => Scaffold(
        appBar: AppBar(title: Text('${g.myTeam.name} • Sezon ${g.season}')),
        body: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
          const Center(child: Icon(Icons.assignment_late, size: 64)),
          Center(child: Text('Görevden alındınız', style: Theme.of(context).textTheme.headlineSmall)),
          const SizedBox(height: 8),
          Text('Yönetim sonuçlardan memnun değil. ${g.myPos}. sıradasınız, hedef ${g.targetText} (${g.target}.) idi.'),
          const SizedBox(height: 16),
          Text('Gelen teklifler', style: Theme.of(context).textTheme.titleMedium),
          const Divider(),
          _offersList(),
        ]),
      );

  // ---- Kadro gelisimi (Faz 3) ----
  Future<void> _pickCaptain() async {
    final sq = g.squad(g.teamId)..sort((a, b) => leadershipScore(b).compareTo(leadershipScore(a)));
    final picked = await showModalBottomSheet<Player>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), shrinkWrap: true, children: [
          const ListTile(title: Text('Kaptan seç'), subtitle: Text('Tecrübeli ve vizyonlu oyuncular üstte')),
          for (final p in sq.take(12))
            ListTile(
              dense: true,
              title: Text(p.name),
              subtitle: Text('${p.position} • ${p.age} yaş • Vizyon ${p.vision}'),
              trailing: p.id == g.captainId ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(ctx).pop(p),
            ),
        ]),
      ),
    );
    if (picked == null) return;
    await g.setCaptain(picked);
    if (mounted) setState(() {});
  }

  Widget _developmentSection() {
    final cap = g.captain;
    final expiring = g.squad(g.teamId).where((p) => p.contract <= 1).toList()..sort((a, b) => b.ca.compareTo(a.ca));
    final th = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Antrenman odağı', style: th.titleMedium),
      const Divider(),
      SegmentedButton<Training>(
        segments: [for (final t in Training.values) ButtonSegment(value: t, label: Text(t.label))],
        selected: {g.training},
        onSelectionChanged: (v) async {
          await g.setTraining(v.first);
          if (mounted) setState(() {});
        },
      ),
      Padding(padding: const EdgeInsets.only(top: 4), child: Text(g.training.desc, style: th.bodySmall)),
      const SizedBox(height: 12),
      Text('Kaptan', style: th.titleMedium),
      const Divider(),
      ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.shield),
        title: Text(cap?.name ?? '-'),
        subtitle: const Text('Galibiyette morali artırır, mağlubiyette düşüşü azaltır'),
        trailing: TextButton(onPressed: _pickCaptain, child: const Text('Değiştir')),
      ),
      if (g.bids.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Gelen transfer teklifleri', style: th.titleMedium),
        const Divider(),
        for (final b in g.bids)
          Card(
            child: ListTile(
              title: Text('${b.team.name} → ${b.player.name}'),
              subtitle: Text('Teklif ${money(b.price)} (değer ${money(b.player.value)})'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                TextButton(
                  onPressed: () async {
                    g.rejectBid(b);
                    if (mounted) setState(() {});
                  },
                  child: const Text('Reddet'),
                ),
                FilledButton.tonal(
                  onPressed: () async {
                    final err = await g.acceptBid(b);
                    if (!mounted) return;
                    setState(() {});
                    snack(context, err ?? '${b.player.name} satıldı');
                  },
                  child: const Text('Kabul'),
                ),
              ]),
            ),
          ),
      ],
      const SizedBox(height: 8),
      Text('Sözleşmesi sezon sonunda bitenler', style: th.titleMedium),
      const Divider(),
      if (expiring.isEmpty) const Text('Sözleşmesi bitecek oyuncu yok.'),
      for (final p in expiring)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('${p.name} (${p.ca}) ${moodEmoji(p.morale)}'),
          subtitle: Text('${p.age} yaş • maaş ${money(p.wage)} • imza parası ${money(signingFee(p.wage))}'),
          trailing: FilledButton.tonal(
            onPressed: () async {
              final err = await g.renewContract(p);
              if (!mounted) return;
              setState(() {});
              snack(context, err ?? '${p.name} sözleşmesi yenilendi');
            },
            child: const Text('Yenile'),
          ),
        ),
    ]);
  }

  Widget _careerList() {
    if (g.careerLog.isEmpty) return const Text('Henüz tamamlanmış sezon yok.');
    return Column(children: [
      for (final r in g.careerLog.reversed)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text('Sezon ${r['season']} • ${r['team_name']}'),
          subtitle: Text('${r['league_name']} • ${r['pos']}. sıra (hedef ${r['target']}.) • ${r['note']}'),
        ),
    ]);
  }

  // ---- Kulup: yonetim + tesisler + kupa + finans ----
  Widget _facilitiesSection() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Kulüp Tesisleri ve Gelişim', style: Theme.of(context).textTheme.titleMedium),
      const Divider(),
      Card(
        child: ListTile(
          leading: const Icon(Icons.stadium, size: 36, color: Colors.blueAccent),
          title: Text('Stadyum Seviyesi: ${g.stadiumLevel}/5'),
          subtitle: Text('Bilet geliri çarpanı: %${((1.0 + (g.stadiumLevel - 1) * 0.25) * 100).round()}'),
          trailing: g.stadiumLevel >= 5
              ? const Chip(label: Text('Maksimum'))
              : FilledButton.tonal(
                  onPressed: () async {
                    final err = await g.upgradeStadium();
                    if (!mounted) return;
                    setState(() {});
                    snack(context, err ?? 'Stadyum geliştirildi!');
                  },
                  child: Text('Yükselt: ${money(g.stadiumUpgradeCost)}'),
                ),
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.fitness_center, size: 36, color: Colors.greenAccent),
          title: Text('Altyapı Tesisleri: ${g.facilityLevel}/5'),
          subtitle: const Text('Genç oyuncu gelişimi ve antrenman verimi artar'),
          trailing: g.facilityLevel >= 5
              ? const Chip(label: Text('Maksimum'))
              : FilledButton.tonal(
                  onPressed: () async {
                    final err = await g.upgradeFacility();
                    if (!mounted) return;
                    setState(() {});
                    snack(context, err ?? 'Altyapı tesisleri geliştirildi!');
                  },
                  child: Text('Yükselt: ${money(g.facilityUpgradeCost)}'),
                ),
        ),
      ),
    ]);
  }

  Widget _cupSection() {
    final roundNames = ['Çeyrek Final', 'Yarı Final', 'Büyük Final', 'Kupa Şampiyonu!'];
    final currentRoundName = roundNames[(g.cupRound - 1).clamp(0, 3)];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.emoji_events, color: Colors.amber, size: 24),
        const SizedBox(width: 8),
        Text('Ulusal Lig Kupası', style: Theme.of(context).textTheme.titleMedium),
        const Spacer(),
        Text('Kazanılan Kupalar: 🏆 ${g.totalTrophiesWon}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
      ]),
      const Divider(),
      Card(
        color: Colors.amber.withValues(alpha: 0.08),
        child: ListTile(
          leading: const Icon(Icons.military_tech, size: 36, color: Colors.amber),
          title: Text('Mevcut Durum: $currentRoundName'),
          subtitle: Text(g.cupEliminated
              ? 'Bu sezon elendiniz. Gelecek sezon tekrar katılacaksınız.'
              : g.cupRound > 3
                  ? 'Kupayı bu sezon müzenize götürdünüz!'
                  : 'Sıradaki Kupa Maçını Oyna'),
          trailing: (g.cupEliminated || g.cupRound > 3)
              ? null
              : FilledButton(
                  onPressed: () {
                    final res = g.playCupMatch();
                    if (!mounted) return;
                    setState(() {});
                    if (res != null) {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Kupa Maçı Sonucu'),
                          content: Text(res),
                          actions: [FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Tamam'))],
                        ),
                      );
                    }
                  },
                  child: const Text('Kupa Maçı Yap'),
                ),
        ),
      ),
    ]);
  }

  Widget _clubTab() {
    final squad = g.squad(g.teamId)..sort((a, b) => b.value.compareTo(a.value));
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      _boardCard(),
      const SizedBox(height: 12),
      _cupSection(),
      const SizedBox(height: 12),
      _facilitiesSection(),
      const SizedBox(height: 12),
      _developmentSection(),
      const SizedBox(height: 12),
      Text('Kariyer geçmişi', style: Theme.of(context).textTheme.titleMedium),
      const Divider(),
      _careerList(),
      const SizedBox(height: 12),
      Text('Finans', style: Theme.of(context).textTheme.titleMedium),
      const Divider(),
      Card(
        child: ListTile(title: const Text('Bütçe'), trailing: Text(money(g.myTeam.budget))),
      ),
      Card(
        child: ListTile(title: const Text('Kadro değeri'), trailing: Text(money(g.squadValue(g.teamId)))),
      ),
      Card(
        child: ListTile(title: const Text('Yıllık maaş gideri'), trailing: Text(money(g.squadWages(g.teamId)))),
      ),
      const SizedBox(height: 12),
      Text('Oyuncu sat (değerin %80\'i)', style: Theme.of(context).textTheme.titleMedium),
      const Divider(),
      for (final p in squad)
        ListTile(
          dense: true,
          title: Text('${p.name}  (${p.ca})'),
          subtitle: Text('${p.grp} • ${p.age} yaş • ⚽ ${p.goalsScored} Gol • 🎯 ${p.assists} Asist'),
          trailing: OutlinedButton(
            onPressed: () async {
              final err = await g.sell(p);
              if (!mounted) return;
              setState(() {});
              snack(context, err ?? '${p.name} satıldı');
            },
            child: Text(money(g.sellPrice(p))),
          ),
          onTap: () => _showPlayerProfile(p),
        ),
    ]);
  }
}
