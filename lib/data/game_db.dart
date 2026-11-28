import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Asset icindeki game.db'yi yazilabilir konuma kopyalar. Takim/oyuncu isimlerini degistirmek
/// icin assets/game.db'yi (tools/build_game_db.py ciktisi) degistirmek yeterlidir.
class GameDb {
  late Database db;
  late String path;

  static Future<GameDb> open() async {
    final g = GameDb();
    g.path = join(await getDatabasesPath(), 'game.db');
    if (!await databaseExists(g.path)) {
      await g._copyAsset();
    }
    await g._openAndPrepare();
    return g;
  }

  Future<void> _copyAsset() async {
    await Directory(dirname(path)).create(recursive: true);
    final data = await rootBundle.load('assets/game.db');
    await File(path).writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
  }

  Future<void> _openAndPrepare() async {
    db = await openDatabase(path);
    await db.execute('CREATE TABLE IF NOT EXISTS Save('
        'id INTEGER PRIMARY KEY, team_id INTEGER, league_id INTEGER, week INTEGER, season INTEGER)');
    await db.execute('CREATE TABLE IF NOT EXISTS Lineup('
        'id INTEGER PRIMARY KEY, formation TEXT, mentality INTEGER, xi TEXT)');
    await db.execute('CREATE TABLE IF NOT EXISTS PlayerStatus('
        'player_id INTEGER PRIMARY KEY, injury_weeks INTEGER, ban_weeks INTEGER, yellows INTEGER)');
    try {
      // Eski kayitlarda 'press' sutunu yok; varsa hata verir, yok sayilir.
      await db.execute('ALTER TABLE Lineup ADD COLUMN press INTEGER DEFAULT 1');
    } catch (_) {}
    // Faz 2 (kariyer): eski kayitlarda sutunlar yok; varsa hata verir, yok sayilir.
    for (final col in [
      'sat REAL',
      'rep REAL',
      'target INTEGER',
      'start_budget INTEGER',
      'sacked INTEGER DEFAULT 0',
      'closed INTEGER DEFAULT 0',
      'captain INTEGER', // Faz 3
      'training INTEGER DEFAULT 0',
    ]) {
      try {
        await db.execute('ALTER TABLE Save ADD COLUMN $col');
      } catch (_) {}
    }
    await db.execute('CREATE TABLE IF NOT EXISTS PlayerState(player_id INTEGER PRIMARY KEY, morale INTEGER, contract INTEGER)');
    await db.execute('CREATE TABLE IF NOT EXISTS Offers(team_id INTEGER PRIMARY KEY, reason TEXT)');
    await db.execute('CREATE TABLE IF NOT EXISTS Career('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, season INTEGER, team_name TEXT, league_name TEXT, '
        'pos INTEGER, target INTEGER, sat REAL, note TEXT)');
    await db.execute('CREATE TABLE IF NOT EXISTS Fixtures('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, week INTEGER, home INTEGER, away INTEGER, hg INTEGER, ag INTEGER)');
  }

  /// Yeni oyun: veritabanini asset'ten sifirla (budce/transfer degisiklikleri silinir).
  Future<void> reset() async {
    await db.close();
    await deleteDatabase(path);
    await _copyAsset();
    await _openAndPrepare();
  }

  Future<List<Map<String, Object?>>> leagues() =>
      db.rawQuery('SELECT l.id, l.country, l.name, l.strength, COUNT(t.id) AS teams '
          'FROM Leagues l LEFT JOIN Teams t ON t.league_id = l.id GROUP BY l.id ORDER BY l.strength DESC, l.name');

  Future<List<Map<String, Object?>>> allClubs() => db.rawQuery(
      'SELECT t.id, t.name, t.league_id, t.budget, l.country, l.name AS lname, l.strength '
      'FROM Teams t JOIN Leagues l ON l.id = t.league_id');

  Future<List<Map<String, Object?>>> playerStates() => db.query('PlayerState');

  Future<List<Map<String, Object?>>> offers() => db.query('Offers');

  Future<List<Map<String, Object?>>> career() => db.query('Career', orderBy: 'id');

  Future<List<Map<String, Object?>>> teamsOf(int leagueId) =>
      db.query('Teams', where: 'league_id = ?', whereArgs: [leagueId], orderBy: 'budget DESC');

  Future<List<Map<String, Object?>>> playersOfLeague(int leagueId) => db.rawQuery(
      'SELECT p.* FROM Players p JOIN Teams t ON p.team_id = t.id WHERE t.league_id = ?', [leagueId]);

  Future<Map<String, Object?>?> loadSave() async {
    final r = await db.query('Save', where: 'id = 1');
    return r.isEmpty ? null : r.first;
  }

  Future<List<Map<String, Object?>>> statuses() => db.query('PlayerStatus');

  Future<Map<String, Object?>?> loadLineup() async {
    final r = await db.query('Lineup', where: 'id = 1');
    return r.isEmpty ? null : r.first;
  }

  Future<List<Map<String, Object?>>> fixtures() => db.query('Fixtures', orderBy: 'week, id');
}
