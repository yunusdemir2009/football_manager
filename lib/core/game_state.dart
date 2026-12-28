import 'dart:async';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../data/game_db.dart';
import 'career.dart';
import 'club.dart';
import 'engine.dart';
import 'euro.dart';
import 'extras.dart';
import 'manager.dart';
import 'matchday.dart';
import 'match.dart';
import 'news.dart';
import 'squad.dart';

const int kMinSquad = 18;
const int kMaxSquad = 30;
const Map<String, int> kMinByGroup = {'GK': 2, 'DEF': 5, 'MID': 5, 'FWD': 3};

/// Oyun durumu: yonetilen lig bellekte tutulur, degisiklikler SQLite'a yazilir.
class GameState {
  final GameDb gdb;
  int teamId; // yonetilen takim (teklif kabul edilince degisir)
  int leagueId;
  int week;
  int season;
  final Random rng = Random();

  List<Team> teams = [];
  List<Player> players = [];
  List<Fixture> fixtures = [];
  List<String> lastResults = [];
  List<String> news = []; // bu haftanin kullanici haberleri (Maç sekmesi)
  List<NewsItem> inbox = []; // kalici haber kutusu (en yeni basta)
  bool soundOn = true; // gun gecerken yeni haber uyarisi
  Difficulty difficulty = Difficulty.normal;
  Set<String> achieved = {}; // kazanilan basari kimlikleri

  // Kariyer (Faz 2)
  double satisfaction = kStartSatisfaction; // yonetim memnuniyeti 0-100
  double rep = 50; // menajer itibari 0-100
  int target = 0; // sezon basi hedeflenen bitis sirasi
  int startBudget = 0;
  bool sacked = false; // gorevden alindi: teklif secmek zorunlu
  bool closed = false; // sezon degerlendirmesi yapildi
  List<Club> clubs = [];
  Map<int, double> prestige = {};
  List<Offer> offers = [];
  List<Map<String, Object?>> careerLog = [];

  // Kadro gelisimi (Faz 3)
  Training training = Training.balanced;
  int captainId = 0;
  int penaltyTakerId = 0; // 0: otomatik (en iyi bitirici)
  int setPieceTakerId = 0; // 0: otomatik
  List<String> marketNews = []; // AI kulupleri arasi onemli transferler
  List<Bid> bids = []; // kullanicinin oyuncusuna gelen teklifler (kalici degil)

  // Kulup Tesisleri & Kupa
  int stadiumLevel = 1; // 1..5
  int facilityLevel = 1; // 1..5
  int cupRound = 1; // 1..4 (1: Çeyrek Final, 2: Yarı Final, 3: Final, 4: Şampiyon)
  bool cupEliminated = false;
  String cupOpponent = '';
  int totalTrophiesWon = 0;
  int coachLevel = 1; // 1..5: antrenman verimi
  int doctorLevel = 1; // 1..5: sakatlik suresi
  // Parti C: menajer sozlesmesi, sponsor, bilet, gozlemci, U19, izleme listesi
  int mgrYears = 3;
  int mgrWage = 0; // yillik; 0 = henuz belirlenmedi
  int mgrWealth = 0; // birikmis kisisel servet
  Sponsor? sponsor;
  List<Sponsor> sponsorChoices = [];
  int ticketLevel = 1; // 0 ucuz, 1 normal, 2 pahali
  int scoutLevel = 1;
  int u19W = 0, u19D = 0, u19L = 0, u19Gf = 0, u19Ga = 0;
  Set<int> watch = {};
  List<int> budgetHistory = []; // bu sezonun haftalik butcesi
  int pressWeek = 0; // basin toplantisi yapilan hafta (bellekte)

  // Avrupa kupalari (Faz 4)
  EuroComp euroComp = EuroComp.none; // bu sezon katildigi kupa
  EuroComp euroQual = EuroComp.none; // gelecek sezon hak kazandigi kupa
  int euroRound = 1; // 1..4 (Son 16, Ceyrek, Yari, Final); 5 = sampiyon
  bool euroElim = false;
  int euroTitles = 0;

  // Taktik
  Formation formation = kFormations.first;
  Mentality mentality = Mentality.balanced;
  Pressing pressing = Pressing.normal;
  List<int> xiIds = [];

  // Hafta durumu
  final Map<int, (int, int)> _pending = {};
  final List<MatchSession> _sessions = [];
  MatchSession? live;

  GameState._(this.gdb, this.teamId, this.leagueId, this.week, this.season);

  static Future<GameState> create(GameDb gdb, int leagueId, int teamId) async {
    await gdb.reset();
    final s = GameState._(gdb, teamId, leagueId, 1, 1);
    await s._loadTeamsAndPlayers();
    await s._loadClubs();
    s.rep = s.prestige[teamId] ?? 50;
    s._setupSeasonGoals();
    s.euroComp = qualifyComp(s.target, s.teams.length, s._myLeagueStrength);
    await s._generateFixtures();
    s.ensureLineup(forceAuto: true);
    await s._saveMeta();
    await s._saveTactic();
    return s;
  }

  static Future<GameState?> resume(GameDb gdb) async {
    final m = await gdb.loadSave();
    if (m == null) return null;
    final s = GameState._(gdb, m['team_id'] as int, m['league_id'] as int, m['week'] as int, m['season'] as int);
    await s._loadTeamsAndPlayers();
    await s._loadClubs();
    s.satisfaction = (m['sat'] as num?)?.toDouble() ?? kStartSatisfaction;
    s.rep = (m['rep'] as num?)?.toDouble() ?? (s.prestige[s.teamId] ?? 50);
    s.target = (m['target'] as int?) ?? 0;
    s.startBudget = (m['start_budget'] as int?) ?? 0;
    s.sacked = ((m['sacked'] as int?) ?? 0) == 1;
    s.closed = ((m['closed'] as int?) ?? 0) == 1;
    if (s.target == 0) s._setupSeasonGoals(); // eski kayit
    s.training = Training.values[((m['training'] as int?) ?? 0).clamp(0, Training.values.length - 1).toInt()];
    s.captainId = (m['captain'] as int?) ?? 0;
    s.penaltyTakerId = (m['pen_taker'] as int?) ?? 0;
    s.setPieceTakerId = (m['sp_taker'] as int?) ?? 0;
    s.stadiumLevel = (m['stadium_level'] as int?) ?? 1;
    s.facilityLevel = (m['facility_level'] as int?) ?? 1;
    final cr = (m['cup_round'] as int?) ?? 1;
    s.cupEliminated = cr < 0; // elenme: cup_round negatif saklanir
    s.cupRound = cr.abs().clamp(1, 4).toInt();
    s.soundOn = ((m['sound'] as int?) ?? 1) == 1;
    EuroComp ec(Object? v) => EuroComp.values[((v as int?) ?? 0).clamp(0, EuroComp.values.length - 1).toInt()];
    s.euroComp = ec(m['euro_comp']);
    s.euroQual = ec(m['euro_qual']);
    final er = (m['euro_round'] as int?) ?? 1;
    s.euroElim = er < 0;
    s.euroRound = er.abs().clamp(1, 5).toInt();
    s.euroTitles = (m['euro_won'] as int?) ?? 0;
    s.coachLevel = ((m['coach_level'] as int?) ?? 1).clamp(1, 5).toInt();
    s.doctorLevel = ((m['doctor_level'] as int?) ?? 1).clamp(1, 5).toInt();
    s.difficulty = Difficulty.values[((m['difficulty'] as int?) ?? 1).clamp(0, Difficulty.values.length - 1).toInt()];
    s.achieved = {for (final r in await gdb.achievements()) r['id'] as String};
    await s._loadClubExtras(m);
    s.inbox = [
      for (final r in await gdb.inbox())
        NewsItem(r['id'] as int, (r['season'] as int?) ?? 1, (r['week'] as int?) ?? 1,
            NewsKind.values[((r['kind'] as int?) ?? 0).clamp(0, NewsKind.values.length - 1).toInt()],
            (r['text'] as String?) ?? '', ((r['read'] as int?) ?? 0) == 1),
    ];
    s.totalTrophiesWon = (m['cup_won'] as int?) ?? 0;
    s.fixtures = (await gdb.fixtures())
        .map((r) => Fixture(r['id'] as int, r['week'] as int, r['home'] as int, r['away'] as int,
            r['hg'] as int?, r['ag'] as int?))
        .toList();
    final l = await gdb.loadLineup();
    if (l != null) {
      s.formation = formationByName((l['formation'] as String?) ?? '4-4-2');
      final mi = (l['mentality'] as int?) ?? 1;
      s.mentality = Mentality.values[mi.clamp(0, Mentality.values.length - 1).toInt()];
      final pressIdx = (l['press'] as int?) ?? 1;
      s.pressing = Pressing.values[pressIdx.clamp(0, Pressing.values.length - 1).toInt()];
      final raw = (l['xi'] as String?) ?? '';
      s.xiIds = raw.isEmpty ? [] : raw.split(',').map(int.parse).toList();
    }
    s.ensureLineup();
    s.careerLog = await gdb.career();
    final clubById = {for (final c in s.clubs) c.id: c};
    s.offers = [
      for (final r in await gdb.offers())
        if (clubById[r['team_id'] as int] != null)
          Offer(clubById[r['team_id'] as int]!, s.prestige[r['team_id'] as int] ?? 0, (r['reason'] as String?) ?? ''),
    ];
    if (s.seasonOver && !s.closed && !s.sacked) await s._closeSeason();
    return s;
  }

