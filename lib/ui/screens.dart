import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/career.dart';
import '../core/club.dart';
import '../core/engine.dart';
import '../core/euro.dart';
import '../core/extras.dart';
import '../core/game_state.dart';
import '../core/manager.dart';
import '../core/match.dart';
import '../core/matchday.dart';
import '../core/settings.dart';
import 'settings_screen.dart';
import '../core/news.dart';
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
  int tab = -1; // -1: ana sayfa (menü); 0..5: bölümler
  bool busy = false;
  GameState get g => widget.game;

  static const _sectionNames = ['Maç', 'Tablo ve İstatistik', 'Taktik', 'Haberler', 'Transfer', 'Kulüp', 'Fikstür'];
  int _lastUnread = 0;
  int _lastWeek = 0;
  int _lastSeason = 0;

  @override
  void initState() {
    super.initState();
    _lastUnread = g.unreadCount;
    _lastWeek = g.week;
    _lastSeason = g.season;
  }

  /// Gün (hafta) geçerken yeni haber geldiyse rahatsız etmeyen kısa bir tık sesi.
  void _checkNewsSound() {
    final u = g.unreadCount;
    final dayPassed = g.week != _lastWeek || g.season != _lastSeason;
    if (dayPassed && u > _lastUnread && g.soundOn) {
      SystemSound.play(SystemSoundType.click);
      if (AppSettings.instance.haptics) HapticFeedback.selectionClick();
    }
    _lastUnread = u;
    _lastWeek = g.week;
    _lastSeason = g.season;
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() => busy = true);
    await f();
    if (mounted) setState(() => busy = false);
  }

  void _openSection(int i) => setState(() => tab = i);

  Future<void> _closeSection() async {
    if (tab == 3) await g.markAllRead();
    if (mounted) setState(() => tab = -1);
  }

  @override
  Widget build(BuildContext context) {
    if (g.sacked) return _dismissedScreen();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkNewsSound();
    });
    final unread = g.unreadCount;
    final inHub = tab < 0;
    final pages = [_matchTab(), _tableTab(), _tacticTab(), _newsTab(), _transferTab(), _clubTab(), _fixtureTab()];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (tab >= 0) {
          _closeSection();
        } else {
          _confirmExitToMainMenu();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: inHub ? null : IconButton(icon: const Icon(Icons.arrow_back), onPressed: _closeSection),
          title: Text(inHub ? '${g.myTeam.name} • Sezon ${g.season}' : _sectionNames[tab]),
          actions: [
            IconButton(
              tooltip: 'Haberler',
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: Icon(unread > 0 ? Icons.mark_email_unread : Icons.mail_outline,
                    color: unread > 0 ? Colors.amber : null),
              ),
              onPressed: () {
                if (tab != 3) _openSection(3);
              },
            ),
            if (inHub)
              IconButton(
                icon: const Icon(Icons.home_outlined),
                tooltip: 'Kayıt / Ana Menü',
                onPressed: () => _confirmExitToMainMenu(),
              ),
          ],
          bottom: busy ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator()) : null,
        ),
        body: inHub ? _hub() : pages[tab],
      ),
    );
  }

  // ---- Ana sayfa (menü) ----
  Widget _menuTile(IconData icon, String label, VoidCallback onTap, {bool alert = false, int badge = 0}) {
    final color = alert ? Colors.amber : null;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Badge(
              isLabelVisible: badge > 0,
              label: Text('$badge'),
              child: Icon(icon, size: 30, color: color),
            ),
            const SizedBox(height: 6),
            Text(label, style: TextStyle(color: color, fontWeight: alert ? FontWeight.bold : FontWeight.normal)),
          ]),
        ),
      ),
    );
  }

  Widget _hub() {
    final next = g.myFixture(g.week);
    final unread = g.unreadCount;
    final over = g.seasonOver;
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(over ? 'Sezon bitti' : 'Hafta ${g.week} / ${g.totalWeeks}',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            if (!over)
              next == null
                  ? const Text('Bu hafta maçınız yok (bay).')
                  : Row(children: [
                      TeamBadge(name: g.teamName(next.home), size: 26),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${g.teamName(next.home)} – ${g.teamName(next.away)}')),
                    ]),
            const SizedBox(height: 8),
            Wrap(spacing: 16, runSpacing: 4, children: [
              Text('Sıra: ${g.myPos}. (hedef ${g.target}.)'),
              Text('Bütçe: ${money(g.myTeam.budget)}'),
              Text('Yönetim: ${g.satisfaction.round()}/100'),
            ]),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      if (over)
        FilledButton.icon(
          onPressed: () => _openSection(0),
          icon: const Icon(Icons.emoji_events),
          label: const Text('Sezon Sonu'),
        )
      else ...[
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
      ],
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.7,
        children: [
          _menuTile(Icons.sports_soccer, 'Maç', () => _openSection(0)),
          _menuTile(Icons.leaderboard, 'Tablo', () => _openSection(1)),
          _menuTile(Icons.dashboard_customize, 'Taktik', () => _openSection(2)),
          _menuTile(unread > 0 ? Icons.mark_email_unread : Icons.mail_outline, 'Haberler', () => _openSection(3),
              alert: unread > 0, badge: unread),
          _menuTile(Icons.swap_horiz, 'Transfer', () => _openSection(4)),
          _menuTile(Icons.business, 'Kulüp', () => _openSection(5)),
          _menuTile(Icons.calendar_month, 'Fikstür', () => _openSection(6)),
          _menuTile(Icons.save_outlined, 'Kayıt / Ana Menü', _confirmExitToMainMenu),
          _menuTile(Icons.settings, 'Ayarlar', () {
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => SettingsScreen(game: g, slot: widget.slot)))
                .then((_) {
              if (mounted) setState(() {});
            });
          }),
        ],
      ),
    ]);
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
        _summaryCard(),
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
      if (next != null) _opponentCard(),
      _pressCard(),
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
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Lig Tablosu')),
              ButtonSegment(value: 1, label: Text('Gol Krallığı')),
              ButtonSegment(value: 2, label: Text('Asist')),
              ButtonSegment(value: 3, label: Text('Haftanın 11\'i')),
              ButtonSegment(value: 4, label: Text('Grafik')),
            ],
            selected: {_tableSubTab},
            onSelectionChanged: (v) => setState(() => _tableSubTab = v.first),
          ),
        ),
      ),
      Expanded(
        child: _tableSubTab == 0
            ? _standingsList()
            : _tableSubTab == 1
                ? _topScorersList()
                : _tableSubTab == 2
                    ? _topAssistersList()
                    : _tableSubTab == 3
                        ? _teamOfTheWeekView()
                        : _chartsView(),
      ),
    ]);
  }

  Widget _chartBlock(String title, Widget chart, {String? note}) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            chart,
            if (note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(note, style: const TextStyle(fontSize: 12, color: Colors.white54))),
          ]),
        ),
      );

  Widget _chartsView() {
    final ws = weeklySeries(g.fixtures, g.teamId, g.teams.map((t) => t.id).toList(), {for (final t in g.teams) t.id: t.name});
    final seasons = [for (final r in g.careerLog) (r['pos'] as int?)?.toDouble()].whereType<double>().toList();
    return ListView(padding: const EdgeInsets.all(12), physics: const AlwaysScrollableScrollPhysics(), children: [
      if (ws.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('İlk maçtan sonra grafikler burada görünür.')))
      else ...[
        _chartBlock('Puan (hafta hafta)', SparkLine(values: ws.points), note: '${ws.points.last.toInt()} puan'),
        _chartBlock('Lig sırası', SparkLine(values: ws.positions, invert: true, color: Colors.amber),
            note: 'Şu an ${ws.positions.last.toInt()}. sıra (yukarı = daha iyi)'),
        _chartBlock('Gol (yeşil atılan, kırmızı yenilen)', SparkLine(values: ws.gf, second: ws.ga),
            note: 'Atılan ${ws.gf.last.toInt()} • Yenilen ${ws.ga.last.toInt()}'),
      ],
      if (seasons.length >= 2)
        _chartBlock('Sezonlar arası bitiş sırası', SparkLine(values: seasons, invert: true, color: Colors.lightBlueAccent),
            note: 'Son sezon ${seasons.last.toInt()}. sıra')
      else
        const Padding(padding: EdgeInsets.all(8), child: Text('Sezonlar arası grafik için en az 2 tamamlanmış sezon gerekir.', style: TextStyle(color: Colors.white54))),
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
              if (p.teamId == g.teamId)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('Potansiyel: ${'★' * ((p.pa - 40) ~/ 10).clamp(1, 5).toInt()}  (en fazla ${p.pa})'),
                ),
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
              if (p.teamId == g.teamId)
                FutureBuilder<List<Map<String, Object?>>>(
                  future: g.gdb.playerHistory(p.id),
                  builder: (ctx, snap) {
                    final rows = snap.data ?? const <Map<String, Object?>>[];
                    if (rows.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Sezon geçmişi', style: TextStyle(fontWeight: FontWeight.bold)),
                        if (rows.length >= 2) ...[
                          const SizedBox(height: 6),
                          SparkLine(
                            values: [for (final r in rows.reversed) ((r['ca'] as int?) ?? 0).toDouble(), p.ca.toDouble()],
                            height: 56,
                          ),
                          const Text('Gelişim (CA)', style: TextStyle(fontSize: 11, color: Colors.white38)),
                        ],
                        for (final r in rows)
                          Text('Sezon ${r['season']}: ${r['team_name']} • ${r['apps']} maç • ${r['goals']} gol • ${r['assists']} asist • CA ${r['ca']}',
                              style: const TextStyle(fontSize: 12, color: Colors.white70)),
                      ]),
                    );
                  },
                ),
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
      _takersCard(),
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

  // ---- Haberler (gelen kutusu) ----
  String newsFilter = 'ALL';

  Widget _newsTab() {
    final items = g.inbox.where((n) => newsFilter == 'ALL' || n.kind.name == newsFilter).toList();
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 6, children: [
        ChoiceChip(label: const Text('Tümü'), selected: newsFilter == 'ALL', onSelected: (_) => setState(() => newsFilter = 'ALL')),
        for (final k in NewsKind.values)
          ChoiceChip(
              label: Text(k.label), selected: newsFilter == k.name, onSelected: (_) => setState(() => newsFilter = k.name)),
      ]),
      const SizedBox(height: 8),
      if (g.lastResults.isNotEmpty)
        Card(
          child: ExpansionTile(
            leading: const Icon(Icons.scoreboard, color: Colors.lightBlue),
            title: const Text('Geçen hafta sonuçları'),
            children: [
              for (final r in g.lastResults)
                Padding(padding: const EdgeInsets.fromLTRB(16, 2, 16, 6), child: Align(alignment: Alignment.centerLeft, child: Text(r))),
            ],
          ),
        ),
      if (items.isEmpty)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Center(
            child: Text('Henüz haber yok. Maçlar oynandıkça kulüp, transfer ve medya haberleri burada görünür.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
          ),
        ),
      for (final n in items)
        Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: Icon(n.read ? Icons.drafts_outlined : Icons.mark_email_unread,
                color: n.read ? Colors.white38 : Colors.amber),
            title: Text(n.text,
                style: TextStyle(
                    color: n.read ? null : Colors.amber, fontWeight: n.read ? FontWeight.normal : FontWeight.bold)),
            subtitle: Text('Sezon ${n.season} • Hafta ${n.week} • ${n.kind.label}',
                style: const TextStyle(fontSize: 12, color: Colors.white54)),
          ),
        ),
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
      if (transferMode == 'WATCH') return g.watch.contains(p.id);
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
            ButtonSegment(value: 'WATCH', label: Text('İzleme')),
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
              leading: IconButton(
                icon: Icon(g.watch.contains(p.id) ? Icons.star : Icons.star_border, color: Colors.amber),
                onPressed: () async {
                  await g.toggleWatch(p);
                  if (mounted) setState(() {});
                },
              ),
              title: Text('${p.name}  (${p.ca}) ${'★' * potentialStars(p.pa)}'),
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
                      onPressed: () => _bargainDialog(p),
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
    if (mounted) setState(() => tab = -1);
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
      _staffCard(true),
      _staffCard(false),
      _scoutCard(),
    ]);
  }

  Widget _scoutCard() {
    final lvl = g.scoutLevel;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.travel_explore, size: 36, color: Colors.lightBlueAccent),
        title: Text('Gözlemci Seviyesi: $lvl/5'),
        subtitle: Text('Haftalık keşif şansı %${20 + 10 * lvl} • izleme listesi: ${g.watch.length} oyuncu'),
        trailing: lvl >= 5
            ? const Chip(label: Text('Maksimum'))
            : FilledButton.tonal(
                onPressed: () async {
                  final err = await g.upgradeScout();
                  if (!mounted) return;
                  setState(() {});
                  snack(context, err ?? 'Gözlemci ağı genişledi!');
                },
                child: Text('Yükselt: ${money(g.scoutCost)}'),
              ),
      ),
    );
  }

  Widget _managerCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.badge, size: 18),
            const SizedBox(width: 6),
            Text('Menajer sözleşmesi', style: Theme.of(context).textTheme.titleSmall),
          ]),
          const SizedBox(height: 6),
          Text('Kalan süre: ${g.mgrYears} sezon • Maaş: ${money(g.mgrWage)}/yıl'),
          Text('Kişisel servet: ${money(g.mgrWealth)}'),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final pct in [0, 10, 25])
              OutlinedButton(
                onPressed: () async {
                  final r = await g.renewManager(pct);
                  if (!mounted) return;
                  setState(() {});
                  snack(context, r);
                },
                child: Text(pct == 0 ? 'Yenile' : 'Yenile +%$pct maaş'),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _sponsorCard() {
    final sp = g.sponsor;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.handshake, size: 18),
            const SizedBox(width: 6),
            Text('Sponsor ve gelir', style: Theme.of(context).textTheme.titleSmall),
          ]),
          const SizedBox(height: 6),
          if (sp != null) Text('${sp.name}: ${sp.summary}'),
          if (sp == null) ...[
            const Text('Aktif sponsor yok; bir teklif seçin:'),
            for (final o in g.sponsorChoices)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(o.name),
                subtitle: Text(o.summary),
                trailing: FilledButton.tonal(
                  onPressed: () async {
                    await g.acceptSponsor(o);
                    if (mounted) setState(() {});
                  },
                  child: const Text('İmzala'),
                ),
              ),
          ],
          const SizedBox(height: 8),
          const Text('Bilet fiyatı (gelir ↔ taraftar memnuniyeti)'),
          SegmentedButton<int>(
            segments: [for (var i = 0; i < 3; i++) ButtonSegment(value: i, label: Text(kTicketLabels[i]))],
            selected: {g.ticketLevel},
            onSelectionChanged: (v) async {
              await g.setTicket(v.first);
              if (mounted) setState(() {});
            },
          ),
          if (g.budgetHistory.length >= 2) ...[
            const SizedBox(height: 10),
            Text('Bütçe (bu sezon)', style: Theme.of(context).textTheme.bodySmall),
            SparkLine(values: [for (final b in g.budgetHistory) b / 1000000.0], color: Colors.lightGreenAccent),
          ],
        ]),
      ),
    );
  }

  Widget _u19Card() {
    final played = g.u19W + g.u19D + g.u19L;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.child_care, size: 32, color: Colors.tealAccent),
        title: Text('U19 takımı: ${g.u19Points} puan'),
        subtitle: Text(played == 0
            ? 'Genç oyuncular (≤19 yaş), ilk 11 dışında kalırsa %40 hızlı gelişir.'
            : 'O$played G${g.u19W} B${g.u19D} M${g.u19L} • ${g.u19Gf}-${g.u19Ga}\nİlk 11 dışındaki ≤19 yaş oyuncular %40 hızlı gelişir.'),
        isThreeLine: played > 0,
      ),
    );
  }

  Widget _staffCard(bool coach) {
    final lvl = coach ? g.coachLevel : g.doctorLevel;
    return Card(
      child: ListTile(
        leading: Icon(coach ? Icons.sports : Icons.medical_services, size: 36, color: coach ? Colors.orangeAccent : Colors.redAccent),
        title: Text('${coach ? 'Antrenör' : 'Doktor'} Seviyesi: $lvl/5'),
        subtitle: Text(coach ? 'Antrenman gelişimi +%${(lvl - 1) * 8}' : 'Sakatlık süreleri −%${(lvl - 1) * 10}'),
        trailing: lvl >= 5
            ? const Chip(label: Text('Maksimum'))
            : FilledButton.tonal(
                onPressed: () async {
                  final err = await g.upgradeStaff(coach: coach);
                  if (!mounted) return;
                  setState(() {});
                  snack(context, err ?? 'Geliştirildi!');
                },
                child: Text('Yükselt: ${money(coach ? g.coachUpgradeCost : g.doctorUpgradeCost)}'),
              ),
      ),
    );
  }

  Widget _euroSection() {
    if (g.euroComp == EuroComp.none) {
      if (g.euroQual == EuroComp.none) return const SizedBox.shrink();
      return Card(
        child: ListTile(
          leading: Text(g.euroQual.emoji, style: const TextStyle(fontSize: 28)),
          title: Text('Gelecek sezon: ${g.euroQual.label}'),
          subtitle: const Text('Avrupa biletini aldınız.'),
        ),
      );
    }
    final c = g.euroComp;
    final done = g.euroRound > 4;
    final status = g.euroElim
        ? 'Elendiniz (${kEuroRounds[(g.euroRound - 1).clamp(0, 3)]})'
        : done
            ? 'Kupayı kazandınız!'
            : g.canPlayEuro
                ? 'Sıradaki: ${kEuroRounds[g.euroRound - 1]} maçı hazır'
                : 'Sıradaki: ${kEuroRounds[g.euroRound - 1]} • ${g.euroWeekOf(g.euroRound)}. hafta';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: Colors.blue.withValues(alpha: 0.08),
        child: ListTile(
          leading: Text(c.emoji, style: const TextStyle(fontSize: 30)),
          title: Text(c.label),
          subtitle: Text('$status • Avrupa kupaları: 🏆 ${g.euroTitles}'),
          trailing: g.canPlayEuro
              ? FilledButton(
                  onPressed: () {
                    final res = g.playEuroMatch();
                    if (!mounted) return;
                    setState(() {});
                    if (res != null) {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text(c.label),
                          content: Text(res),
                          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Tamam'))],
                        ),
                      );
                    }
                  },
                  child: const Text('Oyna'),
                )
              : null,
        ),
      ),
    );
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
                  : g.canPlayCup
                      ? 'Sıradaki Kupa Maçını Oyna'
                      : 'Sıradaki tur ${g.cupWeek(g.cupRound)}. haftada oynanır'),
          trailing: (g.cupEliminated || g.cupRound > 3)
              ? null
              : FilledButton(
                  onPressed: !g.canPlayCup
                      ? null
                      : () {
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

  // ---- Penalti / duran top atici secimi ----
  Widget _takersCard() {
    final sq = [...g.squad(g.teamId)]..sort((a, b) => b.finishing.compareTo(a.finishing));
    Widget picker(String label, int current, void Function(int) onPick) {
      return Row(children: [
        Expanded(child: Text(label)),
        DropdownButton<int>(
          value: sq.any((p) => p.id == current) ? current : 0,
          items: [
            const DropdownMenuItem<int>(value: 0, child: Text('Otomatik')),
            for (final p in sq.take(20)) DropdownMenuItem<int>(value: p.id, child: Text('${p.name} (${p.finishing})')),
          ],
          onChanged: (v) {
            if (v != null) onPick(v);
          },
        ),
      ]);
    }

    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.sports_score),
        title: const Text('Penaltı ve duran top'),
        subtitle: const Text('Atıcıları sen seç (parantez: bitiricilik)'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          picker('Penaltı atıcısı', g.penaltyTakerId, (v) async {
            await g.setTakers(penalty: v);
            if (mounted) setState(() {});
          }),
          picker('Korner / frikik', g.setPieceTakerId, (v) async {
            await g.setTakers(setPiece: v);
            if (mounted) setState(() {});
          }),
        ],
      ),
    );
  }

  // ---- Fikstur ----
  int? _fxTeam; // null: tum lig (hafta hafta), deger: o takimin tum maclari
  int? _fxWeek; // tum lig gorunumunde secili hafta (null: bu hafta)

  Widget _fixtureRow(Fixture f) {
    final mine = f.home == g.teamId || f.away == g.teamId;
    final style = TextStyle(fontWeight: mine ? FontWeight.bold : FontWeight.normal, color: mine ? Colors.amber : null);
    return ListTile(
      dense: true,
      tileColor: mine ? Colors.amber.withValues(alpha: 0.06) : null,
      title: Row(children: [
        Expanded(child: Text(g.teamName(f.home), textAlign: TextAlign.right, style: style, overflow: TextOverflow.ellipsis)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(f.played ? '${f.hg} - ${f.ag}' : 'vs', style: style),
        ),
        Expanded(child: Text(g.teamName(f.away), style: style, overflow: TextOverflow.ellipsis)),
      ]),
    );
  }

  Widget _fixtureTab() {
    final total = g.totalWeeks;
    final teams = [...g.teams]..sort((a, b) => a.name.compareTo(b.name));
    final cur = (_fxWeek ?? (g.week > total ? total : g.week)).clamp(1, max(1, total)).toInt();
    final List<Widget> body;
    if (_fxTeam == null) {
      final list = g.fixturesOfWeek(cur);
      body = [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: cur > 1 ? () => setState(() => _fxWeek = cur - 1) : null,
          ),
          Text('Hafta $cur / $total${cur == g.week ? ' (bu hafta)' : ''}', style: Theme.of(context).textTheme.titleMedium),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: cur < total ? () => setState(() => _fxWeek = cur + 1) : null,
          ),
        ]),
        if (list.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Bu hafta maç yok.')),
        for (final f in list) _fixtureRow(f),
      ];
    } else {
      final id = _fxTeam!;
      final list = g.fixtures.where((f) => f.home == id || f.away == id).toList()
        ..sort((a, b) => a.week.compareTo(b.week));
      body = [
        for (final f in list)
          Row(children: [
            SizedBox(
              width: 44,
              child: Text('H${f.week}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: f.week == g.week ? Colors.amber : Colors.white54)),
            ),
            Expanded(child: _fixtureRow(f)),
          ]),
      ];
    }
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(12), children: [
      InputDecorator(
        decoration: const InputDecoration(labelText: 'Görünüm', border: OutlineInputBorder(), isDense: true),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int?>(
            isExpanded: true,
            isDense: true,
            value: _fxTeam,
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('Tüm lig (hafta hafta)')),
              DropdownMenuItem<int?>(value: g.teamId, child: Text('Benim takımım: ${g.myTeam.name}')),
              for (final t in teams.where((t) => t.id != g.teamId))
                DropdownMenuItem<int?>(value: t.id, child: Text(t.name)),
            ],
            onChanged: (v) => setState(() => _fxTeam = v),
          ),
        ),
      ),
      const SizedBox(height: 8),
      ...body,
    ]);
  }

  // ---- Transfer pazarligi ve basin toplantisi ----
  Future<void> _bargainDialog(Player p) async {
    final full = g.buyPrice(p);
    final pct = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('${p.name} için teklif'),
        children: [
          for (final v in const [100, 90, 80])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, v),
              child: Text(v == 100 ? 'Tam fiyat: ${money(full)}' : '%$v teklif: ${money((full * v / 100).round())}'),
            ),
        ],
      ),
    );
    if (pct == null || !mounted) return;
    final offer = (full * pct / 100).round();
    if (pct == 100) {
      final err = await g.buyAt(p, offer);
      if (!mounted) return;
      setState(() {});
      snack(context, err ?? '${p.name} transfer edildi');
      return;
    }
    final r = await g.negotiate(p, offer);
    if (!mounted) return;
    if (r.counter != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Karşı teklif'),
          content: Text('${g.teamName(p.teamId)} ${money(r.counter!)} istiyor. Kabul edilsin mi?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kabul')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      final err = await g.buyAt(p, r.counter!);
      if (!mounted) return;
      setState(() {});
      snack(context, err ?? '${p.name} transfer edildi');
      return;
    }
    setState(() {});
    snack(context, r.error ?? '${p.name} transfer edildi');
  }

  Widget _pressCard() {
    if (!g.canPress) return const SizedBox.shrink();
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.mic),
        title: const Text('Basın toplantısı'),
        subtitle: const Text('Maç öncesi açıklama yap (haftada bir)'),
        children: [
          for (final c in PressChoice.values)
            ListTile(
              dense: true,
              title: Text(c.label),
              subtitle: Text(c.desc),
              onTap: () async {
                final t = await g.pressConference(c);
                if (!mounted) return;
                setState(() {});
                if (t != null) snack(context, t);
              },
            ),
        ],
      ),
    );
  }

  // ---- Ek ozellikler: sezon ozeti, rakip raporu, basarilar, zorluk ----
  List<String> _reportLines() {
    final me = g.standings().firstWhere((x) => x.teamId == g.teamId);
    return clubReportLines(
      pos: g.myPos,
      target: g.target,
      teamCount: g.teams.length,
      points: me.points,
      gf: me.gf,
      ga: me.ga,
      budget: g.myTeam.budget,
      startBudget: g.startBudget,
      mood: satisfactionLabel(g.satisfaction),
    );
  }

  Widget _summaryCard() {
    final sum = g.seasonSummary();
    if (sum == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sezon özeti ve ödüller', style: Theme.of(context).textTheme.titleMedium),
          const Divider(),
          for (final l in sum.lines) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(l)),
          const Divider(),
          Text('Kulüp karnesi', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          for (final l in _reportLines()) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(l)),
        ]),
      ),
    );
  }

  List<Widget> _matchdayLines() {
    final f = g.myFixture(g.week);
    if (f == null) return const [];
    final ref = g.refereeOf(f);
    final crowd = crowdFactor(stadiumLevel: g.stadiumLevel, userIsHome: f.home == g.teamId);
    return [
      Text('🧑‍⚖️ Hakem: ${refereeLabel(ref)}${ref >= 1.15 ? ' (kart ve penaltı ihtimali yüksek)' : ref < 0.95 ? ' (az kart çıkar)' : ''}'),
      if (crowd > 1.0) Text('🏟️ Seyirci desteği: ev sahibi avantajı +%${((crowd - 1) * 100).round()}'),
    ];
  }

  Widget _opponentCard() {
    final r = g.opponentReport();
    if (r == null) return const SizedBox.shrink();
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.search),
        title: const Text('Rakip raporu'),
        subtitle: Text(r.strengthText),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (r.form.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [const Text('📈 Rakip formu: '), FormDots(form: r.form)]),
            ),
          if (r.danger != null) Text('⚠️ Tehlikeli oyuncu: ${r.danger}'),
          if (r.absent > 0) Text('🩹 Rakipte ${r.absent} önemli eksik var'),
          ..._matchdayLines(),
          const SizedBox(height: 4),
          Text('💡 ${r.tip}'),
        ],
      ),
    );
  }

  Widget _achievementsSection() {
    final got = kAchievements.where((a) => g.achieved.contains(a.id)).length;
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.military_tech),
        title: const Text('Başarılar'),
        subtitle: Text('$got / ${kAchievements.length} kazanıldı'),
        children: [
          for (final a in kAchievements)
            ListTile(
              dense: true,
              leading: Text(a.emoji, style: TextStyle(fontSize: 22, color: g.achieved.contains(a.id) ? null : Colors.white24)),
              title: Text(a.title,
                  style: TextStyle(
                      fontWeight: g.achieved.contains(a.id) ? FontWeight.bold : FontWeight.normal,
                      color: g.achieved.contains(a.id) ? null : Colors.white54)),
              subtitle: Text(a.desc),
              trailing: g.achieved.contains(a.id) ? const Icon(Icons.check_circle, color: Colors.greenAccent) : null,
            ),
        ],
      ),
    );
  }

  Widget _difficultySection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Zorluk seviyesi', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<Difficulty>(
            segments: [for (final d in Difficulty.values) ButtonSegment(value: d, label: Text(d.label))],
            selected: {g.difficulty},
            onSelectionChanged: (v) async {
              await g.setDifficulty(v.first);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 6),
          Text(g.difficulty.desc, style: const TextStyle(color: Colors.white54)),
        ]),
      ),
    );
  }

  Widget _clubTab() {
    final squad = g.squad(g.teamId)..sort((a, b) => b.value.compareTo(a.value));
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      _boardCard(),
      const SizedBox(height: 12),
      _euroSection(),
      _cupSection(),
      const SizedBox(height: 12),
      _facilitiesSection(),
      const SizedBox(height: 12),
      _developmentSection(),
      const SizedBox(height: 12),
      _achievementsSection(),
      const SizedBox(height: 12),
      _managerCard(),
      _sponsorCard(),
      _u19Card(),
      _difficultySection(),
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
