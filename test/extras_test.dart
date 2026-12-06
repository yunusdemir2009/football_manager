import 'package:flutter_test/flutter_test.dart';
import 'package:football_manager/core/engine.dart';
import 'package:football_manager/core/extras.dart';

Player pl(int id, int team, int ca, {String grp = 'MID', int goals = 0, int assists = 0}) => Player(
      id: id,
      name: 'Oyuncu$id',
      age: 25,
      teamId: team,
      position: grp,
      grp: grp,
      finishing: 10,
      passing: 10,
      tackling: 10,
      vision: 10,
      stamina: 10,
      ca: ca,
      pa: ca + 5,
      value: 1000,
      wage: 100,
    )
      ..goalsScored = goals
      ..assists = assists;

void main() {
  test('zorluk: sadece kötü sonuçlar ölçeklenir', () {
    expect(scaleSatisfaction(-2.0, Difficulty.easy), closeTo(-1.4, 1e-9));
    expect(scaleSatisfaction(-2.0, Difficulty.hard), closeTo(-2.6, 1e-9));
    expect(scaleSatisfaction(2.0, Difficulty.hard), 2.0);
    expect(Difficulty.hard.buyFactor, greaterThan(Difficulty.easy.buyFactor));
  });

  test('seri hesabı', () {
    final r = streaksOf([(2, 0), (3, 1), (1, 1), (6, 1), (0, 1), (2, 2)]);
    expect(r.wins, 3);
    expect(r.winStreak, 2);
    expect(r.unbeaten, 4);
    expect(r.bigWin, 5);
  });

  test('başarılar: yalnızca yeni olanlar döner', () {
    const f = AchFacts(wins: 1, winStreak: 5, seasonClosed: true, pos: 1, target: 3, careerSeasons: 1);
    final got = newAchievements({}, f);
    expect(got, containsAll(['first_win', 'win5', 'target_met', 'champion']));
    expect(got.contains('rich'), false);
    expect(newAchievements({'first_win', 'win5', 'target_met', 'champion'}, f), isEmpty);
    // sezon kapanmadan sezon başarıları verilmez
    expect(newAchievements({}, const AchFacts(pos: 1, target: 3)), isEmpty);
    for (final id in got) {
      expect(achievementById(id), isNotNull);
    }
  });

  test('sezon özeti: şampiyon, gol kralı, en iyi atak/savunma', () {
    final a = Standing(1)..gf = 60..ga = 30..points = 80;
    final b = Standing(2)..gf = 40..ga = 20..points = 70;
    final players = [pl(1, 1, 60, goals: 20, assists: 3), pl(2, 2, 55, goals: 10, assists: 12), pl(3, 9, 50, goals: 99)];
    final s = buildSummary([a, b], players, (id) => 'T$id')!;
    expect(s.champion, 'T1');
    expect(s.topScorer, contains('Oyuncu1'));
    expect(s.topAssister, contains('Oyuncu2'));
    expect(s.bestAttack, startsWith('T1'));
    expect(s.bestDefense, startsWith('T2'));
    expect(s.lines.length, greaterThanOrEqualTo(5));
    expect(buildSummary([], players, (id) => 'T$id'), null);
  });

  test('rakip raporu: güç farkı ve öneri', () {
    final mine = [for (var i = 0; i < 16; i++) pl(i, 1, 50)];
    final strong = [for (var i = 0; i < 16; i++) pl(100 + i, 2, 58)];
    final weak = [for (var i = 0; i < 16; i++) pl(200 + i, 3, 42)];
    final r1 = buildReport(mine: mine, opp: strong, oppIsHome: true, oppForm: ['W']);
    expect(r1.strengthDiff, 8);
    expect(r1.tip, contains('kontra'));
    final r2 = buildReport(mine: mine, opp: weak, oppIsHome: false, oppForm: ['L', 'L', 'L']);
    expect(r2.strengthDiff, -8);
    expect(r2.tip, contains('Hücum'));
    expect(r2.tip, contains('kötü formda'));
    strong[0].injuryWeeks = 2;
    strong[1].banWeeks = 1;
    expect(buildReport(mine: mine, opp: strong, oppIsHome: true, oppForm: []).absent, 2);
  });

  test('haftalık seriler: puan, sıra ve gol kümülatif', () {
    final fx = [
      Fixture(1, 1, 1, 2, 2, 0),
      Fixture(2, 1, 3, 4, 1, 1),
      Fixture(3, 2, 2, 1, 0, 0),
      Fixture(4, 2, 4, 3, 3, 0),
      Fixture(5, 3, 1, 3), // oynanmadı
    ];
    final ws = weeklySeries(fx, 1, [1, 2, 3, 4], {1: 'A', 2: 'B', 3: 'C', 4: 'D'});
    expect(ws.points, [3, 4]);
    expect(ws.gf, [2, 2]);
    expect(ws.ga, [0, 0]);
    expect(ws.positions.first, 1);
    expect(ws.isEmpty, false);
    expect(weeklySeries([], 1, [1, 2], {1: 'A', 2: 'B'}).isEmpty, true);
  });

  test('kulüp karnesi notu ve satırları', () {
    expect(clubGrade(1, 5), 'A');
    expect(clubGrade(5, 5), 'B');
    expect(clubGrade(7, 5), 'C');
    expect(clubGrade(11, 5), 'D');
    expect(clubGrade(15, 5), 'F');
    final l = clubReportLines(
        pos: 3, target: 5, teamCount: 20, points: 60, gf: 50, ga: 30, budget: 900000, startBudget: 1000000, mood: 'Memnun');
    expect(l.length, 5);
    expect(l.first, contains('A'));
    expect(l[2], contains('+20'));
    expect(l[3], contains('-100K'));
  });

  test('rakip raporu formu taşır', () {
    final mine = [for (var i = 0; i < 16; i++) pl(i, 1, 50)];
    final opp = [for (var i = 0; i < 16; i++) pl(100 + i, 2, 50)];
    final r = buildReport(mine: mine, opp: opp, oppIsHome: true, oppForm: ['W', 'L']);
    expect(r.form, ['W', 'L']);
  });
}