  Future<void> _loadClubs() async {
    clubs = (await gdb.allClubs())
        .map((r) => Club(r['id'] as int, r['name'] as String, r['league_id'] as int, r['country'] as String,
            r['lname'] as String, r['strength'] as int, r['budget'] as int))
        .toList();
    prestige = clubPrestige(clubs);
  }

  /// Sezon basi: guce gore beklenen sira ve yonetim hedefi.
  void _setupSeasonGoals() {
    final st = {for (final t in teams) t.id: teamStrength(squad(t.id))};
    target = targetPosition(expectedRank(st, teamId), teams.length);
    startBudget = myTeam.budget;
    sacked = false;
    closed = false;
  }

  Future<void> _loadTeamsAndPlayers() async {
    teams = (await gdb.teamsOf(leagueId))
        .map((r) => Team(r['id'] as int, r['name'] as String, r['league_id'] as int, r['budget'] as int))
        .toList();
    players = (await gdb.playersOfLeague(leagueId)).map(Player.fromMap).toList();
    final byId = {for (final p in players) p.id: p};
    for (final p in players) {
      p.contract = defaultContract(p.id);
      p.morale = kBaseMorale;
    }
    for (final r in await gdb.playerStates()) {
      final p = byId[r['player_id'] as int];
      if (p == null) continue;
      p.morale = (r['morale'] as int?) ?? kBaseMorale;
      p.contract = (r['contract'] as int?) ?? p.contract;
      p.goalsScored = (r['goals'] as int?) ?? 0;
      p.assists = (r['assists'] as int?) ?? 0;
      p.appearances = (r['apps'] as int?) ?? 0;
      p.isLoan = (r['is_loan'] as int?) ?? 0;
      p.loanParentTeamId = (r['parent_team'] as int?) ?? 0;
    }
    for (final r in await gdb.statuses()) {
      final p = byId[r['player_id'] as int];
      if (p == null) continue;
      p.injuryWeeks = (r['injury_weeks'] as int?) ?? 0;
      p.banWeeks = (r['ban_weeks'] as int?) ?? 0;
      p.yellows = (r['yellows'] as int?) ?? 0;
    }
  }

  Future<void> _generateFixtures() async {
    final gen = buildFixtures(teams.map((t) => t.id).toList(), rng);
    await gdb.db.delete('Fixtures');
    final b = gdb.db.batch();
    for (final f in gen) {
      b.insert('Fixtures', {'week': f.week, 'home': f.home, 'away': f.away});
    }
    await b.commit(noResult: true);
    fixtures = (await gdb.fixtures())
        .map((r) => Fixture(r['id'] as int, r['week'] as int, r['home'] as int, r['away'] as int))
        .toList();
  }

