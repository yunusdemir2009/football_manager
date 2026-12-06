import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Uygulama ayarlari (tema, yazi boyutu, titresim). Kayit slotlarindan bagimsiz, kucuk bir metin dosyasinda tutulur.

/// "anahtar=deger" satirlarini ayristirir; bozuk satirlar yok sayilir.
Map<String, String> parseSettings(String text) {
  final out = <String, String>{};
  for (final line in text.split('\n')) {
    final i = line.indexOf('=');
    if (i <= 0) continue;
    out[line.substring(0, i).trim()] = line.substring(i + 1).trim();
  }
  return out;
}

String serializeSettings(Map<String, String> m) => m.entries.map((e) => '${e.key}=${e.value}').join('\n');

const List<double> kTextScales = [0.9, 1.0, 1.15, 1.3];

class AppSettings extends ChangeNotifier {
  static final AppSettings instance = AppSettings._();
  AppSettings._();

  int theme = 0; // 0 koyu, 1 acik, 2 sistem
  int scaleIndex = 1; // kTextScales indeksi
  bool haptics = true;

  double get textScale => kTextScales[scaleIndex];

  void applyMap(Map<String, String> m) {
    theme = (int.tryParse(m['theme'] ?? '') ?? 0).clamp(0, 2).toInt();
    scaleIndex = (int.tryParse(m['scale'] ?? '') ?? 1).clamp(0, kTextScales.length - 1).toInt();
    haptics = (m['haptics'] ?? '1') != '0';
  }

  Map<String, String> toMap() => {'theme': '$theme', 'scale': '$scaleIndex', 'haptics': haptics ? '1' : '0'};

  Future<File> _file() async => File(join(await getDatabasesPath(), 'settings.txt'));

  Future<void> load() async {
    try {
      final f = await _file();
      if (await f.exists()) applyMap(parseSettings(await f.readAsString()));
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      await (await _file()).writeAsString(serializeSettings(toMap()));
    } catch (_) {}
  }

  Future<void> update({int? theme, int? scaleIndex, bool? haptics}) async {
    if (theme != null) this.theme = theme;
    if (scaleIndex != null) this.scaleIndex = scaleIndex;
    if (haptics != null) this.haptics = haptics;
    notifyListeners();
    await _save();
  }
}
