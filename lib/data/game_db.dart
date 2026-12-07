import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Asset icindeki game.db'yi yazilabilir konuma kopyalar. Takim/oyuncu isimlerini degistirmek
/// icin assets/game.db'yi (tools/build_game_db.py ciktisi) degistirmek yeterlidir.
class GameDb {
  late Database db;
  late String path;

  static Future<GameDb> open({int slot = 1}) async {
    final g = GameDb();
    final name = slot == 1 ? 'game.db' : 'game_slot_$slot.db';
    g.path = join(await getDatabasesPath(), name);
    if (!await databaseExists(g.path)) {
      await g._copyAsset();
    }
    await g._openAndPrepare();
    return g;
  }

  /// Belirtilen slotun ozet bilgilerini doner (slot bos ise null)
  static Future<Map<String, Object?>?> getSlotSummary(int slot) async {
    final name = slot == 1 ? 'game.db' : 'game_slot_$slot.db';
    final p = join(await getDatabasesPath(), name);
    if (!await databaseExists(p)) return null;
    Database? d;
    try {
      d = await openDatabase(p);
      final saves = await d.query('Save', where: 'id = 1');
      if (saves.isEmpty) return null;
      final s = saves.first;
      final tid = s['team_id'] as int?;
      if (tid == null) return null;
      final teams = await d.query('Teams', where: 'id = ?', whereArgs: [tid]);
      final leagues = await d.query('Leagues', where: 'id = ?', whereArgs: [s['league_id']]);
      final teamName = teams.isNotEmpty ? teams.first['name'] as String? : 'Bilinmeyen Takım';
      final leagueName = leagues.isNotEmpty ? leagues.first['name'] as String? : 'Bilinmeyen Lig';
      return {
        'slot': slot,
        'team_name': teamName,
        'league_name': leagueName,
        'season': s['season'],
        'week': s['week'],
        'sat': s['sat'],
      };
    } catch (_) {
      return null;
    } finally {
      await d?.close();
    }
  }

  /// Slotu siler
  static Future<void> deleteSlot(int slot) async {
    final name = slot == 1 ? 'game.db' : 'game_slot_$slot.db';
    final p = join(await getDatabasesPath(), name);
    if (await databaseExists(p)) {
      await deleteDatabase(p);
    }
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
      'stadium_level INTEGER DEFAULT 1',
      'facility_level INTEGER DEFAULT 1',
      'cup_round INTEGER DEFAULT 0',
      'cup_won INTEGER DEFAULT 0',
      'sound INTEGER DEFAULT 1',
      'difficulty INTEGER DEFAULT 1',
      'euro_comp INTEGER DEFAULT 0',
      'euro_qual INTEGER DEFAULT 0',
      'euro_round INTEGER DEFAULT 1',
      'euro_won INTEGER DEFAULT 0',
      'coach_level INTEGER DEFAULT 1',
      'pen_taker INTEGER DEFAULT 0',
      'sp_taker INTEGER DEFAULT 0',
      'doctor_level INTEGER DEFAULT 1',
      'mgr_years INTEGER DEFAULT 3',
      'mgr_wage INTEGER DEFAULT 0',
      'mgr_wealth INTEGER DEFAULT 0',
      'sp_name TEXT',
      'sp_kind INTEGER DEFAULT 0',
      'sp_years INTEGER DEFAULT 0',
      'sp_fixed INTEGER DEFAULT 0',
      'sp_win INTEGER DEFAULT 0',
      'sp_home INTEGER DEFAULT 0',
      'ticket INTEGER DEFAULT 1',
      'scout_level INTEGER DEFAULT 1',
      'u19_w INTEGER DEFAULT 0',
      'u19_d INTEGER DEFAULT 0',
      'u19_l INTEGER DEFAULT 0',
      'u19_gf INTEGER DEFAULT 0',
      'u19_ga INTEGER DEFAULT 0',
    ]) {
      try {
        await db.execute('ALTER TABLE Save ADD COLUMN $col');
      } catch (_) {}
    }
    await db.execute('CREATE TABLE IF NOT EXISTS PlayerState('
        'player_id INTEGER PRIMARY KEY, morale INTEGER, contract INTEGER, '
        'goals INTEGER DEFAULT 0, assists INTEGER DEFAULT 0, apps INTEGER DEFAULT 0, '
        'is_loan INTEGER DEFAULT 0, parent_team INTEGER DEFAULT 0)');
    await db.execute('CREATE TABLE IF NOT EXISTS News('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, season INTEGER, week INTEGER, kind INTEGER, text TEXT, '
        'read INTEGER DEFAULT 0)');
    await db.execute('CREATE TABLE IF NOT EXISTS Achievements(id TEXT PRIMARY KEY, season INTEGER)');
    await db.execute('CREATE TABLE IF NOT EXISTS PlayerHistory('
        'player_id INTEGER, season INTEGER, team_name TEXT, apps INTEGER, goals INTEGER, assists INTEGER, ca INTEGER, '
        'PRIMARY KEY(player_id, season))');
    await db.execute('CREATE TABLE IF NOT EXISTS Watchlist(player_id INTEGER PRIMARY KEY)');
    await db.execute('CREATE TABLE IF NOT EXISTS BudgetLog('
        'season INTEGER, week INTEGER, budget INTEGER, PRIMARY KEY(season, week))');
    await db.execute('CREATE TABLE IF NOT EXISTS Offers(team_id INTEGER PRIMARY KEY, reason TEXT)');
    await db.execute('CREATE TABLE IF NOT EXISTS Career('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, season INTEGER, team_name TEXT, league_name TEXT, '
        'pos INTEGER, target INTEGER, sat REAL, note TEXT)');
    await db.execute('CREATE TABLE IF NOT EXISTS Fixtures('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, week INTEGER, home INTEGER, away INTEGER, hg INTEGER, ag INTEGER)');
  }

  String get backupPath => '$path.bak';

  /// Slotun yedegini alir (ayni klasorde .bak dosyasi). Onceki yedegin ustune yazar.
  Future<void> backup() async {
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    } catch (_) {}
    await File(path).copy(backupPath);
  }

  /// Yedegin tarihi (yedek yoksa null).
  Future<DateTime?> backupTime() async {
    final f = File(backupPath);
    return await f.exists() ? f.lastModified() : null;
  }

  /// Yedegi geri yukler ve veritabanini yeniden acar.
  Future<bool> restoreBackup() async {
    final f = File(backupPath);
    if (!await f.exists()) return false;
    await db.close();
    await f.copy(path);
    await _openAndPrepare();
    return true;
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

  Future<List<Map<String, Object?>>> inbox({int limit = 150}) =>
      db.query('News', orderBy: 'id DESC', limit: limit);

  Future<List<Map<String, Object?>>> achievements() => db.query('Achievements');
  Future<List<Map<String, Object?>>> watchlist() => db.query('Watchlist');
  Future<List<Map<String, Object?>>> budgetLog() => db.query('BudgetLog', orderBy: 'season, week');

  Future<List<Map<String, Object?>>> playerHistory(int playerId) =>
      db.query('PlayerHistory', where: 'player_id = ?', whereArgs: [playerId], orderBy: 'season DESC', limit: 8);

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