  Future<void> _saveMeta() => gdb.db.insert(
        'Save',
        {
          'id': 1,
          'team_id': teamId,
          'league_id': leagueId,
          'week': week,
          'season': season,
          'sat': satisfaction,
          'rep': rep,
          'target': target,
          'start_budget': startBudget,
          'sacked': sacked ? 1 : 0,
          'closed': closed ? 1 : 0,
          'captain': captainId,
          'pen_taker': penaltyTakerId,
          'sp_taker': setPieceTakerId,
          'training': training.index,
          'stadium_level': stadiumLevel,
          'facility_level': facilityLevel,
          'cup_round': cupEliminated ? -cupRound : cupRound,
          'sound': soundOn ? 1 : 0,
          'difficulty': difficulty.index,
          'euro_comp': euroComp.index,
          'euro_qual': euroQual.index,
          'euro_round': euroElim ? -euroRound : euroRound,
          'euro_won': euroTitles,
          'coach_level': coachLevel,
          'doctor_level': doctorLevel,
          'mgr_years': mgrYears,
          'mgr_wage': mgrWage,
          'mgr_wealth': mgrWealth,
          'sp_name': sponsor?.name,
          'sp_kind': sponsor?.kind.index ?? 0,
          'sp_years': sponsor?.years ?? 0,
          'sp_fixed': sponsor?.fixed ?? 0,
          'sp_win': sponsor?.perWin ?? 0,
          'sp_home': sponsor?.perHome ?? 0,
          'ticket': ticketLevel,
          'scout_level': scoutLevel,
          'u19_w': u19W,
          'u19_d': u19D,
          'u19_l': u19L,
          'u19_gf': u19Gf,
          'u19_ga': u19Ga,
          'cup_won': totalTrophiesWon,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> _saveTactic() => gdb.db.insert(
        'Lineup',
        {'id': 1, 'formation': formation.name, 'mentality': mentality.index, 'press': pressing.index, 'xi': xiIds.join(',')},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // ---- sorgular ----
  Team team(int id) => teams.firstWhere((t) => t.id == id);
  Team get myTeam => team(teamId);
  String teamName(int id) => team(id).name;
  List<Player> squad(int tid) => players.where((p) => p.teamId == tid).toList();
  int get totalWeeks => fixtures.isEmpty ? 0 : fixtures.map((f) => f.week).reduce(max);
  bool get seasonOver => week > totalWeeks;
  List<Fixture> fixturesOfWeek(int w) => fixtures.where((f) => f.week == w).toList();
  Fixture? myFixture(int w) {
    for (final f in fixtures) {
      if (f.week == w && (f.home == teamId || f.away == teamId)) return f;
    }
    return null;
  }

  List<Standing> standings() =>
      computeStandings(teams.map((t) => t.id).toList(), fixtures, {for (final t in teams) t.id: t.name});

  // ---- kariyer sorgulari ----
  String get leagueName => clubs.where((c) => c.id == teamId).map((c) => c.leagueName).firstOrNull ?? '';
  int get myGames => fixtures.where((f) => f.home == teamId || f.away == teamId).length;
  int get myPlayed => fixtures.where((f) => f.played && (f.home == teamId || f.away == teamId)).length;
  int get myPos => standings().indexWhere((s) => s.teamId == teamId) + 1;
  int get myPoints => standings().firstWhere((s) => s.teamId == teamId).points;
  String get targetText => targetLabel(target, teams.length);
  List<Objective> get objectives => buildObjectives(
        pos: myPos,
        target: target,
        teamCount: teams.length,
        points: myPoints,
        played: myPlayed,
        totalGames: myGames,
        budget: myTeam.budget,
        startBudget: startBudget,
      );

  int squadValue(int tid) => squad(tid).fold<int>(0, (a, p) => a + p.value);
  int squadWages(int tid) => squad(tid).fold<int>(0, (a, p) => a + p.wage);

  // ---- taktik / kadro ----
  List<Player> get myXI {
    final byId = {for (final p in squad(teamId)) p.id: p};
    return xiIds.map((id) => byId[id]).whereType<Player>().toList();
  }

  List<Player> get myBench => autoBench(squad(teamId), myXI);

  Player? get captain {
    for (final p in squad(teamId)) {
      if (p.id == captainId) return p;
    }
    return null;
  }

  void _ensureCaptain() {
    if (captain != null) return;
    final sq = squad(teamId);
    if (sq.isEmpty) return;
    sq.sort((a, b) => leadershipScore(b).compareTo(leadershipScore(a)));
    captainId = sq.first.id;
  }

  Future<void> setCaptain(Player p) async {
    captainId = p.id;
    await _saveMeta();
  }

  /// Mac icin hakem sertligi (ayni mac hep ayni hakem).
  double refereeOf(Fixture f) => refereeStrictness(season * 1000 + f.week * 37 + f.home * 7 + f.away);

  Future<void> setTakers({int? penalty, int? setPiece}) async {
    if (penalty != null) penaltyTakerId = penalty;
    if (setPiece != null) setPieceTakerId = setPiece;
    await _saveMeta();
  }

  Future<void> setTraining(Training t) async {
    training = t;
    await _saveMeta();
  }

  void ensureLineup({bool forceAuto = false}) {
    _ensureLineupCore(forceAuto: forceAuto);
    _ensureCaptain();
  }

  /// Ilk 11 gecersizse (oyuncu satildi, dizilis uymuyor) otomatik duzelt; sakat/cezali oyunculari degistir.
  void _ensureLineupCore({bool forceAuto = false}) {
    final sq = squad(teamId);
    if (forceAuto || !lineupValid(myXI, formation)) {
      xiIds = autoXI(sq, formation).map((p) => p.id).toList();
      return;
    }
    final byId = {for (final p in sq) p.id: p};
    final ids = [...xiIds];
    for (var i = 0; i < ids.length; i++) {
      final cur = byId[ids[i]];
      if (cur == null || cur.available) continue;
      Player? best;
      for (final c in sq) {
        if (c.grp == cur.grp && c.available && !ids.contains(c.id) && (best == null || c.ca > best.ca)) best = c;
      }
      if (best != null) ids[i] = best.id;
    }
    xiIds = ids;
  }

  Future<void> setFormation(Formation f) async {
    formation = f;
    xiIds = autoXI(squad(teamId), f).map((p) => p.id).toList();
    await _saveTactic();
  }

  Future<void> setMentality(Mentality m) async {
    mentality = m;
    await _saveTactic();
  }

  Future<void> setPressing(Pressing p) async {
    pressing = p;
    await _saveTactic();
  }

  /// Ilk 11'de herhangi iki oyuncunun yerini degistir (sürükle-bırak).
  Future<String?> swapAnyXI(int outId, int inId) async {
    final sq = squad(teamId);
    final byId = {for (final p in sq) p.id: p};
    final pIn = byId[inId];
    if (pIn == null) return 'Oyuncu bulunamadı';
    if (!pIn.available) return '${pIn.name} sakat veya cezalı';

    final outIdx = xiIds.indexOf(outId);
    final inIdx = xiIds.indexOf(inId);

    if (outIdx >= 0 && inIdx >= 0) {
      // İkisi de ilk 11'de: yerlerini takas et
      final temp = xiIds[outIdx];
      xiIds[outIdx] = xiIds[inIdx];
      xiIds[inIdx] = temp;
      await _saveTactic();
      return null;
    } else if (outIdx >= 0) {
      // outId 11'de, inId yedekten/kadro dışından geliyor
      xiIds[outIdx] = inId;
      await _saveTactic();
      return null;
    } else if (inIdx >= 0) {
      // inId 11'de, outId yedekten geliyor
      xiIds[inIdx] = outId;
      await _saveTactic();
      return null;
    }
    return 'En az bir oyuncu ilk 11\'de olmalı';
  }

  /// Ilk 11'de ayni mevkiden oyuncu degistir.
  Future<String?> swapStarter(Player out, Player inn) async {
    if (out.grp != inn.grp) return 'Aynı mevkiden oyuncu seçin';
    if (!inn.available) return '${inn.name} sakat ya da cezalı';
    final i = xiIds.indexOf(out.id);
    if (i < 0) return 'Oyuncu ilk 11\'de değil';
    xiIds[i] = inn.id;
    await _saveTactic();
    return null;
  }

  Future<void> autoPickLineup() async {
    ensureLineup(forceAuto: true);
    await _saveTactic();
  }

  MatchSide _userSide() {
    final xi = myXI;
    return MatchSide(
      teamId: teamId,
      teamName: myTeam.name,
      isUser: true,
      formation: formation,
      mentality: mentality,
      pressing: pressing,
      xi: [...xi],
      bench: [...autoBench(squad(teamId), xi)],
    )
      ..penaltyTakerId = penaltyTakerId == 0 ? null : penaltyTakerId
      ..setPieceTakerId = setPieceTakerId == 0 ? null : setPieceTakerId;
  }

  MatchSide _aiSide(Team t) {
    final sq = squad(t.id);
    final f = kFormations[(t.id * 7) % kFormations.length];
    final xi = autoXI(sq, f);
    return MatchSide(
      teamId: t.id,
      teamName: t.name,
      isUser: false,
      formation: f,
      mentality: Mentality.balanced,
      pressing: Pressing.values[(t.id * 5) % Pressing.values.length],
      xi: xi,
      bench: autoBench(sq, xi),
    );
  }

  // ---- hafta ----
  /// Haftayi baslatir: diger maclar hemen simule edilir. Yonetilen takimin maci varsa canli oturum doner.
  MatchSession? beginWeek() {
    if (seasonOver) return null;
    ensureLineup();
    final base = {for (final t in teams) t.id: baselineRating(squad(t.id))};
    final avgAtt = base.values.fold<double>(0, (a, r) => a + r.att) / base.length;
    final avgDef = base.values.fold<double>(0, (a, r) => a + r.def) / base.length;

    _pending.clear();
    _sessions.clear();
    live = null;
    for (final f in fixturesOfWeek(week)) {
      final mine = f.home == teamId || f.away == teamId;
      final home = f.home == teamId ? _userSide() : _aiSide(team(f.home));
      final away = f.away == teamId ? _userSide() : _aiSide(team(f.away));
      final session = MatchSession(
        rng: rng,
        home: home,
        away: away,
        avgAtt: avgAtt,
        avgDef: avgDef,
        refereeFactor: refereeOf(f),
        homeCrowd: crowdFactor(stadiumLevel: stadiumLevel, userIsHome: f.home == teamId),
      );
      _sessions.add(session);
      if (mine) {
        live = session;
      } else {
        session.autoAll = true;
        session.simulateToEnd();
        _pending[f.id!] = (session.hg, session.ag);
      }
    }
    return live;
  }

  /// Sonuclari isler, finansi gunceller, haftayi ilerletir.
  Future<void> finishWeek() async {
    if (seasonOver) return;
    final s = live;
    if (s != null && !s.finished) {
      s.autoAll = true;
      s.simulateToEnd();
    }
    lastResults = [];
    final batch = gdb.db.batch();
    for (final f in fixturesOfWeek(week)) {
      final mine = f.home == teamId || f.away == teamId;
      final r = mine ? (s != null ? (s.hg, s.ag) : null) : _pending[f.id!];
      if (r == null) continue;
      f.hg = r.$1;
      f.ag = r.$2;
      batch.update('Fixtures', {'hg': r.$1, 'ag': r.$2}, where: 'id = ?', whereArgs: [f.id]);
      lastResults.add('${teamName(f.home)} ${r.$1}-${r.$2} ${teamName(f.away)}');
    }

    // Finans: haftalik maas gideri + mac geliri (stadyum seviyesi çarpanı ile)
    final mine = myFixture(week);
    final sv = squadValue(teamId);
    int net = -(squadWages(teamId) / max(totalWeeks, 1)).round();
    final sp = sponsor;
    if (sp != null) net += sponsorFixedWeekly(sp, totalWeeks);
    if (mgrWage > 0) {
      final w = (mgrWage / max(totalWeeks, 1)).round();
      mgrWealth += w; // maas kulup giderinden degil, menajerin cebine
    }
    if (mine != null && mine.played) {
      final isHome = mine.home == teamId;
      final my = isHome ? mine.hg! : mine.ag!;
      final opp = isHome ? mine.ag! : mine.hg!;
      final stadiumBoost = 1.0 + (stadiumLevel - 1) * 0.25;
      double income = (0.0030 + (isHome ? 0.0012 : 0.0)) * stadiumBoost;
      if (isHome) income *= ticketIncomeFactor(ticketLevel);
      if (my > opp) income += 0.0008;
      net += (sv * income).round();
      if (sp != null) net += sponsorMatchBonus(sp, won: my > opp, home: isHome);
      if (isHome) satisfaction = (satisfaction + ticketMood(ticketLevel)).clamp(0.0, 100.0).toDouble();
      _playU19(mine);
    }
    myTeam.budget += net;
    batch.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]);

    // Oynayan oyuncularin mac sayisini artir
    for (final s in _sessions) {
      for (final p in [...s.home.xi, ...s.away.xi]) {
        p.appearances++;
      }
      // Gol/asist yapanlar yedekten girse de kaydedilsin
      for (final p in [...s.home.xi, ...s.home.bench, ...s.away.xi, ...s.away.bench]) {
        _stateRow(batch, p);
      }
    }
    _applyIncidents(batch);
    final sackNow = _updateBoard(mine);
    _weeklyDevelopment(batch, mine);
    _weeklyMarket(batch);
    _weeklyScout(batch);
    _weeklyMedia();
    budgetHistory.add(myTeam.budget);
    batch.insert('BudgetLog', {'season': season, 'week': week, 'budget': myTeam.budget},
        conflictAlgorithm: ConflictAlgorithm.replace);
    week++;
    live = null;
    _pending.clear();
    _sessions.clear();
    await batch.commit(noResult: true);
    ensureLineup();
    await _saveTactic();
    await _saveMeta();
    if (sackNow) {
      await _dismiss('Görevden alındı');
    } else if (seasonOver && !closed) {
      await _closeSeason();
    }
    await _checkAchievements();
  }

  // ---- ek ozellikler: zorluk, basarilar, sezon ozeti, rakip raporu ----
  Future<void> setDifficulty(Difficulty d) async {
    difficulty = d;
    await _saveMeta();
  }

  /// Sezon ozeti (sezon bitince anlamli).
  SeasonSummary? seasonSummary() => buildSummary(standings(), players, teamName);

  /// Siradaki rakip icin rapor; bu hafta mac yoksa null.
  OpponentReport? opponentReport() {
    final f = myFixture(week);
    if (f == null) return null;
    final opp = f.home == teamId ? f.away : f.home;
    return buildReport(
        mine: squad(teamId), opp: squad(opp), oppIsHome: opp == f.home, oppForm: formOf(opp));
  }

  Future<void> _checkAchievements() async {
    final res = <(int, int)>[];
    final mineFx = fixtures.where((f) => f.played && (f.home == teamId || f.away == teamId)).toList()
      ..sort((a, b) => a.week.compareTo(b.week));
    for (final f in mineFx) {
      res.add(f.home == teamId ? (f.hg!, f.ag!) : (f.ag!, f.hg!));
    }
    final st = streaksOf(res);
    final scorers = topScorers(count: 1);
    final facts = AchFacts(
      wins: st.wins,
      winStreak: st.winStreak,
      unbeaten: st.unbeaten,
      bigWin: st.bigWin,
      seasonClosed: seasonOver && closed,
      pos: myPos,
      target: target,
      cupsWon: totalTrophiesWon,
      budget: myTeam.budget,
      startBudget: startBudget,
      careerSeasons: careerLog.length,
      topScorerIsMine: scorers.isNotEmpty && scorers.first.goalsScored > 0 && scorers.first.teamId == teamId,
    );
    for (final id in newAchievements(achieved, facts)) {
      achieved.add(id);
      await gdb.db.insert('Achievements', {'id': id, 'season': season}, conflictAlgorithm: ConflictAlgorithm.ignore);
      final a = achievementById(id);
      if (a != null) _notify('${a.emoji} Başarı kazandın: ${a.title} – ${a.desc}', kind: NewsKind.club);
    }
  }

  // ---- kadro gelisimi (Faz 3) ----
  // ---- haber kutusu ----
  int get unreadCount => inbox.where((n) => !n.read).length;

  /// Haberi hem bu haftanin listesine hem kalici gelen kutusuna (okunmamis) ekler.
  void _notify(String text, {NewsKind? kind}) {
    news.add(text);
    final item = NewsItem(0, season, week, kind ?? kindOfText(text), text, false);
    inbox.insert(0, item);
    if (inbox.length > 150) inbox.removeLast();
    unawaited(gdb.db
        .insert('News', {'season': season, 'week': week, 'kind': item.kind.index, 'text': text, 'read': 0})
        .then((id) => item.id = id)
        .catchError((_) => 0));
  }

  Future<void> markAllRead() async {
    for (final n in inbox) {
      n.read = true;
    }
    await gdb.db.update('News', {'read': 1}, where: 'read = 0');
  }

  Future<void> setSound(bool on) async {
    soundOn = on;
    await _saveMeta();
  }

  /// Haftalik medya haberi (bazi haftalar).
  void _weeklyMedia() {
    final sq = squad(teamId);
    final top14 = ([...sq]..sort((a, b) => b.ca.compareTo(a.ca))).take(14).map((p) => p.id).toSet();
    final xi = xiIds.toSet();
    Player? star;
    for (final p in sq) {
      if (p.morale < 40 && top14.contains(p.id) && !xi.contains(p.id) && p.available) {
        star = p;
        break;
      }
    }
    final scorer = topScorers(count: 1);
    final text = mediaStory(
      rng,
      team: myTeam.name,
      pos: myPos,
      target: target,
      teamCount: teams.length,
      form: formOf(teamId),
      satisfaction: satisfaction,
      played: myPlayed,
      unhappyStar: star?.name,
      topScorer: scorer.isEmpty ? null : scorer.first.name,
      topGoals: scorer.isEmpty ? 0 : scorer.first.goalsScored,
    );
    if (text != null) _notify(text, kind: NewsKind.media);
  }

  String _mil(int v) => '${(v / 1000000).toStringAsFixed(1)}M €';

  void _stateRow(Batch b, Player p) => b.insert(
      'PlayerState',
      {
        'player_id': p.id,
        'morale': p.morale,
        'contract': p.contract,
        'goals': p.goalsScored,
        'assists': p.assists,
        'apps': p.appearances,
        'is_loan': p.isLoan,
        'parent_team': p.loanParentTeamId,
      },
      conflictAlgorithm: ConflictAlgorithm.replace);

  /// Haftalik antrenman gelisimi ve moral (yalnizca kullanicinin kadrosu).
  void _weeklyDevelopment(Batch batch, Fixture? mine) {
    final sq = squad(teamId);
    final top14 = ([...sq]..sort((a, b) => b.ca.compareTo(a.ca))).take(14).map((p) => p.id).toSet();
    final xi = xiIds.toSet();
    final capInXI = xi.contains(captainId);
    int? result;
    if (mine != null && mine.played) {
      final isHome = mine.home == teamId;
      final my = isHome ? mine.hg! : mine.ag!;
      final opp = isHome ? mine.ag! : mine.hg!;
      result = my > opp ? 1 : (my == opp ? 0 : -1);
    }
    for (final p in sq) {
      final g = weeklyGrowth(rng,
          age: p.age,
          ca: p.ca,
          pa: p.pa,
          grp: p.grp,
          focus: training,
          morale: p.morale,
          boost: (1.0 + (facilityLevel - 1) * 0.12) *
              coachBoost(coachLevel) *
              (p.age <= 19 && !xi.contains(p.id) ? kU19GrowthBoost : 1.0));
      if (g != 0) {
        p.ca = (p.ca + g).clamp(1, 99).toInt();
        p.value = valueOf(p.ca, p.age);
        batch.update('Players', {'ca': p.ca, 'value': p.value}, where: 'id = ?', whereArgs: [p.id]);
        if (g > 0) _notify('📈 ${p.name} gelişti (güç ${p.ca}).');
      }
      final before = p.morale;
      p.morale = nextMorale(
        morale: p.morale,
        result: result ?? 0,
        started: xi.contains(p.id) && p.available,
        star: p.available && top14.contains(p.id) && !xi.contains(p.id),
        captainInXI: capInXI,
      );
      if (before >= 40 && p.morale < 40) _notify('😠 ${p.name} mutsuz (morali düştü).');
      _stateRow(batch, p);
    }
  }

  Map<int, List<Player>> _squadMap() => {for (final t in teams) t.id: squad(t.id)};

  void _applyAiTrade(Batch? batch, AiTrade t) {
    final buyer = team(t.to);
    final seller = team(t.from);
    buyer.budget -= t.fee;
    seller.budget += t.fee;
    t.player.teamId = t.to;
    t.swap.teamId = t.from;
    t.player.contract = kRenewYears;
    t.swap.contract = kRenewYears;
    if (batch != null) {
      batch.update('Players', {'team_id': t.to}, where: 'id = ?', whereArgs: [t.player.id]);
      batch.update('Players', {'team_id': t.from}, where: 'id = ?', whereArgs: [t.swap.id]);
      batch.update('Teams', {'budget': buyer.budget}, where: 'id = ?', whereArgs: [buyer.id]);
      batch.update('Teams', {'budget': seller.budget}, where: 'id = ?', whereArgs: [seller.id]);
      _stateRow(batch, t.player);
      _stateRow(batch, t.swap);
    }
    if (t.player.ca >= 55 || t.fee >= 5000000) {
      marketNews.insert(0, '🔄 ${t.player.name} (${t.player.ca}): ${teamName(t.from)} → ${teamName(t.to)} • ${_mil(t.fee)}');
      if (marketNews.length > 8) marketNews.removeLast();
    }
  }

  /// Haftalik piyasa: AI kulupleri arasi takaslar ve kullanicinin oyuncusuna gelen teklif.
  void _weeklyMarket(Batch batch) {
    bids = [];
    if (rng.nextDouble() < 0.7) {
      final t = planAiTrade(rng, teams, _squadMap(), teamId);
      if (t != null) _applyAiTrade(batch, t);
    }
    final bid = maybeBid(rng, squad(teamId), teams, teamId);
    if (bid != null) {
      bids = [bid];
      _notify('💰 ${bid.team.name}, ${bid.player.name} için ${_mil(bid.price)} teklif etti (Kulüp sekmesi).');
    }
  }

  Future<String?> acceptBid(Bid b) async {
    final p = b.player;
    if (p.teamId != teamId) return 'Oyuncu artık sizde değil';
    if (squad(teamId).length <= kMinSquad) return 'Kadro en az $kMinSquad oyuncu olmalı';
    if (_groupCount(teamId, p.grp) <= (kMinByGroup[p.grp] ?? 0)) {
      return 'Bu mevkide en az ${kMinByGroup[p.grp]} oyuncu kalmalı';
    }
    if (b.team.budget < b.price) return 'Alıcının bütçesi yetersiz';
    if (squad(b.team.id).length >= kMaxSquad) return 'Alıcı kulübün kadrosu dolu';
    myTeam.budget += b.price;
    b.team.budget -= b.price;
    p.teamId = b.team.id;
    p.contract = kRenewYears;
    bids.remove(b);
    await _persistTransfer(p, [myTeam, b.team]);
    final sb = gdb.db.batch();
    _stateRow(sb, p);
    await sb.commit(noResult: true);
    ensureLineup();
    await _saveTactic();
    await _saveMeta();
    return null;
  }

  void rejectBid(Bid b) => bids.remove(b);

  /// Sozlesme yenile: moral dusukse reddeder; imza parasi odenir, maas artar.
  Future<String?> renewContract(Player p) async {
    if (p.teamId != teamId) return 'Oyuncu sizin değil';
    final refuse = renewalRefusal(p.morale);
    if (refuse != null) return refuse;
    final fee = signingFee(p.wage);
    if (myTeam.budget < fee) return 'Bütçe yetersiz';
    myTeam.budget -= fee;
    p.wage = renewedWage(p.wage, p.morale);
    p.contract = renewYears(p.age);
    final b = gdb.db.batch();
    b.update('Players', {'wage': p.wage}, where: 'id = ?', whereArgs: [p.id]);
    b.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]);
    _stateRow(b, p);
    await b.commit(noResult: true);
    return null;
  }

  /// Sezon arasi: sozlesme bitisleri, emeklilik, genclik, AI kadro duzeni ve transfer donemi.
  Future<void> _offseasonRoster(List<String> notes) async {
    // 1) Sozlesmeler
    for (final p in [...players.where((p) => p.contract <= 0)]) {
      if (p.teamId != teamId) {
        p.contract = 2 + rng.nextInt(3);
        continue;
      }
      final canLeave = squad(teamId).length > kMinSquad && _groupCount(teamId, p.grp) > (kMinByGroup[p.grp] ?? 0);
      final dest = teams.where((t) => t.id != teamId).toList();
      if (canLeave && dest.isNotEmpty) {
        final to = dest[rng.nextInt(dest.length)];
        p.teamId = to.id;
        p.contract = 2;
        notes.add('👋 ${p.name} sözleşmesi bitti, ${to.name} takımına gitti.');
      } else {
        p.contract = 1;
        notes.add('✍️ ${p.name} sözleşmesi kadro yetersizliği nedeniyle zorunlu uzatıldı.');
      }
    }
    // 2) Emeklilik, 3) Genclik, 4) AI kadro duzeni
    final removeIds = <int>[];
    final pool = [...players];
    final newRows = <(int, NewPlayer)>[];
    for (final t in teams) {
      final sq = squad(t.id);
      for (final p in releaseCandidates(sq, 999)) {
        removeIds.add(p.id);
        if (t.id == teamId) notes.add('🎩 ${p.name} (${p.age}) emekli oldu.');
      }
      final remaining = sq.where((p) => !removeIds.contains(p.id)).toList();
      final room = kMaxSquad - remaining.length;
      final count = t.id == teamId ? min(3, room) : 2;
      for (final np in generateYouth(rng, pool, remaining, count, bonus: t.id == teamId ? facilityLevel - 1 : 0)) {
        newRows.add((t.id, np));
      }
      if (t.id != teamId) {
        for (final p in releaseCandidates(remaining, 27 - count, retire: false)) {
          removeIds.add(p.id);
        }
      }
    }
    if (removeIds.isNotEmpty) {
      final rm = removeIds.toSet();
      players.removeWhere((p) => rm.contains(p.id));
      final b = gdb.db.batch();
      for (final id in rm) {
        b.delete('Players', where: 'id = ?', whereArgs: [id]);
        b.delete('PlayerState', where: 'player_id = ?', whereArgs: [id]);
        b.delete('PlayerStatus', where: 'player_id = ?', whereArgs: [id]);
      }
      await b.commit(noResult: true);
    }
    final added = <Player>[];
    await gdb.db.transaction((txn) async {
      for (final (tid, np) in newRows) {
        final id = await txn.insert('Players', {
          'name': np.name,
          'age': np.age,
          'team_id': tid,
          'position': np.position,
          'grp': np.grp,
          'finishing': np.finishing,
          'passing': np.passing,
          'tackling': np.tackling,
          'vision': np.vision,
          'stamina': np.stamina,
          'ca': np.ca,
          'pa': np.pa,
          'value': np.value,
          'wage': np.wage,
        });
        final p = Player(
          id: id,
          name: np.name,
          age: np.age,
          teamId: tid,
          position: np.position,
          grp: np.grp,
          finishing: np.finishing,
          passing: np.passing,
          tackling: np.tackling,
          vision: np.vision,
          stamina: np.stamina,
          ca: np.ca,
          pa: np.pa,
          value: np.value,
          wage: np.wage,
        )..contract = 3;
        added.add(p);
        if (tid == teamId) {
          final stars = ((np.pa - 40) ~/ 10).clamp(1, 5).toInt();
          notes.add('🌱 Gençlikten ${np.name} (${np.age}, ${np.position}) kadroya katıldı • potansiyel ${'★' * stars}');
        }
      }
    });
    players.addAll(added);
    // 5) Transfer donemi: AI kulupleri arasi takaslar
    for (var i = 0; i < 10; i++) {
      final t = planAiTrade(rng, teams, _squadMap(), teamId);
      if (t != null) _applyAiTrade(null, t);
    }
  }

  // ---- kariyer: memnuniyet, degerlendirme, teklifler ----
  /// Haftalik memnuniyeti gunceller; gorevden alinma gerekiyorsa true doner.
  bool _updateBoard(Fixture? mine) {
    if (mine == null || !mine.played) return false;
    final isHome = mine.home == teamId;
    final my = isHome ? mine.hg! : mine.ag!;
    final opp = isHome ? mine.ag! : mine.hg!;
    final res = my > opp ? 1 : (my == opp ? 0 : -1);
    satisfaction = (satisfaction +
            scaleSatisfaction(
                satisfactionDelta(
                    result: res, pos: myPos, target: target, played: myPlayed, totalGames: myGames),
                difficulty))
        .clamp(0.0, 100.0)
        .toDouble();
    return shouldSack(satisfaction: satisfaction, played: myPlayed, totalGames: myGames);
  }

  Future<void> _logCareer(String note) async {
    await gdb.db.insert('Career', {
      'season': season,
      'team_name': myTeam.name,
      'league_name': leagueName,
      'pos': myPos,
      'target': target,
      'sat': satisfaction,
      'note': note,
    });
    careerLog = await gdb.career();
  }

  Future<void> _makeOffers() async {
    await _loadClubs();
    offers = generateOffers(
        clubs: clubs, prestige: prestige, currentId: teamId, rep: rep, sacked: sacked, rng: rng);
    final b = gdb.db.batch();
    b.delete('Offers');
    for (final o in offers) {
      b.insert('Offers', {'team_id': o.club.id, 'reason': o.reason});
      _notify('💼 ${o.club.name} (${o.club.leagueName}) sizi teknik direktör olarak istiyor.', kind: NewsKind.offer);
    }
    await b.commit(noResult: true);
  }

  Future<void> _dismiss(String note) async {
    sacked = true;
    rep = (rep - 5).clamp(0.0, 100.0).toDouble();
    await _logCareer(note);
    await _makeOffers();
    await _saveMeta();
  }

  /// Sezon sonu: hedef degerlendirmesi, itibar, kariyer kaydi, teklifler.
  Future<void> _closeSeason() async {
    closed = true;
    final pos = myPos;
    final sum = seasonSummary();
    if (sum != null) {
      _notify('📰 Sezon özeti – ${sum.lines.take(3).join(' • ')}', kind: NewsKind.media);
    }
    satisfaction = (satisfaction +
            seasonEndDelta(pos: pos, target: target, budget: myTeam.budget, startBudget: startBudget))
        .clamp(0.0, 100.0)
        .toDouble();
    rep = reputationAfterSeason(rep, pos, target);
    if (sackedAtSeasonEnd(satisfaction)) {
      await _dismiss('Sezon sonunda görevden alındı');
      return;
    }
    _closeClubContracts();
    euroQual = qualifyComp(pos, teams.length, _myLeagueStrength);
    if (euroQual != EuroComp.none) {
      _notify('${euroQual.emoji} Gelecek sezon ${euroQual.label} oynamaya hak kazandınız!', kind: NewsKind.cup);
    }
    await _logCareer(pos <= target ? 'Hedef tutturuldu' : 'Hedef kaçırıldı');
    if (pos <= target && satisfaction >= 55) {
      await _makeOffers();
    } else {
      offers = [];
      await gdb.db.delete('Offers');
    }
    await _saveMeta();
  }

  /// Teklif edilen kulubu kabul et: yeni takimin (gerekirse yeni ligin) yeni sezonu baslar.
  Future<void> acceptOffer(Offer o) async {
    teamId = o.club.id;
    leagueId = o.club.leagueId;
    await _loadTeamsAndPlayers();
    await _loadClubs();
    satisfaction = kStartSatisfaction;
    euroQual = EuroComp.none;
    sponsor = null;
    sponsorChoices = [];
    mgrYears = 3;
    mgrWage = 0;
    watch = {};
    await gdb.db.delete('Watchlist');
    await _ageAndBeginSeason(forceAuto: true);
  }

  /// Sakatlik/ceza/sari kart olaylarini oyunculara isler (haftalik azaltma + yeni olaylar).
  void _applyIncidents(Batch batch) {
    news = [];
    final changed = <Player>{};
    final byId = {for (final p in players) p.id: p};
    bool mineP(Player p) => p.teamId == teamId;

    for (final p in players) {
      if (p.injuryWeeks > 0) {
        p.injuryWeeks--;
        changed.add(p);
        if (p.injuryWeeks == 0 && mineP(p)) _notify('✅ ${p.name} sakatlıktan döndü.');
      }
      if (p.banWeeks > 0) {
        p.banWeeks--;
        changed.add(p);
        if (p.banWeeks == 0 && mineP(p)) _notify('✅ ${p.name} cezasını tamamladı.');
      }
    }
    for (final s in _sessions) {
      s.injuries.forEach((id, w) {
        final p = byId[id];
        if (p == null) return;
        final ww = mineP(p) ? doctorReduce(w, doctorLevel) : w;
        p.injuryWeeks = ww;
        changed.add(p);
        if (mineP(p)) _notify('🩹 ${p.name} sakatlandı: $ww hafta yok.');
      });
      s.bans.forEach((id, w) {
        final p = byId[id];
        if (p == null) return;
        p.banWeeks = max(p.banWeeks, w);
        changed.add(p);
        if (mineP(p)) _notify('🟥 ${p.name} kırmızı kart gördü: $w maç cezalı.');
      });
      s.yellowsGiven.forEach((id, c) {
        final p = byId[id];
        if (p == null) return;
        p.yellows += c;
        changed.add(p);
        if (p.yellows >= 5) {
          p.yellows -= 5;
          p.banWeeks = max(p.banWeeks, 1);
          if (mineP(p)) _notify('🟨 ${p.name} 5. sarı kartını gördü: 1 maç cezalı.');
        }
      });
    }
    for (final p in changed) {
      batch.insert(
        'PlayerStatus',
        {'player_id': p.id, 'injury_weeks': p.injuryWeeks, 'ban_weeks': p.banWeeks, 'yellows': p.yellows},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  /// Son 5 oynanmis maci (en yeni sonda) W/D/L olarak dondurur.
  List<String> formOf(int tid) {
    final played = fixtures.where((f) => f.played && (f.home == tid || f.away == tid)).toList()
      ..sort((a, b) => a.week.compareTo(b.week));
    final last = played.length > 5 ? played.sublist(played.length - 5) : played;
    return last.map((f) {
      final my = f.home == tid ? f.hg! : f.ag!;
      final opp = f.home == tid ? f.ag! : f.hg!;
      return my > opp ? 'W' : my == opp ? 'D' : 'L';
    }).toList();
  }

  /// Kullanici takiminin sonraki n maci.
  List<Fixture> upcoming(int n) =>
      (fixtures.where((f) => !f.played && (f.home == teamId || f.away == teamId)).toList()
            ..sort((a, b) => a.week.compareTo(b.week)))
          .take(n)
          .toList();

  /// Hizli simulasyon: canli izlemeden, kayitli taktikle haftayi oynar.
  Future<void> quickPlayWeek() async {
    final s = beginWeek();
    if (s != null) {
      s.autoAll = true;
      s.simulateToEnd();
    }
    await finishWeek();
  }

  // ---- transfer ----
  int buyPrice(Player p) => (p.value * 1.1 * difficulty.buyFactor).round();
  int sellPrice(Player p) => (p.value * 0.8).round();

  int _groupCount(int tid, String grp) => players.where((p) => p.teamId == tid && p.grp == grp).length;

  /// Basariliysa null, degilse hata mesaji.
  Future<String?> buy(Player p) => buyAt(p, buyPrice(p));

  /// Pazarlik: teklif kabul, karsi teklif ya da ret. Kabulde transfer yapilir.
  Future<({String? error, int? counter})> negotiate(Player p, int offer) async {
    final full = buyPrice(p);
    final r = bargain(rng, offer, full);
    switch (r.kind) {
      case BargainKind.accepted:
        return (error: await buyAt(p, r.price), counter: null);
      case BargainKind.counter:
        return (error: null, counter: r.price);
      case BargainKind.refused:
        return (error: '${teamName(p.teamId)} teklifi reddetti', counter: null);
    }
  }

  Future<String?> buyAt(Player p, int price) async {
    if (p.teamId == teamId) return 'Oyuncu zaten takımınızda';
    if (myTeam.budget < price) return 'Bütçe yetersiz';
    if (squad(teamId).length >= kMaxSquad) return 'Kadro dolu (maks. $kMaxSquad)';
    if (squad(p.teamId).length <= kMinSquad || _groupCount(p.teamId, p.grp) <= (kMinByGroup[p.grp] ?? 0)) {
      return 'Rakip kulüp bu oyuncuyu satmak istemiyor';
    }
    final from = p.teamId;
    myTeam.budget -= price;
    team(from).budget += price;
    p.teamId = teamId;
    p.contract = kRenewYears;
    await _persistTransfer(p, [myTeam, team(from)]);
    ensureLineup();
    await _saveTactic();
    return null;
  }

  Future<String?> sell(Player p) async {
    if (p.teamId != teamId) return 'Oyuncu sizin değil';
    if (squad(teamId).length <= kMinSquad) return 'Kadro en az $kMinSquad oyuncu olmalı';
    if (_groupCount(teamId, p.grp) <= (kMinByGroup[p.grp] ?? 0)) {
      return 'Bu mevkide en az ${kMinByGroup[p.grp]} oyuncu kalmalı';
    }
    final buyers = teams.where((t) => t.id != teamId && squad(t.id).length < kMaxSquad).toList();
    if (buyers.isEmpty) return 'Alıcı kulüp bulunamadı';
    final to = buyers[rng.nextInt(buyers.length)];
    final price = sellPrice(p);
    myTeam.budget += price;
    to.budget -= price;
    p.teamId = to.id;
    p.contract = kRenewYears;
    await _persistTransfer(p, [myTeam, to]);
    ensureLineup();
    await _saveTactic();
    return null;
  }

  Future<void> _persistTransfer(Player p, List<Team> changed) async {
    final b = gdb.db.batch();
    b.update('Players', {'team_id': p.teamId}, where: 'id = ?', whereArgs: [p.id]);
    _stateRow(b, p);
    for (final t in changed) {
      b.update('Teams', {'budget': t.budget}, where: 'id = ?', whereArgs: [t.id]);
    }
    await b.commit(noResult: true);
  }

  // ---- Kupa Maçı Simülasyonu ----
  /// Kupa turlari sezonun %25 / %50 / %75'inde oynanir.
  int cupWeek(int round) => max(1, (totalWeeks * round / 4).round());
  bool get canPlayCup => !cupEliminated && cupRound <= 3 && week >= cupWeek(cupRound);

  String? playCupMatch() {
    if (cupEliminated) return 'Bu sezon kupadan elendiniz.';
    if (cupRound > 3) return 'Kupayı zaten kazandınız!';
    if (!canPlayCup) return 'Sıradaki kupa turu ${cupWeek(cupRound)}. haftada oynanacak.';

    final otherTeams = teams.where((t) => t.id != teamId).toList();
    if (otherTeams.isEmpty) return 'Rakip bulunamadı.';
    final opp = otherTeams[rng.nextInt(otherTeams.length)];

    final res = playTie(rng, teamStrength(myXI), teamStrength(autoXI(squad(opp.id), kFormations.first)));
    final won = res.won;
    final myGoals = res.my;
    final oppGoals = res.opp;
    final roundNames = ['Çeyrek Final', 'Yarı Final', 'Büyük Final'];
    final currentRoundName = roundNames[(cupRound - 1).clamp(0, 2)];

    if (won) {
      final prize = cupRound * 2000000;
      myTeam.budget += prize;
      unawaited(gdb.db.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]));
      if (cupRound >= 3) {
        cupRound = 4;
        totalTrophiesWon++;
        _notify('🏆 TEBRİKLER! ${opp.name} takımını $myGoals-$oppGoals yenerek KUPAYI KAZANDINIZ! (${_mil(prize)} ödül)');
        _saveMeta();
        return '🏆 KUPA ŞAMPİYONU! Finalde ${opp.name} mağlup edildi ($myGoals-$oppGoals)! Ödül: ${_mil(prize)}';
      } else {
        cupRound++;
        _notify('🎉 Kupa $currentRoundName: ${opp.name} takımını $myGoals-$oppGoals yenerek tur atladınız! (${_mil(prize)} ödül)');
        _saveMeta();
        return 'Tebrikler! ${opp.name} karşısında $myGoals-$oppGoals galip gelerek bir üst tura çıktınız! Ödül: ${_mil(prize)}';
      }
    } else {
      cupEliminated = true;
      _notify('❌ Kupadan Elendiniz: $currentRoundName maçında ${opp.name} takımına $myGoals-$oppGoals kaybettiniz.');
      _saveMeta();
      return 'Maalesef ${opp.name} takımına $myGoals-$oppGoals mağlup olarak kupadan elendiniz.';
    }
  }

  // ---- Avrupa kupalari (Faz 4) ----
  int get _myLeagueStrength {
    for (final c in clubs) {
      if (c.id == teamId) return c.strength;
    }
    return 5;
  }

  int euroWeekOf(int round) => euroWeek(round, totalWeeks);
  bool get canPlayEuro =>
      euroComp != EuroComp.none && !euroElim && euroRound <= 4 && week >= euroWeekOf(euroRound) && !seasonOver;

  /// Siradaki Avrupa maci; sonuc metnini doner (null = oynanamaz).
  String? playEuroMatch() {
    if (!canPlayEuro) return null;
    final me = clubs.where((c) => c.id == teamId).toList();
    if (me.isEmpty) return null;
    final opp = pickEuroOpponent(rng, clubs, prestige, euroComp, euroRound, me.first);
    if (opp == null) return null;
    final res = playTie(rng, teamStrength(myXI), euroStrength(prestige[opp.id] ?? 50));
    final roundName = kEuroRounds[(euroRound - 1).clamp(0, 3)];
    final tag = '${euroComp.label} $roundName';
    if (res.won) {
      final prize = euroPrize(euroComp, euroRound);
      myTeam.budget += prize;
      unawaited(gdb.db.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]));
      if (euroRound >= 4) {
        euroRound = 5;
        euroTitles++;
        _notify('🏆 ${euroComp.label} ŞAMPİYONU! Finalde ${opp.name} yenildi (${res.score}). Ödül: ${_mil(prize)}', kind: NewsKind.cup);
      } else {
        euroRound++;
        _notify('🎉 $tag: ${opp.name} (${opp.country}) yenildi, ${res.score}. Ödül: ${_mil(prize)}', kind: NewsKind.cup);
      }
      _saveMeta();
      return '$tag: ${opp.name} (${opp.country}) takımını ${res.score} yendiniz! Ödül: ${_mil(prize)}';
    }
    euroElim = true;
    _notify('❌ $tag: ${opp.name} (${opp.country}) takımına ${res.score} kaybedip elendiniz.', kind: NewsKind.cup);
    _saveMeta();
    return '$tag: ${opp.name} (${opp.country}) takımına ${res.score} kaybettiniz, elendiniz.';
  }

  // ---- Tesis Geliştirme ----
  int get stadiumUpgradeCost => stadiumLevel * 3000000;
  int get facilityUpgradeCost => facilityLevel * 2500000;

  Future<String?> upgradeStadium() async {
    if (stadiumLevel >= 5) return 'Stadyum maksimum seviyede (5/5)';
    final cost = stadiumUpgradeCost;
    if (myTeam.budget < cost) return 'Bütçe yetersiz (${_mil(cost)} gerekli)';
    myTeam.budget -= cost;
    stadiumLevel++;
    await gdb.db.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]);
    await _saveMeta();
    _notify('🏟️ Stadyum genişletildi! Kapasite artırıldı (Seviye $stadiumLevel/5).');
    return null;
  }

  Future<String?> upgradeFacility() async {
    if (facilityLevel >= 5) return 'Altyapı tesisleri maksimum seviyede (5/5)';
    final cost = facilityUpgradeCost;
    if (myTeam.budget < cost) return 'Bütçe yetersiz (${_mil(cost)} gerekli)';
    myTeam.budget -= cost;
    facilityLevel++;
    await gdb.db.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]);
    await _saveMeta();
    _notify('⭐ Altyapı ve antrenman tesisleri geliştirildi (Seviye $facilityLevel/5).');
    return null;
  }

  // ---- Parti C: kulup yonetimi ----
  Future<void> _loadClubExtras(Map<String, Object?> m) async {
    mgrYears = ((m['mgr_years'] as int?) ?? 3).clamp(0, 9).toInt();
    mgrWage = (m['mgr_wage'] as int?) ?? 0;
    if (mgrWage == 0) mgrWage = managerBaseWage(rep);
    mgrWealth = (m['mgr_wealth'] as int?) ?? 0;
    final sn = m['sp_name'] as String?;
    final sy = (m['sp_years'] as int?) ?? 0;
    sponsor = (sn == null || sy <= 0)
        ? null
        : Sponsor(sn, SponsorKind.values[((m['sp_kind'] as int?) ?? 0).clamp(0, 2).toInt()], sy,
            (m['sp_fixed'] as int?) ?? 0, (m['sp_win'] as int?) ?? 0, (m['sp_home'] as int?) ?? 0);
    ticketLevel = ((m['ticket'] as int?) ?? 1).clamp(0, 2).toInt();
    scoutLevel = ((m['scout_level'] as int?) ?? 1).clamp(1, 5).toInt();
    u19W = (m['u19_w'] as int?) ?? 0;
    u19D = (m['u19_d'] as int?) ?? 0;
    u19L = (m['u19_l'] as int?) ?? 0;
    u19Gf = (m['u19_gf'] as int?) ?? 0;
    u19Ga = (m['u19_ga'] as int?) ?? 0;
    watch = {for (final r in await gdb.watchlist()) r['player_id'] as int};
    budgetHistory = [
      for (final r in await gdb.budgetLog())
        if (r['season'] == season) (r['budget'] as int?) ?? 0
    ];
    if (sponsor == null) refreshSponsorChoices();
  }

  void refreshSponsorChoices() {
    sponsorChoices = sponsorOffers(rng, prestige: rep, stadiumLevel: stadiumLevel);
  }

  Future<void> acceptSponsor(Sponsor s) async {
    sponsor = s;
    sponsorChoices = [];
    _notify('🤝 ${s.name} ile sponsorluk anlaşması imzalandı (${s.years} yıl).', kind: NewsKind.media);
    await _saveMeta();
  }

  Future<void> setTicket(int level) async {
    ticketLevel = level.clamp(0, 2).toInt();
    await _saveMeta();
  }

  int get u19Points => u19W * 3 + u19D;

  void _playU19(Fixture mine) {
    final home = mine.home == teamId;
    final oppId = home ? mine.away : mine.home;
    final mineStr = u19Strength(squad(teamId));
    final oppStr = u19Strength(squad(oppId));
    final r = home ? simulateU19(rng, mineStr, oppStr) : simulateU19(rng, oppStr, mineStr);
    final my = home ? r.$1 : r.$2;
    final op = home ? r.$2 : r.$1;
    u19Gf += my;
    u19Ga += op;
    if (my > op) {
      u19W++;
    } else if (my == op) {
      u19D++;
    } else {
      u19L++;
    }
  }

  void _weeklyScout(Batch batch) {
    final p = scoutFind(rng, players, level: scoutLevel, myTeamId: teamId, exclude: watch);
    if (p == null) return;
    watch.add(p.id);
    batch.insert('Watchlist', {'player_id': p.id}, conflictAlgorithm: ConflictAlgorithm.replace);
    _notify('🔭 Gözlemci: ${p.name} (${p.age} yaş, güç ${p.ca}, ${'★' * potentialStars(p.pa)}) izleme listesine eklendi.');
  }

  Future<void> toggleWatch(Player p) async {
    if (watch.remove(p.id)) {
      await gdb.db.delete('Watchlist', where: 'player_id = ?', whereArgs: [p.id]);
    } else {
      watch.add(p.id);
      await gdb.db.insert('Watchlist', {'player_id': p.id}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  int get scoutCost => scoutUpgradeCost(scoutLevel);

  Future<String?> upgradeScout() async {
    if (scoutLevel >= 5) return 'Maksimum seviyede (5/5)';
    if (myTeam.budget < scoutCost) return 'Bütçe yetersiz (${_mil(scoutCost)} gerekli)';
    myTeam.budget -= scoutCost;
    scoutLevel++;
    await gdb.db.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]);
    await _saveMeta();
    _notify('🔭 Gözlemci ağı genişledi (Seviye $scoutLevel/5).');
    return null;
  }

  /// Menajer sozlesmesini yenile: [askPercent] maas artisi istegi. Sonuc metni doner.
  Future<String> renewManager(int askPercent) async {
    final ch = managerRenewalChance(rep: rep, sat: satisfaction, askPercent: askPercent);
    if (rng.nextDouble() < ch) {
      mgrWage = managerWageWithRaise(rep, askPercent);
      mgrYears = 3;
      _notify('✍️ Yönetim sözleşmenizi 3 yıl uzattı (yıllık ${_mil(mgrWage)}).', kind: NewsKind.media);
      await _saveMeta();
      return 'Kabul edildi! Yeni maaş: ${_mil(mgrWage)}/yıl, 3 yıl.';
    }
    satisfaction = (satisfaction - 3).clamp(0.0, 100.0).toDouble();
    await _saveMeta();
    return 'Yönetim talebinizi reddetti (memnuniyet düştü).';
  }

  void _closeClubContracts() {
    mgrYears--;
    if (mgrYears <= 0) {
      mgrWage = managerBaseWage(rep);
      mgrYears = 2;
      _notify('✍️ Menajer sözleşmeniz otomatik yenilendi (2 yıl, ${_mil(mgrWage)}/yıl).');
    }
    final sp = sponsor;
    if (sp != null) {
      if (sp.years <= 1) {
        sponsor = null;
        _notify('🤝 ${sp.name} sponsorluğu sona erdi; yeni teklifler Kulüp sekmesinde.', kind: NewsKind.media);
      } else {
        sponsor = Sponsor(sp.name, sp.kind, sp.years - 1, sp.fixed, sp.perWin, sp.perHome);
      }
    }
    if (sponsor == null) refreshSponsorChoices();
  }

  // ---- Antrenor, doktor, basin toplantisi ----
  int get coachUpgradeCost => staffUpgradeCost(coachLevel);
  int get doctorUpgradeCost => staffUpgradeCost(doctorLevel);

  Future<String?> upgradeStaff({required bool coach}) async {
    final lvl = coach ? coachLevel : doctorLevel;
    if (lvl >= 5) return 'Maksimum seviyede (5/5)';
    final cost = staffUpgradeCost(lvl);
    if (myTeam.budget < cost) return 'Bütçe yetersiz (${_mil(cost)} gerekli)';
    myTeam.budget -= cost;
    if (coach) {
      coachLevel++;
    } else {
      doctorLevel++;
    }
    await gdb.db.update('Teams', {'budget': myTeam.budget}, where: 'id = ?', whereArgs: [teamId]);
    await _saveMeta();
    _notify(coach ? '🧑‍🏫 Antrenör kadrosu güçlendirildi (Seviye $coachLevel/5).' : '🩺 Sağlık ekibi güçlendirildi (Seviye $doctorLevel/5).');
    return null;
  }

  bool get canPress => !seasonOver && pressWeek != week && myFixture(week) != null;

  /// Mac oncesi basin toplantisi (haftada bir). Sonuc metnini doner.
  Future<String?> pressConference(PressChoice c) async {
    if (!canPress) return null;
    pressWeek = week;
    final f = formOf(teamId);
    final o = pressOutcome(rng, c, f.isEmpty ? null : f.last);
    final b = gdb.db.batch();
    for (final p in squad(teamId)) {
      p.morale = (p.morale + o.morale).clamp(0, 100).toInt();
      _stateRow(b, p);
    }
    await b.commit(noResult: true);
    satisfaction = (satisfaction + o.satisfaction).clamp(0.0, 100.0).toDouble();
    await _saveMeta();
    _notify(o.text, kind: NewsKind.media);
    return o.text;
  }

  // ---- Kiralama ----
  int loanFee(Player p) => (p.value * 0.15).round();

  Future<String?> loanPlayer(Player p) async {
    if (p.teamId == teamId) return 'Oyuncu zaten sizde';
    final fee = loanFee(p);
    if (myTeam.budget < fee) return 'Kiralama bedeli için bütçe yetersiz';
    if (squad(teamId).length >= kMaxSquad) return 'Kadro dolu (maks $kMaxSquad)';

    final fromId = p.teamId;
    myTeam.budget -= fee;
    team(fromId).budget += fee;
    p.teamId = teamId;
    p.isLoan = 1;
    p.loanParentTeamId = fromId;
    p.contract = 1;

    await _persistTransfer(p, [myTeam, team(fromId)]);
    _notify('🤝 ${p.name} sezon sonuna kadar ${teamName(fromId)} takımından kiralandı.');
    return null;
  }

  // Gol kralligi
  List<Player> topScorers({int count = 10}) {
    final list = [...players]..sort((a, b) => b.goalsScored.compareTo(a.goalsScored));
    return list.take(count).toList();
  }

  // Asist kralligi
  List<Player> topAssisters({int count = 10}) {
    final list = [...players]..sort((a, b) => b.assists.compareTo(a.assists));
    return list.take(count).toList();
  }

  // Haftanin 11'i (en formda oyuncular)
  List<Player> teamOfTheWeek() {
    final f = kFormations.first;
    return autoXI(players, f);
  }

  // ---- yeni sezon ----
  Future<void> newSeason() async {
    satisfaction = (satisfaction + kStartSatisfaction) / 2; // yeni sezonda kismen yenilenir
    await _ageAndBeginSeason();
  }

  Future<void> _ageAndBeginSeason({bool forceAuto = false}) async {
    final notes = <String>[];
    // Oyuncu sezon gecmisi: kendi kadronun sezon istatistikleri (sifirlanmadan once)
    final hb = gdb.db.batch();
    for (final p in squad(teamId)) {
      hb.insert(
          'PlayerHistory',
          {
            'player_id': p.id,
            'season': season,
            'team_name': teamName(teamId),
            'apps': p.appearances,
            'goals': p.goalsScored,
            'assists': p.assists,
            'ca': p.ca,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await hb.commit(noResult: true);
    // Kiralik oyuncular sezon sonunda sahibi kulube doner; sezon istatistikleri ve kupa sifirlanir
    for (final p in players.where((p) => p.isLoan == 1).toList()) {
      final parent = p.loanParentTeamId;
      if (parent != 0 && teams.any((t) => t.id == parent)) {
        if (p.teamId == teamId) notes.add('🤝 ${p.name} kiralık dönemini tamamladı, ${teamName(parent)} takımına döndü.');
        p.teamId = parent;
        p.contract = 3; // sezon basi azaltmasindan sonra da gecerli kalsin
      }
      p.isLoan = 0;
      p.loanParentTeamId = 0;
    }
    for (final p in players) {
      p.goalsScored = 0;
      p.assists = 0;
      p.appearances = 0;
    }
    cupRound = 1;
    cupEliminated = false;
    euroComp = euroQual;
    euroQual = EuroComp.none;
    euroRound = 1;
    euroElim = false;
    for (final p in players) {
      p.age++;
      final mine = p.teamId == teamId;
      if (mine) {
        // kullanicinin kadrosu haftalik antrenmanla gelisir/duser
      } else if (p.age <= 22 && p.ca < p.pa) {
        p.ca = min(p.pa, p.ca + rng.nextInt(4));
      } else if (p.age >= 31) {
        p.ca = max(1, p.ca - rng.nextInt(4));
      } else {
        p.ca = max(1, p.ca + rng.nextInt(3) - 1);
      }
      p.value = valueOf(p.ca, p.age);
      if (!mine) p.wage = (p.value * 0.12).round(); // kullanicinin oyuncularinda sozlesmedeki maas gecerli
      p.contract--;
      p.morale = ((p.morale + kBaseMorale) / 2).round();
    }
    await _offseasonRoster(notes);
    final b = gdb.db.batch();
    for (final p in players) {
      b.update('Players',
          {'age': p.age, 'ca': p.ca, 'value': p.value, 'wage': p.wage, 'team_id': p.teamId},
          where: 'id = ?', whereArgs: [p.id]);
      _stateRow(b, p);
    }
    await b.commit(noResult: true);
    for (final p in players) {
      p.injuryWeeks = 0;
      p.banWeeks = 0;
      p.yellows = 0;
    }
    await gdb.db.delete('PlayerStatus');
    news = [];
    season++;
    week = 1;
    lastResults = [];
    for (final n in notes) {
      _notify(n);
    }
    unawaited(gdb.db.delete('News', where: 'id NOT IN (SELECT id FROM News ORDER BY id DESC LIMIT 200)'));
    offers = [];
    await gdb.db.delete('Offers');
    await _generateFixtures();
    _setupSeasonGoals();
    u19W = u19D = u19L = u19Gf = u19Ga = 0;
    budgetHistory = [];
    await gdb.db.delete('BudgetLog');
    if (sponsor == null) refreshSponsorChoices();
    if (mgrWage == 0) mgrWage = managerBaseWage(rep);
    ensureLineup(forceAuto: forceAuto);
    await _saveMeta();
    await _saveTactic();
  }
}
